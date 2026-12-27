import 'dart:async';

import 'package:discord_bot/application/autharie_api.dart';
import 'package:discord_bot/application/autharie_feed.dart';
import 'package:discord_bot/infrastructure/bot_environment.dart';
import 'package:discord_bot/infrastructure/http_autharie_api.dart';
import 'package:discord_bot/infrastructure/service_token.dart';
import 'package:discord_bot/presentation/actions/action_provider.dart';
import 'package:discord_bot/presentation/discord/discord_messages.dart';
import 'package:discord_bot/presentation/discord/discord_places.dart';
import 'package:discord_bot/presentation/incidents/incident_provider.dart';
import 'package:discord_bot/presentation/signals/signal_provider.dart';
import 'package:http/http.dart' as http;
import 'package:mineral/api.dart';
import 'package:mineral/container.dart';
import 'package:mineral/contracts.dart';
import 'package:mineral_cache/providers/memory.dart';

void main() async {
  final client = ClientBuilder()
      .setIntent(Intent.guilds)
      .setCache(MemoryProvider.new)
      .validateEnvironmentOf([BotEnvironment.new])
      .registerProvider(AdapterProvider.new)
      .registerProvider(ActionProvider.new)
      .registerProvider(SignalProvider.new)
      .registerProvider(IncidentProvider.new)
      .build();

  client.events.ready((bot) {
    client.logger.info('${bot.username} is ready');
    unawaited(ioc.resolve<AutharieFeed>().follow());
  });

  await client.init();
}

final class AdapterProvider extends Provider {
  final http.Client _http = http.Client();
  late final AutharieFeed _feed;

  AdapterProvider(Client client) {
    final api = HttpAutharieApi(
      _http,
      baseUrl: Uri.parse(_read(BotEnvironment.apiUrl)),
      token: ServiceToken(
        _http,
        url: Uri.parse(_read(BotEnvironment.tokenUrl)),
        clientId: _read(BotEnvironment.clientId),
        clientSecret: _read(BotEnvironment.clientSecret),
      ),
    );
    final places = DiscordPlaces(
      guildId: _read(BotEnvironment.guildId),
      alertsChannelId: _read(BotEnvironment.alertsChannelId),
      incidentsChannelId: _read(BotEnvironment.incidentsChannelId),
      onCallChannelId: _read(BotEnvironment.onCallChannelId),
      onCallRoleId: _read(BotEnvironment.onCallRoleId),
      escalationRoleId: _read(BotEnvironment.escalationRoleId),
    );
    final messages = DiscordMessages(
      ioc.resolve<DataStoreContract>(),
      places.guildId,
    );
    _feed = AutharieFeed(
      api,
      isTemporary: isTemporaryDiscordFailure,
      report: (message, error) => client.logger.error('$message: $error'),
    );
    ioc
      ..bind<AutharieApi>(() => api)
      ..bind<AutharieFeed>(() => _feed)
      ..bind<DiscordPlaces>(() => places)
      ..bind<DiscordMessages>(() => messages);
  }

  @override
  void dispose() {
    _feed.stop();
    _http.close();
  }

  static String _read(String name) => env.get<String>(name);
}
