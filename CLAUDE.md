# Autharie Discord bot

Dart, Mineral 5.3.

| Folder | Holds | May import |
| --- | --- | --- |
| `lib/domain` | Autharie's objects | nothing |
| `lib/application` | `AutharieApi`, the only port, and the event feed | `domain` |
| `lib/infrastructure` | HTTP client, JSON, environment | `domain`, `application` |
| `lib/presentation` | What Discord shows, one folder and one provider per feature | `domain`, `application` |

- `bin/main.dart` is the only place that names an adapter.
- A slash command goes in `<feature>/commands`, a button or modal in `components`, an Autharie event handler in `events`. Register it in the provider of the feature.
- Buttons come from the `actions` Autharie sends. The bot never decides whether an action is possible.
- Every write made for a person takes an `Actor`.
- `oncall` appears only where Autharie imposes it: routes, event types, `spec-oncall-<n>` test tags.
- No comments in the code.

Check: `dart format --output=none --set-exit-if-changed . && dart analyze --fatal-infos && dart test`
