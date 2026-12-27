import 'package:discord_bot/domain/offered_action.dart';
import 'package:discord_bot/domain/subject.dart';

final class Signal {
  final String id;
  final String kind;
  final Subject subject;
  final String message;
  final DateTime openedAt;
  final DateTime? closedAt;
  final List<OfferedAction> actions;

  const Signal({
    required this.id,
    required this.kind,
    required this.subject,
    required this.message,
    required this.openedAt,
    required this.actions,
    this.closedAt,
  });
}
