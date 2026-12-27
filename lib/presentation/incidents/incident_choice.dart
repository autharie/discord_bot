import 'package:discord_bot/application/autharie_api.dart';
import 'package:discord_bot/domain/incident.dart';
import 'package:discord_bot/presentation/discord/card.dart';
import 'package:discord_bot/presentation/incidents/incident_card.dart';
import 'package:mineral/api.dart';
import 'package:mineral/container.dart';

const longestChoice = 100;
const mostChoices = 25;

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
    return await ioc.resolve<AutharieApi>().incidents(openOnly: openOnly);
  } on AutharieFailure {
    return const [];
  }
}

Future<IncidentDetail> chosenIncident(String value) async {
  final api = ioc.resolve<AutharieApi>();
  final trimmed = value.trim();
  if (_number.firstMatch(trimmed)?.group(1) case final number?) {
    for (final incident in await api.incidents(openOnly: false)) {
      if ('${incident.number}' == number) {
        return api.incident(incident.id);
      }
    }
  } else if (_identifier.hasMatch(trimmed)) {
    return api.incident(trimmed);
  }
  throw Refused('incident « $value » introuvable');
}
