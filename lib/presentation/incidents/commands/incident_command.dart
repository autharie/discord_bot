import 'package:discord_bot/application/autharie_contract.dart';
import 'package:discord_bot/application/incidents/incident_card.dart';
import 'package:discord_bot/application/messages/card.dart';
import 'package:discord_bot/application/people.dart';
import 'package:discord_bot/domain/incident.dart';
import 'package:discord_bot/domain/subject.dart';
import 'package:discord_bot/presentation/incidents/components/open_incident_modal.dart';
import 'package:discord_bot/presentation/incidents/incident_choice.dart';
import 'package:discord_bot/presentation/shared/private_answer.dart';
import 'package:mineral/api.dart';
import 'package:mineral/container.dart';

final class IncidentCommand implements CommandDeclaration {
  static const _longestEntry = 300;
  static const _longestAnswer = 3800;
  static final _subject = RegExp(
    r'^(deployment|dataplane|action):([0-9a-fA-F-]{36})$',
  );

  Future<void> open(GuildCommandContext ctx, CommandOptions options) async {
    final typed = options.get<String>('sujet');
    if (typed == null) {
      return ctx.interaction.modal(openIncidentModal(null));
    }

    final match = _subject.firstMatch(typed.trim());
    if (match == null) {
      return replyPrivately(
        ctx.interaction,
        'Sujet illisible. Écris `deployment:<uuid>` ou `dataplane:<uuid>`.',
      );
    }
    await ctx.interaction.modal(
      openIncidentModal(Subject(kind: match.group(1)!, id: match.group(2)!)),
    );
  }

  Future<void> list(GuildCommandContext ctx, CommandOptions options) =>
      answerPrivately(ctx.interaction, () async {
        final autharie = ioc.resolve<AutharieContract>();
        final incidents = await autharie.incidents(openOnly: true);
        if (incidents.isEmpty) {
          return MessageBuilder.text('Aucun incident ouvert.');
        }
        final people = await People.read(autharie);
        return card(
          [
            for (final incident in incidents) _line(incident, people),
          ].join('\n'),
        );
      });

  Future<void> show(
    GuildCommandContext ctx,
    CommandOptions options,
  ) => answerPrivately(ctx.interaction, () async {
    final detail = await chosenIncident(options.require('incident'));
    final people = await People.read(ioc.resolve<AutharieContract>());
    final header = '${describe(detail.incident, people)}\n\n**Chronologie**';
    return card('$header\n${_latest(detail.timeline, people, header.length)}');
  });

  String _line(Incident incident, People people) => [
    '**${severityOf(incident)}** ${titleOf(incident)}',
    if (incident.responsible case final subject?) people.nameOf(subject),
    if (incident.link?.threadId case final threadId?) '<#$threadId>',
  ].join(' · ');

  String _latest(List<TimelineEntry> timeline, People people, int used) {
    final lines = <String>[];
    var length = used;
    for (final entry in timeline.reversed) {
      final line =
          '${dateIn(entry.at)} '
          '${clip(entryLine(entry, people), _longestEntry)}';
      length += line.length + 1;
      if (length > _longestAnswer) {
        break;
      }
      lines.insert(0, line);
    }
    return lines.join('\n');
  }

  Future<List<Choice<String>>> _suggestSubjects(AutocompleteContext ctx) async {
    final subjects = {
      for (final incident in await suggestedIncidents(openOnly: true))
        if (incident.subject case final subject?) '$subject': incident,
    };
    return [
      for (final MapEntry(key: subject, value: incident) in subjects.entries)
        if (subject.contains(ctx.value))
          Choice(
            clip('$subject (${titleOf(incident)})', longestChoice),
            subject,
          ),
    ].take(mostChoices).toList();
  }

  @override
  CommandDeclarationBuilder build() => CommandDeclarationBuilder()
    ..setName('incident')
    ..setDescription('Ouvre et suit les incidents')
    ..addSubCommand((command) {
      command
        ..setName('ouvrir')
        ..setDescription('Ouvre un incident')
        ..addOption(
          Option.string(
            name: 'sujet',
            description: 'deployment:<uuid> ou dataplane:<uuid>',
            autocomplete: true,
            onAutocomplete: _suggestSubjects,
          ),
        )
        ..setHandle(open);
    })
    ..addSubCommand((command) {
      command
        ..setName('liste')
        ..setDescription('Affiche les incidents ouverts')
        ..setHandle(list);
    })
    ..addSubCommand((command) {
      command
        ..setName('voir')
        ..setDescription("Affiche la chronologie d'un incident")
        ..addOption(incidentOption())
        ..setHandle(show);
    });
}
