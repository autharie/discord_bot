import 'package:discord_bot/application/autharie_contract.dart';
import 'package:discord_bot/application/messages/card.dart';
import 'package:discord_bot/application/shifts/person_name.dart';
import 'package:discord_bot/application/shifts/shift_card.dart';
import 'package:discord_bot/domain/actor.dart';
import 'package:discord_bot/domain/schedule.dart';
import 'package:discord_bot/presentation/astreinte/paris_time.dart';
import 'package:discord_bot/presentation/shared/private_answer.dart';
import 'package:mineral/api.dart';
import 'package:mineral/container.dart';

final class AstreinteCommand implements CommandDeclaration {
  static const _shownPeriod = Duration(days: 28);
  static const _mostChoices = 25;

  AutharieContract get _autharie => ioc.resolve<AutharieContract>();

  Future<void> now(GuildCommandContext ctx, CommandOptions options) =>
      answerPrivately(
        ctx.interaction,
        () async => card(describeOnCall(await _autharie.onCallNow())),
      );

  Future<void> schedule(GuildCommandContext ctx, CommandOptions options) =>
      answerPrivately(ctx.interaction, () async {
        final shifts = await _nextShifts();
        return shifts.isEmpty
            ? MessageBuilder.text('Aucune garde prévue.')
            : card(shifts.map(_line).join('\n'));
      });

  Future<void> swap(GuildCommandContext ctx, CommandOptions options) =>
      answerPrivately(ctx.interaction, () async {
        final shift = _readShift(options.require('garde'));
        if (shift == null) {
          return MessageBuilder.text('Choisis une garde dans la liste.');
        }
        final person = options.require<Member>('personne');
        await _autharie.requestSwap(
          Actor(ctx.member.id.value),
          SwapRequest(
            role: shift.role,
            shiftStartsAt: shift.startsAt,
            targetDiscordUserId: person.id.value,
          ),
        );
        return MessageBuilder.text(
          "Demande d'échange envoyée à <@${person.id.value}>.",
        );
      });

  Future<void> replace(GuildCommandContext ctx, CommandOptions options) =>
      answerPrivately(ctx.interaction, () async {
        final startsAt = parisTime(options.require('début'));
        final endsAt = parisTime(options.require('fin'));
        if (startsAt == null || endsAt == null) {
          return MessageBuilder.text(
            'Date illisible. Écris `AAAA-MM-JJ HH:MM`, heure de Paris.',
          );
        }
        final person = options.require<Member>('personne');
        await _autharie.replace(
          Actor(ctx.member.id.value),
          Replacement(
            role: OnCallRole.values.byName(options.require('rôle')),
            discordUserId: person.id.value,
            startsAt: startsAt,
            endsAt: endsAt,
          ),
        );
        return MessageBuilder.text(
          'Remplacement enregistré : <@${person.id.value}>, '
          '${dateIn(startsAt)} → ${dateIn(endsAt)}.',
        );
      });

  Future<void> link(GuildCommandContext ctx, CommandOptions options) =>
      answerPrivately(ctx.interaction, () async {
        final link = await _autharie.startAccountLink(
          Actor(ctx.member.id.value),
        );
        return MessageBuilder.text(
          'Ouvre ce lien pour lier ton compte : ${link.url}\n'
          "Il marche une seule fois, jusqu'au ${dateIn(link.expiresAt)}.",
        );
      });

  Future<void> unlink(GuildCommandContext ctx, CommandOptions options) =>
      answerPrivately(ctx.interaction, () async {
        await _autharie.removeAccountLink(Actor(ctx.member.id.value));
        return MessageBuilder.text("Ton compte n'est plus lié.");
      });

  Future<List<Shift>> _nextShifts() {
    final from = DateTime.now().toUtc();
    return _autharie.schedule(from: from, to: from.add(_shownPeriod));
  }

  String _line(Shift shift) =>
      '${dateIn(shift.startsAt)} → ${dateIn(shift.endsAt)} · '
      '${nameOfRole(shift.role)} : ${nameOfPerson(shift.person)}';

  Future<List<Choice<String>>> _suggestShifts(AutocompleteContext ctx) async {
    final userId = ctx.userId?.value;
    if (userId == null) {
      return const [];
    }
    try {
      return [
        for (final shift in await _nextShifts())
          if (shift.person.discordUserId == userId)
            Choice(
              '${nameOfRole(shift.role)}, ${parisDay(shift.startsAt)}',
              '${shift.role.name}|${shift.startsAt.toUtc().toIso8601String()}',
            ),
      ].take(_mostChoices).toList();
    } on AutharieFailure {
      return const [];
    }
  }

  ({OnCallRole role, DateTime startsAt})? _readShift(String value) {
    if (value.split('|') case [final roleName, final start]) {
      final role = OnCallRole.values.asNameMap()[roleName];
      final startsAt = DateTime.tryParse(start);
      if (role != null && startsAt != null) {
        return (role: role, startsAt: startsAt);
      }
    }
    return null;
  }

  @override
  CommandDeclarationBuilder build() => CommandDeclarationBuilder()
    ..setName('astreinte')
    ..setDescription("Affiche et organise l'astreinte")
    ..addSubCommand((command) {
      command
        ..setName('qui')
        ..setDescription("Affiche qui est d'astreinte maintenant")
        ..setHandle(now);
    })
    ..addSubCommand((command) {
      command
        ..setName('planning')
        ..setDescription('Affiche les quatre prochaines semaines')
        ..setHandle(schedule);
    })
    ..addSubCommand((command) {
      command
        ..setName('échanger')
        ..setDescription("Demande à quelqu'un de prendre une de tes gardes")
        ..addOption(
          Option.string(
            name: 'garde',
            description: 'La garde à donner',
            required: true,
            autocomplete: true,
            onAutocomplete: _suggestShifts,
          ),
        )
        ..addOption(
          Option.user(
            name: 'personne',
            description: 'Qui prendrait la garde',
            required: true,
          ),
        )
        ..setHandle(swap);
    })
    ..addSubCommand((command) {
      command
        ..setName('remplacer')
        ..setDescription("Met quelqu'un d'astreinte sur une période")
        ..addOption(
          Option.user(
            name: 'personne',
            description: 'Qui sera de garde',
            required: true,
          ),
        )
        ..addOption(
          Option.string(
            name: 'début',
            description: 'AAAA-MM-JJ HH:MM, heure de Paris',
            required: true,
          ),
        )
        ..addOption(
          Option.string(
            name: 'fin',
            description: 'AAAA-MM-JJ HH:MM, heure de Paris',
            required: true,
          ),
        )
        ..addOption(
          ChoiceOption.string(
            name: 'rôle',
            description: 'Principal ou secondaire',
            required: true,
            choices: [
              for (final role in OnCallRole.values)
                Choice(nameOfRole(role), role.name),
            ],
          ),
        )
        ..setHandle(replace);
    })
    ..addSubCommand((command) {
      command
        ..setName('lier')
        ..setDescription('Lie ton compte Discord à ton compte Autharie')
        ..setHandle(link);
    })
    ..addSubCommand((command) {
      command
        ..setName('délier')
        ..setDescription('Supprime le lien avec ton compte Autharie')
        ..setHandle(unlink);
    });
}
