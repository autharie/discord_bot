import 'package:discord_bot/domain/actor.dart';
import 'package:discord_bot/domain/autharie_event.dart';
import 'package:discord_bot/domain/incident.dart';
import 'package:discord_bot/domain/offered_action.dart';
import 'package:discord_bot/domain/schedule.dart';
import 'package:discord_bot/domain/signal.dart';

sealed class AutharieFailure implements Exception {
  const AutharieFailure();
}

final class NotLinked extends AutharieFailure {
  const NotLinked();

  @override
  String toString() => 'NotLinked';
}

final class Refused extends AutharieFailure {
  final String message;

  const Refused(this.message);

  @override
  String toString() => 'Refused: $message';
}

final class Unavailable extends AutharieFailure {
  final String message;

  const Unavailable(this.message);

  @override
  String toString() => 'Unavailable: $message';
}

abstract interface class AutharieContract {
  Future<int> cursor();

  Future<List<AutharieEvent>> events({required int after});

  Future<void> confirm(int sequence);

  Future<List<Incident>> incidents({required bool openOnly});

  Future<IncidentDetail> incident(String id);

  Future<Signal> signal(String id);

  Future<PostmortemDraft> postmortem(String incidentId);

  Future<OnCallNow> onCallNow();

  Future<List<Shift>> schedule({required DateTime from, required DateTime to});

  Future<List<Person>> rotation();

  Future<void> linkIncident(String incidentId, DiscordLink link);

  Future<AccountLink> startAccountLink(Actor actor);

  Future<void> removeAccountLink(Actor actor);

  Future<void> perform(
    Actor actor,
    ActionCall call, [
    Map<String, Object?> values,
  ]);

  Future<Incident> openIncident(Actor actor, NewIncident incident);

  Future<void> addNote(
    Actor actor,
    String incidentId,
    String text, {
    required NoteSource source,
  });

  Future<void> publishPostmortem(Actor actor, String incidentId, Uri url);

  Future<void> replace(Actor actor, Replacement replacement);

  Future<void> requestSwap(Actor actor, SwapRequest request);
}
