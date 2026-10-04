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

  test('nextOccurrence rolls over to tomorrow once the time has passed', () {
    final at = nextOccurrence(9 * 60, DateTime(2026, 10, 4, 10));
    expect(at, DateTime(2026, 10, 5, 9));
    final later = nextOccurrence(22 * 60, DateTime(2026, 10, 4, 10));
    expect(later, DateTime(2026, 10, 4, 22));
  });
}
