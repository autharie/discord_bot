import 'dart:async';

import 'package:discord_bot/application/autharie_api.dart';
import 'package:discord_bot/application/autharie_feed.dart';
import 'package:discord_bot/domain/autharie_event.dart';
import 'package:discord_bot/domain/signal.dart';
import 'package:discord_bot/domain/subject.dart';
import 'package:test/test.dart';

import '../support/fake_autharie_api.dart';

final class DiscordDown implements Exception {}

final class ChannelGone implements Exception {}

final class Recorder implements EventHandler<SignalOpened> {
  final List<int> handled;
  final List<Object> failures;

  Recorder(this.handled, this.failures);

  @override
  Future<void> handle(SignalOpened event) async {
    if (failures.isNotEmpty) {
      throw failures.removeAt(0);
    }
    handled.add(event.sequence);
  }
}

SignalOpened opened(int sequence) => SignalOpened(
  id: 'event-$sequence',
  sequence: sequence,
  signal: Signal(
    id: 'signal-$sequence',
    kind: 'backup.failed',
    subject: const Subject(kind: 'deployment', id: 'd1'),
    message: 'm',
    openedAt: DateTime.utc(2026),
    actions: const [],
  ),
);

void main() {
  late FakeAutharieApi api;
  late List<int> handled;
  late List<Object> failures;
  late List<Object> reported;
  late List<Duration> pauses;
  late AutharieFeed feed;

  setUp(() {
    api = FakeAutharieApi();
    handled = [];
    failures = [];
    reported = [];
    pauses = [];
    feed = AutharieFeed(
      api,
      isTemporary: (error) => error is DiscordDown,
      report: (message, error) => reported.add(error),
      pause: (duration) async => pauses.add(duration),
    )..register<SignalOpened>(() => Recorder(handled, failures));
  });

  Future<void> followUntil(bool Function() done) async {
    final following = feed.follow();
    while (!done()) {
      await Future<void>.delayed(Duration.zero);
    }
    feed.stop();
    await following;
  }

  test('handles events in sequence order and confirms each one', () async {
    api.feed.addAll([opened(3), opened(1), opened(2)]);

    await followUntil(() => api.confirmed.length == 3);

    expect(handled, [1, 2, 3]);
    expect(api.confirmed, [1, 2, 3]);
  });

  test('resumes after the last confirmed sequence', () async {
    api
      ..position = 2
      ..feed.addAll([opened(1), opened(2), opened(3)]);

    await followUntil(() => api.confirmed.isNotEmpty);

    expect(handled, [3]);
  });

  test('retries the same event when Discord is temporarily down', () async {
    api.feed.addAll([opened(1), opened(2)]);
    failures.addAll([DiscordDown(), const Unavailable('timeout')]);

    await followUntil(() => api.confirmed.length == 2);

    expect(handled, [1, 2]);
    expect(api.confirmed, [1, 2]);
    expect(pauses, [const Duration(seconds: 1), const Duration(seconds: 2)]);
  });

  test('reports a permanent failure and goes on', () async {
    final gone = ChannelGone();
    api.feed.addAll([opened(1), opened(2)]);
    failures.add(gone);

    await followUntil(() => api.confirmed.length == 2);

    expect(handled, [2]);
    expect(reported, [gone]);
  });

  test('reports an unreadable event and goes on', () async {
    const cause = FormatException('unknown');
    api.feed.addAll([
      const UnreadableEvent(id: 'e1', sequence: 1, type: 'x', cause: cause),
      opened(2),
    ]);

    await followUntil(() => api.confirmed.length == 2);

    expect(handled, [2]);
    expect(reported, [cause]);
  });

  test('waits and reads again when Autharie does not answer', () async {
    api
      ..feedFailures.addAll([
        const Unavailable('down'),
        const Refused('forbidden'),
      ])
      ..feed.add(opened(1));

    await followUntil(() => api.confirmed.isNotEmpty);

    expect(handled, [1]);
    expect(reported, hasLength(2));
    expect(pauses, hasLength(2));
  });

  test('follows once however often it is started', () async {
    api.feed.add(opened(1));

    final second = Completer<void>();
    unawaited(
      Future<void>.delayed(Duration.zero).then((_) async {
        await feed.follow();
        second.complete();
      }),
    );
    await followUntil(() => api.confirmed.isNotEmpty);
    await second.future;

    expect(handled, [1]);
  });
}
