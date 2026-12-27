import 'package:timezone/data/latest_10y.dart';
import 'package:timezone/timezone.dart';

final _format = RegExp(r'^(\d{4})-(\d{2})-(\d{2}) (\d{2}):(\d{2})$');

final Location _paris = () {
  initializeTimeZones();
  return getLocation('Europe/Paris');
}();

DateTime? parisTime(String text) {
  final match = _format.firstMatch(text.trim());
  if (match == null) {
    return null;
  }
  final [year, month, day, hour, minute] = [
    for (var group = 1; group <= 5; group++) int.parse(match.group(group)!),
  ];
  final date = TZDateTime(_paris, year, month, day, hour, minute);
  final exists =
      date.month == month &&
      date.day == day &&
      date.hour == hour &&
      date.minute == minute;
  return exists
      ? DateTime.fromMillisecondsSinceEpoch(
          date.millisecondsSinceEpoch,
          isUtc: true,
        )
      : null;
}

String parisDay(DateTime date) {
  final local = TZDateTime.from(date, _paris);
  String two(int number) => number.toString().padLeft(2, '0');
  return '${two(local.day)}/${two(local.month)}/${local.year} '
      '${two(local.hour)}:${two(local.minute)}';
}
