import 'package:beep_reminder/beep_plan.dart';
import 'package:beep_reminder/beep_settings.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Tuesday 8 December 2026, 10:07.
  final now = DateTime(2026, 12, 8, 10, 7);

  test('every day within the limit repeats daily, end time included', () {
    final plan = buildPlan(const BeepSettings(), now, limit: 64);

    expect(plan.repeat, BeepRepeat.daily);
    expect(plan.beeps.length, 37); // 09:00 to 18:00 every 15 minutes
    expect(plan.beeps.first.at, DateTime(2026, 12, 8, 10, 15));
    expect(plan.beeps.last.at, DateTime(2026, 12, 9, 10));
  });

  test('chosen weekdays repeat weekly when they fit', () {
    const settings = BeepSettings(intervalMinutes: 60, days: {1, 3});
    final plan = buildPlan(settings, now, limit: 64);

    expect(plan.repeat, BeepRepeat.weekly);
    expect(plan.beeps.length, 20);
    expect(plan.beeps.first.at, DateTime(2026, 12, 9, 9)); // Wednesday
    expect(plan.beeps.map((b) => b.id).toSet().length, 20);
  });

  test('too many beeps fall back to the next ones, up to the limit', () {
    const settings = BeepSettings(days: {1, 2, 3, 4, 5});
    final plan = buildPlan(settings, now, limit: 64);

    expect(plan.repeat, BeepRepeat.none);
    expect(plan.beeps.length, 64);
    expect(plan.beeps.first.at, DateTime(2026, 12, 8, 10, 15));
    expect(plan.beeps.map((b) => b.id).toSet().length, 64);
    expect(plan.beeps.every((b) => b.at.hour >= 9 && b.at.hour <= 18), isTrue);
  });

  test('without active hours it beeps around the clock', () {
    const settings = BeepSettings(
      activeHoursEnabled: false,
      intervalMinutes: 30,
      days: {},
    );
    final plan = buildPlan(settings, now, limit: 64);

    expect(plan.repeat, BeepRepeat.daily);
    expect(plan.beeps.length, 48);
    expect(plan.beeps.first.at, DateTime(2026, 12, 8, 10, 30));
  });

  test('a window past midnight belongs to the day it starts', () {
    const settings = BeepSettings(
      startMinute: 22 * 60,
      endMinute: 2 * 60,
      intervalMinutes: 120,
      days: {1}, // Monday night into Tuesday
    );
    final plan = buildPlan(settings, now, limit: 64);

    expect(plan.beeps.map((b) => b.at), [
      DateTime(2026, 12, 14, 22),
      DateTime(2026, 12, 15, 0),
      DateTime(2026, 12, 15, 2),
    ]);
  });

  test('no days means no beeps', () {
    final plan = buildPlan(const BeepSettings(days: {}), now, limit: 64);

    expect(plan.beeps, isEmpty);
  });

  test('settings survive a round trip', () {
    const settings = BeepSettings(
      enabled: true,
      intervalMinutes: 7,
      days: {2, 5},
      sound: BeepSound.chime,
      updatedAt: 1796700000000,
    );

    expect(BeepSettings.fromMap(settings.toMap()).toMap(), settings.toMap());
  });
}
