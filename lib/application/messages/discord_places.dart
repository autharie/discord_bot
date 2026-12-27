final class DiscordPlaces {
  final String guildId;
  final String alertsChannelId;
  final String incidentsChannelId;
  final String onCallChannelId;
  final String onCallRoleId;
  final String escalationRoleId;

  const DiscordPlaces({
    required this.guildId,
    required this.alertsChannelId,
    required this.incidentsChannelId,
    required this.onCallChannelId,
    required this.onCallRoleId,
    required this.escalationRoleId,
  });
}
