import 'package:discord_bot/application/autharie_api.dart';

final class People {
  final Map<String, String> _discordIds;

  const People._(this._discordIds);

  static Future<People> read(AutharieApi api) async {
    try {
      return People._({
        for (final person in await api.rotation())
          person.subject: ?person.discordUserId,
      });
    } on Refused {
      return const People._({});
    }
  }

  String nameOf(String subject) => switch (_discordIds[subject]) {
    final id? => '<@$id>',
    null => '`$subject`',
  };
}
