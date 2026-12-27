import 'package:discord_bot/domain/autharie_event.dart';
import 'package:discord_bot/domain/incident.dart';
import 'package:discord_bot/domain/schedule.dart';
import 'package:discord_bot/presentation/incidents/incident_provider.dart';
import 'package:test/test.dart';

import '../../support/harness.dart';
import '../../support/samples.dart';

IncidentOpened opened(Incident incident, {int sequence = 1}) =>
    IncidentOpened(id: 'e$sequence', sequence: sequence, incident: incident);

IncidentChanged changed(
  IncidentChange change,
  Incident incident,
  TimelineEntry entry, {
  int sequence = 2,
}) => IncidentChanged(
  id: 'e$sequence',
  sequence: sequence,
  change: change,
  incident: incident,
  entry: entry,
);

void main() {
  late Harness harness;

  setUp(() async {
    harness = await Harness.start([IncidentProvider.new]);
    harness.api
      ..addIncident(incident())
      ..people = [const Person(subject: 'operator-1', discordUserId: '501')];
  });

  Incident current() => harness.api.incidentDetails['i1']!.incident;

  Future<void> open() => harness.deliver([opened(incident())]);

  void change({
    IncidentState state = IncidentState.open,
    String? responsible,
    String? resolution,
    DateTime? resolvedAt,
  }) => harness.api.addIncident(
    incident(
      state: state,
      responsible: responsible,
      resolution: resolution,
      resolvedAt: resolvedAt,
      link: current().link,
      actions: state == IncidentState.resolved
          ? const []
          : const [take, resolve],
    ),
  );

  test('an opened incident gets a message, a thread and a link', () async {
    await open();

    final message = harness.discord.messagesIn(incidentsRoom).single;
    expect(message.text, contains('SEV2'));
    expect(message.text, contains('Data plane muet'));
    expect(message.buttons, [
      'act:incident:i1:incident.take',
      'act:incident:i1:incident.resolve',
    ]);
    expect(harness.discord.threads, {message.id: '#7 Data plane muet'});
    expect(current().link?.channelId, incidentsRoom);
    expect(current().link?.messageId, message.id);
    expect(current().link?.threadId, message.id);
  });

  test('a title cannot notify the server', () async {
    harness.api.addIncident(incident(title: '@everyone'));

    await open();

    final message = harness.discord.messagesIn(incidentsRoom).single;
    expect(message.mentions['parse'], isEmpty);
  });

  test(
    'a stop between the message and the thread leaves one of each',
    () async {
      harness.discord.refusals['POST /channels/202/messages/1001/threads'] =
          500;
      final delivery = open();
      await harness.until(() => harness.reported.isNotEmpty);
      harness.discord.refusals.clear();
      await delivery;

      expect(harness.discord.messagesIn(incidentsRoom), hasLength(1));
      expect(harness.discord.threads, hasLength(1));
      expect(current().link?.threadId, '1001');
    },
  );

  test('an incident already in Discord is not posted again', () async {
    harness.api.addIncident(
      incident(
        link: const DiscordLink(
          channelId: incidentsRoom,
          messageId: '5',
          threadId: '5',
        ),
      ),
    );

    await open();

    expect(harness.discord.messagesIn(incidentsRoom), isEmpty);
  });

  test('a change updates the message and is told in the thread', () async {
    await open();
    change(state: IncidentState.acknowledged, responsible: 'operator-1');

    await harness.deliver([
      changed(
        IncidentChange.taken,
        incident(),
        entry('Pris en charge', actor: 'operator-1'),
      ),
    ]);

    final message = harness.discord.messagesIn(incidentsRoom).single;
    expect(message.text, contains('<@501>'));
    final told = harness.discord.messagesIn(message.id).single;
    expect(told.text, contains('Pris en charge'));
    expect(told.text, contains('<@501>'));
    expect(told.mentions['parse'], isEmpty);
    expect(told.buttons, isEmpty);
  });

  test('an operator out of the rotation keeps the name of Autharie', () async {
    await open();
    change(responsible: 'operator-9');

    await harness.deliver([
      changed(
        IncidentChange.taken,
        incident(),
        entry('x', actor: 'operator-9'),
      ),
    ]);

    expect(
      harness.discord.messagesIn(incidentsRoom).single.text,
      contains('operator-9'),
    );
  });

  test(
    'the last closed signal offers to resolve and resolves nothing',
    tags: 'spec-oncall-7',
    () async {
      await open();

      await harness.deliver([
        changed(
          IncidentChange.allSignalsClosed,
          incident(),
          entry('Tous les signals rattachés sont fermés'),
        ),
      ]);

      final thread = harness.discord.threads.keys.single;
      final told = harness.discord.messagesIn(thread).single;
      expect(told.buttons, contains('act:incident:i1:incident.resolve'));
      expect(harness.api.performed, isEmpty);
      expect(harness.discord.archived, isEmpty);
    },
  );

  test(
    'a resolved incident loses its buttons and its thread is archived',
    tags: 'spec-oncall-12',
    () async {
      await open();
      change(
        state: IncidentState.resolved,
        resolution: 'redémarré',
        resolvedAt: DateTime.utc(2026, 12, 20, 16, 5),
      );

      await harness.deliver([
        changed(IncidentChange.resolved, incident(), entry('Résolu : fini')),
      ]);

      final message = harness.discord.messagesIn(incidentsRoom).single;
      expect(message.buttons, isEmpty);
      expect(message.text, contains('Résolu'));
      expect(message.text, contains('redémarré'));
      expect(message.text, contains('2 h 05'));
      expect(harness.discord.archived, {message.id});
      expect(harness.discord.messagesIn(message.id), hasLength(1));
    },
  );

  test('a deleted message does not silence the thread', () async {
    await open();
    final id = harness.discord.messagesIn(incidentsRoom).single.id;
    harness.discord.refusals['GET /channels/202/messages/$id'] = 404;

    await harness.deliver([
      changed(IncidentChange.noteAdded, incident(), entry('note')),
    ]);

    expect(harness.discord.messagesIn(id).single.text, contains('note'));
    expect(harness.reported, hasLength(1));
  });
}
