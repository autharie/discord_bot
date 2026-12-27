import 'package:discord_bot/domain/incident.dart';
import 'package:discord_bot/domain/schedule.dart';
import 'package:discord_bot/domain/signal.dart';

sealed class AutharieEvent {
  final String id;
  final int sequence;

  const AutharieEvent({required this.id, required this.sequence});
}

final class SignalOpened extends AutharieEvent {
  final Signal signal;

  const SignalOpened({
    required super.id,
    required super.sequence,
    required this.signal,
  });
}

final class SignalClosed extends AutharieEvent {
  final Signal signal;

  const SignalClosed({
    required super.id,
    required super.sequence,
    required this.signal,
  });
}

final class IncidentOpened extends AutharieEvent {
  final Incident incident;

  const IncidentOpened({
    required super.id,
    required super.sequence,
    required this.incident,
  });
}

enum IncidentChange {
  taken,
  severityChanged,
  noteAdded,
  signalAttached,
  allSignalsClosed,
  resolved,
}

final class IncidentChanged extends AutharieEvent {
  final IncidentChange change;
  final Incident incident;
  final TimelineEntry entry;

  const IncidentChanged({
    required super.id,
    required super.sequence,
    required this.change,
    required this.incident,
    required this.entry,
  });
}

final class PageSent extends AutharieEvent {
  final Page page;

  const PageSent({
    required super.id,
    required super.sequence,
    required this.page,
  });
}

final class PageAcknowledged extends AutharieEvent {
  final Page page;

  const PageAcknowledged({
    required super.id,
    required super.sequence,
    required this.page,
  });
}

final class ShiftStarted extends AutharieEvent {
  final Handover handover;

  const ShiftStarted({
    required super.id,
    required super.sequence,
    required this.handover,
  });
}

final class SwapRequested extends AutharieEvent {
  final Swap swap;

  const SwapRequested({
    required super.id,
    required super.sequence,
    required this.swap,
  });
}

final class UnreadableEvent extends AutharieEvent {
  final String type;
  final Object cause;

  const UnreadableEvent({
    required super.id,
    required super.sequence,
    required this.type,
    required this.cause,
  });
}
