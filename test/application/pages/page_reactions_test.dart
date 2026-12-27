import 'package:discord_bot/application/autharie_contract.dart';
import 'package:discord_bot/domain/autharie_event.dart';
import 'package:discord_bot/domain/incident.dart';
import 'package:discord_bot/domain/schedule.dart';
import 'package:test/test.dart';

import '../../support/fake_discord.dart';
import '../../support/harness.dart';
import '../../support/samples.dart';

const thread = '4242';
const linked = DiscordLink(
  channelId: incidentsRoom,
  messageId: thread,
  threadId: thread,
);
const primary = Person(subject: 'operator-1', discordUserId: '501');
const secondary = Person(subject: 'operator-2', discordUserId: '502');
const unlinked = Person(subject: 'operator-9');
const ack = 'go:POST:/platform/oncall/pages/p1/ack';

final anaRoom = FakeDiscord.directChannelOf('501');
final bobRoom = FakeDiscord.directChannelOf('502');

Page page({
  int level = 1,
  PageReason? reason,
  List<Person> targets = const [primary],
  bool escalate = false,
}) => Page(
  id: 'p1',
  level: level,
  reason: reason ?? IncidentReason(incident()),
  targets: targets,
  escalate: escalate,
  actions: const [acknowledge],
);

PageSent sent(Page page, {int sequence = 1}) =>
    PageSent(id: 'e$sequence', sequence: sequence, page: page);

PageAcknowledged acknowledged(Page page, {int sequence = 9}) =>
    PageAcknowledged(id: 'e$sequence', sequence: sequence, page: page);

void main() {
  late Harness harness;

  setUp(() async {
    harness = await Harness.start();
    harness.autharie.addIncident(incident(link: linked));
  });

  test('a page reaches the person in private and in the thread', () async {
    await harness.deliver([sent(page())]);

    final direct = harness.discord.messagesIn(anaRoom).single;
    expect(direct.text, contains('#7 Data plane muet'));
    expect(direct.text, contains('<#$thread>'));
    expect(direct.buttons, [ack]);
    final shared = harness.discord.messagesIn(thread).single;
    expect(shared.text, contains('<@501>'));
    expect(shared.mentions['users'], ['501']);
    expect(shared.mentions, isNot(contains('roles')));
    expect(shared.buttons, [ack]);
  });

  test('the second level reaches both people', tags: 'spec-oncall-5', () async {
    await harness.deliver([
      sent(page()),
      sent(page(level: 2, targets: const [primary, secondary]), sequence: 2),
    ]);

    expect(harness.discord.messagesIn(anaRoom), hasLength(2));
    expect(harness.discord.messagesIn(bobRoom), hasLength(1));
    final shared = harness.discord.messagesIn(thread).last;
    expect(shared.mentions['users'], ['501', '502']);
  });

  test('an escalation mentions the escalation role', () async {
    await harness.deliver([sent(page(level: 3, escalate: true))]);

    final shared = harness.discord.messagesIn(thread).single;
    expect(shared.text, contains('<@&$escalationRole>'));
    expect(shared.mentions['roles'], [escalationRole]);
  });

  test('a person without a linked account escalates at once', () async {
    await harness.deliver([
      sent(page(targets: const [unlinked])),
    ]);

    final shared = harness.discord.messagesIn(thread).single;
    expect(shared.text, contains('operator-9'));
    expect(shared.mentions['roles'], [escalationRole]);
  });

  test('the first page of a signal stays private', () async {
    await harness.deliver([sent(page(reason: SignalReason(signal())))]);

    final direct = harness.discord.messagesIn(anaRoom).single;
    expect(direct.text, contains('dataplane.heartbeat_stale'));
    expect(harness.discord.messagesIn(alerts), isEmpty);
  });

  test('a closed direct message moves the page to the channel', () async {
    harness.discord.refusals['POST /channels/$anaRoom/messages'] = 403;

    await harness.deliver([sent(page(reason: SignalReason(signal())))]);

    final shared = harness.discord.messagesIn(alerts).single;
    expect(shared.mentions['users'], ['501']);
    expect(shared.buttons, [ack]);
  });

  test(
    'an incident without a thread is paged in the incidents channel',
    () async {
      harness.autharie.addIncident(incident());

      await harness.deliver([sent(page())]);

      expect(harness.discord.messagesIn(incidentsRoom), hasLength(1));
    },
  );

  test('a retry after an outage sends nothing twice', () async {
    harness.discord.refusals['POST /channels/$thread/messages'] = 503;
    final delivery = harness.deliver([sent(page())]);
    await harness.until(() => harness.reported.isNotEmpty);
    harness.discord.refusals.clear();
    await delivery;

    expect(harness.discord.messagesIn(anaRoom), hasLength(1));
    expect(harness.discord.messagesIn(thread), hasLength(1));
  });

  test('an acknowledged page loses every button', () async {
    final both = page(level: 2, targets: const [primary, secondary]);
    await harness.deliver([sent(page()), sent(both, sequence: 2)]);

    await harness.deliver([acknowledged(both)]);

    for (final room in [anaRoom, bobRoom, thread]) {
      expect(harness.discord.messagesIn(room), isNotEmpty);
      for (final message in harness.discord.messagesIn(room)) {
        expect(message.buttons, isEmpty, reason: room);
      }
    }
  });

  test('a deleted thread moves the page to the incidents channel', () async {
    harness.discord.refusals['GET /channels/$thread/messages'] = 404;
    final escalated = page(level: 3, escalate: true);

    await harness.deliver([sent(escalated)]);

    final shared = harness.discord.messagesIn(incidentsRoom).single;
    expect(shared.mentions['roles'], [escalationRole]);

    await harness.deliver([acknowledged(escalated)]);

    expect(harness.discord.messagesIn(incidentsRoom).single.buttons, isEmpty);
  });

  test('a page is sent even when its incident cannot be read', () async {
    harness.autharie.readFailure = const Refused('not found');

    await harness.deliver([sent(page())]);

    expect(harness.discord.messagesIn(anaRoom), hasLength(1));
    expect(harness.discord.messagesIn(incidentsRoom), hasLength(1));
  });

  test('a page of a resolved incident loses its buttons', () async {
    await harness.deliver([sent(page())]);
    harness.discord.archived.add(thread);
    harness.autharie.addIncident(
      incident(state: IncidentState.resolved, link: linked),
    );

    await harness.deliver([acknowledged(page())]);

    expect(harness.discord.messagesIn(anaRoom).single.buttons, isEmpty);
    expect(harness.discord.messagesIn(thread).single.buttons, isEmpty);
    expect(harness.discord.archived, contains(thread));
  });

  test('an unreachable room does not keep the buttons of the others', () async {
    final both = page(level: 2, targets: const [primary, secondary]);
    await harness.deliver([sent(both)]);
    harness.discord.refusals['GET /channels/$anaRoom/messages'] = 403;

    await harness.deliver([acknowledged(both)]);

    expect(harness.discord.messagesIn(bobRoom).single.buttons, isEmpty);
    expect(harness.discord.messagesIn(thread).single.buttons, isEmpty);
    expect(harness.reported, hasLength(1));
  });
}
