import 'package:discord_bot/domain/signal.dart';
import 'package:discord_bot/presentation/actions/components/action_buttons.dart';
import 'package:discord_bot/presentation/discord/card.dart';
import 'package:mineral/api.dart';

MessageBuilder signalCard(Signal signal, {String? mentioned}) {
  final closedAt = signal.closedAt;
  return card(
    [
      closedAt == null ? '### ${signal.kind}' : '### ~~${signal.kind}~~',
      '**Sujet** : `${signal.subject}`',
      signal.message,
      '**Ouvert** : ${dateIn(signal.openedAt)}',
      if (closedAt != null) '**Fermé** : ${dateIn(closedAt)}',
      if (mentioned != null) '<@$mentioned>',
    ].join('\n'),
    color: closedAt == null ? Color.red_600 : Color.green_600,
    buttons: objectButtons(ActedKind.signal, signal.id, signal.actions),
  );
}
