import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/ai/chat_memory.dart';
import 'package:rafiq/ai/weekly_memory.dart';

void main() {
  final now = DateTime(2026, 11, 29, 14, 30);

  group('buildWeeklyMemory', () {
    test('an empty store produces an empty week with no prose', () {
      final week = buildWeeklyMemory(const [], now: now);
      expect(week.isEmpty, isTrue);
      expect(week.totalFacts, 0);
      expect(week.lines, isEmpty);
      expect(week.toPromptText(), '');
    });

    test('the window is the seven calendar days ending today', () {
      final week = buildWeeklyMemory(const [], now: now);
      expect(week.from, DateTime(2026, 11, 23));
      expect(week.to, DateTime(2026, 11, 30));
    });

    test('a fact inside the window is grouped by kind', () {
      final facts = [
        MemoryFact(kind: 'name', value: 'Toufik', at: DateTime(2026, 11, 24)),
        MemoryFact(
            kind: 'likes', value: 'football', at: DateTime(2026, 11, 25)),
      ];
      final week = buildWeeklyMemory(facts, now: now);
      expect(week.totalFacts, 2);
      expect(week.lines, ['name: Toufik', 'likes: football']);
    });

    test('distinct values of one kind are both kept', () {
      final facts = [
        MemoryFact(
            kind: 'likes', value: 'football', at: DateTime(2026, 11, 24)),
        MemoryFact(kind: 'likes', value: 'chess', at: DateTime(2026, 11, 27)),
      ];
      final week = buildWeeklyMemory(facts, now: now);
      expect(week.lines, ['likes: football, chess']);
    });

    test('a repeated value is not repeated in the paragraph', () {
      final facts = [
        MemoryFact(
            kind: 'likes', value: 'football', at: DateTime(2026, 11, 24)),
        MemoryFact(
            kind: 'likes', value: 'football', at: DateTime(2026, 11, 27)),
      ];
      final week = buildWeeklyMemory(facts, now: now);
      expect(week.lines, ['likes: football']);
      // But the fact count is honest about how many records were there.
      expect(week.totalFacts, 2);
    });

    test('a fact from last week is excluded', () {
      final facts = [
        MemoryFact(kind: 'name', value: 'Toufik', at: DateTime(2026, 11, 22)),
        MemoryFact(
            kind: 'likes', value: 'football', at: DateTime(2026, 11, 23)),
      ];
      final week = buildWeeklyMemory(facts, now: now);
      expect(week.totalFacts, 1);
      expect(week.lines, ['likes: football']);
    });

    test('a fact dated tomorrow is excluded', () {
      final facts = [
        MemoryFact(kind: 'event', value: 'exam', at: DateTime(2026, 11, 30, 8)),
      ];
      expect(buildWeeklyMemory(facts, now: now).isEmpty, isTrue);
    });

    test('a fact written late tonight is still part of today', () {
      final facts = [
        MemoryFact(
            kind: 'event', value: 'exam', at: DateTime(2026, 11, 29, 23, 59)),
      ];
      expect(buildWeeklyMemory(facts, now: now).lines, ['event: exam']);
    });

    test('the prompt text says what the pet learned, in both languages', () {
      final facts = [
        MemoryFact(
            kind: 'likes', value: 'football', at: DateTime(2026, 11, 25)),
      ];
      final week = buildWeeklyMemory(facts, now: now);
      expect(week.toPromptText(), 'This week you learned: likes: football.');
      expect(week.toPromptText(english: false),
          'هذا الأسبوع تعلمت: likes: football.');
    });

    test('the paragraph never invents a value that is not in the store', () {
      // Guard against a future "model-written" version: every word of a value
      // must come from the fact itself.
      final facts = [
        MemoryFact(
            kind: 'event',
            value: 'exam on Tuesday',
            at: DateTime(2026, 11, 26)),
      ];
      final text = buildWeeklyMemory(facts, now: now).toPromptText();
      expect(text, contains('exam on Tuesday'));
      expect(text, isNot(contains('scary')));
      expect(text, isNot(contains('important')));
    });

    test('the week is stable for a fixed now', () {
      final facts = [
        MemoryFact(
            kind: 'likes', value: 'football', at: DateTime(2026, 11, 25)),
      ];
      final a = buildWeeklyMemory(facts, now: now);
      final b = buildWeeklyMemory(facts, now: now);
      expect(a.lines, b.lines);
      expect(a.from, b.from);
    });
  });
}
