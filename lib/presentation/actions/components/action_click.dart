import 'package:discord_bot/application/autharie_contract.dart';
import 'package:discord_bot/application/messages/action_buttons.dart';
import 'package:discord_bot/application/messages/discord_messages.dart';
import 'package:discord_bot/domain/actor.dart';
import 'package:discord_bot/domain/offered_action.dart';
import 'package:discord_bot/presentation/actions/components/action_form.dart';
import 'package:discord_bot/presentation/shared/private_answer.dart';
import 'package:mineral/api.dart';
import 'package:mineral/container.dart';
import 'package:mineral/contracts.dart';
import 'package:mineral/events.dart';

const _gone = "Cette action n'est plus possible.";
const _done = 'Fait.';
const _patience = Duration(seconds: 2);

typedef _Click = ({
  InteractionContract interaction,
  String customId,
  String channelId,
  String messageId,
  Actor actor,
});

final class GuildActionClick extends GuildButtonClickEvent {
  @override
  Future<void> handle(GuildButtonContext ctx) => _click((
    interaction: ctx.interaction,
    customId: ctx.customId,
    channelId: ctx.channelId.value,
    messageId: ctx.messageId.value,
    actor: Actor(ctx.member.id.value),
  ));
}

final class PrivateActionClick extends PrivateButtonClickEvent {
  @override
  Future<void> handle(PrivateButtonContext ctx) => _click((
    interaction: ctx.interaction,
    customId: ctx.customId,
    channelId: ctx.channelId.value,
    messageId: ctx.messageId.value,
    actor: Actor(ctx.authorId!.value),
  ));
}

final class GuildActionSubmit
    extends GuildModalSubmitEvent<Map<String, dynamic>> {
  @override
  Future<void> handle(GuildModalContext ctx, Map<String, dynamic> data) =>
      _submit(ctx.interaction, ctx.customId, Actor(ctx.member.id.value), data);
}

final class PrivateActionSubmit
    extends PrivateModalSubmitEvent<Map<String, dynamic>> {
  @override
  Future<void> handle(PrivateModalContext ctx, Map<String, dynamic> data) =>
      _submit(ctx.interaction, ctx.customId, Actor(ctx.user.id.value), data);
}

Future<void> _click(_Click click) async {
  switch (click.customId.split(':')) {
    case ['act', final kind, final id, ...final action]:
      await _act(click.interaction, click.actor, kind, id, action.join(':'));
    case ['go', final method, ...final path]:
      await _go(click, ActionCall(method, path.join(':')));
  }
}

Future<void> _act(
  InteractionContract interaction,
  Actor actor,
  String kind,
  String id,
  String actionId,
) async {
  final OfferedAction? action;
  try {
    action = await _offered(
      kind,
      id,
      actionId,
    ).timeout(_patience, onTimeout: () => throw const Unavailable('timeout'));
  } on AutharieFailure catch (failure) {
    return replyPrivately(interaction, explain(failure));
  }

  if (action == null) {
    return replyPrivately(interaction, _gone);
  }
  if (action.form case final form?) {
    return interaction.modal(
      modalOf(form, customId: 'form:$kind:$id:$actionId'),
    );
  }
  final call = action.call;
  await answerPrivately(interaction, () async {
    await ioc.resolve<AutharieContract>().perform(actor, call);
    return MessageBuilder.text(_done);
  });
}

Future<void> _go(_Click click, ActionCall call) =>
    answerPrivately(click.interaction, () async {
      await ioc.resolve<AutharieContract>().perform(click.actor, call);
      try {
        await ioc.resolve<DiscordMessages>().removeButtons(
          click.channelId,
          click.messageId,
        );
      } on Exception catch (error) {
        ioc.resolve<LoggerContract>().warn('$error');
      }
      return MessageBuilder.text(_done);
    });

Future<void> _submit(
  InteractionContract interaction,
  String customId,
  Actor actor,
  Map<String, dynamic> data,
) async {
  if (customId.split(':') case [
    'form',
    final kind,
    final id,
    ...final action,
  ]) {
    await answerPrivately(interaction, () async {
      final offered = await _offered(kind, id, action.join(':'));
      if (offered == null) {
        return MessageBuilder.text(_gone);
      }
      await ioc.resolve<AutharieContract>().perform(actor, offered.call, {
        if (offered.form case final form?) ...valuesOf(form, data),
      });
      return MessageBuilder.text(_done);
    });
  }
}

Future<OfferedAction?> _offered(String kind, String id, String action) async {
  final autharie = ioc.resolve<AutharieContract>();
  final actions = switch (ActedKind.values.asNameMap()[kind]) {
    ActedKind.incident => (await autharie.incident(id)).incident.actions,
    ActedKind.signal => (await autharie.signal(id)).actions,
    null => const <OfferedAction>[],
  };
  return actions.where((offered) => offered.id == action).firstOrNull;
}
