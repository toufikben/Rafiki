// The settings that outlive the screen: bedtime, the alarm, the Ramadan times,
// and whether walks are on. They live in one small JSON file that the screens
// read back, so a write that does not survive a reload is a setting the person
// turned on and the app forgot.
//
// These started as a probe into an asymmetry in the store: `setAlarm` called
// `load()` first while `setBedtime` and `setRamadanTimes` did not. That is not
// cosmetic. `_save` writes the *whole* object from memory, and `habitsProvider`
// starts the load without awaiting it, so a setter that runs before the load
// finishes writes empty defaults over a file that already held real data.
//
// The probe proved it: set an alarm and two glasses of water, then set the
// bedtime on a fresh store, and the alarm came back null and the water 0. The
// setters now await `load()` like the rest, and the loss test below fails if
// that is ever removed.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/wellbeing/habits_store.dart';

void main() {
  late Directory dir;

  HabitsStore build() => HabitsStore(
        fileProvider: () async => File('${dir.path}/habits.json'),
      );

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('habits_settings');
  });

  tearDown(() async {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  group('settings survive a reload', () {
    test('bedtime round-trips through the file', () async {
      final first = build();
      await first.setBedtime(22 * 60 + 30);

      final second = build();
      await second.load();
      expect(second.bedtimeMinutes, 1350);
    });

    test('a null bedtime is stored as "off", not as a missing key', () async {
      final first = build();
      await first.setBedtime(1260);
      await first.setBedtime(null);

      final second = build();
      await second.load();
      expect(second.bedtimeMinutes, isNull);
    });

    test('the alarm round-trips', () async {
      final first = build();
      await first.setAlarm(7 * 60);
      expect(first.alarmMinutes, 420);

      final second = build();
      await second.load();
      expect(second.alarmMinutes, 420);
    });

    test('the Ramadan pair round-trips together', () async {
      final first = build();
      await first.setRamadanTimes(suhoor: 4 * 60 + 20, iftar: 18 * 60 + 5);

      final second = build();
      await second.load();
      expect(second.suhoorMinutes, 260);
      expect(second.iftarMinutes, 1085);
    });

    test('one of the Ramadan pair can be cleared without the other', () async {
      final first = build();
      await first.setRamadanTimes(suhoor: 260, iftar: 1085);
      // The signature defaults both to null, so passing one clears the other.
      // That is the documented API and this pins it rather than leaving it to
      // be discovered by a person whose iftar reminder vanished.
      await first.setRamadanTimes(suhoor: 260);

      final second = build();
      await second.load();
      expect(second.suhoorMinutes, 260);
      expect(second.iftarMinutes, isNull);
    });

    test('walks on/off survives, because it is a permission the person gave',
        () async {
      final first = build();
      expect(first.stepsEnabled, isFalse, reason: 'off by default');
      await first.setStepsEnabled(true);

      final second = build();
      await second.load();
      expect(second.stepsEnabled, isTrue);
    });
  });

  // The regression group. Each of these failed before the setters awaited
  // `load()`: the in-memory store was still at its defaults, and `_save` wrote
  // the whole object, so the sibling values were replaced with empty ones.
  group('a setting never writes over data it did not load', () {
    test('setting the bedtime on a cold store keeps the alarm', () async {
      final writer = build();
      await writer.setAlarm(420);

      // A second store stands in for a cold start: it has loaded nothing yet.
      final cold = build();
      await cold.setBedtime(1400);

      final reader = build();
      await reader.load();
      expect(reader.bedtimeMinutes, 1400, reason: 'the new setting persisted');
      expect(reader.alarmMinutes, 420,
          reason: 'the alarm the person had already set must survive');
    });

    test('setting the bedtime on a cold store keeps the water count', () async {
      final writer = build();
      await writer.drinkWater();
      await writer.drinkWater();

      final cold = build();
      await cold.setBedtime(1400);

      final reader = build();
      await reader.load();
      expect(reader.waterToday, 2);
    });

    test('setting the bedtime on a cold store keeps the feelings', () async {
      final writer = build();
      await writer.logMood(4);
      await writer.addGratitude('the cat came home');

      final cold = build();
      await cold.setBedtime(1400);

      final reader = build();
      await reader.load();
      expect(reader.moodToday, 4,
          reason: 'a mood is the child saying how '
              'they are; losing it to a bedtime toggle is not recoverable');
      expect(reader.gratitude.length, 1);
    });

    test('setting a Ramadan time on a cold store keeps the alarm and walks',
        () async {
      final writer = build();
      await writer.setAlarm(420);
      await writer.setStepsEnabled(true);

      final cold = build();
      await cold.setRamadanTimes(suhoor: 260, iftar: 1085);

      final reader = build();
      await reader.load();
      expect(reader.suhoorMinutes, 260);
      expect(reader.alarmMinutes, 420);
      expect(reader.stepsEnabled, isTrue,
          reason: 'walks are a permission the person granted; a Ramadan '
              'time must not silently revoke it');
    });

    test('toggling walks on a cold store keeps the alarm', () async {
      final writer = build();
      await writer.setAlarm(420);

      final cold = build();
      await cold.setStepsEnabled(true);

      final reader = build();
      await reader.load();
      expect(reader.alarmMinutes, 420);
      expect(reader.stepsEnabled, isTrue);
    });
  });

  group('delete all data removes everything, not just the numbers', () {
    test('coming back from a clear starts from zero', () async {
      final store = build();
      await store.setAlarm(420);
      await store.setBedtime(1400);
      await store.drinkWater();
      await store.logMood(2);
      await store.addGratitude('a good day');
      await store.completeBreathing();
      await store.completeFocus();

      await store.clear();

      // In memory: the weekly summary reads these lists, not the counters, so a
      // clear that emptied only the counters left the summary claiming a week
      // of calm sessions that the person had just deleted.
      expect(store.breathingDays, isEmpty,
          reason: 'the weekly summary would still show this session');
      expect(store.focusDays, isEmpty);
      expect(store.breathingSessions, 0);
      expect(store.focusSessions, 0);
      expect(store.alarmMinutes, isNull);
      expect(store.bedtimeMinutes, isNull);
      expect(store.waterToday, 0);
      expect(store.moodToday, isNull);
      expect(store.gratitude, isEmpty);
      expect(store.stepsEnabled, isFalse);

      // And nothing is left on disk for a fresh store to find.
      final fresh = build();
      await fresh.load();
      expect(fresh.alarmMinutes, isNull);
      expect(fresh.breathingDays, isEmpty);
      expect(fresh.waterToday, 0);
    });
  });

  group('the file is small and self-describing', () {
    test('it is one JSON object with keys a person can read', () async {
      final store = build();
      await store.setAlarm(420);
      await store.drinkWater();

      final raw = await File('${dir.path}/habits.json').readAsString();
      expect(raw.trimLeft().startsWith('{'), isTrue);
      expect(raw, contains('"alarm"'));
      expect(raw, contains('"waterCount"'));
    });
  });
}
