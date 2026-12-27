import 'package:discord_bot/application/autharie_api.dart';
import 'package:discord_bot/application/autharie_feed.dart';
import 'package:discord_bot/domain/autharie_event.dart';
import 'package:discord_bot/domain/incident.dart';
import 'package:discord_bot/presentation/actions/components/action_buttons.dart';
import 'package:discord_bot/presentation/discord/card.dart';
import 'package:discord_bot/presentation/discord/discord_messages.dart';
import 'package:discord_bot/presentation/discord/people.dart';
import 'package:discord_bot/presentation/incidents/incident_card.dart';
import 'package:mineral/container.dart';

final class OnIncidentChanged implements EventHandler<IncidentChanged> {
  final AutharieApi _api = ioc.resolve<AutharieApi>();
  final DiscordMessages _messages = ioc.resolve<DiscordMessages>();

  @override
  Future<void> handle(IncidentChanged event) async {
    final incident = (await _api.incident(event.incident.id)).incident;
    final link = incident.link;
    if (link == null) {
      return;
    }

    final people = await People.read(_api);
    if (link.threadId case final threadId?) {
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
        await _messages.archive(threadId);
      }
    }
    await _messages.edit(
      link.channelId,
      link.messageId,
      incidentCard(incident, people),
    );
  }
}
