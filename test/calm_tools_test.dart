import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/features/wellbeing/breathing_screen.dart';
import 'package:rafiq/wellbeing/habits_store.dart';

void main() {
  group('breathing rhythm', () {
    test('calm: four seconds in, six out, lungs full at the turn', () {
      const p = BreathPattern.calm;
      expect(p.cycle, 10);
      expect(p.at(0).phase, BreathPhase.inhale);
      expect(p.at(0).fill, closeTo(0, 1e-9));
      expect(p.at(3.99).phase, BreathPhase.inhale);
      expect(p.at(4.01).phase, BreathPhase.exhale);
      expect(p.at(4.0).fill, closeTo(1, 1e-6));
      expect(p.at(9.99).fill, lessThan(0.01));
      expect(p.at(10.5).phase, BreathPhase.inhale, reason: 'it loops');
    });

    test('box breathing holds after both halves', () {
      const p = BreathPattern.box;
      expect(p.at(5).phase, BreathPhase.holdIn);
      expect(p.at(5).fill, 1);
      expect(p.at(13).phase, BreathPhase.holdOut);
      expect(p.at(13).fill, 0);
    });

    test('4-7-8 lasts nineteen seconds', () {
      expect(BreathPattern.sleep.cycle, 19);
      expect(BreathPattern.sleep.at(8).phase, BreathPhase.holdIn);
      expect(BreathPattern.sleep.at(12).phase, BreathPhase.exhale);
    });
  });

  group('gratitude bones', () {
    late Directory dir;
    setUp(() async => dir = await Directory.systemTemp.createTemp('gratitude'));
    tearDown(() async => dir.delete(recursive: true));

    test('buried, kept across restarts and dug up from an older day', () async {
      var clock = DateTime(2026, 10, 1, 21);
      HabitsStore store() => HabitsStore(
            fileProvider: () async => File('${dir.path}/h.json'),
            clock: () => clock,
          );
      final a = store();
      await a.addGratitude('Coffee with my sister');
      await a.addGratitude('   ');
      expect(a.gratitude.length, 1, reason: 'empty lines are ignored');
      expect(a.gratitudeToday, 1);

      clock = DateTime(2026, 10, 3, 20);
      final b = store();
      await b.load();
      await b.addGratitude('The sun came out');
      expect(b.gratitude.length, 2);
      for (var seed = 0; seed < 10; seed++) {
        expect(b.digUp(seed)!.text, 'Coffee with my sister',
            reason: 'a hard day brings back an older good thing');
      }
      await b.completeBreathing();
      expect(b.breathingSessions, 1);

      await b.clear();
      expect(b.gratitude, isEmpty);
      expect(b.digUp(1), isNull);
    });
  });
}
