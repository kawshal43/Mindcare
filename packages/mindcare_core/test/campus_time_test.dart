import 'package:mindcare_core/mindcare_core.dart';
import 'package:test/test.dart';

void main() {
  test('a campus morning is stored as the correct UTC instant', () {
    final instant = campusTimeToUtc(DateTime(2026, 12, 8), hour: 9, minute: 0);
    expect(instant, DateTime.utc(2026, 12, 8, 3, 30));
  });

  test('campus midnight crosses the previous UTC date', () {
    final instant = campusTimeToUtc(DateTime(2026, 12, 8), hour: 0, minute: 0);
    expect(instant, DateTime.utc(2026, 12, 7, 18, 30));
    final clock = toCampusTime(instant);
    expect(clock.day, 8);
    expect(clock.hour, 0);
  });

  test('invalid clock values cannot roll into another booking date', () {
    expect(() => campusTimeToUtc(DateTime(2026, 12, 8), hour: 24, minute: 0),
        throwsArgumentError);
    expect(() => campusTimeToUtc(DateTime(2026, 12, 8), hour: 9, minute: -1),
        throwsArgumentError);
  });
}
