import 'package:discord_bot/application/autharie_contract.dart';
import 'package:mineral/api.dart';
import 'package:mineral/container.dart';
import 'package:mineral/contracts.dart';

Future<void> answerPrivately(
  InteractionContract interaction,
  Future<MessageBuilder> Function() answer,
) async {
  await interaction.wait();
  await interaction.editReply(builder: await _explained(answer));
}

Future<void> replyPrivately(InteractionContract interaction, String text) =>
    interaction.reply(builder: MessageBuilder.text(text), ephemeral: true);

String explain(AutharieFailure failure) => switch (failure) {
  NotLinked() =>
    'Compte non lié. Utilise `/astreinte lier` pour lier ton compte Autharie.',
  Refused(:final message) => 'Autharie a refusé : $message',
  Unavailable() => 'Autharie ne répond pas. Réessaie dans un instant.',
};

Future<MessageBuilder> _explained(
  Future<MessageBuilder> Function() answer,
) async {
  try {
    return await answer();
  } on AutharieFailure catch (failure) {
    ioc.resolve<LoggerContract>().warn('$failure');
    return MessageBuilder.text(explain(failure));
  } on Object catch (error) {
    ioc.resolve<LoggerContract>().error('$error');
    return MessageBuilder.text(
      'Une erreur est survenue. Elle est dans les logs du bot.',
    );
  }
}
