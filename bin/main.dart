import 'package:mineral/api.dart';
import 'package:mineral_cache/providers/memory.dart';

void main() async {
  final client = ClientBuilder().setCache(MemoryProvider.new).build();

  client.events.ready((Bot bot) {
    client.logger.info('${bot.username} is ready! 🚀');
  });

  await client.init();
}
