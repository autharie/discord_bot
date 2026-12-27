import 'package:discord_bot/domain/incident.dart';
import 'package:discord_bot/domain/offered_action.dart';
import 'package:discord_bot/domain/signal.dart';

enum OnCallRole { primary, secondary }

final class Person {
  final String subject;
  final String? discordUserId;

  const Person({required this.subject, this.discordUserId});
}

final class OnCallNow {
  final Person primary;
  final Person? secondary;
  final DateTime shiftEndsAt;

  const OnCallNow({
    required this.primary,
    required this.shiftEndsAt,
    this.secondary,
  });
}

final class Shift {
  final OnCallRole role;
  final Person person;
  final DateTime startsAt;
  final DateTime endsAt;

  const Shift({
    required this.role,
    required this.person,
    required this.startsAt,
    required this.endsAt,
  });
}

final class Handover {
  final OnCallNow now;
  final OnCallNow? previous;
  final List<Incident> openIncidents;
  final List<Signal> openSignals;
  final List<Incident> quietIncidents;
  final List<Incident> postmortemsDue;

  const Handover({
    required this.now,
    required this.openIncidents,
    required this.openSignals,
    required this.quietIncidents,
    required this.postmortemsDue,
    this.previous,
  });
}

sealed class PageReason {
  const PageReason();
}

final class IncidentReason extends PageReason {
  final Incident incident;

  const IncidentReason(this.incident);
}

final class SignalReason extends PageReason {
  final Signal signal;

  const SignalReason(this.signal);
}

final class Page {
  final String id;
  final int level;
  final PageReason reason;
  final List<Person> targets;
  final bool escalate;
  final List<OfferedAction> actions;

  const Page({
    required this.id,
    required this.level,
    required this.reason,
    required this.targets,
    required this.escalate,
    required this.actions,
  });
}

final class Swap {
  final String id;
  final OnCallRole role;
  final DateTime shiftStartsAt;
  final DateTime shiftEndsAt;
  final Person requester;
  final Person target;
  final List<OfferedAction> actions;

  const Swap({
    required this.id,
    required this.role,
    required this.shiftStartsAt,
    required this.shiftEndsAt,
    required this.requester,
    required this.target,
    required this.actions,
  });
}

final class Replacement {
  final OnCallRole role;
  final String discordUserId;
  final DateTime startsAt;
  final DateTime endsAt;

  const Replacement({
    required this.role,
    required this.discordUserId,
    required this.startsAt,
    required this.endsAt,
  });
}

final class SwapRequest {
  final OnCallRole role;
  final DateTime shiftStartsAt;
  final String targetDiscordUserId;

  const SwapRequest({
    required this.role,
    required this.shiftStartsAt,
    required this.targetDiscordUserId,
  });
}

final class AccountLink {
  final Uri url;
  final DateTime expiresAt;

  const AccountLink({required this.url, required this.expiresAt});
}
