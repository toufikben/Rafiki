import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/wellbeing/habits_store.dart';

void main() {
  late Directory dir;
  late DateTime now;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('rafiq_habits_');
    now = DateTime(2026, 10, 4, 10);
  });

  tearDown(() async {
    if (await dir.exists()) await dir.delete(recursive: true);
  });

  HabitsStore store() => HabitsStore(
        fileProvider: () async => File('${dir.path}/habits.json'),
        clock: () => now,
      );

  test('water counts per day and resets the next morning', () async {
    final s = store();
    await s.drinkWater();
    await s.drinkWater();
    expect(s.waterToday, 2);
    now = now.add(const Duration(days: 1));
    expect(s.waterToday, 0);
    await s.drinkWater();
    expect(s.waterToday, 1);
  });

  test('one mood per day, the latest wins, and it survives a reload', () async {
    final s = store();
    await s.logMood(1);
    await s.logMood(4);
    expect(s.moodToday, 4);
    expect(s.moods.length, 1);

    final reloaded = store();
    await reloaded.load();
    expect(reloaded.moodToday, 4);
  });

  test('the week view is seven days, oldest first, with gaps', () async {
    final s = store();
    now = DateTime(2026, 10, 1, 9);
    await s.logMood(0);
    now = DateTime(2026, 10, 4, 9);
    await s.logMood(3);
    final week = s.moodWeek();
    expect(week.length, 7);
    expect(week.last, 3);
    expect(week[3], 0);
    expect(week[4], isNull);
  });

  test('clear forgets everything', () async {
    final s = store();
    await s.drinkWater();
    await s.logMood(2);
    await s.completeFocus();
    await s.clear();
    expect(s.waterToday, 0);
    expect(s.moods, isEmpty);
    expect(s.focusSessions, 0);
    expect(File('${dir.path}/habits.json').existsSync(), isFalse);
  });

  group('walks from the step counter', () {
    test('the first reading of a day is only a baseline', () async {
      final s = store();
      expect(await s.recordStepCounter(50000), 0);
      expect(s.stepsToday, 0);
    });

    test('every 1000 steps earns one walk, once', () async {
      final s = store();
      await s.recordStepCounter(10000);
      expect(await s.recordStepCounter(10600), 0);
      expect(await s.recordStepCounter(11050), 1);
      expect(await s.recordStepCounter(11100), 0, reason: 'already credited');
      expect(await s.recordStepCounter(13200), 2);
      expect(s.stepsToday, 3200);
      expect(s.walksToday, 3);
    });

    test('a reboot mid-day keeps the steps already counted', () async {
      final s = store();
      await s.recordStepCounter(20000);
      await s.recordStepCounter(20800);
      // Phone restarted: the counter starts again from zero.
      expect(await s.recordStepCounter(400), 1);
      expect(s.stepsToday, 1200);
    });

    test('walks are capped per day and reset tomorrow', () async {
      final s = store();
      await s.recordStepCounter(0);
      expect(await s.recordStepCounter(25000), HabitsStore.maxWalksPerDay);
      expect(await s.recordStepCounter(40000), 0);
      now = now.add(const Duration(days: 1));
      expect(s.stepsToday, 0);
      expect(await s.recordStepCounter(40500), 0, reason: 'new baseline');
      expect(await s.recordStepCounter(41600), 1);
    });
  });

  test('nextOccurrence rolls over to tomorrow once the time has passed', () {
    final at = nextOccurrence(9 * 60, DateTime(2026, 10, 4, 10));
    expect(at, DateTime(2026, 10, 5, 9));
    final later = nextOccurrence(22 * 60, DateTime(2026, 10, 4, 10));
    expect(later, DateTime(2026, 10, 4, 22));
  });
}
