import 'package:discord_bot/presentation/astreinte/paris_time.dart';
import 'package:test/test.dart';

void main() {
  test('reads winter and summer time', () {
    expect(parisTime('2026-12-28 10:00'), DateTime.utc(2026, 12, 28, 9));
    expect(parisTime(' 2026-07-06 10:00 '), DateTime.utc(2026, 7, 6, 8));
  });

  for (final text in [
    'demain',
    '2026-02-31 10:00',
    '2026-12-28',
    '2026-12-28 25:00',
    '2026-03-29 02:30',
  ]) {
    test('refuses $text', () => expect(parisTime(text), isNull));
  }
}
