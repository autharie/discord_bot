import 'package:discord_bot/presentation/actions/components/action_click.dart';
import 'package:mineral/api.dart';

final class ActionProvider extends Provider {
  ActionProvider(Client client) {
    client
      ..register<GuildActionClick>(GuildActionClick.new)
      ..register<PrivateActionClick>(PrivateActionClick.new)
      ..register<GuildActionSubmit>(GuildActionSubmit.new)
      ..register<PrivateActionSubmit>(PrivateActionSubmit.new);
  }
}
