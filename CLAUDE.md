# Autharie Discord bot

Dart, Mineral 5.3.

| Folder | Holds | May import |
| --- | --- | --- |
| `lib/domain` | Autharie's objects | nothing |
| `lib/application` | `AutharieContract`, the reactions to **Autharie** events, and the messages they send with Mineral | `domain` |
| `lib/presentation` | The reactions to **Discord** events: commands, buttons, modals | `domain`, `application` |
| `lib/infrastructure` | What talks to Autharie: HTTP client, event feed, environment | `domain`, `application` |

- Mineral is used directly in `application` and `presentation`. There is no contract in front of Discord.
- `bin/main.dart` is the only place that names an implementation of `AutharieContract`.
- A slash command goes in `presentation/<feature>/commands`, a button or modal in `components`. Register it in the provider of the feature.
- A reaction to an Autharie event goes in `application/<feature>` and is listed in `autharie_reactions.dart`.
- Buttons come from the `actions` Autharie sends. The bot never decides whether an action is possible.
- Every write made for a person takes an `Actor`.
- `oncall` appears only where Autharie imposes it: routes, event types, `spec-oncall-<n>` test tags.
- No comments in the code.

Check: `dart format --output=none --set-exit-if-changed . && dart analyze --fatal-infos && dart test`
