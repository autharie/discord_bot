import 'package:discord_bot/application/autharie_contract.dart';
import 'package:discord_bot/application/messages/discord_messages.dart';
import 'package:discord_bot/application/messages/discord_places.dart';
import 'package:discord_bot/application/signals/signal_card.dart';
import 'package:discord_bot/domain/autharie_event.dart';
import 'package:mineral/api.dart';

final class SignalReactions {
  final AutharieContract _autharie;
  final DiscordMessages _messages;
  final DiscordPlaces _places;

  SignalReactions(this._autharie, this._messages, this._places);

  Future<void> opened(SignalOpened event) async {
    final onCall = await _onCall();
    await _messages.publish(
      channelId: _places.alertsChannelId,
      eventId: event.id,
      objectId: event.signal.id,
      builder: signalCard(event.signal, mentioned: onCall),
      mentions: AllowedMentions(users: [if (onCall != null) Snowflake(onCall)]),
    );
  }

  Future<void> closed(SignalClosed event) async {
    final signal = event.signal;
    final channelId = _places.alertsChannelId;
    final ids = await _messages.about(
      channelId,
      signal.id,
      since: signal.openedAt,
    );
    for (final id in ids) {
      await _messages.edit(channelId, id, signalCard(signal));
    }
  }

  Future<String?> _onCall() async {
    try {
      return (await _autharie.onCallNow()).primary.discordUserId;
    } on Refused {
      return null;
    }
  }
}
