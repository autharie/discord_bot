import 'package:discord_bot/domain/offered_action.dart';
import 'package:discord_bot/domain/subject.dart';

enum Severity { sev1, sev2, sev3 }

enum IncidentState { open, acknowledged, resolved }

final class Incident {
  final String id;
  final int number;
  final String title;
  final String? description;
  final Severity severity;
  final IncidentState state;
  final String? responsible;
  final Subject? subject;
  final int signalCount;
  final DateTime openedAt;
  final DateTime? resolvedAt;
  final String? resolution;
  final DiscordLink? link;
  final List<OfferedAction> actions;

  const Incident({
    required this.id,
    required this.number,
    required this.title,
    required this.severity,
    required this.state,
    required this.signalCount,
    required this.openedAt,
    required this.actions,
    this.description,
    this.responsible,
    this.subject,
    this.resolvedAt,
    this.resolution,
    this.link,
  });
}

final class DiscordLink {
  final String channelId;
  final String messageId;
  final String? threadId;

  const DiscordLink({
    required this.channelId,
    required this.messageId,
    this.threadId,
  });
}

final class TimelineEntry {
  final DateTime at;
  final String? actor;
  final String text;
  final NoteSource? source;

  const TimelineEntry({
    required this.at,
    required this.text,
    this.actor,
    this.source,
  });
}

final class NoteSource {
  final String author;
  final DateTime writtenAt;

  const NoteSource({required this.author, required this.writtenAt});
}

final class IncidentDetail {
  final Incident incident;
  final List<TimelineEntry> timeline;

  const IncidentDetail({required this.incident, required this.timeline});
}

final class NewIncident {
  final String title;
  final Severity severity;
  final String? description;
  final Subject? subject;

  const NewIncident({
    required this.title,
    required this.severity,
    this.description,
    this.subject,
  });
}

final class PostmortemDraft {
  final String filename;
  final String markdown;

  const PostmortemDraft({required this.filename, required this.markdown});
}
