import 'package:env_guard/env_guard.dart';

final class BotEnvironment implements DefineEnvironment {
  static const guildId = 'DISCORD_GUILD_ID';
  static const alertsChannelId = 'DISCORD_ALERTS_CHANNEL_ID';
  static const incidentsChannelId = 'DISCORD_INCIDENTS_CHANNEL_ID';
  static const onCallChannelId = 'DISCORD_ASTREINTE_CHANNEL_ID';
  static const onCallRoleId = 'DISCORD_ASTREINTE_ROLE_ID';
  static const escalationRoleId = 'DISCORD_ESCALATION_ROLE_ID';
  static const apiUrl = 'AUTHARIE_API_URL';
  static const tokenUrl = 'FERRISKEY_TOKEN_URL';
  static const clientId = 'FERRISKEY_CLIENT_ID';
  static const clientSecret = 'FERRISKEY_CLIENT_SECRET';

  @override
  final Map<String, EnvSchema> schema = {
    guildId: env.string(),
    alertsChannelId: env.string(),
    incidentsChannelId: env.string(),
    onCallChannelId: env.string(),
    onCallRoleId: env.string(),
    escalationRoleId: env.string(),
    apiUrl: env.string(),
    tokenUrl: env.string(),
    clientId: env.string(),
    clientSecret: env.string(),
  };
}
