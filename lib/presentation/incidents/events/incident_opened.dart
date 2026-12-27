import 'package:discord_bot/application/autharie_api.dart';
import 'package:discord_bot/application/autharie_feed.dart';
import 'package:discord_bot/domain/autharie_event.dart';
import 'package:discord_bot/domain/incident.dart';
import 'package:discord_bot/presentation/discord/discord_messages.dart';
import 'package:discord_bot/presentation/discord/discord_places.dart';
import 'package:discord_bot/presentation/discord/people.dart';
import 'package:discord_bot/presentation/incidents/incident_card.dart';
import 'package:mineral/container.dart';

final class OnIncidentOpened implements EventHandler<IncidentOpened> {
  final AutharieApi _api = ioc.resolve<AutharieApi>();
  final DiscordMessages _messages = ioc.resolve<DiscordMessages>();
  final String _channelId = ioc.resolve<DiscordPlaces>().incidentsChannelId;

  @override
  Future<void> handle(IncidentOpened event) async {
    final incident = (await _api.incident(event.incident.id)).incident;
    if (incident.link?.threadId != null) {
      return;
    }

    final messageId = await _messages.publish(
      channelId: _channelId,
      eventId: event.id,
      objectId: incident.id,
      builder: incidentCard(incident, await People.read(_api)),
    );
    final threadId = await _messages.openThread(
      _channelId,
      messageId,
      titleOf(incident),
    );
    await _api.linkIncident(
      incident.id,
      DiscordLink(
        channelId: _channelId,
        messageId: messageId,
        threadId: threadId,
      ),
    );
  }
}
