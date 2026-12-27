import 'package:discord_bot/domain/autharie_event.dart';
import 'package:discord_bot/domain/offered_action.dart';
import 'package:discord_bot/domain/schedule.dart';
import 'package:test/test.dart';

import '../../support/harness.dart';
import '../../support/samples.dart';

const openFromSignal = OfferedAction(
  id: 'incident.open_from_signal',
  label: 'Ouvrir un incident',
  style: ActionStyle.danger,
  call: ActionCall('POST', '/platform/signals/s1/incident'),
);

final opened = SignalOpened(
  id: 'e1',
  sequence: 1,
  signal: signal(actions: const [openFromSignal]),
);

final closed = SignalClosed(
  id: 'e2',
  sequence: 2,
  signal: signal(closedAt: DateTime.utc(2026, 12, 20, 15)),
);

void main() {
  late Harness harness;

  setUp(() async {
    harness = await Harness.start();
    harness.autharie.now = OnCallNow(
      primary: const Person(subject: 'operator-1', discordUserId: '501'),
      shiftEndsAt: DateTime.utc(2026, 12, 28),
    );
  });

  test(
    'an opened signal is posted and notifies the person on call',
    tags: 'spec-oncall-4',
    () async {
      await harness.deliver([opened]);

      final message = harness.discord.messagesIn(alerts).single;
      expect(message.text, contains('dataplane.heartbeat_stale'));
      expect(message.text, contains('dataplane:dp1'));
      expect(message.text, contains('plus de battement depuis 5 min'));
      expect(message.text, contains('<@501>'));
      expect(message.mentions['users'], ['501']);
      expect(message.buttons, ['act:signal:s1:incident.open_from_signal']);
    },
  );

  test('is posted without a mention when nobody is on call', () async {
    harness.autharie.now = null;

    await harness.deliver([opened]);

    final message = harness.discord.messagesIn(alerts).single;
    expect(message.mentions, isNot(contains('users')));
  });

  test('a closed signal edits its message without notifying', () async {
    await harness.deliver([opened]);
    final id = harness.discord.messagesIn(alerts).single.id;

    await harness.deliver([closed]);

    final message = harness.discord.messagesIn(alerts).single;
    expect(message.id, id);
    expect(message.text, contains('~~dataplane.heartbeat_stale~~'));
    expect(message.buttons, isEmpty);
    expect(message.mentions, isNot(contains('users')));
  });

  test(
    'a signal opened while the bot was stopped appears once',
    tags: 'spec-oncall-6',
    () async {
      harness.autharie.feed.add(opened);
      final autharie = harness.autharie;
      final discord = harness.discord;

      await harness.deliver([]);
      await harness.stop();
      expect(discord.messagesIn(alerts), hasLength(1));

      autharie
        ..position = 0
        ..confirmed.clear();
      final restarted = await Harness.start(
        autharie: autharie,
        discord: discord,
      );
      await restarted.deliver([]);

      expect(discord.messagesIn(alerts), hasLength(1));
    },
  );

  test('a deleted channel does not hold back the next events', () async {
    harness.discord.refusals['GET /channels/201/messages'] = 404;

    await harness.deliver([opened, closed]);

    expect(harness.reported, hasLength(2));
    expect(harness.autharie.confirmed, [1, 2]);
  });

  test('closes a signal behind more than a hundred messages', () async {
    await harness.deliver([
      opened,
      for (var number = 2; number <= 120; number++)
        SignalOpened(
          id: 'o$number',
          sequence: number,
          signal: signal(id: 's$number'),
        ),
    ]);

    await harness.deliver([
      SignalClosed(id: 'c1', sequence: 200, signal: closed.signal),
    ]);

    final first = harness.discord.messagesIn(alerts).first;
    expect(first.text, contains('~~dataplane.heartbeat_stale~~'));
  });
}
