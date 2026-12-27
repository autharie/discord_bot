import 'package:discord_bot/application/autharie_contract.dart';
import 'package:discord_bot/application/messages/attempt_all.dart';
import 'package:discord_bot/application/messages/discord_messages.dart';
import 'package:discord_bot/application/messages/discord_places.dart';
import 'package:discord_bot/application/people.dart';
import 'package:discord_bot/application/shifts/shift_card.dart';
import 'package:discord_bot/domain/autharie_event.dart';
import 'package:discord_bot/domain/schedule.dart';
import 'package:mineral/api.dart';
import 'package:mineral/contracts.dart';

final class ShiftReactions {
  final AutharieContract _autharie;
  final DiscordMessages _messages;
  final DataStoreContract _discord;
  final DiscordPlaces _places;

  ShiftReactions(this._autharie, this._messages, this._discord, this._places);

  Future<void> started(ShiftStarted event) async {
    final handover = event.handover;
    final primary = handover.now.primary;
    final from = handover.previous?.primary.discordUserId;
    final to = primary.discordUserId;
    await attemptAll([
      () async => _messages.publish(
        channelId: _places.onCallChannelId,
        eventId: event.id,
        objectId: event.id,
        builder: handoverCard(handover, await People.read(_autharie)),
        mentions: _only(primary),
      ),
      if (to != null)
        () => _discord.role.add(
          memberId: to,
          guildId: _places.guildId,
          roleId: _places.onCallRoleId,
          reason: null,
        ),
      if (from != null && from != to)
        () => _discord.role.remove(
          memberId: from,
          guildId: _places.guildId,
          roleId: _places.onCallRoleId,
          reason: null,
        ),
    ]);
  }

  Future<void> swapRequested(SwapRequested event) async {
    final swap = event.swap;
    final reached = await _messages.publishPrivately(
      discordUserId: swap.target.discordUserId,
      eventId: event.id,
      objectId: swap.id,
      builder: swapCard(swap, withButtons: true),
    );
    await _messages.publish(
      channelId: _places.onCallChannelId,
      eventId: event.id,
      objectId: swap.id,
      builder: swapCard(swap, withButtons: !reached),
      mentions: _only(swap.target),
    );
  }

  AllowedMentions _only(Person person) => AllowedMentions(
    users: [if (person.discordUserId case final id?) Snowflake(id)],
  );
}
