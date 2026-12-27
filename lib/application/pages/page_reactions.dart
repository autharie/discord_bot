import 'package:discord_bot/application/autharie_contract.dart';
import 'package:discord_bot/application/messages/attempt_all.dart';
import 'package:discord_bot/application/messages/discord_messages.dart';
import 'package:discord_bot/application/messages/discord_places.dart';
import 'package:discord_bot/application/pages/page_card.dart';
import 'package:discord_bot/application/shifts/person_name.dart';
import 'package:discord_bot/domain/autharie_event.dart';
import 'package:discord_bot/domain/incident.dart';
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
    await attemptAll([
      for (final person in page.targets)
        if (person.discordUserId case final id?)
          () async => _removeButtons(await _messages.directChannelOf(id), page),
      () => _removeButtons(_fallbackOf(page), page),
      if (_threadOf(page) case final threadId?)
        () => _removeButtons(threadId, page),
    ]);
  }

  Future<void> _publishToTeam(String eventId, Page page) async {
    final fallback = _fallbackOf(page);
    final threadId = _threadOf(page);
    if (threadId == null) {
      return _publishIn(fallback, eventId, page);
    }
    try {
      await _publishIn(threadId, eventId, page);
    } on HttpStatusException catch (error) {
      if (isTemporaryDiscordFailure(error)) {
        rethrow;
      }
      await _publishIn(fallback, eventId, page);
    }
  }

  Future<void> _publishIn(String channelId, String eventId, Page page) async {
    final unlinked = [
      for (final person in page.targets)
        if (person.discordUserId == null) person,
    ];
    final escalates = page.escalate || unlinked.isNotEmpty;
    await _messages.publish(
      channelId: channelId,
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

  Future<Page> _current(Page page) async {
    final reason = page.reason;
    if (reason is! IncidentReason) {
      return page;
    }
    try {
      final detail = await _autharie.incident(reason.incident.id);
      return Page(
        id: page.id,
        level: page.level,
        reason: IncidentReason(detail.incident),
        targets: page.targets,
        escalate: page.escalate,
        actions: page.actions,
      );
    } on Refused {
      return page;
    }
  }

  String? _threadOf(Page page) => switch (page.reason) {
    IncidentReason(:final incident) => incident.link?.threadId,
    SignalReason() => null,
  };

  String _fallbackOf(Page page) => switch (page.reason) {
    IncidentReason() => _places.incidentsChannelId,
    SignalReason() => _places.alertsChannelId,
  };

  Future<List<String>> _messagesOf(Page page, String channelId) =>
      _messages.about(
        channelId,
        page.id,
        since: switch (page.reason) {
          IncidentReason(:final incident) => incident.openedAt,
          SignalReason(:final signal) => signal.openedAt,
        },
      );

  Future<void> _removeButtons(String channelId, Page page) async {
    final messageIds = await _messagesOf(page, channelId);
    final isThread = channelId == _threadOf(page);
    if (isThread && messageIds.isNotEmpty) {
      await _messages.setArchived(channelId, archived: false);
    }
    for (final messageId in messageIds) {
      await _messages.removeButtons(channelId, messageId);
    }
    if (isThread && messageIds.isNotEmpty && _isResolved(page)) {
      await _messages.setArchived(channelId, archived: true);
    }
  }

  bool _isResolved(Page page) => switch (page.reason) {
    IncidentReason(:final incident) => incident.state == IncidentState.resolved,
    SignalReason() => false,
  };
}
