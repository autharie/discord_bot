import 'package:discord_bot/application/messages/action_buttons.dart';
import 'package:discord_bot/application/messages/card.dart';
import 'package:discord_bot/application/people.dart';
import 'package:discord_bot/domain/incident.dart';
import 'package:mineral/api.dart';

const _longestQuote = 900;
const _longestTitle = 50;

String titleOf(Incident incident) => '#${incident.number} ${incident.title}';

String severityOf(Incident incident) => incident.severity.name.toUpperCase();

MessageBuilder incidentCard(Incident incident, People people) => card(
  describe(incident, people),
  color: incident.state == IncidentState.resolved
      ? Color.green_600
      : switch (incident.severity) {
          Severity.sev1 => Color.red_600,
          Severity.sev2 => Color.amber_500,
          Severity.sev3 => Color.blue_500,
        },
  buttons: objectButtons(ActedKind.incident, incident.id, incident.actions),
);

String describe(Incident incident, People people) => [
  '### ${severityOf(incident)} · ${titleOf(incident)}',
  '**État** : ${switch (incident.state) {
    IncidentState.open => 'Ouvert',
    IncidentState.acknowledged => 'Pris en charge',
    IncidentState.resolved => 'Résolu',
  }}',
  '**Responsable** : ${switch (incident.responsible) {
    final subject? => people.nameOf(subject),
    null => 'personne',
  }}',
  '**Ouvert** : ${dateIn(incident.openedAt)}',
  if (incident.resolvedAt case final resolvedAt?)
    '**Durée** : ${_length(resolvedAt.difference(incident.openedAt))}',
  if (incident.subject case final subject?) '**Sujet** : `$subject`',
  '**Signals rattachés** : ${incident.signalCount}',
  if (incident.description case final description?)
    '\n${clip(description, _longestQuote)}',
  if (incident.resolution case final resolution?)
    '\n**Résumé** : ${clip(resolution, _longestQuote)}',
].join('\n');

String incidentLine(Incident incident, People people) => [
  '**${severityOf(incident)}** ${clip(titleOf(incident), _longestTitle)}',
  if (incident.responsible case final subject?) people.nameOf(subject),
  if (incident.link?.threadId case final threadId?) '<#$threadId>',
].join(' · ');

String entryLine(TimelineEntry entry, People people) {
  final author =
      entry.source?.author ??
      switch (entry.actor) {
        final subject? => people.nameOf(subject),
        null => 'Autharie',
      };
  return '**$author** : ${entry.text}';
}

String _length(Duration duration) {
  final minutes = (duration.inMinutes % 60).toString().padLeft(2, '0');
  return '${duration.inHours} h $minutes';
}
