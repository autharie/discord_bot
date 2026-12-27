import 'dart:async';
import 'dart:io';

import 'package:discord_bot/application/autharie_contract.dart';
import 'package:discord_bot/application/autharie_reactions.dart';
import 'package:discord_bot/application/incidents/incident_reactions.dart';
import 'package:discord_bot/application/messages/discord_messages.dart';
import 'package:discord_bot/application/messages/discord_places.dart';
import 'package:discord_bot/application/pages/page_reactions.dart';
import 'package:discord_bot/application/shifts/shift_reactions.dart';
import 'package:discord_bot/application/signals/signal_reactions.dart';
import 'package:discord_bot/domain/autharie_event.dart';
import 'package:discord_bot/infrastructure/autharie/autharie_feed.dart';
import 'package:env_guard/env_guard.dart';
import 'package:http/http.dart' as http;
import 'package:mineral/api.dart' hide env;
import 'package:mineral/container.dart';
import 'package:mineral/contracts.dart';
import 'package:mineral/mineral_testing.dart';
import 'package:mineral_test/mineral_test.dart' hide ChannelBuilder;
import 'package:test/test.dart';

import 'fake_autharie.dart';
import 'fake_discord.dart';

const guildId = '100';
const alerts = '201';
const incidentsRoom = '202';
const onCallRoom = '203';
const onCallRole = '301';
const escalationRole = '302';

const places = DiscordPlaces(
  guildId: guildId,
  alertsChannelId: alerts,
  incidentsChannelId: incidentsRoom,
  onCallChannelId: onCallRoom,
  onCallRoleId: onCallRole,
  escalationRoleId: escalationRole,
);

final ana = TestUserBuilder().withId('501').withUsername('ana').build();
final bob = TestUserBuilder().withId('502').withUsername('bob').build();
final guild = TestGuildBuilder().withId(guildId).build();

final class Harness {
  final FakeAutharie autharie;
  final FakeDiscord discord;
  final TestBot bot;
  final AutharieFeed feed;
  final List<Object> reported;
  Future<void>? _following;

  Harness._(this.autharie, this.discord, this.bot, this.feed, this.reported);

  static Future<Harness> start({
    List<Provider Function(Client)> providers = const [],
    FakeAutharie? autharie,
    FakeDiscord? discord,
  }) async {
    final control = autharie ?? FakeAutharie();
    final server = discord ?? FakeDiscord();
    final store = _storeOn(server);
    final bot = await TestBot.create();
    final reported = <Object>[];
    final messages = DiscordMessages(store, guildId);
    final feed = AutharieFeed(
      control,
      AutharieReactions(
        SignalReactions(control, messages, places),
        IncidentReactions(control, messages, store, places),
        PageReactions(control, messages, places),
        ShiftReactions(control, messages, store, places),
      ).react,
      isTemporary: isTemporaryDiscordFailure,
      report: (_, error) => reported.add(error),
      pause: (_) => Future<void>.delayed(Duration.zero),
    );
    ioc
      ..bind<AutharieContract>(() => control)
      ..bind<DataStoreContract>(() => store)
      ..bind<DiscordMessages>(() => messages);
    for (final provider in providers) {
      provider(bot.client);
    }

    final harness = Harness._(control, server, bot, feed, reported);
    addTearDown(harness.stop);
    return harness;
  }

  static DataStoreContract _storeOn(FakeDiscord discord) {
    final root = Directory.systemTemp.createTempSync();
    File('${root.path}/.env').writeAsStringSync('LOG_LEVEL=INFO\n');
    env
      ..dispose()
      ..define({'LOG_LEVEL': env.string()}, root: root);
    root.deleteSync(recursive: true);
    http.runWithClient(
      () => ClientBuilder()
          .setToken('token')
          .setIntent(Intent.guilds)
          .setDiscordRestHttpVersion(10)
          .setDiscordWssVersion(10)
          .setLogger((_) => FakeLogger())
          .build(),
      () => discord.client,
    );
    return ioc.resolve<DataStoreContract>();
  }

