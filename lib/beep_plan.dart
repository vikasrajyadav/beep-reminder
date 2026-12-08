// Works out when to beep. ios/Runner/BeepScheduler.swift follows the same rules.
import 'beep_settings.dart';

enum BeepRepeat { daily, weekly, none }

class Beep {
  const Beep(this.id, this.at);

  final int id;

  /// The next time this beep fires.
  final DateTime at;
}

class BeepPlan {
  const BeepPlan(this.repeat, this.beeps);

  /// [BeepRepeat.none] means the beeps run out and must be scheduled again.
  final BeepRepeat repeat;

  /// Sorted by time.
  final List<Beep> beeps;
}

/// Phones only hold [limit] pending notifications, so use repeating ones when
/// the whole schedule fits, and otherwise the next [limit] one-off beeps.
BeepPlan buildPlan(BeepSettings s, DateTime now, {required int limit}) {
  final active = s.activeHoursEnabled;
  final start = active ? s.startMinute : 0;
  final length = active ? (s.endMinute - s.startMinute) % 1440 : 0;
  // The end time is included. Equal start and end means all 24 hours.
  final last = length == 0 ? 1439 : length;
  final offsets = [for (var m = 0; m <= last; m += s.intervalMinutes) m];
  final days = active ? s.days : allDays;
  if (days.isEmpty) return const BeepPlan(BeepRepeat.none, []);

  final everyDay = days.length == 7;
  final count = everyDay ? offsets.length : offsets.length * days.length;
  if (count <= limit) {
    final beeps = <Beep>[];
    for (final day in everyDay ? const {0} : days) {
      for (final offset in offsets) {
        final total = start + offset;
        final minute = total % 1440;
        // 0 means every day. Windows crossing midnight spill into the next day.
        final weekday = day == 0 ? 0 : (day - 1 + total ~/ 1440) % 7 + 1;
        beeps.add(Beep(weekday * 1440 + minute, _next(now, weekday, minute)));
      }
    }
    beeps.sort((a, b) => a.at.compareTo(b.at));
    return BeepPlan(everyDay ? BeepRepeat.daily : BeepRepeat.weekly, beeps);
  }

  final beeps = <Beep>[];
  // Start at yesterday to catch a window that runs past midnight.
  for (var add = -1; beeps.length < limit; add++) {
    final day = DateTime(now.year, now.month, now.day + add);
    if (!days.contains(day.weekday)) continue;
    for (final offset in offsets) {
      final at = DateTime(day.year, day.month, day.day, 0, start + offset);
      if (!at.isAfter(now)) continue;
      beeps.add(Beep(at.millisecondsSinceEpoch ~/ 60000, at));
      if (beeps.length == limit) break;
    }
  }
  return BeepPlan(BeepRepeat.none, beeps);
}

DateTime _next(DateTime now, int weekday, int minute) {
  var add = 0;
  while (true) {
    final at = DateTime(now.year, now.month, now.day + add, 0, minute);
    if (at.isAfter(now) && (weekday == 0 || at.weekday == weekday)) return at;
    add++;
  }
}
