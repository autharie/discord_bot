import 'package:discord_bot/application/autharie_feed.dart';
import 'package:discord_bot/domain/autharie_event.dart';
import 'package:discord_bot/presentation/discord/discord_messages.dart';
import 'package:discord_bot/presentation/discord/discord_places.dart';
import 'package:discord_bot/presentation/signals/signal_card.dart';
import 'package:mineral/container.dart';

final class OnSignalClosed implements EventHandler<SignalClosed> {
  final DiscordMessages _messages = ioc.resolve<DiscordMessages>();
  final String _channelId = ioc.resolve<DiscordPlaces>().alertsChannelId;

  @override
  Future<void> handle(SignalClosed event) async {
    final signal = event.signal;
    for (final id in await _messages.about(_channelId, signal.id)) {
      await _messages.edit(_channelId, id, signalCard(signal));
    }
  }
}
