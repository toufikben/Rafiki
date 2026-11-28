import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/core/kids_mode.dart';
import 'package:rafiq/features/learn/learn_game.dart';
import 'package:rafiq/features/learn/word_bank.dart';

void main() {
  group('kids mode', () {
    test('PIN, daily limit, resting and a parent extension', () async {
      var now = DateTime(2026, 10, 7, 16);
      final kids = KidsMode(clock: () => now, persist: false);
      await kids.enable(pin: '1234', limitMinutes: 2);
      expect(kids.enabled, isTrue);
      expect(kids.verify('1234'), isTrue);
      expect(kids.verify('0000'), isFalse);
      await kids.tickMinute();
      expect(kids.resting, isFalse);
      await kids.tickMinute();
      expect(kids.resting, isTrue);
      expect(await kids.extendToday('0000'), isFalse);
      expect(await kids.extendToday('1234'), isTrue);
      expect(kids.resting, isFalse);
      // A new day starts fresh.
      now = DateTime(2026, 10, 8, 9);
      expect(kids.minutesToday, 0);
      expect(await kids.disable('9999'), isFalse);
      expect(await kids.disable('1234'), isTrue);
      expect(kids.resting, isFalse);
    });

    test('the PIN is never stored in clear', () {
      expect(KidsMode.hashPin('1234'), isNot(contains('1234')));
      expect(KidsMode.hashPin('1234'), hasLength(64));
    });
  });

  group('learning game', () {
    late Directory dir;
    setUp(() async => dir = await Directory.systemTemp.createTemp('learn'));
    tearDown(() async => dir.delete(recursive: true));

    test('three distinct options including the answer, from one category', () {
      final g = LearnGame(
          fileProvider: () async => File('${dir.path}/l.json'),
          random: Random(1));
      for (var i = 0; i < 30; i++) {
        final q = g.next('fruits');
        expect(q.options, contains(q.word));
        expect(q.options.toSet().length, 3);
        expect(q.options.every((o) => o.category == 'fruits'), isTrue);
      }
    });

    test('a word is known after three right answers; mistakes come back',
        () async {
      final g = LearnGame(
          fileProvider: () async => File('${dir.path}/l.json'),
          random: Random(2));
      final apple = learnWords.firstWhere((w) => w.en == 'apple');
      final q = LearnQuestion(apple, [apple]);
      await g.answer(q, apple);
      await g.answer(q, apple);
      expect(g.knows(apple), isFalse);
      await g.answer(q, apple);
      expect(g.knows(apple), isTrue);
      expect(g.stars, 3);
      final banana = learnWords.firstWhere((w) => w.en == 'banana');
      await g.answer(LearnQuestion(banana, [banana, apple]), apple);
      expect(g.knows(banana), isFalse);

      final again =
          LearnGame(fileProvider: () async => File('${dir.path}/l.json'));
      await again.load();
      expect(again.knows(apple), isTrue);
      expect(again.stars, 3);
    });

    test('every category has enough words for three options', () {
      for (final c in learnCategories) {
        expect(learnWords.where((w) => w.category == c).length,
            greaterThanOrEqualTo(3));
      }
    });
  });
}
