import 'package:discord_bot/domain/offered_action.dart';
import 'package:discord_bot/presentation/discord/card.dart';
import 'package:mineral/api.dart';

enum ActedKind { incident, signal }

const _longestLabel = 80;

List<Button> objectButtons(
  ActedKind kind,
  String objectId,
  List<OfferedAction> actions,
) => [
  for (final action in actions)
    _button(action, 'act:${kind.name}:$objectId:${action.id}'),
];

List<Button> directButtons(List<OfferedAction> actions) => [
  for (final action in actions)
    _button(action, 'go:${action.call.method}:${action.call.path}'),
];

Button _button(OfferedAction action, String customId) => Button(
  type: switch (action.style) {
    ActionStyle.primary => ButtonType.primary,
    ActionStyle.secondary => ButtonType.secondary,
    ActionStyle.success => ButtonType.success,
    ActionStyle.danger => ButtonType.danger,
  },
  customId: customId,
  label: clip(action.label, _longestLabel),
);
