# Autharie Discord bot

Autharie incidents, signals and on-call in Discord. Autharie decides, the bot displays and forwards: it keeps no state and can restart at any time.

## Run

```bash
cp .env.example .env
dart pub get
dart run bin/main.dart
```

`dart run hmr` reloads on change.

## Configuration

| Variable | Value |
| --- | --- |
| `TOKEN` | Discord bot token |
| `DISCORD_GUILD_ID` | The team server |
| `DISCORD_ALERTS_CHANNEL_ID` | Signals |
| `DISCORD_INCIDENTS_CHANNEL_ID` | Incidents, one thread each |
| `DISCORD_ASTREINTE_CHANNEL_ID` | Handovers and swap requests |
| `DISCORD_ASTREINTE_ROLE_ID` | Role held by the person on call |
| `DISCORD_ESCALATION_ROLE_ID` | Role mentioned when nobody answers |
| `AUTHARIE_API_URL` | Autharie API |
| `FERRISKEY_TOKEN_URL`, `FERRISKEY_CLIENT_ID`, `FERRISKEY_CLIENT_SECRET` | Service account holding the `autharie-oncall-bot` role |

The bot needs these Discord permissions: View Channels, Send Messages, Send Messages in Threads, Create Public Threads, Manage Threads, Attach Files, Read Message History, Mention Everyone (for the escalation role), Manage Roles. Its own role must sit above the on-call role. It uses no privileged intent.

## Check

```bash
dart format --output=none --set-exit-if-changed . && dart analyze --fatal-infos && dart test && docker build .
```
