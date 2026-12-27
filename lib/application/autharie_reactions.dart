import 'package:discord_bot/application/incidents/incident_reactions.dart';
import 'package:discord_bot/application/pages/page_reactions.dart';
import 'package:discord_bot/application/shifts/shift_reactions.dart';
import 'package:discord_bot/application/signals/signal_reactions.dart';
import 'package:discord_bot/domain/autharie_event.dart';

final class AutharieReactions {
  final SignalReactions _signals;
  final IncidentReactions _incidents;
  final PageReactions _pages;
  final ShiftReactions _shifts;

  AutharieReactions(this._signals, this._incidents, this._pages, this._shifts);

  Future<void> react(AutharieEvent event) async => switch (event) {
    SignalOpened() => await _signals.opened(event),
    SignalClosed() => await _signals.closed(event),
    IncidentOpened() => await _incidents.opened(event),
    IncidentChanged() => await _incidents.changed(event),
    PageSent() => await _pages.sent(event),
    PageAcknowledged() => await _pages.acknowledged(event),
    ShiftStarted() => await _shifts.started(event),
    SwapRequested() => await _shifts.swapRequested(event),
    UnreadableEvent() => null,
  };
}
