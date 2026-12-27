import 'package:discord_bot/application/autharie_api.dart';
import 'package:discord_bot/domain/actor.dart';
import 'package:discord_bot/domain/incident.dart';
import 'package:discord_bot/presentation/discord/discord_messages.dart';
import 'package:discord_bot/presentation/discord/private_answer.dart';
import 'package:discord_bot/presentation/incidents/incident_card.dart';
import 'package:discord_bot/presentation/incidents/incident_choice.dart';
import 'package:mineral/api.dart';
import 'package:mineral/container.dart';

final class PostmortemCommand implements CommandDeclaration {
  Future<void> handle(GuildCommandContext ctx, CommandOptions options) =>
      answerPrivately(ctx.interaction, () async {
        final chosen = await chosenIncident(options.require('incident'));
        final link = options.get<String>('lien');
        return link == null
            ? _postDraft(chosen.incident)
            : _publish(Actor(ctx.member.id.value), chosen.incident, link);
      });

  Future<MessageBuilder> _postDraft(Incident incident) async {
    final threadId = incident.link?.threadId;
    if (threadId == null) {
      return MessageBuilder.text("Cet incident n'a pas de thread.");
    }
    final draft = await ioc.resolve<AutharieApi>().postmortem(incident.id);
    await ioc.resolve<DiscordMessages>().sendFile(
      threadId,
      name: draft.filename,
      content: draft.markdown,
    );
    return MessageBuilder.text('Brouillon posté dans <#$threadId>.');
  }

  Future<MessageBuilder> _publish(
    Actor actor,
    Incident incident,
    String link,
  ) async {
    final url = Uri.tryParse(link.trim());
    if (url == null || !url.isScheme('https') || url.host.isEmpty) {
      return MessageBuilder.text('Le lien doit commencer par `https://`.');
    }
    await ioc.resolve<AutharieApi>().publishPostmortem(actor, incident.id, url);
    return MessageBuilder.text('Post-mortem publié pour ${titleOf(incident)}.');
  }

  @override
  CommandDeclarationBuilder build() => CommandDeclarationBuilder()
    ..setName('postmortem')
    ..setDescription('Poste le brouillon, ou déclare le post-mortem publié')
    ..addOption(incidentOption())
    ..addOption(
      Option.string(name: 'lien', description: 'Adresse du post-mortem publié'),
    )
    ..setHandle(handle);
}
