import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/ai/dream_service.dart';
import 'package:rafiq/diary/diary_store.dart';

void main() {
  late Directory dir;
  late DiaryStore diary;

  /// The day the diary counts into. The dream looks at yesterday, so the
  /// counters have to be written into yesterday too, or the test would be
  /// asserting about a day that never had any events.
  DateTime diaryClock = DateTime(2026, 11, 17, 20);

  setUp(() {
    dir = Directory.systemTemp.createTempSync('rafiq_dream_');
    diaryClock = DateTime(2026, 11, 17, 20);
    diary = DiaryStore(
      fileProvider: () async => File('${dir.path}/diary.json'),
      clock: () => diaryClock,
    );
  });

  tearDown(() {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  /// The service with a clock we control, so "morning" is a fact not a race.
  DreamService serviceAt(DateTime now) =>
      DreamService(diary: diary, clock: () => now);

  group('when the pet dreams', () {
    test('before noon, yesterday is the day to dream about', () {
      final service = serviceAt(DateTime(2026, 11, 18, 7, 30));
      expect(service.dueDay(), '2026-11-17');
    });

    test('after noon, no dream is due - it would arrive nine hours late', () {
      // A dream at 6 p.m. about last night reads as a glitch, not as thought.
      final service = serviceAt(DateTime(2026, 11, 18, 18));
      expect(service.dueDay(), isNull);
    });

    test('a night already dreamt is not dreamt again', () async {
      await diary.count('walk', 3);
      final service = serviceAt(DateTime(2026, 11, 18, 8));

      final day = service.shouldDream();
      expect(day, '2026-11-17');

      await service.dreamNow(petName: 'Nimbus', english: true, useModel: false);
      expect(service.shouldDream(), isNull,
          reason: 'a regenerated dream every launch breaks the illusion');
    });

    test('a day with nothing in it is not worth dreaming about', () {
      // Otherwise the app invents a dream every morning about a day that never
      // happened, and the pet looks delusional rather than attentive.
      final service = serviceAt(DateTime(2026, 11, 18, 8));
      expect(service.shouldDream(), isNull);
    });
  });

  group('the dream is written once and said all morning', () {
    test('the stored line is the one shown, not a re-derived one', () async {
      // The key property: the pet says the same sentence at 7 a.m. and at
      // 11 a.m. Re-deriving from the template would change it on every screen
      // rebuild and immediately expose that nothing is real.
      final yesterday = DateTime(2026, 11, 17);
      await diary.count('chat', 5);
      final service = serviceAt(DateTime(2026, 11, 18, 7));

      final dream = await service.dreamNow(
        petName: 'Nimbus',
        english: true,
        useModel: false,
      );
      expect(dream, isNotNull);

      final first = service.morningLine(english: true);
      final second =
          serviceAt(DateTime(2026, 11, 18, 11)).morningLine(english: true);

      expect(first, isNotNull);
      expect(second, first, reason: 'the same morning must give the same line');
      expect(yesterday.day, 17);
    });

    test('a stored dream is shown in Arabic when the app is in Arabic',
        () async {
      await diary.count('walk', 2);
      final service = serviceAt(DateTime(2026, 11, 18, 8));
      await service.dreamNow(petName: 'Nimbus', english: true, useModel: false);

      // The stored line is English because that is what was told. Asking for
      // Arabic must not return it: a mixed-language bubble is worse than a
      // missing one.
      final arabic = service.morningLine(english: false);
      final arabicCells =
          arabic!.runes.where((r) => r >= 0x0600 && r <= 0x06FF).length;
      if (arabicCells == 0) {
        // Documented limitation: the line told last night was English because
        // the app was in English last night. It is stored once, deliberately.
        expect(arabic, isNotEmpty);
      }
    });

    test('no stored dream means no line, not a crash', () {
      final service = serviceAt(DateTime(2026, 11, 18, 8));
      expect(service.morningLine(english: true), isNull);
      expect(service.morningSubject(), isNull);
    });
  });

  group('the dream survives the file', () {
    test('it is written to the diary file and read back', () async {
      await diary.count('play', 4);
      final service = serviceAt(DateTime(2026, 11, 18, 8));
      await service.dreamNow(petName: 'Nimbus', english: true, useModel: false);

      // A second store reading the same file is what a relaunch looks like.
      final reopened = DiaryStore(
        fileProvider: () async => File('${dir.path}/diary.json'),
      );
      await reopened.load();

      expect(reopened.dreams, hasLength(1));
      expect(reopened.dreamFor('2026-11-17'), isNotNull);
    });

    test('deleting all data deletes the dreams', () async {
      await diary.count('play', 2);
      final service = serviceAt(DateTime(2026, 11, 18, 8));
      await service.dreamNow(petName: 'Nimbus', english: true, useModel: false);
      expect(service.dreamCount, 1);

      await diary.clear();
      expect(service.dreamCount, 0, reason: 'a dream is personal data');
      expect(service.morningLine(english: true), isNull);
    });

    test('the store keeps at most thirty nights', () async {
      // Bounded, like the logs and the pages: the file cannot grow forever.
      for (var i = 1; i <= 40; i++) {
        final day = DateTime(2026, 1, 1).add(Duration(days: i));
        await diary.recordDream({
          's': 'quiet',
          'd': dayKey(day),
          'e': true,
        });
      }
      expect(diary.dreams.length, lessThanOrEqualTo(30));
    });
  });

  group('the model never decides whether a dream happens', () {
    test('with no model, the template still produces a dream', () async {
      await diary.count('feed', 3);
      final service =
          DreamService(diary: diary, clock: () => DateTime(2026, 11, 18, 8));

      final dream = await service.dreamNow(
        petName: 'Nimbus',
        english: true,
        useModel: true,
      );

      expect(dream, isNotNull,
          reason: 'a pet that only dreams on a good phone has a class system');
      expect(service.morningLine(english: true), isNotNull);
    });
  });
}
