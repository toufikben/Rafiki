import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/ai/dream_engine.dart';
import 'package:rafiq/diary/diary_store.dart';

/// The dream is the cheapest emotional payoff in the app: it needs no model,
/// no download and no network, and it must never be wrong about how the day
/// felt. These tests pin the ordering, because the ordering is the feature.
void main() {
  DayFacts facts({
    DayLog? log,
    String? gratitude,
    int? mood,
    int water = 0,
    int? steps,
  }) =>
      DayFacts(
        petName: 'Nimbus',
        userName: 'Toufik',
        log: log ?? DayLog('2026-11-17'),
        gratitude: gratitude,
        mood: mood,
        water: water,
        steps: steps,
      );

  DayLog logWith(Map<String, int> counts) => DayLog('2026-11-17', counts);

  group('what the pet dreams about', () {
    test('a hard day earns comfort, not the ball', () {
      // The ball on the day its person was sad is the definition of a pet that
      // is not paying attention. The mood outranks every activity.
      final dream = DreamEngine.dreamt(
        facts(
          log: logWith({'play': 9, 'walk': 4, 'feed': 3}),
          mood: 1,
        ),
        logWith({'play': 9, 'walk': 4, 'feed': 3}),
        english: true,
      );

      expect(dream!.subject, DreamSubject.comforting);
      expect(dream.mood, 1);
    });

    test('the good thing the person wrote outranks a good mood', () {
      // Their own words are the most meaningful thing in the file, and a dream
      // built on them is the one they will remember.
      const good = 'my sister called after a year';
      final log = logWith({'play': 2});
      final dream = DreamEngine.dreamt(
        facts(log: log, gratitude: good, mood: 4),
        log,
        english: true,
      );

      expect(dream!.subject, DreamSubject.treasure);
      expect(dream.detail, good);
      expect(dream.line, isNot(contains(good)),
          reason: 'the template must not parrot the person\'s words back');
    });

    test('a happy day without a written note dreams of the celebration', () {
      final log = logWith({'feed': 2});
      final dream = DreamEngine.dreamt(
        facts(log: log, mood: 4),
        log,
        english: true,
      );
      expect(dream!.subject, DreamSubject.celebrating);
    });

    test('a walking day dreams of walking', () {
      final log = logWith({'walk': 2, 'feed': 1});
      final dream =
          DreamEngine.dreamt(facts(log: log, steps: 4200), log, english: true);
      expect(dream!.subject, DreamSubject.walking);
      expect(dream.detail, '4200');
    });

    test('steps alone can make it a walking day with no walk counted', () {
      // A person who walked 4,000 steps but never tapped "walk" still had a
      // day of walking. The pedometer knows what the button does not.
      final log = logWith({'feed': 1});
      final dream =
          DreamEngine.dreamt(facts(log: log, steps: 4000), log, english: true);
      expect(dream!.subject, DreamSubject.walking);
    });

    test('a playful day dreams of play', () {
      final log = logWith({'play': 3, 'trick': 2, 'feed': 1});
      final dream = DreamEngine.dreamt(facts(log: log), log, english: true);
      expect(dream!.subject, DreamSubject.playing);
    });

    test('a day of talking dreams of the person\'s voice', () {
      final log = logWith({'chat': 12, 'joke': 3, 'pet': 4});
      final dream = DreamEngine.dreamt(facts(log: log), log, english: true);
      expect(dream!.subject, DreamSubject.company);
    });

    test('an empty day is a quiet dream, not no dream', () {
      // A pet that only dreams on busy days stops being a companion and
      // becomes a scoreboard.
      final dream = DreamEngine.dreamt(
        facts(),
        DayLog('2026-11-17'),
        english: true,
      );
      expect(dream, isNotNull);
      expect(dream!.subject, DreamSubject.quiet);
    });
  });

  group('how the dream is told', () {
    test('every subject has a line in both languages', () {
      for (final subject in DreamSubject.values) {
        for (final english in [true, false]) {
          final dream = Dream(
            subject: subject,
            day: '2026-11-17',
            english: english,
          );
          expect(dream.line.trim(), isNotEmpty,
              reason:
                  '$subject must speak in ${english ? 'English' : 'Arabic'}');
        }
      }
    });

    test('the Arabic line is actually Arabic', () {
      // The encoding bugs in this repo's history were all Arabic literals
      // damaged by a tool. A template table is exactly where that hides.
      for (final subject in DreamSubject.values) {
        final dream =
            Dream(subject: subject, day: '2026-11-17', english: false);
        final arabic =
            dream.line.runes.where((r) => r >= 0x0600 && r <= 0x06FF).length;
        expect(arabic, greaterThan(20),
            reason: '$subject Arabic line looks damaged: ${dream.line}');
      }
    });

    test('the English line has no Arabic in it', () {
      for (final subject in DreamSubject.values) {
        final dream = Dream(subject: subject, day: '2026-11-17', english: true);
        expect(dream.line.runes.any((r) => r >= 0x0600 && r <= 0x06FF), isFalse,
            reason: '$subject English line contains Arabic: ${dream.line}');
      }
    });

    test('the model is told to write one sentence, and not to explain', () {
      const dream = Dream(
        subject: DreamSubject.walking,
        day: '2026-11-17',
        english: true,
      );
      final instruction = DreamEngine.instructionFor(
        dream,
        facts(log: logWith({'walk': 2}), steps: 3000),
        petName: 'Nimbus',
      );

      expect(instruction, contains('Nimbus'));
      expect(instruction, contains('ONE short sentence'));
      expect(instruction, contains('Do not explain'));
      // The day's real facts must reach the model, or the dream is generic.
      expect(instruction, contains('walks'));
    });

    test('the Arabic instruction carries the facts too', () {
      const dream = Dream(
        subject: DreamSubject.walking,
        day: '2026-11-17',
        english: false,
      );
      final instruction = DreamEngine.instructionFor(
        dream,
        facts(log: logWith({'walk': 2}), steps: 3000),
        petName: 'نيمبوس',
      );
      expect(instruction, contains('نيمبوس'));
      expect(instruction, contains('خطوات'));
    });
  });

  group('which dream is shown in the morning', () {
    test('yesterday\'s dream is the one shown', () {
      final dreams = [
        const Dream(
            subject: DreamSubject.quiet, day: '2026-11-15', english: true),
        const Dream(
            subject: DreamSubject.playing, day: '2026-11-17', english: true),
      ];
      final shown = DreamEngine.forMorning(dreams, DateTime(2026, 11, 18, 8));
      expect(shown!.subject, DreamSubject.playing);
    });

    test('a week-old dream is not shown as this morning\'s', () {
      // Showing it would make the pet look broken rather than thoughtful.
      final dreams = [
        const Dream(
            subject: DreamSubject.playing, day: '2026-11-10', english: true),
      ];
      expect(DreamEngine.forMorning(dreams, DateTime(2026, 11, 18, 8)), isNull);
    });

    test('no dreams at all is null, not a crash', () {
      expect(DreamEngine.forMorning([], DateTime(2026, 11, 18)), isNull);
    });
  });

  group('the dream survives the disk', () {
    test('round-trips every field', () {
      const dream = Dream(
        subject: DreamSubject.treasure,
        day: '2026-11-17',
        english: false,
        detail: 'زرت أمي',
        mood: 3,
      );
      final restored = Dream.fromJson(dream.toJson())!;

      expect(restored.subject, dream.subject);
      expect(restored.day, dream.day);
      expect(restored.english, isFalse);
      expect(restored.detail, 'زرت أمي');
      expect(restored.mood, 3);
    });

    test('a corrupted entry is dropped, not thrown', () {
      expect(Dream.fromJson(null), isNull);
      expect(Dream.fromJson('nonsense'), isNull);
      expect(Dream.fromJson({'d': '2026-11-17'}), isNull);
      expect(
        Dream.fromJson({'d': '2026-11-17', 's': 'not_a_subject'}),
        isNull,
        reason: 'an unknown subject from a future version must not crash an '
            'older build',
      );
    });
  });
}
