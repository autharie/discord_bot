import 'package:discord_bot/domain/autharie_event.dart';
import 'package:discord_bot/domain/incident.dart';
import 'package:discord_bot/domain/offered_action.dart';
import 'package:discord_bot/domain/schedule.dart';
import 'package:test/test.dart';

import '../../support/fake_discord.dart';
import '../../support/harness.dart';
import '../../support/samples.dart';

const primary = Person(subject: 'operator-1', discordUserId: '501');
const secondary = Person(subject: 'operator-2', discordUserId: '502');
const unlinked = Person(subject: 'operator-9');

OnCallNow shift(Person primary, {Person? secondary}) => OnCallNow(
  primary: primary,
  secondary: secondary,
  shiftEndsAt: DateTime.utc(2027, 1, 4, 9),
);

ShiftStarted started({
  OnCallNow? now,
  OnCallNow? previous,
  List<Incident> open = const [],
  List<Incident> quiet = const [],
  List<Incident> due = const [],
}) => ShiftStarted(
  id: 'e1',
  sequence: 1,
  handover: Handover(
    now: now ?? shift(primary, secondary: secondary),
    previous: previous,
    openIncidents: open,
    openSignals: [signal()],
    quietIncidents: quiet,
    postmortemsDue: due,
  ),
);

const accept = OfferedAction(
  id: 'oncall.swap_accept',
  label: 'Accepter',
  style: ActionStyle.success,
  call: ActionCall('POST', '/platform/oncall/swaps/w1/accept'),
);

SwapRequested swap({Person target = secondary}) => SwapRequested(
  id: 'e1',
  sequence: 1,
  swap: Swap(
    id: 'w1',
    role: OnCallRole.primary,
    shiftStartsAt: DateTime.utc(2026, 12, 28, 9),
    shiftEndsAt: DateTime.utc(2027, 1, 4, 9),
    requester: primary,
    target: target,
    actions: const [accept],
  ),
);

void main() {
  late Harness harness;

  setUp(() async => harness = await Harness.start());

  group('a shift that starts', () {
    test('is posted and moves the role', tags: 'spec-oncall-9', () async {
      await harness.deliver([
        started(
          previous: shift(secondary),
          open: [incident(title: 'ouvert')],
          quiet: [incident(number: 8, title: 'discret')],
          due: [incident(number: 9, title: 'à raconter')],
        ),
      ]);

      final message = harness.discord.messagesIn(onCallRoom).single;
      expect(message.text, contains('<@501>'));
      expect(message.text, contains('<@502>'));
      expect(message.text, contains('#7 ouvert'));
      expect(message.text, contains('#8 discret'));
      expect(message.text, contains('#9 à raconter'));
      expect(message.text, contains('dataplane.heartbeat_stale'));
      expect(message.mentions['users'], ['501']);
      expect(harness.discord.roleChanges, [
        'PUT 501 $onCallRole',
        'DELETE 502 $onCallRole',
      ]);
    });

    test('keeps the role when the same person goes on', () async {
      await harness.deliver([started(previous: shift(primary))]);

      expect(harness.discord.roleChanges, ['PUT 501 $onCallRole']);
    });

    test('names a person without a linked account', () async {
      await harness.deliver([
        started(now: shift(unlinked), previous: shift(primary)),
      ]);

      expect(
        harness.discord.messagesIn(onCallRoom).single.text,
        contains('operator-9'),
      );
      expect(harness.discord.roleChanges, ['DELETE 501 $onCallRole']);
    });

    test('is posted and frees the role even when giving it fails', () async {
      harness
              .discord
              .refusals['PUT /guilds/$guildId/members/501/roles/$onCallRole'] =
          403;

      await harness.deliver([started(previous: shift(secondary))]);

      expect(harness.discord.messagesIn(onCallRoom), hasLength(1));
      expect(harness.discord.roleChanges, ['DELETE 502 $onCallRole']);
      expect(harness.reported, hasLength(1));
    });

    test('moves the role even when its message is refused', () async {
      harness.discord.refusals['POST /channels/$onCallRoom/messages'] = 403;

      await harness.deliver([started(previous: shift(secondary))]);

      expect(harness.discord.roleChanges, hasLength(2));
      expect(harness.reported, hasLength(1));
    });

    test('shows every part of a long handover', () async {
      final many = [
        for (var number = 1; number <= 60; number++)
          incident(
            number: number,
            title: 'x' * 200,
            link: const DiscordLink(
              channelId: incidentsRoom,
              messageId: '4242',
              threadId: '4242',
            ),
          ),
      ];

      await harness.deliver([
        started(
          open: many,
          quiet: many,
          due: [incident(number: 99, title: 'à raconter')],
        ),
      ]);

      final text = harness.discord.messagesIn(onCallRoom).single.text;
      expect(text, contains('#99 à raconter'));
      expect('<#4242>'.allMatches(text), hasLength(14));
      expect(text, contains('53 autres'));
    });
  });

  group('a swap request', () {
    final bobRoom = FakeDiscord.directChannelOf('502');

    test('offers its buttons only to the person asked', () async {
      await harness.deliver([swap()]);

      final direct = harness.discord.messagesIn(bobRoom).single;
      expect(direct.buttons, ['go:POST:/platform/oncall/swaps/w1/accept']);
      final shared = harness.discord.messagesIn(onCallRoom).single;
      expect(shared.text, allOf(contains('<@501>'), contains('<@502>')));
      expect(shared.mentions['users'], ['502']);
      expect(shared.buttons, isEmpty);
    });

    test(
      'offers them in the channel when the direct message is closed',
      () async {
        harness.discord.refusals['POST /channels/$bobRoom/messages'] = 403;

        await harness.deliver([swap()]);

        expect(harness.discord.messagesIn(onCallRoom).single.buttons, [
          'go:POST:/platform/oncall/swaps/w1/accept',
        ]);
      },
    );

    test('offers them in the channel when no account is linked', () async {
      await harness.deliver([swap(target: unlinked)]);

      final shared = harness.discord.messagesIn(onCallRoom).single;
      expect(shared.text, contains('operator-9'));
      expect(shared.buttons, hasLength(1));
    });
  });
}
