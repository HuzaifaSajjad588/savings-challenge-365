/// Calendar-date helpers that ignore time-of-day and DST shifts.
class ChallengeDateUtils {
  ChallengeDateUtils._();

  /// Strips hours, minutes, seconds so comparisons are purely by calendar date.
  static DateTime normalize(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

  /// Exact number of calendar days from [from] to [to].
  /// Uses UTC midnights so Daylight Saving Time transitions never skew the count.
  static int calendarDaysBetween(DateTime from, DateTime to) {
    final startUtc = DateTime.utc(from.year, from.month, from.day);
    final endUtc = DateTime.utc(to.year, to.month, to.day);
    return endUtc.difference(startUtc).inDays;
  }

  /// Returns 1-based challenge day number (Day 1 = startDate).
  static int challengeDayNumber(DateTime startDate, {DateTime? today}) {
    final now = today ?? DateTime.now();
    return calendarDaysBetween(startDate, now) + 1;
  }

  /// Returns true if [date] is strictly after today's calendar date.
  static bool isFutureDate(DateTime date, {DateTime? today}) {
    final now = today ?? DateTime.now();
    return calendarDaysBetween(now, date) > 0;
  }

  /// Computes (currentStreak, bestStreak) in calendar days.
  /// A streak stays alive if the user saved today OR yesterday.
  static ({int current, int best}) calculateStreaks(
    Iterable<DateTime> savedDates, {
    DateTime? today,
  }) {
    final uniqueDays = savedDates.map(normalize).toSet().toList()..sort();
    if (uniqueDays.isEmpty) {
      return (current: 0, best: 0);
    }

    int best = 1;
    int run = 1;
    for (int i = 1; i < uniqueDays.length; i++) {
      final diff = calendarDaysBetween(uniqueDays[i - 1], uniqueDays[i]);
      if (diff == 1) {
        run++;
        if (run > best) best = run;
      } else {
        run = 1;
      }
    }

    final todayNorm = normalize(today ?? DateTime.now());
    final lastSaved = uniqueDays.last;
    final daysSinceLast = calendarDaysBetween(lastSaved, todayNorm);

    int current = 0;
    if (daysSinceLast == 0 || daysSinceLast == 1) {
      current = 1;
      for (int i = uniqueDays.length - 1; i > 0; i--) {
        if (calendarDaysBetween(uniqueDays[i - 1], uniqueDays[i]) == 1) {
          current++;
        } else {
          break;
        }
      }
    }

    return (current: current, best: best);
  }
}
