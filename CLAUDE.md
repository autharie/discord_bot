# Autharie Discord bot

Dart, Mineral 5.3.

| Folder | Holds | May import |
| --- | --- | --- |
| `lib/domain` | Autharie's objects | nothing |
| `lib/application` | The ports, and the reactions to **Autharie** events | `domain` |
| `lib/presentation` | What listens to **Discord**: commands, buttons, modals, and the cards it shows | `domain`, `application` |
| `lib/infrastructure` | The adapters: `autharie` (HTTP, event feed), `discord` (messages) | everything |

- An Autharie event goes `infrastructure/autharie` → `application` → port → `infrastructure/discord`.
- A Discord event goes `presentation` → port.
- `bin/main.dart` is the only place that names an adapter.
- A slash command goes in `presentation/<feature>/commands`, a button or modal in `components`. Register it in the provider of the feature. An Autharie event never enters `presentation`.
- Buttons come from the `actions` Autharie sends. The bot never decides whether an action is possible.
- Every write made for a person takes an `Actor`.
- `oncall` appears only where Autharie imposes it: routes, event types, `spec-oncall-<n>` test tags.
- No comments in the code.

Check: `dart format --output=none --set-exit-if-changed . && dart analyze --fatal-infos && dart test`
