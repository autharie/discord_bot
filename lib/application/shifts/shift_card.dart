import 'package:discord_bot/application/incidents/incident_card.dart';
import 'package:discord_bot/application/messages/action_buttons.dart';
import 'package:discord_bot/application/messages/card.dart';
import 'package:discord_bot/application/people.dart';
import 'package:discord_bot/application/shifts/person_name.dart';
import 'package:discord_bot/domain/schedule.dart';
import 'package:mineral/api.dart';

const _longestList = 8;
const _longestLine = 100;

String describeOnCall(OnCallNow now) => [
  '**Principal** : ${nameOfPerson(now.primary)}',
  if (now.secondary case final person?)
    '**Secondaire** : ${nameOfPerson(person)}',
  "**Jusqu'au** : ${dateIn(now.shiftEndsAt)}",
].join('\n');

MessageBuilder handoverCard(Handover handover, People people) => card(
  [
    '### Relève',
    describeOnCall(handover.now),
    ..._section('Incidents ouverts', [
      for (final incident in handover.openIncidents)
        incidentLine(incident, people),
    ]),
    ..._section('Signals ouverts', [
      for (final signal in handover.openSignals)
        '${signal.kind} · `${signal.subject}`',
    ]),
    ..._section('SEV3 ouverts pendant la nuit', [
      for (final incident in handover.quietIncidents)
        incidentLine(incident, people),
    ]),
    ..._section('Post-mortems à publier', [
      for (final incident in handover.postmortemsDue)
        incidentLine(incident, people),
    ]),
  ].join('\n'),
  color: Color.blue_500,
);

MessageBuilder swapCard(Swap swap, {required bool withButtons}) => card(
  '### Échange de garde\n'
  '${nameOfPerson(swap.requester)} demande à ${nameOfPerson(swap.target)} '
  'de prendre sa garde.\n'
  '**${nameOfRole(swap.role)}** : ${dateIn(swap.shiftStartsAt)} → '
  '${dateIn(swap.shiftEndsAt)}',
  color: Color.blue_500,
  buttons: withButtons ? directButtons(swap.actions) : const [],
);

List<String> _section(String title, List<String> lines) => [
  if (lines.isNotEmpty) ...[
    '\n**$title**',
    for (final line in lines.take(_longestList))
      '- ${clip(line, _longestLine)}',
    if (lines.length > _longestList) '- ${lines.length - _longestList} autres',
  ],
];
