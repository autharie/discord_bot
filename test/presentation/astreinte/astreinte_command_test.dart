import 'package:discord_bot/application/autharie_contract.dart';
import 'package:discord_bot/domain/schedule.dart';
import 'package:discord_bot/presentation/astreinte/astreinte_provider.dart';
import 'package:discord_bot/presentation/astreinte/commands/astreinte_command.dart';
import 'package:test/test.dart';

import '../../support/harness.dart';

const primary = Person(subject: 'operator-1', discordUserId: '501');
const secondary = Person(subject: 'operator-2', discordUserId: '502');

Shift shift(OnCallRole role, Person person, {int day = 28}) => Shift(
  role: role,
  person: person,
  startsAt: DateTime.utc(2026, 12, day, 9),
  endsAt: DateTime.utc(2026, 12, day, 9).add(const Duration(days: 7)),
);

void main() {
  late Harness harness;

  setUp(() async {
    harness = await Harness.start(providers: [AstreinteProvider.new]);
  });

  tearDown(() => expect(harness.repliedInPrivate, isTrue));

  Future<void> run(String command, [Map<String, Object?> options = const {}]) =>
      harness.bot.simulateCommand(
        'astreinte.$command',
        invokedBy: ana,
        in_: guild,
        options: options,
      );

  test('qui names both people and the end of the shift', () async {
    harness.autharie.now = OnCallNow(
      primary: primary,
      secondary: secondary,
      shiftEndsAt: DateTime.utc(2027, 1, 4, 9),
    );

    await run('qui');

    expect(harness.lastReply, contains('<@501>'));
    expect(harness.lastReply, contains('<@502>'));
    expect(harness.lastReply, contains('<t:1799053200:f>'));
  });

  test('qui shows the refusal of Autharie', () async {
    await run('qui');

    expect(harness.lastReply, contains('no rotation'));
  });

  test('planning shows the next four weeks', () async {
    harness.autharie.shifts = [
      shift(OnCallRole.primary, primary),
      shift(OnCallRole.secondary, const Person(subject: 'operator-9')),
    ];

    await run('planning');

    final read = harness.autharie.scheduleReads.single;
    expect(read.to.difference(read.from), const Duration(days: 28));
    expect(harness.lastReply, contains('<@501>'));
    expect(harness.lastReply, contains('operator-9'));
  });

  test('planning says when it is empty', () async {
    await run('planning');

    expect(harness.lastReply, contains('Aucune garde'));
  });

  group('échanger', () {
    test('offers only the shifts of the person', () async {
      harness.autharie.shifts = [
        shift(OnCallRole.primary, primary),
        shift(OnCallRole.secondary, secondary),
      ];

      expect(
        await harness.suggest(
          AstreinteCommand(),
          'astreinte.échanger',
          'garde',
        ),
        ['primary|2026-12-28T09:00:00.000Z'],
      );
    });

    test('offers nothing when Autharie does not answer', () async {
      harness.autharie.readFailure = const Unavailable('down');

      expect(
        await harness.suggest(
          AstreinteCommand(),
          'astreinte.échanger',
          'garde',
        ),
        isEmpty,
      );
    });

    test('asks for the swap', () async {
      await run('échanger', {
        'garde': 'primary|2026-12-28T09:00:00.000Z',
        'personne': bob,
      });

      final swap = harness.autharie.swaps.single;
      expect(swap.actor, '501');
      expect(swap.request.role, OnCallRole.primary);
      expect(swap.request.shiftStartsAt, DateTime.utc(2026, 12, 28, 9));
      expect(swap.request.targetDiscordUserId, '502');
    });

    test('refuses a shift that was not chosen in the list', () async {
      await run('échanger', {'garde': 'lundi', 'personne': bob});

      expect(harness.autharie.swaps, isEmpty);
      expect(harness.lastReply, contains('liste'));
    });
  });

  group('remplacer', () {
    const dates = {'début': '2026-12-28 10:00', 'fin': '2026-12-30 10:00'};

    test('sends the dates of Paris', () async {
      await run('remplacer', {'personne': bob, ...dates, 'rôle': 'secondary'});

      final replacement = harness.autharie.replacements.single;
      expect(replacement.actor, '501');
      expect(replacement.replacement.discordUserId, '502');
      expect(replacement.replacement.role, OnCallRole.secondary);
      expect(replacement.replacement.startsAt, DateTime.utc(2026, 12, 28, 9));
      expect(replacement.replacement.endsAt, DateTime.utc(2026, 12, 30, 9));
    });

    test('refuses an unreadable date', () async {
      await run('remplacer', {
        'personne': bob,
        ...dates,
        'fin': 'demain',
        'rôle': 'primary',
      });

      expect(harness.autharie.replacements, isEmpty);
      expect(harness.lastReply, contains('AAAA-MM-JJ HH:MM'));
    });

    test('shows the refusal of Autharie', tags: 'spec-oncall-8', () async {
      harness.autharie.writeFailure = const Refused('période sans principal');

      await run('remplacer', {'personne': bob, ...dates, 'rôle': 'primary'});

      expect(harness.lastReply, contains('période sans principal'));
    });
  });

  test('lier answers with the link of the person', () async {
    await run('lier');

    expect(harness.lastReply, contains('https://console.test/link/abc'));
  });

  test('délier removes the link of the person', () async {
    await run('délier');

    expect(harness.autharie.unlinked, ['501']);
  });
}
