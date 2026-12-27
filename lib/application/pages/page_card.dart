import 'package:discord_bot/application/incidents/incident_card.dart';
import 'package:discord_bot/application/messages/action_buttons.dart';
import 'package:discord_bot/application/messages/card.dart';
import 'package:discord_bot/domain/incident.dart';
import 'package:discord_bot/domain/schedule.dart';
import 'package:discord_bot/domain/signal.dart';
import 'package:mineral/api.dart';

MessageBuilder pageCard(Page page, {List<String> called = const []}) => card(
  [
    '### Appel ${page.level}',
    ...switch (page.reason) {
      IncidentReason(:final incident) => _incident(incident),
      SignalReason(:final signal) => _signal(signal),
    },
    ...called,
  ].join('\n'),
  color: Color.red_600,
  buttons: directButtons(page.actions),
);

List<String> _incident(Incident incident) => [
  '**${severityOf(incident)}** ${titleOf(incident)}',
  if (incident.link?.threadId case final threadId?) '<#$threadId>',
];

List<String> _signal(Signal signal) => [
  '**${signal.kind}** · `${signal.subject}`',
  signal.message,
];
