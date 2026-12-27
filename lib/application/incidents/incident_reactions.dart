import 'package:discord_bot/application/autharie_contract.dart';
import 'package:discord_bot/application/incidents/incident_card.dart';
import 'package:discord_bot/application/messages/action_buttons.dart';
import 'package:discord_bot/application/messages/card.dart';
import 'package:discord_bot/application/messages/discord_messages.dart';
import 'package:discord_bot/application/messages/discord_places.dart';
import 'package:discord_bot/application/people.dart';
import 'package:discord_bot/domain/autharie_event.dart';
import 'package:discord_bot/domain/incident.dart';
import 'package:mineral/api.dart';
import 'package:mineral/contracts.dart';

final class IncidentReactions {
  final AutharieContract _autharie;
  final DiscordMessages _messages;
  final DataStoreContract _discord;
  final DiscordPlaces _places;

  IncidentReactions(
    this._autharie,
    this._messages,
    this._discord,
    this._places,
  );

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
    final threadId = await _messages.openThread(
      channelId,
      messageId,
      titleOf(incident),
    );
    await _autharie.linkIncident(
      incident.id,
      DiscordLink(
        channelId: channelId,
        messageId: messageId,
        threadId: threadId,
      ),
    );
  }

  Future<void> changed(IncidentChanged event) async {
    final incident = (await _autharie.incident(event.incident.id)).incident;
    final link = incident.link;
    if (link == null) {
      return;
    }

    final people = await People.read(_autharie);
    if (link.threadId case final threadId?) {
      await _tell(event, incident, threadId, people);
    }
    await _messages.edit(
      link.channelId,
      link.messageId,
      incidentCard(incident, people),
    );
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
      await _discord.channel.update<Channel>(
        threadId,
        ChannelBuilder(null)..setArchived(true),
        guildId: _places.guildId,
      );
    }
  }
}
