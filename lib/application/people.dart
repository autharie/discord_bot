import 'package:discord_bot/application/autharie_contract.dart';

final class People {
  final Map<String, String> _discordIds;

  const People._(this._discordIds);

  static Future<People> read(AutharieContract autharie) async {
    try {
      return People._({
        for (final person in await autharie.rotation())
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
