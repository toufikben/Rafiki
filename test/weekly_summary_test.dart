import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/features/wellbeing/weekly_summary.dart';
import 'package:rafiq/wellbeing/habits_store.dart';

/// `AT-15`: a plain weekly summary with no advice and no score.
///
/// The arithmetic is the part that can be wrong. A summary that drops a day,
/// counts one twice, or reports "no entry" as "low mood" would be believed —
/// and believed by a parent who is about to show it to a clinician.
void main() {
  final now = DateTime(2026, 11, 27, 15, 30);

  WeeklySummary build({
    List<MoodEntry> moods = const [],
    List<GratitudeEntry> gratitude = const [],
    List<DateTime> breathing = const [],
    List<DateTime> focus = const [],
  }) =>
      buildWeeklySummary(
        now: now,
        moods: moods,
        gratitude: gratitude,
        breathingDays: breathing,
        focusDays: focus,
      );

  group('the window is seven calendar days ending today', () {
    test('it covers today and the six before it', () {
      final s = build();
      expect(s.days, hasLength(7));
      expect(s.from, DateTime(2026, 11, 21));
      expect(s.to, DateTime(2026, 11, 27));
      expect(s.days.last.date, DateTime(2026, 11, 27));
    });

    test('the boundary is midnight, not the hour it was asked at', () {
      // A day is a calendar day. A window of 168 hours ending at 15:30 would
      // put yesterday evening's entry in today's column.
      final s = build(moods: [MoodEntry(DateTime(2026, 11, 27, 0, 5), 3)]);
      expect(s.days.last.mood, 3);
    });

    test('an entry eight days old is outside the window', () {
      final s = build(moods: [MoodEntry(DateTime(2026, 11, 20), 1)]);
      expect(s.moodsRecorded, 0);
      expect(s.isEmpty, isTrue);
    });
  });

  group('a day with no entry is not a low day', () {
    test('no mood recorded reads as null, not zero', () {
      // Reporting a missing entry as the lowest mood would turn a week of not
      // opening the app into a week of despair on the parent's screen.
      final s = build();
      expect(s.days.every((d) => d.mood == null), isTrue);
      expect(s.days.every((d) => d.mood != 0), isTrue);
    });

    test('the average of no entries is null, not zero', () {
      final s = build();
      expect(s.averageMood, isNull);
    });

    test('an empty week says it is empty', () {
      expect(build().isEmpty, isTrue);
    });
  });

  group('the arithmetic', () {
    test('a mood lands on the right day', () {
      final s = build(moods: [
        MoodEntry(DateTime(2026, 11, 25, 9), 4),
        MoodEntry(DateTime(2026, 11, 27, 9), 1),
      ]);
      expect(s.days[4].mood, 4);
      expect(s.days[6].mood, 1);
      expect(s.moodsRecorded, 2);
    });

    test('the average counts only days with a mood', () {
      // The mistake this catches: dividing by seven. Two entries of 4 and 2 is
      // an average of 3, not of 0.86.
      final s = build(moods: [
        MoodEntry(DateTime(2026, 11, 26), 4),
        MoodEntry(DateTime(2026, 11, 27), 2),
      ]);
      expect(s.averageMood, closeTo(3.0, 0.001));
    });

    test('the same day recorded twice counts once', () {
      // `logMood` replaces the entry for a day, so a duplicate in the list is a
      // corrupt file rather than a real second mood. Counting it twice would
      // silently weight that day.
      final s = build(moods: [
        MoodEntry(DateTime(2026, 11, 27, 8), 1),
        MoodEntry(DateTime(2026, 11, 27, 20), 4),
      ]);
      expect(s.moodsRecorded, 1);
    });

    test('calm tools are counted per day and per tool', () {
      final s = build(
        breathing: [
          DateTime(2026, 11, 26, 10),
          DateTime(2026, 11, 26, 22),
          DateTime(2026, 11, 27, 8),
        ],
        focus: [DateTime(2026, 11, 27, 9)],
      );
      expect(s.toolCounts['breathing'], 3);
      expect(s.toolCounts['focus'], 1);
      expect(s.days[5].calmTools, hasLength(2));
      expect(s.days[6].calmTools, hasLength(2));
    });

    test('gratitude is summed across the week', () {
      final s = build(gratitude: [
        GratitudeEntry(DateTime(2026, 11, 25), 'a'),
        GratitudeEntry(DateTime(2026, 11, 25), 'b'),
        GratitudeEntry(DateTime(2026, 11, 27), 'c'),
      ]);
      expect(s.gratitudeTotal, 3);
      expect(s.days[4].gratitude, 2);
    });

    test('days recorded counts a day with any entry', () {
      final s = build(
        moods: [MoodEntry(DateTime(2026, 11, 27), 3)],
        focus: [DateTime(2026, 11, 25)],
      );
      expect(s.daysRecorded, 2);
    });
  });

  group('nothing here advises, scores or diagnoses', () {
    final source =
        File('lib/features/wellbeing/weekly_summary.dart').readAsStringSync();

    /// The file with comment lines removed.
    final code = source
        .split('\n')
        .where((l) => !l.trimLeft().startsWith('//'))
        .join('\n')
        .toLowerCase();

    test('no advice vocabulary in the code', () {
      for (final banned in [
        'should',
        'consider',
        'recommend',
        'suggest',
        'try to',
        'improve',
        'worse',
        'better than',
      ]) {
        expect(code.contains(banned), isFalse,
            reason: 'weekly_summary.dart says "$banned" outside a comment');
      }
    });

    test('no diagnosis vocabulary in the code', () {
      for (final banned in [
        'anxious',
        'depress',
        'dysregulat',
        'disorder',
        'symptom',
        'diagnos',
      ]) {
        expect(code.contains(banned), isFalse,
            reason: 'weekly_summary.dart says "$banned" outside a comment');
      }
    });

    test('no score vocabulary in the code', () {
      for (final banned in ['streak', 'score', 'points', 'out of', 'percent']) {
        expect(code.contains(banned), isFalse,
            reason: 'weekly_summary.dart says "$banned" outside a comment');
      }
    });

    test('the mood words are the plainest available', () {
      // "Low" and "great" describe a number the parent chose. "Depressed" and
      // "stable" would describe a child the app has never met.
      expect(moodWord(0), 'low');
      expect(moodWord(2), 'okay');
      expect(moodWord(4), 'great');
      expect(moodWord(null), isNull);
    });
  });
}
