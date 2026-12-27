import 'package:discord_bot/application/autharie_api.dart';
import 'package:discord_bot/application/autharie_feed.dart';
import 'package:discord_bot/domain/autharie_event.dart';
import 'package:discord_bot/presentation/discord/discord_messages.dart';
import 'package:discord_bot/presentation/discord/discord_places.dart';
import 'package:discord_bot/presentation/signals/signal_card.dart';
import 'package:mineral/api.dart';
import 'package:mineral/container.dart';

final class OnSignalOpened implements EventHandler<SignalOpened> {
  final AutharieApi _api = ioc.resolve<AutharieApi>();
  final DiscordMessages _messages = ioc.resolve<DiscordMessages>();
  final String _channelId = ioc.resolve<DiscordPlaces>().alertsChannelId;

  @override
  Future<void> handle(SignalOpened event) async {
    final onCall = await _onCall();
    await _messages.publish(
      channelId: _channelId,
      eventId: event.id,
      objectId: event.signal.id,
      builder: signalCard(event.signal, mentioned: onCall),
      mentions: AllowedMentions(users: [if (onCall != null) Snowflake(onCall)]),
    );
  }

  Future<String?> _onCall() async {
    try {
      return (await _api.onCallNow()).primary.discordUserId;
    } on Refused {
      return null;
    }
  }
}
