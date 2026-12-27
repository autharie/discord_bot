import 'dart:convert';

import 'package:discord_bot/application/autharie_contract.dart';
import 'package:discord_bot/application/incidents/incident_card.dart';
import 'package:discord_bot/domain/actor.dart';
import 'package:discord_bot/domain/incident.dart';
import 'package:discord_bot/presentation/incidents/incident_choice.dart';
import 'package:discord_bot/presentation/shared/private_answer.dart';
import 'package:mineral/api.dart';
import 'package:mineral/container.dart';
import 'package:mineral/contracts.dart';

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
    final draft = await ioc.resolve<AutharieContract>().postmortem(incident.id);
    final file = MediaItem.fromNetwork('attachment://${draft.filename}')
      ..bytes = utf8.encode(draft.markdown);
    await ioc.resolve<DataStoreContract>().message.send<Message>(
      null,
      threadId,
      MessageBuilder.fromComponents([AttachedFile(file)])
        ..allowedMentions = const AllowedMentions.none(),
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
    await ioc.resolve<AutharieContract>().publishPostmortem(
      actor,
      incident.id,
      url,
    );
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
