import 'package:discord_bot/application/autharie_contract.dart';
import 'package:discord_bot/application/messages/action_buttons.dart';
import 'package:discord_bot/application/messages/card.dart';
import 'package:discord_bot/application/messages/discord_messages.dart';
import 'package:discord_bot/domain/offered_action.dart';
import 'package:discord_bot/presentation/actions/action_provider.dart';
import 'package:mineral/api.dart';
import 'package:mineral/container.dart';
import 'package:test/test.dart';

import '../../support/fake_discord.dart';
import '../../support/harness.dart';
import '../../support/samples.dart';

void main() {
  late Harness harness;

  setUp(() async {
    harness = await Harness.start(providers: [ActionProvider.new]);
    harness.autharie.addIncident(incident());
  });

  Future<void> click(String customId) =>
      harness.bot.simulateButton(customId, clickedBy: ana, in_: guild);

  test('an action without a form is done for the person who clicked', () async {
    await click('act:incident:i1:incident.take');

    expect(harness.autharie.performed.single.actor, '501');
    expect(
      harness.autharie.performed.single.call,
      'POST /platform/incidents/i1/take',
    );
    expect(harness.repliedInPrivate, isTrue);
  });

  test('a signal action is read again before it is done', () async {
    harness.autharie.signals['s1'] = signal(
      actions: const [
        OfferedAction(
          id: 'signal.mute',
          label: 'Taire',
          style: ActionStyle.secondary,
          call: ActionCall('POST', '/platform/signals/s1/mute'),
        ),
      ],
    );

    await click('act:signal:s1:signal.mute');

    expect(
      harness.autharie.performed.single.call,
      'POST /platform/signals/s1/mute',
    );
  });

  test('an action with a form opens its modal', () async {
    await click('act:incident:i1:incident.resolve');

    final modal = harness.bot.actions.modals.single;
    expect(modal.customId, 'form:incident:i1:incident.resolve');
    expect(modal.title, "Résoudre l'incident");
    expect(harness.autharie.performed, isEmpty);
  });

  test('a submitted form sends its values', () async {
    await harness.bot.simulateModalSubmit(
      'form:incident:i1:incident.resolve',
      submittedBy: ana,
      fields: {'summary': 'redémarré', 'cause': ''},
      in_: guild,
    );

    expect(harness.autharie.performed.single.actor, '501');
    expect(
      harness.autharie.performed.single.call,
      'POST /platform/incidents/i1/resolve',
    );
    expect(harness.autharie.performed.single.values, {'summary': 'redémarré'});
  });

  test(
    'an unlinked person is told so in private',
    tags: 'spec-oncall-2',
    () async {
      harness.autharie.writeFailure = const NotLinked();

      await click('act:incident:i1:incident.take');

      expect(harness.lastReply, contains('Compte non lié'));
      expect(harness.lastReply, contains('/astreinte lier'));
      expect(harness.repliedInPrivate, isTrue);
      expect(harness.autharie.performed, isEmpty);
    },
  );

  test('a refusal is shown in private', () async {
    harness.autharie.writeFailure = const Refused('déjà résolu');

    await click('act:incident:i1:incident.take');

    expect(harness.lastReply, contains('déjà résolu'));
    expect(harness.repliedInPrivate, isTrue);
  });

  test('an unexpected failure still gets an answer', () async {
    harness.autharie.writeFailure = StateError('bug');

    await click('act:incident:i1:incident.take');

    expect(harness.lastReply, contains('erreur'));
  });

  test('an action Autharie no longer offers does nothing', () async {
    harness.autharie.addIncident(incident(actions: const []));

    await click('act:incident:i1:incident.take');

    expect(harness.lastReply, "Cette action n'est plus possible.");
    expect(harness.autharie.performed, isEmpty);
  });

  test('a slow Autharie is answered before Discord gives up', () async {
    harness.autharie.readDelay = const Duration(seconds: 4);
    final watch = Stopwatch()..start();

    await click('act:incident:i1:incident.take');

    expect(harness.lastReply, contains('Autharie ne répond pas'));
    expect(watch.elapsed, lessThan(const Duration(seconds: 3)));
  });

  test(
    'an action added by Autharie becomes a button',
    tags: 'spec-oncall-13',
    () {
      const restart = OfferedAction(
        id: 'dataplane.restart',
        label: 'Redémarrer',
        style: ActionStyle.danger,
        call: ActionCall('POST', '/platform/dataplanes/d1/restart'),
      );

      final button = objectButtons(ActedKind.incident, 'i1', [restart]).single;

      expect(button.customId, 'act:incident:i1:dataplane.restart');
      expect(button.label, 'Redémarrer');
      expect(button.style, ButtonType.danger);
    },
  );

  test('no action gives no button', () {
    expect(objectButtons(ActedKind.incident, 'i1', const []), isEmpty);
    expect(card('x').build(), hasLength(1));
  });

  group('a direct action', () {
    late String channel;
    late String message;

    Future<void> publishTo(String target) async {
      channel = target;
      message = await ioc.resolve<DiscordMessages>().publish(
        channelId: target,
        eventId: 'e1',
        objectId: 'p1',
        builder: card('appel', buttons: directButtons(const [acknowledge])),
      );
    }

    Future<void> clickDirect({required bool inDirectMessage}) =>
        harness.clickMessage(
          'go:POST:/platform/oncall/pages/p1/ack',
          channelId: channel,
          messageId: message,
          inDirectMessage: inDirectMessage,
        );

    test('is done and its buttons go away', () async {
      await publishTo(alerts);

      await clickDirect(inDirectMessage: false);

      expect(
        harness.autharie.performed.single.call,
        'POST /platform/oncall/pages/p1/ack',
      );
      expect(harness.discord.messagesIn(alerts).single.buttons, isEmpty);
    });

    test('works in a direct message', () async {
      await publishTo(FakeDiscord.directChannelOf('501'));

      await clickDirect(inDirectMessage: true);

      expect(harness.autharie.performed.single.actor, '501');
      expect(harness.discord.messagesIn(channel).single.buttons, isEmpty);
    });

    test('keeps its buttons when it is refused', () async {
      await publishTo(alerts);
      harness.autharie.writeFailure = const NotLinked();

      await clickDirect(inDirectMessage: false);

      expect(harness.discord.messagesIn(alerts).single.buttons, [
        'go:POST:/platform/oncall/pages/p1/ack',
      ]);
    });
  });
}
