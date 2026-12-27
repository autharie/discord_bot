import 'package:discord_bot/application/autharie_feed.dart';
import 'package:discord_bot/domain/autharie_event.dart';
import 'package:discord_bot/presentation/incidents/commands/add_to_timeline_command.dart';
import 'package:discord_bot/presentation/incidents/commands/incident_command.dart';
import 'package:discord_bot/presentation/incidents/commands/postmortem_command.dart';
import 'package:discord_bot/presentation/incidents/components/open_incident_modal.dart';
import 'package:discord_bot/presentation/incidents/events/incident_changed.dart';
import 'package:discord_bot/presentation/incidents/events/incident_opened.dart';
import 'package:mineral/api.dart';
import 'package:mineral/container.dart';

final class IncidentProvider extends Provider {
  IncidentProvider(Client client) {
    client
      ..register<IncidentCommand>(IncidentCommand.new)
      ..register<PostmortemCommand>(PostmortemCommand.new)
      ..register<AddToTimelineCommand>(AddToTimelineCommand.new)
      ..register<OpenIncidentModal>(OpenIncidentModal.new);
    ioc.resolve<AutharieFeed>()
      ..register<IncidentOpened>(OnIncidentOpened.new)
      ..register<IncidentChanged>(OnIncidentChanged.new);
  }
}
