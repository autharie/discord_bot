import 'package:discord_bot/application/messages/card.dart';
import 'package:discord_bot/application/messages/discord_messages.dart';
import 'package:mineral/api.dart';
import 'package:mineral/container.dart';
import 'package:test/test.dart';

import '../../support/harness.dart';

void main() {
  late Harness harness;
  late DiscordMessages messages;

  setUp(() async {
    harness = await Harness.start();
    messages = ioc.resolve<DiscordMessages>();
  });

  Future<String> publish(String eventId, {String text = 'bonjour'}) =>
      messages.publish(
        channelId: alerts,
        eventId: eventId,
        objectId: 'o1',
        builder: card(text, buttons: [Button.primary('act:x', label: 'X')]),
      );

  test('publishes an event once', () async {
    final first = await publish('e1');
    final second = await publish('e1');
    await publish('e2');

    expect(second, first);
    expect(harness.discord.messagesIn(alerts), hasLength(2));
  });

  test('notifies nobody by default', () async {
    await publish('e1', text: '@everyone');

    expect(harness.discord.messagesIn(alerts).single.mentions, {
      'parse': <String>[],
      'replied_user': false,
    });
  });

  test('finds the messages of an object', () async {
    final first = await publish('e1');
    final second = await publish('e2');

    expect(
      await messages.about(alerts, 'o1', since: DateTime.utc(2026)),
      unorderedEquals([first, second]),
    );
    expect(
      await messages.about(alerts, 'o2', since: DateTime.utc(2026)),
      isEmpty,
    );
  });

  test('an edited message is still known as the one of its event', () async {
    final id = await publish('e1');

    await messages.edit(alerts, id, card('fermé'));

    expect(await publish('e1'), id);
    expect(harness.discord.messagesIn(alerts).single.text, contains('fermé'));
  });

  test('removes the buttons and keeps the text', () async {
    final id = await publish('e1');

    await messages.removeButtons(alerts, id);

    final message = harness.discord.messagesIn(alerts).single;
    expect(message.buttons, isEmpty);
    expect(message.text, contains('bonjour'));
    expect(await publish('e1'), id);
  });

  test('clips a text Discord would refuse', () async {
    await publish('e1', text: 'é' * 9000);

    expect(
      harness.discord.messagesIn(alerts).single.text.length,
      lessThanOrEqualTo(4000),
    );
  });

  test('reuses the thread a message already has', () async {
    final id = await publish('e1');

    final first = await messages.openThread(alerts, id, 'x' * 200);
    final second = await messages.openThread(alerts, id, 'x');

    expect(second, first);
    expect(harness.discord.threads[id], hasLength(100));
  });

  group('a Discord failure', () {
    for (final (status, temporary) in [
      (401, true),
      (403, false),
      (404, false),
      (429, true),
      (500, true),
      (503, true),
    ]) {
      test('$status is ${temporary ? 'temporary' : 'permanent'}', () {
        expect(
          isTemporaryDiscordFailure(HttpStatusException(status, '')),
          temporary,
        );
      });
    }
  });
}
