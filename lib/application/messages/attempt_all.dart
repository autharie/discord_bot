import 'package:discord_bot/application/autharie_contract.dart';
import 'package:discord_bot/application/messages/discord_messages.dart';

Future<void> attemptAll(Iterable<Future<void> Function()> steps) async {
  (Object, StackTrace)? failure;
  for (final step in steps) {
    try {
      await step();
    } on Object catch (error, trace) {
      if (failure == null || _deservesRetry(error)) {
        failure = (error, trace);
      }
    }
  }
  if (failure case (final error, final trace)) {
    Error.throwWithStackTrace(error, trace);
  }
}

bool _deservesRetry(Object error) =>
    error is Unavailable || isTemporaryDiscordFailure(error);
