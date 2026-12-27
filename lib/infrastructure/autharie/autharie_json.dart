import 'package:discord_bot/domain/autharie_event.dart';
import 'package:discord_bot/domain/incident.dart';
import 'package:discord_bot/domain/offered_action.dart';
import 'package:discord_bot/domain/schedule.dart';
import 'package:discord_bot/domain/signal.dart';
import 'package:discord_bot/domain/subject.dart';

typedef Json = Map<String, dynamic>;

List<T> listOf<T>(Object? values, T Function(Json json) read) => [
  for (final value in values as List<dynamic>) read(value as Json),
];

DateTime? _dateOrNull(Object? value) =>
    value == null ? null : DateTime.parse(value as String);

T? _orNull<T>(Object? value, T Function(Json json) read) =>
    value == null ? null : read(value as Json);

AutharieEvent readEvent(Json json) {
  final id = json['id'] as String;
  final sequence = json['sequence'] as int;
  final type = json['type'] as String;
  try {
    return _readKnownEvent(id, sequence, type, json['data'] as Json);
  } on Object catch (cause) {
    return UnreadableEvent(
      id: id,
      sequence: sequence,
      type: type,
      cause: cause,
    );
  }
}

AutharieEvent _readKnownEvent(String id, int sequence, String type, Json data) {
  IncidentChanged changed(IncidentChange change) => IncidentChanged(
    id: id,
    sequence: sequence,
    change: change,
    incident: readIncident(data['incident'] as Json),
    entry: readTimelineEntry(data['entry'] as Json),
  );

  return switch (type) {
    'signal.opened' => SignalOpened(
      id: id,
      sequence: sequence,
      signal: readSignal(data),
    ),
    'signal.closed' => SignalClosed(
      id: id,
      sequence: sequence,
      signal: readSignal(data),
    ),
    'incident.opened' => IncidentOpened(
      id: id,
      sequence: sequence,
      incident: readIncident(data['incident'] as Json),
    ),
    'incident.taken' => changed(IncidentChange.taken),
    'incident.severity_changed' => changed(IncidentChange.severityChanged),
    'incident.note_added' => changed(IncidentChange.noteAdded),
    'incident.signal_attached' => changed(IncidentChange.signalAttached),
    'incident.all_signals_closed' => changed(IncidentChange.allSignalsClosed),
    'incident.resolved' => changed(IncidentChange.resolved),
    'oncall.page' => PageSent(
      id: id,
      sequence: sequence,
      page: _readPage(data['page'] as Json),
    ),
    'oncall.page_acknowledged' => PageAcknowledged(
      id: id,
      sequence: sequence,
      page: _readPage(data['page'] as Json),
    ),
    'oncall.shift_started' => ShiftStarted(
      id: id,
      sequence: sequence,
      handover: _readHandover(data),
    ),
    'oncall.swap_requested' => SwapRequested(
      id: id,
      sequence: sequence,
      swap: _readSwap(data['swap'] as Json),
    ),
    _ => throw FormatException('unknown event type', type),
  };
}

Subject _readSubject(Json json) =>
    Subject(kind: json['kind'] as String, id: json['id'] as String);

Signal readSignal(Json view) {
  final json = view['signal'] as Json;
  return Signal(
    id: json['id'] as String,
    kind: json['kind'] as String,
    subject: _readSubject(json['subject'] as Json),
    message: json['message'] as String,
    openedAt: DateTime.parse(json['opened_at'] as String),
    closedAt: _dateOrNull(json['closed_at']),
    actions: listOf(view['actions'], _readAction),
  );
}

Incident readIncident(Json view) {
  final json = view['incident'] as Json;
  final links = view['links'] as Json;
  return Incident(
    id: json['id'] as String,
    number: json['number'] as int,
    title: json['title'] as String,
    description: json['description'] as String?,
    severity: Severity.values.byName(json['severity'] as String),
    state: IncidentState.values.byName(json['state'] as String),
    responsible: json['responsible'] as String?,
    subject: _orNull(json['subject'], _readSubject),
    signalCount: (json['signals'] as List<dynamic>).length,
    openedAt: DateTime.parse(json['opened_at'] as String),
    resolvedAt: _dateOrNull(json['resolved_at']),
    resolution: json['resolution'] as String?,
    link: _orNull(
      links['discord'],
      (link) => DiscordLink(
        channelId: link['channel_id'] as String,
        messageId: link['message_id'] as String,
        threadId: link['thread_id'] as String?,
      ),
    ),
    actions: listOf(view['actions'], _readAction),
  );
}

