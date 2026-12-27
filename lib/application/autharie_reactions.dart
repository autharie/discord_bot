import 'package:discord_bot/application/incidents/incident_reactions.dart';
import 'package:discord_bot/application/signals/signal_reactions.dart';
import 'package:discord_bot/domain/autharie_event.dart';

final class AutharieReactions {
  final SignalReactions _signals;
  final IncidentReactions _incidents;

  AutharieReactions(this._signals, this._incidents);

  Future<void> react(AutharieEvent event) async => switch (event) {
    SignalOpened() => await _signals.opened(event),
    SignalClosed() => await _signals.closed(event),
    IncidentOpened() => await _incidents.opened(event),
    IncidentChanged() => await _incidents.changed(event),
    PageSent() ||
    PageAcknowledged() ||
    ShiftStarted() ||
    SwapRequested() ||
    UnreadableEvent() => null,
  };
}
