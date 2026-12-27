import 'package:discord_bot/application/autharie_contract.dart';
import 'package:discord_bot/application/messages/discord_messages.dart';
import 'package:discord_bot/application/messages/discord_places.dart';
import 'package:discord_bot/application/pages/page_card.dart';
import 'package:discord_bot/application/shifts/person_name.dart';
import 'package:discord_bot/domain/autharie_event.dart';
import 'package:discord_bot/domain/schedule.dart';
import 'package:mineral/api.dart';

final class PageReactions {
  final AutharieContract _autharie;
  final DiscordMessages _messages;
  final DiscordPlaces _places;

  PageReactions(this._autharie, this._messages, this._places);

  Future<void> sent(PageSent event) async {
    final page = await _current(event.page);
    var everyoneReached = true;
    for (final person in page.targets) {
      final reached = await _messages.publishPrivately(
        discordUserId: person.discordUserId,
        eventId: event.id,
        objectId: page.id,
        builder: pageCard(page),
      );
      everyoneReached = everyoneReached && reached;
    }

    final staysPrivate =
        page.reason is SignalReason && page.level == 1 && !page.escalate;
    if (!staysPrivate || !everyoneReached) {
      await _publishToTeam(event.id, page);
    }
  }

  Future<void> acknowledged(PageAcknowledged event) async {
    final page = await _current(event.page);
    await _removeButtons(_channelOf(page), page.id);
    for (final person in page.targets) {
      if (person.discordUserId case final id?) {
        await _removeButtons(await _messages.directChannelOf(id), page.id);
      }
    }
  }

  Future<void> _publishToTeam(String eventId, Page page) async {
    final unlinked = [
      for (final person in page.targets)
        if (person.discordUserId == null) person,
    ];
    final escalates = page.escalate || unlinked.isNotEmpty;
    await _messages.publish(
      channelId: _channelOf(page),
      eventId: eventId,
      objectId: page.id,
      builder: pageCard(
        page,
        called: [
          [
            ...page.targets.map(nameOfPerson),
            if (escalates) '<@&${_places.escalationRoleId}>',
          ].join(' '),
          for (final person in unlinked)
            "${nameOfPerson(person)} n'a pas lié son compte Discord.",
        ],
      ),
      mentions: AllowedMentions(
        users: [
          for (final person in page.targets)
            if (person.discordUserId case final id?) Snowflake(id),
        ],
        roles: [if (escalates) Snowflake(_places.escalationRoleId)],
      ),
    );
  }

  Future<Page> _current(Page page) async => switch (page.reason) {
    IncidentReason(:final incident) => Page(
      id: page.id,
      level: page.level,
      reason: IncidentReason((await _autharie.incident(incident.id)).incident),
      targets: page.targets,
      escalate: page.escalate,
      actions: page.actions,
    ),
    SignalReason() => page,
  };

  String _channelOf(Page page) => switch (page.reason) {
    IncidentReason(:final incident) =>
      incident.link?.threadId ?? _places.incidentsChannelId,
    SignalReason() => _places.alertsChannelId,
  };

  Future<void> _removeButtons(String channelId, String pageId) async {
    for (final messageId in await _messages.about(channelId, pageId)) {
      await _messages.removeButtons(channelId, messageId);
    }
  }
}
