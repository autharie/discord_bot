import 'package:discord_bot/application/autharie_contract.dart';
import 'package:discord_bot/domain/autharie_event.dart';
import 'package:discord_bot/domain/incident.dart';
import 'package:discord_bot/domain/subject.dart';
import 'package:discord_bot/presentation/incidents/commands/incident_command.dart';
import 'package:discord_bot/presentation/incidents/incident_provider.dart';
import 'package:test/test.dart';

import '../../support/harness.dart';
import '../../support/samples.dart';

const linked = DiscordLink(
  channelId: incidentsRoom,
  messageId: '4242',
  threadId: '4242',
);

void main() {
  late Harness harness;

  setUp(() async {
    harness = await Harness.start(providers: [IncidentProvider.new]);
  });

  Future<void> run(String command, [Map<String, Object?> options = const {}]) =>
      harness.bot.simulateCommand(
        command,
        invokedBy: ana,
        in_: guild,
        options: options,
      );

  Future<List<Object?>> suggest(String path, String option) =>
      harness.suggest(IncidentCommand(), path, option);

  group('/incident ouvrir', () {
    Future<void> submit(String customId) => harness.bot.simulateModalSubmit(
      customId,
      submittedBy: ana,
      in_: guild,
      fields: {
        'title': 'Data plane muet',
        'severity': 'sev1',
        'description': '',
      },
    );

    test(
      'creates the incident, then its message and thread',
      tags: 'spec-oncall-1',
      () async {
        await run('incident.ouvrir');
        expect(harness.bot.actions.modals.single.customId, 'open');

        await submit('open');

        final request = harness.autharie.opened.single;
        expect(request.actor, '501');
        expect(request.incident.title, 'Data plane muet');
        expect(request.incident.severity, Severity.sev1);
        expect(request.incident.description, isNull);
        expect(harness.discord.messagesIn(incidentsRoom), isEmpty);

        final created = harness.autharie.incidentDetails.values.single.incident;
        await harness.deliver([
          IncidentOpened(id: 'e1', sequence: 1, incident: created),
        ]);
        expect(harness.discord.messagesIn(incidentsRoom), hasLength(1));
        expect(harness.discord.threads, hasLength(1));
      },
    );

    test('carries the subject to the incident', () async {
      const id = '0b8f0000-0000-4000-8000-000000000001';
      await run('incident.ouvrir', {'sujet': 'deployment:$id'});
      await submit(harness.bot.actions.modals.single.customId);

      expect(
        '${harness.autharie.opened.single.incident.subject}',
        'deployment:$id',
      );
    });

    test('refuses an unreadable subject', () async {
      await run('incident.ouvrir', {'sujet': 'la prod'});

      expect(harness.bot.actions.modals, isEmpty);
      expect(harness.lastReply, contains('deployment:<uuid>'));
      expect(harness.repliedInPrivate, isTrue);
    });

    test('suggests the subjects of the open incidents once', () async {
      const subject = Subject(kind: 'dataplane', id: 'dp1');
      harness.autharie
        ..addIncident(incident(subject: subject))
        ..addIncident(incident(id: 'i2', subject: subject))
        ..addIncident(incident(id: 'i3'));

      expect(await suggest('incident.ouvrir', 'sujet'), ['dataplane:dp1']);
    });

    test('suggests nothing when Autharie is down', () async {
      harness.autharie.readFailure = const Unavailable('down');

      expect(await suggest('incident.ouvrir', 'sujet'), isEmpty);
    });
  });

  group('/incident liste', () {
    test('shows the open incidents only', () async {
      harness.autharie
        ..addIncident(incident(link: linked))
        ..addIncident(
          incident(
            id: 'i2',
            number: 6,
            title: 'Ancien',
            state: IncidentState.resolved,
          ),
        );

      await run('incident.liste');

      expect(harness.lastReply, contains('#7'));
      expect(harness.lastReply, contains('<#4242>'));
      expect(harness.lastReply, isNot(contains('Ancien')));
      expect(harness.repliedInPrivate, isTrue);
    });

    test('says when there is none', () async {
      await run('incident.liste');

      expect(harness.lastReply, 'Aucun incident ouvert.');
    });
  });

  test('/incident liste says how many it does not show', () async {
    for (var number = 1; number <= 30; number++) {
      harness.autharie.addIncident(
        incident(id: 'i$number', number: number, title: 'x' * 200),
      );
    }

    await run('incident.liste');

    expect(harness.lastReply, contains('10 autres'));
  });

  group('/incident voir', () {
    test('shows the timeline', () async {
      harness.autharie.addIncident(
        incident(),
        timeline: [entry('Pris en charge', actor: 'operator-1')],
      );

      await run('incident.voir', {'incident': 'i1'});

      expect(harness.lastReply, contains('Data plane muet'));
      expect(harness.lastReply, contains('Pris en charge'));
    });

    test('accepts the number of the incident', () async {
      harness.autharie.addIncident(incident());

      await run('incident.voir', {'incident': '#7'});

      expect(harness.lastReply, contains('Data plane muet'));
    });

    test('keeps the latest entries of a long timeline', () async {
      harness.autharie.addIncident(
        incident(description: 'd' * 2000),
        timeline: [
          for (var i = 0; i < 60; i++) entry('entrée $i ${'x' * 200}'),
        ],
      );

      await run('incident.voir', {'incident': 'i1'});

      expect(harness.lastReply!.length, lessThanOrEqualTo(4000));
      expect(harness.lastReply, contains('entrée 59'));
      expect(harness.lastReply, isNot(contains('entrée 0 ')));
    });

    test('refuses what is not an incident', () async {
      await run('incident.voir', {'incident': '../oncall/now'});

      expect(harness.lastReply, contains('introuvable'));
    });

    test('suggests the known incidents', () async {
      harness.autharie.addIncident(incident());

      expect(await suggest('incident.voir', 'incident'), ['i1']);
    });
  });

  group('Ajouter à la chronologie', () {
    test(
      'copies the message in the timeline of its thread',
      tags: 'spec-oncall-11',
      () async {
        harness.autharie.addIncident(incident(link: linked));

        await harness.useOnMessage(
          'Ajouter à la chronologie',
          channelId: '4242',
          text: 'le disque est plein',
        );

        final note = harness.autharie.notes.single;
        expect(note.actor, '501');
        expect(note.incidentId, 'i1');
        expect(note.text, 'le disque est plein');
        expect(note.source.author, 'ana');
        expect(note.source.writtenAt, DateTime.utc(2026, 12, 20, 14, 3, 11));

        await run('incident.voir', {'incident': 'i1'});
        expect(harness.lastReply, contains('le disque est plein'));
      },
    );

    test('refuses a message out of an incident thread', () async {
      harness.autharie.addIncident(incident(link: linked));

      await harness.useOnMessage(
        'Ajouter à la chronologie',
        channelId: '4343',
        text: 'x',
      );

      expect(harness.autharie.notes, isEmpty);
      expect(harness.lastReply, contains("thread d'un incident"));
    });

    test('refuses a message without text', () async {
      harness.autharie.addIncident(incident(link: linked));

      await harness.useOnMessage(
        'Ajouter à la chronologie',
        channelId: '4242',
        text: '',
      );

      expect(harness.autharie.notes, isEmpty);
      expect(harness.lastReply, contains('pas de texte'));
    });
  });

  group('/postmortem', () {
    test('posts the draft in the thread', tags: 'spec-oncall-10', () async {
      harness.autharie
        ..addIncident(incident(state: IncidentState.resolved, link: linked))
        ..postmortems['i1'] = const PostmortemDraft(
          filename: 'incident-7.md',
          markdown: '# Incident 7\n\n- 14:05 Pris en charge',
        );

      await run('postmortem', {'incident': 'i1'});

      expect(harness.discord.messagesIn('4242').single.files, {
        'incident-7.md': '# Incident 7\n\n- 14:05 Pris en charge',
      });
      expect(harness.lastReply, contains('<#4242>'));
      expect(harness.autharie.published, isEmpty);
    });

    test('shows the refusal of Autharie', () async {
      harness.autharie.addIncident(incident(link: linked));

      await run('postmortem', {'incident': 'i1'});

      expect(harness.lastReply, contains('the incident is not resolved'));
      expect(harness.discord.messagesIn('4242'), isEmpty);
    });

    test('declares a published post-mortem', () async {
      harness.autharie.addIncident(
        incident(state: IncidentState.resolved, link: linked),
      );

      await run('postmortem', {'incident': 'i1', 'lien': 'https://doc.test/7'});

      final published = harness.autharie.published.single;
      expect(published.actor, '501');
      expect(published.incidentId, 'i1');
      expect('${published.url}', 'https://doc.test/7');
      expect(harness.discord.messagesIn('4242'), isEmpty);
    });

    test('refuses a link that is not one', () async {
      harness.autharie.addIncident(incident(link: linked));

      await run('postmortem', {'incident': 'i1', 'lien': 'bientôt'});

      expect(harness.autharie.published, isEmpty);
      expect(harness.lastReply, contains('https://'));
    });
  });
}