TimelineEntry readTimelineEntry(Json json) => TimelineEntry(
  at: DateTime.parse(json['at'] as String),
  actor: json['actor'] as String?,
  text: json['text'] as String,
  source: _orNull(
    json['source'],
    (source) => NoteSource(
      author: source['author'] as String,
      writtenAt: DateTime.parse(source['written_at'] as String),
    ),
  ),
);

IncidentDetail readIncidentDetail(Json json) => IncidentDetail(
  incident: readIncident(json),
  timeline: listOf(json['timeline'], readTimelineEntry),
);

OfferedAction _readAction(Json json) => OfferedAction(
  id: json['id'] as String,
  label: json['label'] as String,
  style: ActionStyle.values.asNameMap()[json['style']] ?? ActionStyle.secondary,
  call: ActionCall(json['method'] as String, json['path'] as String),
  form: _orNull(
    json['form'],
    (form) => ActionForm(
      title: form['title'] as String,
      fields: listOf(form['fields'], _readField),
    ),
  ),
);

ActionField _readField(Json json) => ActionField(
  name: json['name'] as String,
  label: json['label'] as String,
  kind: FieldKind.values.asNameMap()[json['kind']] ?? FieldKind.short,
  isRequired: json['required'] as bool,
  maxLength: json['max_length'] as int?,
  options: listOf(
    json['options'] ?? const <dynamic>[],
    (option) => FieldOption(
      value: option['value'] as String,
      label: option['label'] as String,
    ),
  ),
);

Person readPerson(Json json) => Person(
  subject: json['subject'] as String,
  discordUserId: json['discord_user_id'] as String?,
);

OnCallNow readOnCallNow(Json json) => OnCallNow(
  primary: readPerson(json['primary'] as Json),
  secondary: _orNull(json['secondary'], readPerson),
  shiftEndsAt: DateTime.parse(json['shift_ends_at'] as String),
);

OnCallRole _readRole(Object? value) =>
    OnCallRole.values.byName(value as String);

Shift readShift(Json json) => Shift(
  role: _readRole(json['role']),
  person: readPerson(json['person'] as Json),
  startsAt: DateTime.parse(json['starts_at'] as String),
  endsAt: DateTime.parse(json['ends_at'] as String),
);

Handover _readHandover(Json json) => Handover(
  now: readOnCallNow(json['now'] as Json),
  previous: _orNull(json['previous'], readOnCallNow),
  openIncidents: listOf(json['open_incidents'], readIncident),
  openSignals: listOf(json['open_signals'], readSignal),
  quietIncidents: listOf(json['quiet_sev3'], readIncident),
  postmortemsDue: listOf(json['postmortems_due'], readIncident),
);

Page _readPage(Json json) => Page(
  id: json['id'] as String,
  level: json['level'] as int,
  reason: switch (json['reason']) {
    {'incident': final Json incident} => IncidentReason(readIncident(incident)),
    {'signal': final Json signal} => SignalReason(readSignal(signal)),
    final reason => throw FormatException('unknown page reason', reason),
  },
  targets: listOf(json['targets'], readPerson),
  escalate: json['escalate'] as bool,
  actions: listOf(json['actions'], _readAction),
);

Swap _readSwap(Json json) => Swap(
  id: json['id'] as String,
  role: _readRole(json['role']),
  shiftStartsAt: DateTime.parse(json['shift_starts_at'] as String),
  shiftEndsAt: DateTime.parse(json['shift_ends_at'] as String),
  requester: readPerson(json['requester'] as Json),
  target: readPerson(json['target'] as Json),
  actions: listOf(json['actions'], _readAction),
);
