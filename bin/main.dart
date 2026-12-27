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
import 'package:discord_bot/infrastructure/autharie/autharie_feed.dart';
import 'package:discord_bot/infrastructure/autharie/http_autharie.dart';
import 'package:discord_bot/infrastructure/autharie/service_token.dart';
import 'package:discord_bot/infrastructure/bot_environment.dart';
import 'package:discord_bot/presentation/actions/action_provider.dart';
import 'package:discord_bot/presentation/astreinte/astreinte_provider.dart';
import 'package:discord_bot/presentation/incidents/incident_provider.dart';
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
      .registerProvider(IncidentProvider.new)
      .registerProvider(AstreinteProvider.new)
      .build();

  client.events.ready((bot) {
    client.logger.info('${bot.username} is ready');
    unawaited(ioc.resolve<AutharieFeed>().follow());
  });

  Future<void> shutdown(ProcessSignal _) async {
    await client.dispose();
    exit(0);
  }

  ProcessSignal.sigint.watch().listen(shutdown);
  ProcessSignal.sigterm.watch().listen(shutdown);

  await client.init();
}

final class AdapterProvider extends Provider {
  final http.Client _http = http.Client();
  late final AutharieFeed _feed;

  AdapterProvider(Client client) {
    final autharie = HttpAutharie(
      _http,
      baseUrl: Uri.parse(env.get<String>(BotEnvironment.apiUrl)),
      token: ServiceToken(
        _http,
        url: Uri.parse(env.get<String>(BotEnvironment.tokenUrl)),
        clientId: env.get<String>(BotEnvironment.clientId),
        clientSecret: env.get<String>(BotEnvironment.clientSecret),
      ),
    );
    final places = DiscordPlaces(
      guildId: env.get<String>(BotEnvironment.guildId),
      alertsChannelId: env.get<String>(BotEnvironment.alertsChannelId),
      incidentsChannelId: env.get<String>(BotEnvironment.incidentsChannelId),
      onCallChannelId: env.get<String>(BotEnvironment.onCallChannelId),
      onCallRoleId: env.get<String>(BotEnvironment.onCallRoleId),
      escalationRoleId: env.get<String>(BotEnvironment.escalationRoleId),
    );
    final discord = ioc.resolve<DataStoreContract>();
    final messages = DiscordMessages(discord, places.guildId);
    final reactions = AutharieReactions(
      SignalReactions(autharie, messages, places),
      IncidentReactions(autharie, messages, places),
      PageReactions(autharie, messages, places),
      ShiftReactions(autharie, messages, discord, places),
    );
    _feed = AutharieFeed(
      autharie,
      reactions.react,
      isTemporary: isTemporaryDiscordFailure,
      report: (message, error) => client.logger.error('$message: $error'),
    );
    ioc
      ..bind<AutharieContract>(() => autharie)
      ..bind<AutharieFeed>(() => _feed)
      ..bind<DiscordMessages>(() => messages);
  }

  @override
  void dispose() {
    _feed.stop();
    _http.close();
  }
}
