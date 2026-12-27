import 'package:discord_bot/domain/incident.dart';
import 'package:discord_bot/domain/offered_action.dart';
import 'package:discord_bot/domain/signal.dart';
import 'package:discord_bot/domain/subject.dart';

const take = OfferedAction(
  id: 'incident.take',
  label: 'Je prends',
  style: ActionStyle.primary,
  call: ActionCall('POST', '/platform/incidents/i1/take'),
);

const resolve = OfferedAction(
  id: 'incident.resolve',
  label: 'Résoudre',
  style: ActionStyle.success,
  call: ActionCall('POST', '/platform/incidents/i1/resolve'),
  form: ActionForm(
    title: "Résoudre l'incident",
    fields: [
      ActionField(
        name: 'summary',
        label: 'Résumé',
        kind: FieldKind.paragraph,
        isRequired: true,
        maxLength: 2000,
      ),
      ActionField(
        name: 'cause',
        label: 'Cause',
        kind: FieldKind.select,
        isRequired: false,
        options: [FieldOption(value: 'net', label: 'Réseau')],
      ),
    ],
  ),
);

const acknowledge = OfferedAction(
  id: 'oncall.page_ack',
  label: "J'ai vu",
  style: ActionStyle.primary,
  call: ActionCall('POST', '/platform/oncall/pages/p1/ack'),
);

Incident incident({
  String id = 'i1',
  int number = 7,
  String title = 'Data plane muet',
  String? description,
  IncidentState state = IncidentState.open,
  Severity severity = Severity.sev2,
  String? responsible,
  Subject? subject,
  DiscordLink? link,
  DateTime? resolvedAt,
  String? resolution,
  List<OfferedAction> actions = const [take, resolve],
}) => Incident(
  id: id,
  number: number,
  title: title,
  description: description,
  severity: severity,
  state: state,
  responsible: responsible,
  subject: subject,
  signalCount: 1,
  openedAt: DateTime.utc(2026, 12, 20, 14),
  resolvedAt: resolvedAt,
  resolution: resolution,
  link: link,
  actions: actions,
);

Signal signal({
  String id = 's1',
  DateTime? closedAt,
  List<OfferedAction> actions = const [],
}) => Signal(
  id: id,
  kind: 'dataplane.heartbeat_stale',
  subject: const Subject(kind: 'dataplane', id: 'dp1'),
  message: 'plus de battement depuis 5 min',
  openedAt: DateTime.utc(2026, 12, 20, 14),
  closedAt: closedAt,
  actions: actions,
);

TimelineEntry entry(String text, {String? actor}) => TimelineEntry(
  at: DateTime.utc(2026, 12, 20, 14, 5),
  text: text,
  actor: actor,
);
