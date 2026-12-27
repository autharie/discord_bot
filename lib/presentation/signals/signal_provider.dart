import 'package:discord_bot/application/autharie_feed.dart';
import 'package:discord_bot/domain/autharie_event.dart';
import 'package:discord_bot/presentation/signals/events/signal_closed.dart';
import 'package:discord_bot/presentation/signals/events/signal_opened.dart';
import 'package:mineral/api.dart';
import 'package:mineral/container.dart';

final class SignalProvider extends Provider {
  SignalProvider(Client _) {
    ioc.resolve<AutharieFeed>()
      ..register<SignalOpened>(OnSignalOpened.new)
      ..register<SignalClosed>(OnSignalClosed.new);
  }
}
