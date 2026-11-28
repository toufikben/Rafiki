/// `AT-15`: a plain weekly summary, on device, with no advice.
///
/// ## What this refuses to be
///
/// - **No advice.** "Your child seemed low on Tuesday, consider..." is a
///   sentence an app has no standing to write. It is also the sentence that,
///   read on a bad day, does harm. The numbers are the product; the parent
///   brings them to someone qualified.
/// - **No score.** Not "7/7 days", not a streak, not a percentage. A week with
///   three calm sessions is not a failing week.
/// - **No diagnosis.** The words "anxious", "dysregulated", "improving" do not
///   appear. What appears is what was recorded: a mood number, a day, a tool.
///
/// ## Why it is a value and not a widget
///
/// The arithmetic is the part that can be wrong — a summary that drops a day, or
/// counts a day twice, or reports "no mood recorded" as a low mood, would be
/// believed. Keeping it here means it can be tested without a screen.
library;

import '../../wellbeing/habits_store.dart';

/// One day in the summary.
class SummaryDay {
  const SummaryDay({
    required this.date,
    required this.mood,
    required this.calmTools,
    required this.gratitude,
  });

  final DateTime date;

  /// 0..4, or null when no mood was recorded that day.
  ///
  /// Null rather than 0. A day with no entry is a day with no entry; reporting
  /// it as the lowest possible mood would turn a week of not opening the app
  /// into a week of despair on the parent's screen.
  final int? mood;

  /// Which calm tools were used, as short names such as `breathing`.
  final List<String> calmTools;

  /// How many good things were written down.
  final int gratitude;

  bool get hasAnything => mood != null || calmTools.isNotEmpty || gratitude > 0;
}

/// A week of entries, oldest first.
class WeeklySummary {
  const WeeklySummary(
      {required this.days, required this.from, required this.to});

  final List<SummaryDay> days;

  /// The window the summary covers, inclusive.
  final DateTime from;
  final DateTime to;

  /// Days with any entry at all.
  int get daysRecorded => days.where((d) => d.hasAnything).length;

  /// Days with a mood entry.
  int get moodsRecorded => days.where((d) => d.mood != null).length;

  /// The mean mood over the days that have one, or null when none do.
  ///
  /// Null rather than zero, for the same reason [SummaryDay.mood] is null: an
  /// average of no entries is not "very low", it is nothing.
  double? get averageMood {
    final values = days.where((d) => d.mood != null).map((d) => d.mood!);
    if (values.isEmpty) return null;
    return values.reduce((a, b) => a + b) / values.length;
  }

  /// How many times each calm tool was used, across the week.
  Map<String, int> get toolCounts {
    final counts = <String, int>{};
    for (final day in days) {
      for (final tool in day.calmTools) {
        counts[tool] = (counts[tool] ?? 0) + 1;
      }
    }
    return counts;
  }

  int get gratitudeTotal => days.fold(0, (sum, d) => sum + d.gratitude);

  bool get isEmpty => daysRecorded == 0;
}

/// Builds the summary for the seven days ending at [now].
///
/// [now] is a parameter rather than `DateTime.now()` so the window can be
/// pinned in a test; a summary whose week depends on when it was asked for is a
/// summary nobody can check.
WeeklySummary buildWeeklySummary({
  required DateTime now,
  required List<MoodEntry> moods,
  required List<GratitudeEntry> gratitude,
  required List<DateTime> breathingDays,
  required List<DateTime> focusDays,
  int days = 7,
}) {
  // Midnight of today, so "a day" means a calendar day rather than 24 hours
  // ending at whatever minute the parent opened the screen.
  final today = DateTime(now.year, now.month, now.day);
  final from = today.subtract(Duration(days: days - 1));

  final moodByDay = <String, int>{};
  for (final m in moods) {
    moodByDay[_key(m.day)] = m.mood;
  }

  final gratitudeByDay = <String, int>{};
  for (final g in gratitude) {
    final k = _key(g.day);
    gratitudeByDay[k] = (gratitudeByDay[k] ?? 0) + 1;
  }

  final toolsByDay = <String, List<String>>{};
  void addTool(DateTime when, String name) {
    final k = _key(when);
    (toolsByDay[k] ??= <String>[]).add(name);
  }

  for (final d in breathingDays) {
    addTool(d, 'breathing');
  }
  for (final d in focusDays) {
    addTool(d, 'focus');
  }

  final out = <SummaryDay>[];
  for (var i = 0; i < days; i++) {
    final date = from.add(Duration(days: i));
    final k = _key(date);
    out.add(
      SummaryDay(
        date: date,
        mood: moodByDay[k],
        calmTools: List.unmodifiable(toolsByDay[k] ?? const <String>[]),
        gratitude: gratitudeByDay[k] ?? 0,
      ),
    );
  }

  return WeeklySummary(days: List.unmodifiable(out), from: from, to: today);
}

String _key(DateTime d) => '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

/// A one-line label for a mood value, or null.
///
/// Deliberately the plainest possible words. "Low" and "great" describe a
/// number the parent chose; "depressed" and "stable" would describe a child the
/// app has never met.
String? moodWord(int? mood) => switch (mood) {
      null => null,
      0 => 'low',
      1 => 'low',
      2 => 'okay',
      3 => 'good',
      4 => 'great',
      _ => null,
    };
