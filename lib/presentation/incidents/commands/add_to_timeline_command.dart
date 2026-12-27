import 'package:discord_bot/application/autharie_contract.dart';
import 'package:discord_bot/application/incidents/incident_card.dart';
import 'package:discord_bot/domain/actor.dart';
import 'package:discord_bot/domain/incident.dart';
import 'package:discord_bot/presentation/shared/private_answer.dart';
import 'package:mineral/api.dart';
import 'package:mineral/container.dart';

final class AddToTimelineCommand implements MessageCommand {
  Future<void> handle(MessageCommandContext ctx, CommandOptions options) =>
      answerPrivately(ctx.interaction, () async {
        final message = ctx.target;
        if (message.content.isEmpty) {
          return MessageBuilder.text("Ce message n'a pas de texte.");
        }

        final autharie = ioc.resolve<AutharieContract>();
        final incident = (await autharie.incidents(openOnly: false))
            .where((known) => known.link?.threadId == message.channelId.value)
            .firstOrNull;
        if (incident == null) {
          return MessageBuilder.text(
            "Ce message n'est pas dans le thread d'un incident.",
          );
        }

        final author = await message.resolveUser();
        await autharie.addNote(
          Actor(ctx.user.id.value),
          incident.id,
          message.content,
          source: NoteSource(
            author: author.username,
            writtenAt: message.createdAt,
          ),
        );
        return MessageBuilder.text('Ajouté à ${titleOf(incident)}.');
      });

  @override
  MessageCommandBuilder build() => MessageCommandBuilder()
    ..setName('Ajouter à la chronologie')
    ..setHandle(handle);
}
