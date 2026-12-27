import 'package:discord_bot/presentation/astreinte/commands/astreinte_command.dart';
import 'package:mineral/api.dart';

final class AstreinteProvider extends Provider {
  AstreinteProvider(Client client) {
    client.register<AstreinteCommand>(AstreinteCommand.new);
  }
}