  Future<void> deliver(List<AutharieEvent> events) async {
    autharie.feed.addAll(events);
    _following ??= feed.follow();
    await until(() => autharie.confirmed.contains(autharie.feed.last.sequence));
  }

  Future<void> until(bool Function() done) async {
    final watch = Stopwatch()..start();
    while (!done()) {
      if (watch.elapsed > const Duration(seconds: 10)) {
        fail('$reported');
      }
      await Future<void>.delayed(const Duration(milliseconds: 1));
    }
  }

  Future<void> clickMessage(
    String customId, {
    required String channelId,
    required String messageId,
    bool inDirectMessage = false,
  }) => bot.simulateGateway('INTERACTION_CREATE', {
    ..._interaction(3, channelId, inDirectMessage: inDirectMessage),
    'message': discord.message(channelId, messageId),
    'data': {'custom_id': customId, 'component_type': 2},
  });

  Future<void> useOnMessage(
    String command, {
    required String channelId,
    required String text,
  }) => bot.simulateGateway('INTERACTION_CREATE', {
    ..._interaction(2, channelId),
    'data': {
      'id': '700',
      'name': command,
      'type': 3,
      'target_id': '701',
      'resolved': {
        'messages': {'701': _message('701', channelId, text: text)},
      },
    },
  });

  Future<List<Object?>> suggest(
    CommandDeclaration command,
    String path,
    String option, {
    String typed = '',
  }) async {
    final registration = command.build().reduceHandlers().singleWhere(
      (registration) => registration.name == path,
    );
    final declared = registration.declaredOptions
        .whereType<Option>()
        .singleWhere((declared) => declared.name == option);
    final choices = await declared.onAutocomplete!(
      AutocompleteContext(
        name: option,
        value: typed,
        options: const {},
        userId: Snowflake(ana.id),
      ),
    );
    return [for (final choice in choices) choice.value];
  }

  Map<String, dynamic> _interaction(
    int type,
    String channelId, {
    bool inDirectMessage = false,
  }) {
    bot.dataStore.seed(
      users: [ana],
      guilds: [guild],
      channels: [
        TestChannel(
          id: channelId,
          name: 'room',
          guildId: inDirectMessage ? null : guildId,
          type: inDirectMessage ? 1 : 0,
          recipients: [if (inDirectMessage) ana],
        ),
      ],
    );
    return {
      'id': '800',
      'application_id': '900',
      'type': type,
      'token': 'token-800',
      'version': 1,
      'channel_id': channelId,
      'locale': 'fr',
      'app_permissions': '0',
      'entitlements': <dynamic>[],
      'context': inDirectMessage ? 1 : 0,
      if (inDirectMessage)
        'user': ana.toRawJson()
      else ...{
        'guild_id': guildId,
        'guild': {'id': guildId},
        'member': {
          ...TestMember(
            id: ana.id,
            guildId: guildId,
            user: ana,
            roles: const [],
            nickname: null,
          ).toRawJson(),
          'permissions': '0',
        },
      },
    };
  }

  Map<String, dynamic> _message(
    String id,
    String channelId, {
    required String text,
  }) => {
    'id': id,
    'channel_id': channelId,
    'type': 0,
    'content': text,
    'flags': 0,
    'tts': false,
    'pinned': false,
    'mention_everyone': false,
    'mentions': <dynamic>[],
    'mention_roles': <dynamic>[],
    'attachments': <dynamic>[],
    'embeds': <dynamic>[],
    'components': <dynamic>[],
    'timestamp': '2026-12-20T14:03:11Z',
    'edited_timestamp': null,
    'author': ana.toRawJson(),
  };

  Future<void> stop() async {
    feed.stop();
    await _following;
    await bot.dispose();
  }

  String? get lastReply => bot.actions.interactionReplies.last.content;

  bool get repliedInPrivate =>
      bot.actions.interactionReplies.every((reply) => reply.ephemeral);
}
