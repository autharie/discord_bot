import 'package:discord_bot/domain/schedule.dart';

String nameOfPerson(Person person) => switch (person.discordUserId) {
  final id? => '<@$id>',
  null => '`${person.subject}`',
};

String nameOfRole(OnCallRole role) => switch (role) {
  OnCallRole.primary => 'Principal',
  OnCallRole.secondary => 'Secondaire',
};
