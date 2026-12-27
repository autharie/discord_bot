import 'dart:async';
import 'dart:convert';

import 'package:discord_bot/application/autharie_contract.dart';
import 'package:discord_bot/domain/actor.dart';
import 'package:discord_bot/domain/autharie_event.dart';
import 'package:discord_bot/domain/incident.dart';
import 'package:discord_bot/domain/offered_action.dart';
import 'package:discord_bot/domain/schedule.dart';
import 'package:discord_bot/domain/subject.dart';
import 'package:discord_bot/infrastructure/autharie/http_autharie.dart';
import 'package:discord_bot/infrastructure/autharie/service_token.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

import '../../support/payloads.dart';

const actor = Actor('501');
const actingFor = 'x-autharie-acting-for';

http.Response json(Object? body, [int status = 200]) =>
    http.Response.bytes(utf8.encode(jsonEncode(body)), status);

void main() {
  late List<http.Request> requests;
  late FutureOr<http.Response> Function(http.Request request) answer;
  late int tokens;
  late HttpAutharie autharie;

  setUp(() {
    requests = [];
    tokens = 0;
    answer = (_) => json({});
    final client = MockClient((request) async {
      if (request.url.host == 'auth.test') {
        tokens++;
        return json({'access_token': 'token-$tokens', 'expires_in': 300});
      }
      requests.add(request);
      return answer(request);
    });
    autharie = HttpAutharie(
      client,
      baseUrl: Uri.parse('https://api.test/v1'),
      token: ServiceToken(
        client,
        url: Uri.parse('https://auth.test/token'),
        clientId: 'bot',
        clientSecret: 's3cret',
      ),
      patience: const Duration(milliseconds: 50),
    );
  });

  Object? sentBody() => jsonDecode(requests.last.body);

  group('authentication', () {
    test('sends the service token and no actor on a read', () async {
      answer = (_) => json({'sequence': 12});

      expect(await autharie.cursor(), 12);

      expect(
        requests.single.url.toString(),
        'https://api.test/v1/platform/oncall/events/cursor',
      );
      expect(requests.single.headers['authorization'], 'Bearer token-1');
      expect(requests.single.headers, isNot(contains(actingFor)));
    });

    test('renews the token once after a 401', () async {
      answer = (request) => request.headers['authorization'] == 'Bearer token-1'
          ? json({'code': 'E_AUTHENTICATION_FAILED'}, 401)
          : json({'sequence': 12});

      expect(await autharie.cursor(), 12);
      expect(requests, hasLength(2));
    });

    test('is unavailable when the new token is refused too', () async {
      answer = (_) => json({'code': 'E_AUTHENTICATION_FAILED'}, 401);

      await expectLater(autharie.cursor(), throwsA(isA<Unavailable>()));
      expect(requests, hasLength(2));
    });
  });

  group('operator writes', () {
    test('name the person who clicked', tags: 'spec-oncall-3', () async {
      await autharie.perform(
        actor,
        const ActionCall('POST', '/platform/incidents/i1/take'),
        {'a': 'b'},
      );

      expect(requests.single.method, 'POST');
      expect(requests.single.url.path, '/v1/platform/incidents/i1/take');
      expect(requests.single.headers[actingFor], 'discord:501');
      expect(sentBody(), {'a': 'b'});
    });

    for (final call in const [
      ActionCall('GET', '/platform/incidents/i1'),
      ActionCall('POST', '/internal/users'),
      ActionCall('POST', '/platform/../internal'),
      ActionCall('POST', 'https://evil.test/platform/x'),
      ActionCall('POST', '/platform//evil.test'),
      ActionCall('POST', '/platform/x?admin=1'),
      ActionCall('POST', '/platform/%2e%2e/internal'),
    ]) {
      test('never call ${call.method} ${call.path}', () async {
        await expectLater(
          autharie.perform(actor, call),
          throwsA(isA<Refused>()),
        );
        expect(requests, isEmpty);
      });
    }

    test('open an incident with its subject', () async {
      answer = (_) => json(incidentView(), 201);

      final incident = await autharie.openIncident(
        actor,
        const NewIncident(
          title: 'Data plane muet',
          severity: Severity.sev2,
          description: 'depuis 14 h',
          subject: Subject(kind: 'dataplane', id: 'dp1'),
        ),
      );

      expect(incident.number, 7);
      expect(requests.single.headers[actingFor], 'discord:501');
      expect(sentBody(), {
        'title': 'Data plane muet',
        'severity': 'sev2',
        'description': 'depuis 14 h',
        'subject': {'kind': 'dataplane', 'id': 'dp1'},
      });
    });

    test('add a note with its author and date', () async {
      await autharie.addNote(
        actor,
        'i1',
        'vu',
        source: NoteSource(author: 'ana', writtenAt: DateTime.utc(2026, 1, 2)),
      );

      expect(requests.single.url.path, '/v1/platform/incidents/i1/notes');
      expect(sentBody(), {
        'text': 'vu',
        'source': {'author': 'ana', 'written_at': '2026-01-02T00:00:00.000Z'},
      });
    });

    test('publish a post-mortem', () async {
      await autharie.publishPostmortem(
        actor,
        'i1',
        Uri.parse('https://doc.test/1'),
      );

      expect(
        requests.single.url.path,
        '/v1/platform/incidents/i1/postmortem/published',
      );
      expect(sentBody(), {'url': 'https://doc.test/1'});
    });

    test('replace a shift', () async {
      await autharie.replace(
        actor,
        Replacement(
          role: OnCallRole.primary,
          discordUserId: '502',
          startsAt: DateTime.utc(2026, 1, 2),
          endsAt: DateTime.utc(2026, 1, 3),
        ),
      );

      expect(requests.single.url.path, '/v1/platform/oncall/overrides');
      expect(sentBody(), {
        'role': 'primary',
        'person': {'discord_user_id': '502'},
        'starts_at': '2026-01-02T00:00:00.000Z',
        'ends_at': '2026-01-03T00:00:00.000Z',
      });
    });

    test('request a swap', () async {
      await autharie.requestSwap(
        actor,
        SwapRequest(
          role: OnCallRole.secondary,
          shiftStartsAt: DateTime.utc(2026, 1, 2),
          targetDiscordUserId: '502',
        ),
      );

      expect(requests.single.url.path, '/v1/platform/oncall/swaps');
      expect(sentBody(), {
        'role': 'secondary',
        'shift_starts_at': '2026-01-02T00:00:00.000Z',
        'target': {'discord_user_id': '502'},
      });
    });

    test('unlink the account of the person', () async {
      answer = (_) => http.Response('', 204);

      await autharie.removeAccountLink(actor);

      expect(requests.single.method, 'DELETE');
      expect(requests.single.url.path, '/v1/platform/oncall/links/discord/501');
      expect(requests.single.headers[actingFor], 'discord:501');
    });
  });

  group('bot writes', () {
    test('link an incident without an actor', () async {
      answer = (_) => http.Response('', 204);

      await autharie.linkIncident(
        'i1',
        const DiscordLink(channelId: '1', messageId: '2', threadId: '3'),
      );

      expect(requests.single.method, 'PUT');
      expect(
        requests.single.url.path,
        '/v1/platform/incidents/i1/links/discord',
      );
      expect(requests.single.headers, isNot(contains(actingFor)));
      expect(sentBody(), {
        'channel_id': '1',
        'message_id': '2',
        'thread_id': '3',
      });
    });

    test('start an account link without an actor', () async {
      answer = (_) => json({
        'url': 'https://console.test/link/abc',
        'expires_at': '2026-12-20T14:10:00Z',
      });

      final link = await autharie.startAccountLink(actor);

      expect(link.url.host, 'console.test');
      expect(requests.single.headers, isNot(contains(actingFor)));
      expect(sentBody(), {'chat_user_id': '501'});
    });

    test('confirm a sequence', () async {
      await autharie.confirm(9);

      expect(requests.single.url.path, '/v1/platform/oncall/events/ack');
      expect(sentBody(), {'sequence': 9});
    });
  });

  group('failures', () {
    test('an unlinked account is its own failure', () async {
      answer = (_) => json({
        'code': 'E_CHAT_ACCOUNT_NOT_LINKED',
        'status': 403,
        'message': 'x',
      }, 403);

      await expectLater(
        autharie.perform(
          actor,
          const ActionCall('POST', '/platform/incidents/i1'),
        ),
        throwsA(isA<NotLinked>()),
      );
    });

    test(
      'a refusal keeps the message of Autharie',
      tags: 'spec-oncall-8',
      () async {
        answer = (_) => json({
          'code': 'E_CONFLICT',
          'status': 409,
          'message': 'période sans principal',
        }, 409);

        await expectLater(
          autharie.perform(actor, const ActionCall('POST', '/platform/x')),
          throwsA(
            isA<Refused>().having(
              (refusal) => refusal.message,
              'message',
              'période sans principal',
            ),
          ),
        );
      },
    );

    test('a refusal without a readable body is still a refusal', () async {
      answer = (_) => http.Response('<html>', 404);

      await expectLater(autharie.incident('i1'), throwsA(isA<Refused>()));
    });

    for (final status in [429, 500, 503]) {
      test('$status is an outage', () async {
        answer = (_) => http.Response('', status);

        await expectLater(autharie.cursor(), throwsA(isA<Unavailable>()));
      });
    }

    test('a broken connection is an outage', () async {
      answer = (_) => throw http.ClientException('reset');

      await expectLater(autharie.cursor(), throwsA(isA<Unavailable>()));
    });

    test('silence is an outage', () async {
      answer = (_) => Completer<http.Response>().future;

      await expectLater(autharie.cursor(), throwsA(isA<Unavailable>()));
    });

    test('an answer of an unknown shape does not block the feed', () async {
      answer = (_) => json({'incident': 'broken'});

      await expectLater(autharie.incident('i1'), throwsA(isA<Refused>()));
    });

    test('an unreadable answer is an outage', () async {
      answer = (_) => http.Response('<html>', 200);

      await expectLater(autharie.cursor(), throwsA(isA<Unavailable>()));
    });
  });

  group('reads', () {
    test('an incident with its timeline', () async {
      answer = (_) => json({
        ...incidentView(
          links: {
            'discord': {'channel_id': '1', 'message_id': '2', 'thread_id': '3'},
          },
        ),
        'timeline': [timelineEntry()],
      });

      final detail = await autharie.incident('i1');

      expect(detail.incident.title, 'Data plane muet');
      expect(detail.incident.severity, Severity.sev2);
      expect(detail.incident.signalCount, 2);
      expect(detail.incident.link?.threadId, '3');
      expect(detail.incident.actions.first.call.path, contains('/take'));
      final fields = detail.incident.actions.last.form!.fields;
      expect(fields.first.kind, FieldKind.paragraph);
      expect(fields.first.maxLength, 2000);
      expect(fields.last.options.single.value, 'sev1');
      expect(detail.timeline.single.text, 'Pris en charge');
      expect(detail.timeline.single.actor, 'operator-1');
    });

    test('open incidents only, or all of them', () async {
      answer = (_) => json({
        'data': [incidentView()],
      });

      expect(await autharie.incidents(openOnly: true).toList(), hasLength(1));
      expect(requests.last.url.query, 'state=open&limit=100');

      await autharie.incidents(openOnly: false).toList();
      expect(requests.last.url.query, 'state=all&limit=100');
    });

    test('every page of the incidents', () async {
      answer = (request) => json({
        'data': [incidentView()],
        'next_cursor': request.url.queryParameters.containsKey('cursor')
            ? null
            : 'abc',
      });

      expect(await autharie.incidents(openOnly: false).toList(), hasLength(2));
      expect(requests.last.url.query, 'state=all&limit=100&cursor=abc');
    });

    test('no more pages of incidents than needed', () async {
      answer = (_) => json({
        'data': [incidentView()],
        'next_cursor': 'abc',
      });
      final before = requests.length;

      await autharie.incidents(openOnly: false).first;

      final pages = requests
          .skip(before)
          .where((request) => request.url.path.endsWith('/incidents'));
      expect(pages, hasLength(1));
    });

    test('the schedule between two dates', () async {
      answer = (_) => json({
        'from': '2026-12-20T00:00:00Z',
        'to': '2027-01-17T00:00:00Z',
        'segments': [
          {
            'role': 'primary',
            'person': {'subject': 'operator-1', 'discord_user_id': '501'},
            'starts_at': '2026-12-21T09:00:00Z',
            'ends_at': '2026-12-28T09:00:00Z',
            'source': 'rotation',
          },
        ],
      });

      final shifts = await autharie.schedule(
        from: DateTime.utc(2026, 12, 20),
        to: DateTime.utc(2027, 1, 17),
      );

      expect(shifts.single.role, OnCallRole.primary);
      expect(shifts.single.person.discordUserId, '501');
      expect(requests.single.url.queryParameters, {
        'from': '2026-12-20T00:00:00.000Z',
        'to': '2027-01-17T00:00:00.000Z',
      });
    });

    test('who is on call and the rotation', () async {
      answer = (_) => json({
        'primary': {'subject': 'operator-1'},
        'secondary': null,
        'shift_ends_at': '2026-12-28T09:00:00Z',
        'members': [
          {'subject': 'operator-1', 'discord_user_id': '501'},
        ],
      });

      expect((await autharie.onCallNow()).secondary, isNull);
      expect((await autharie.rotation()).single.discordUserId, '501');
    });

    test('a post-mortem draft', () async {
      answer = (_) => json({'filename': 'pm.md', 'markdown': '# é'});

      expect((await autharie.postmortem('i1')).markdown, '# é');
    });

    test('an unknown button style falls back to a neutral one', () async {
      answer = (_) => json({
        ...incidentView(
          actions: [
            {...takeAction(), 'style': 'sparkling'},
          ],
        ),
        'timeline': <Object?>[],
      });

      final detail = await autharie.incident('i1');

      expect(detail.incident.actions.single.style, ActionStyle.secondary);
    });
  });

  group('events', () {
    Future<AutharieEvent> decode(String type, Object? data) async {
      answer = (_) => json({
        'data': [eventOf(type, data)],
      });
      return (await autharie.events(after: 0)).single;
    }

    test('are asked for after the last sequence, with a wait', () async {
      answer = (_) => json({'data': <Object?>[]});

      expect(await autharie.events(after: 41), isEmpty);
      expect(requests.single.url.query, 'after=41&wait=25&limit=100');
    });

    test('decode signals', () async {
      final opened = await decode('signal.opened', signalView());
      final closed = await decode('signal.closed', signalView());

      expect(
        opened,
        isA<SignalOpened>().having((e) => e.signal.id, 'signal', 's1'),
      );
      expect(closed, isA<SignalClosed>());
    });

    test('decode incidents', () async {
      expect(
        await decode('incident.opened', {
          'incident': incidentView(),
          'entry': timelineEntry(),
        }),
        isA<IncidentOpened>().having((e) => e.incident.id, 'incident', 'i1'),
      );
      for (final (type, change) in [
        ('incident.taken', IncidentChange.taken),
        ('incident.severity_changed', IncidentChange.severityChanged),
        ('incident.note_added', IncidentChange.noteAdded),
        ('incident.signal_attached', IncidentChange.signalAttached),
        ('incident.all_signals_closed', IncidentChange.allSignalsClosed),
        ('incident.resolved', IncidentChange.resolved),
      ]) {
        expect(
          await decode(type, {
            'incident': incidentView(),
            'entry': timelineEntry(),
          }),
          isA<IncidentChanged>()
              .having((e) => e.change, 'change', change)
              .having((e) => e.entry.text, 'text', 'Pris en charge'),
        );
      }
    });

    test('decode pages', () async {
      final sent = await decode('oncall.page', {'page': pageView()});
      final incident = await decode('oncall.page_acknowledged', {
        'page': {
          ...pageView(),
          'reason': {'incident': incidentView()},
        },
      });

      expect(
        (sent as PageSent).page.reason,
        isA<SignalReason>().having((r) => r.signal.id, 'signal', 's1'),
      );
      expect(sent.page.targets.last.discordUserId, isNull);
      expect((incident as PageAcknowledged).page.reason, isA<IncidentReason>());
    });

    test('decode a handover and a swap', () async {
      final started = await decode('oncall.shift_started', handover());
      final swap = await decode('oncall.swap_requested', {'swap': swapView()});

      final data = (started as ShiftStarted).handover;
      expect(data.previous?.primary.discordUserId, '502');
      expect(data.openIncidents.single.number, 7);
      expect(data.openSignals.single.id, 's1');
      expect((swap as SwapRequested).swap.role, OnCallRole.secondary);
    });

    test('an unknown type does not hide the events around it', () async {
      answer = (_) => json({
        'data': [
          eventOf('oncall.karaoke', {'x': 1}),
          eventOf('signal.opened', {'signal': 'broken'}, sequence: 2),
          eventOf('signal.opened', signalView(), sequence: 3),
        ],
      });

      final events = await autharie.events(after: 0);

      expect(events[0], isA<UnreadableEvent>());
      expect(events[1], isA<UnreadableEvent>());
      expect(events[1].sequence, 2);
      expect(events[2], isA<SignalOpened>());
    });
  });
}
