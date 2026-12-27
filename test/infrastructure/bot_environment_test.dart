import 'dart:io';

import 'package:discord_bot/infrastructure/bot_environment.dart';
import 'package:env_guard/env_guard.dart';
import 'package:test/test.dart';

void main() {
  test('the example file satisfies the schema', () {
    final example = env.parse(File('.env.example').readAsStringSync());

    expect(
      () => env.validate(BotEnvironment().schema, example),
      returnsNormally,
    );
  });

  test('a missing variable is refused', () {
    final example = env.parse(File('.env.example').readAsStringSync())
      ..remove('AUTHARIE_API_URL');

    expect(
      () => env.validate(BotEnvironment().schema, example),
      throwsA(anything),
    );
  });
}
