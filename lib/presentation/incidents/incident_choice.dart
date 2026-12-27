import 'package:discord_bot/application/autharie_contract.dart';
import 'package:discord_bot/application/incidents/incident_card.dart';
import 'package:discord_bot/application/messages/card.dart';
import 'package:discord_bot/domain/incident.dart';
import 'package:mineral/api.dart';
import 'package:mineral/container.dart';

const longestChoice = 100;
const mostChoices = 25;
const _mostSuggested = 100;

final _identifier = RegExp(r'^[A-Za-z0-9-]+$');
final _number = RegExp(r'^#?(\d+)$');

Option incidentOption() => Option.string(
  name: 'incident',
  description: "Numéro ou titre de l'incident",
  required: true,
  autocomplete: true,
  onAutocomplete: _suggest,
);

Future<List<Choice<String>>> _suggest(AutocompleteContext ctx) async {
  final typed = ctx.value.toLowerCase();
  return [
    for (final incident in await suggestedIncidents(openOnly: false))
      if (titleOf(incident).toLowerCase().contains(typed))
        Choice(clip(titleOf(incident), longestChoice), incident.id),
  ].take(mostChoices).toList();
}

Future<List<Incident>> suggestedIncidents({required bool openOnly}) async {
  try {
    return await ioc
        .resolve<AutharieContract>()
        .incidents(openOnly: openOnly)
        .take(_mostSuggested)
        .toList();
  } on AutharieFailure {
    return const [];
  }
}

Future<IncidentDetail> chosenIncident(String value) async {
  final autharie = ioc.resolve<AutharieContract>();
  final trimmed = value.trim();
  if (_number.firstMatch(trimmed)?.group(1) case final number?) {
    await for (final incident in autharie.incidents(openOnly: false)) {
      if ('${incident.number}' == number) {
        return autharie.incident(incident.id);
      }
    }
  } else if (_identifier.hasMatch(trimmed)) {
    return autharie.incident(trimmed);
  }
  throw Refused('incident « $value » introuvable');
}
