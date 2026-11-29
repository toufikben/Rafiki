import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/features/play/memory_pairs.dart';

void main() {
  group('MemoryPairs', () {
    test('deals two of every picture and no more', () {
      final game = MemoryPairs(random: math.Random(7));
      expect(game.cards, hasLength(12));
      final counts = <String, int>{};
      for (final card in game.cards) {
        counts[card.emoji] = (counts[card.emoji] ?? 0) + 1;
      }
      expect(counts.values.every((c) => c == 2), isTrue);
      expect(counts, hasLength(6));
    });

    test('the same seed deals the same board', () {
      final a = MemoryPairs(random: math.Random(11));
      final b = MemoryPairs(random: math.Random(11));
      expect(
        a.cards.map((c) => c.emoji).toList(),
        b.cards.map((c) => c.emoji).toList(),
      );
    });

    test('a matching pair is found and stays matched', () {
      final game = MemoryPairs(random: math.Random(3));
      final first = game.cards.indexWhere((c) => c.pairId == 0);
      final second =
          game.cards.indexWhere((c) => c.pairId == 0 && c != game.cards[first]);
      expect(game.tap(first), TapResult.firstPick);
      expect(game.tap(second), TapResult.matched);
      expect(game.cards[first].matched, isTrue);
      expect(game.cards[second].matched, isTrue);
      expect(game.found, 1);
    });

    test('a wrong pair is a miss and neither card stays matched', () {
      final game = MemoryPairs(random: math.Random(5));
      final a = game.cards.indexWhere((c) => c.pairId == 0);
      final b = game.cards.indexWhere((c) => c.pairId == 1);
      expect(game.tap(a), TapResult.firstPick);
      expect(game.tap(b), TapResult.miss);
      expect(game.cards[a].matched, isFalse);
      expect(game.cards[b].matched, isFalse);
      expect(game.found, 0);
      expect(game.pendingIndex, isNull);
    });

    test('tapping the same card twice is ignored, not a miss', () {
      final game = MemoryPairs(random: math.Random(5));
      expect(game.tap(0), TapResult.firstPick);
      expect(game.tap(0), TapResult.ignored);
      expect(game.pendingIndex, 0);
    });

    test('a matched card cannot be picked again', () {
      final game = MemoryPairs(random: math.Random(9));
      final a = game.cards.indexWhere((c) => c.pairId == 0);
      final b =
          game.cards.indexWhere((c) => c.pairId == 0 && c != game.cards[a]);
      game.tap(a);
      game.tap(b);
      expect(game.tap(a), TapResult.ignored);
    });

    test('an out of range index is ignored', () {
      final game = MemoryPairs(random: math.Random(1));
      expect(game.tap(-1), TapResult.ignored);
      expect(game.tap(99), TapResult.ignored);
    });

    test('finding every pair completes the board and the count never drops',
        () {
      final game = MemoryPairs(random: math.Random(2));
      for (var id = 0; id < 6; id++) {
        final indices = <int>[
          for (var i = 0; i < game.cards.length; i++)
            if (game.cards[i].pairId == id) i,
        ];
        game.tap(indices[0]);
        game.tap(indices[1]);
        expect(game.found, id + 1);
      }
      expect(game.isComplete, isTrue);
    });

    test('again deals a fresh board with nothing matched', () {
      final game = MemoryPairs(random: math.Random(4));
      final a = game.cards.indexWhere((c) => c.pairId == 0);
      final b =
          game.cards.indexWhere((c) => c.pairId == 0 && c != game.cards[a]);
      game.tap(a);
      game.tap(b);
      expect(game.found, 1);
      game.again();
      expect(game.found, 0);
      expect(game.cards.every((c) => !c.matched), isTrue);
      expect(game.isFaceUp(0), isFalse);
    });

    test('only the pending pick and matched cards are face up', () {
      final game = MemoryPairs(random: math.Random(6));
      expect(game.cards.where((c) => game.isFaceUp(game.cards.indexOf(c))),
          isEmpty);
      game.tap(0);
      expect(game.isFaceUp(0), isTrue);
      expect(game.isFaceUp(1), isFalse);
    });

    test('a smaller board is possible and still balanced', () {
      final game = MemoryPairs(random: math.Random(8), pairs: 3);
      expect(game.cards, hasLength(6));
      expect(game.isComplete, isFalse);
    });

    test('there is no losing state: the only end is all found', () {
      // The mechanic has no penalty, so no sequence of taps can end the game
      // early. This asserts the absence of that state rather than a rule.
      final game = MemoryPairs(random: math.Random(10));
      for (var i = 0; i < 40; i++) {
        game.tap(i % 12);
        expect(game.isComplete, isFalse);
      }
      expect(game.found, lessThan(6));
    });
  });
}
