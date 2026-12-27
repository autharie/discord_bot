import 'package:discord_bot/application/autharie_contract.dart';
import 'package:discord_bot/domain/actor.dart';
import 'package:discord_bot/domain/autharie_event.dart';
import 'package:discord_bot/domain/incident.dart';
import 'package:discord_bot/domain/offered_action.dart';
import 'package:discord_bot/domain/schedule.dart';
import 'package:discord_bot/domain/signal.dart';

final class FakeAutharie implements AutharieContract {
  final List<AutharieEvent> feed = [];
  final List<int> confirmed = [];
  final List<Object> feedFailures = [];
  int position = 0;

  final Map<String, IncidentDetail> incidentDetails = {};
  final Map<String, Signal> signals = {};
  final Map<String, PostmortemDraft> postmortems = {};
  OnCallNow? now;
  List<Shift> shifts = [];
  List<Person> people = [];
  Uri accountLink = Uri.parse('https://console.test/link/abc');

  Object? writeFailure;
  Object? readFailure;
  Duration readDelay = Duration.zero;

  final List<({String actor, String call, Map<String, Object?> values})>
  performed = [];
  final List<({String actor, NewIncident incident})> opened = [];
  final List<
    ({String actor, String incidentId, String text, NoteSource source})
  >
  notes = [];
  final List<({String actor, String incidentId, Uri url})> published = [];
  final List<({String actor, Replacement replacement})> replacements = [];
  final List<({String actor, SwapRequest request})> swaps = [];
  final List<({String from, String to})> scheduleReads = [];
  final List<String> unlinked = [];

  void addIncident(
    Incident incident, {
    List<TimelineEntry> timeline = const [],
  }) {
    incidentDetails[incident.id] = IncidentDetail(
      incident: incident,
      timeline: timeline,
    );
  }

  Future<void> _read() async {
    if (readDelay > Duration.zero) {
      await Future<void>.delayed(readDelay);
    }
    if (readFailure case final failure?) {
      throw failure;
    }
  }

  void _write() {
    if (writeFailure case final failure?) {
      throw failure;
    }
  }

  @override
  Future<int> cursor() async => position;

  @override
  Future<List<AutharieEvent>> events({required int after}) async {
    if (feedFailures.isNotEmpty) {
      throw feedFailures.removeAt(0);
    }
    await Future<void>.delayed(Duration.zero);
    return feed.where((event) => event.sequence > after).toList();
  }

  @override
  Future<void> confirm(int sequence) async {
    confirmed.add(sequence);
    position = sequence;
  }

  @override
  Future<List<Incident>> incidents({required bool openOnly}) async {
    await _read();
    return [
      for (final detail in incidentDetails.values)
        if (!openOnly || detail.incident.state != IncidentState.resolved)
          detail.incident,
    ];
  }

  @override
  Future<IncidentDetail> incident(String id) async {
    await _read();
    return incidentDetails[id] ?? (throw const Refused('incident not found'));
  }

  @override
  Future<Signal> signal(String id) async {
    await _read();
    return signals[id] ?? (throw const Refused('signal not found'));
  }

  @override
  Future<PostmortemDraft> postmortem(String incidentId) async =>
      postmortems[incidentId] ??
      (throw const Refused('the incident is not resolved'));

  @override
  Future<OnCallNow> onCallNow() async {
    await _read();
    return now ?? (throw const Refused('no rotation'));
  }

  @override
  Future<List<Shift>> schedule({
    required DateTime from,
    required DateTime to,
  }) async {
    scheduleReads.add((from: from.toIso8601String(), to: to.toIso8601String()));
    return shifts;
  }

  @override
  Future<List<Person>> rotation() async => people;

  @override
  Future<void> linkIncident(String incidentId, DiscordLink link) async {
    final detail = incidentDetails[incidentId]!;
    final incident = detail.incident;
    addIncident(
      Incident(
        id: incident.id,
        number: incident.number,
        title: incident.title,
        description: incident.description,
        severity: incident.severity,
        state: incident.state,
        responsible: incident.responsible,
        subject: incident.subject,
        signalCount: incident.signalCount,
        openedAt: incident.openedAt,
        resolvedAt: incident.resolvedAt,
        resolution: incident.resolution,
        actions: incident.actions,
        link: link,
      ),
      timeline: detail.timeline,
    );
  }

  @override
  Future<AccountLink> startAccountLink(Actor actor) async => AccountLink(
    url: accountLink,
    expiresAt: DateTime.utc(2026, 12, 20, 14, 10),
  );

  @override
  Future<void> removeAccountLink(Actor actor) async {
    _write();
    unlinked.add(actor.discordUserId);
  }

  @override
  Future<void> perform(
    Actor actor,
    ActionCall call, [
    Map<String, Object?> values = const {},
  ]) async {
    _write();
    performed.add((
      actor: actor.discordUserId,
      call: '${call.method} ${call.path}',
      values: values,
    ));
  }

  @override
  Future<Incident> openIncident(Actor actor, NewIncident incident) async {
    _write();
    opened.add((actor: actor.discordUserId, incident: incident));
    final created = Incident(
      id: 'incident-${opened.length}',
      number: opened.length,
      title: incident.title,
      description: incident.description,
      severity: incident.severity,
      state: IncidentState.open,
      subject: incident.subject,
      signalCount: 0,
      openedAt: DateTime.utc(2026, 12, 20, 14),
      actions: const [],
    );
    addIncident(created);
    return created;
  }

  @override
  Future<void> addNote(
    Actor actor,
    String incidentId,
    String text, {
    required NoteSource source,
  }) async {
    _write();
    notes.add((
      actor: actor.discordUserId,
      incidentId: incidentId,
      text: text,
      source: source,
    ));
    final detail = incidentDetails[incidentId]!;
    addIncident(
      detail.incident,
      timeline: [
        ...detail.timeline,
        TimelineEntry(at: source.writtenAt, text: text, source: source),
      ],
    );
  }

  @override
  Future<void> publishPostmortem(
    Actor actor,
    String incidentId,
    Uri url,
  ) async {
    _write();
    published.add((
      actor: actor.discordUserId,
      incidentId: incidentId,
      url: url,
    ));
  }

  @override
  Future<void> replace(Actor actor, Replacement replacement) async {
    _write();
    replacements.add((actor: actor.discordUserId, replacement: replacement));
  }

  @override
  Future<void> requestSwap(Actor actor, SwapRequest request) async {
    _write();
    swaps.add((actor: actor.discordUserId, request: request));
  }
}
