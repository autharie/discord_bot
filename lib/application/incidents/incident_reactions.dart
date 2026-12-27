import 'package:discord_bot/application/autharie_contract.dart';
import 'package:discord_bot/application/incidents/incident_card.dart';
import 'package:discord_bot/application/messages/action_buttons.dart';
import 'package:discord_bot/application/messages/attempt_all.dart';
import 'package:discord_bot/application/messages/card.dart';
import 'package:discord_bot/application/messages/discord_messages.dart';
import 'package:discord_bot/application/messages/discord_places.dart';
import 'package:discord_bot/application/people.dart';
import 'package:discord_bot/domain/autharie_event.dart';
import 'package:discord_bot/domain/incident.dart';
import 'package:mineral/api.dart';

final class IncidentReactions {
  final AutharieContract _autharie;
  final DiscordMessages _messages;
  final DiscordPlaces _places;

  IncidentReactions(this._autharie, this._messages, this._places);

  Future<void> opened(IncidentOpened event) async {
    final incident = (await _autharie.incident(event.incident.id)).incident;
    if (incident.link?.threadId != null) {
      return;
    }

    final channelId = _places.incidentsChannelId;
    final messageId = await _messages.publish(
      channelId: channelId,
      eventId: event.id,
      objectId: incident.id,
      builder: incidentCard(incident, await People.read(_autharie)),
    );
    Future<void> link(String? threadId) => _autharie.linkIncident(
      incident.id,
      DiscordLink(
        channelId: channelId,
        messageId: messageId,
        threadId: threadId,
      ),
    );
    try {
      await link(
        await _messages.openThread(channelId, messageId, titleOf(incident)),
      );
    } on HttpStatusException catch (error) {
      if (!isTemporaryDiscordFailure(error)) {
        await link(null);
      }
      rethrow;
    }
  }

  Future<void> changed(IncidentChanged event) async {
    final incident = (await _autharie.incident(event.incident.id)).incident;
    final link = incident.link;
    if (link == null) {
      return;
    }

    final people = await People.read(_autharie);
    await attemptAll([
      if (link.threadId case final threadId?)
        () => _tell(event, incident, threadId, people),
      () => _messages.edit(
        link.channelId,
        link.messageId,
        incidentCard(incident, people),
      ),
    ]);
  }

  Future<void> _tell(
    IncidentChanged event,
    Incident incident,
    String threadId,
    People people,
  ) async {
    await _messages.publish(
      channelId: threadId,
      eventId: event.id,
      objectId: incident.id,
      builder: card(
        entryLine(event.entry, people),
        buttons: event.change == IncidentChange.allSignalsClosed
            ? objectButtons(ActedKind.incident, incident.id, incident.actions)
            : const [],
      ),
    );
    if (incident.state == IncidentState.resolved) {
      await _messages.setArchived(threadId, archived: true);
    }
  }
}
