import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/ai/semantic_index.dart';

/// The index is the part of semantic memory that can be wrong on a phone where
/// no test can reach the model: cosine over quantised vectors, capacity,
/// replacement, and the on-disk format. Each of those is pinned here with
/// hand-written vectors so a failure means arithmetic, not hardware.
void main() {
  /// A unit vector at [angle] in two dimensions.
  List<double> unit(double angle) =>
      <double>[math.cos(angle), math.sin(angle)];

  SemanticIndex index({int maxEntries = 400}) => SemanticIndex(
        modelId: 'test-model',
        dimensions: 2,
        maxEntries: maxEntries,
      );

  group('search', () {
    test('ranks by angle, not by magnitude', () {
      final i = index();
      i.put('same', unit(0.0));
      i.put('close', unit(0.5));
      i.put('far', unit(2.0));
      // A floor of -1 keeps the direction-opposite vector in the list, so this
      // asserts the ORDER rather than the floor.
      final hits = i.search(unit(0.0), limit: 3, minimumScore: -1.0);
      expect(hits.map((h) => h.text).toList(), ['same', 'close', 'far']);
      expect(hits.first.score, closeTo(1.0, 1e-6));
    });

    test('a rescaled vector scores the same as the unit one', () {
      final i = index();
      i.put('a', <double>[5.0, 0.0]);
      final hits = i.search(<double>[0.001, 0.0]);
      expect(hits.single.score, closeTo(1.0, 1e-6));
    });

    test('an unrelated vector is not returned', () {
      final i = index();
      i.put('a', unit(0.0));
      expect(i.search(unit(math.pi / 2), minimumScore: 0.35), isEmpty);
    });

    test('an empty index answers with an empty list', () {
      expect(index().search(unit(0.0)), isEmpty);
    });

    test('a query of the wrong width is refused rather than padded', () {
      final i = index();
      i.put('a', unit(0.0));
      // Three dimensions into a two-dimensional index: the caller mixed
      // models, and a padded query would produce a number that looks like a
      // score.
      expect(i.search(<double>[1, 0, 0]), isEmpty);
    });
  });

  group('put', () {
    test('the same sentence twice is one entry', () {
      final i = index();
      i.put('hello there', unit(0.0));
      i.put('hello there', unit(0.1));
      expect(i.length, 1);
    });

    test('surrounding whitespace is not a different memory', () {
      final i = index();
      i.put('hello', unit(0.0));
      i.put('  hello  ', unit(0.0));
      expect(i.length, 1);
    });

    test('an empty line is not stored', () {
      final i = index();
      i.put('   ', unit(0.0));
      expect(i.isEmpty, isTrue);
    });

    test('a vector of the wrong width throws where the mistake is', () {
      final i = index();
      expect(
        () => i.put('a', <double>[1, 0, 0]),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('past the cap the oldest memory is the one dropped', () {
      final i = index(maxEntries: 2);
      i.put('first', unit(0.0));
      i.put('second', unit(0.1));
      i.put('third', unit(0.2));
      expect(i.entries.map((e) => e.text), ['second', 'third']);
    });

    test('contains sees a stored line', () {
      final i = index();
      i.put('a line', unit(0.0));
      expect(i.contains('a line'), isTrue);
      expect(i.contains('another'), isFalse);
    });
  });

  group('round trip', () {
    test('a saved index loads with its ranking intact', () {
      final i = index();
      i.put('same', unit(0.0));
      i.put('far', unit(2.0), fromUser: false);
      final restored = SemanticIndex.fromJson(
        i.toJson(),
        modelId: 'test-model',
        dimensions: 2,
      );
      expect(restored, isNotNull);
      expect(restored!.length, 2);
      final hits =
          restored.search(unit(0.0), limit: 2, minimumScore: -1.0);
      expect(hits.first.text, 'same');
      expect(hits.last.fromUser, isFalse);
    });

    test('quantisation keeps the ranking but not the exact score', () {
      final i = index();
      // Two vectors a tenth of a radian apart, which is the real separation
      // between two related-but-different sentences.
      i.put('a', unit(0.0));
      i.put('b', unit(0.1));
      final restored = SemanticIndex.fromJson(
        i.toJson(),
        modelId: 'test-model',
        dimensions: 2,
      )!;
      final hits = restored.search(unit(0.0), limit: 2, minimumScore: 0.0);
      expect(hits.map((h) => h.text).toList(), ['a', 'b']);
      expect(hits.first.score, closeTo(1.0, 0.02));
    });

    test('an index from another model is refused, not merged', () {
      final i = index();
      i.put('a', unit(0.0));
      final other = SemanticIndex.fromJson(
        i.toJson(),
        modelId: 'different-model',
        dimensions: 2,
      );
      expect(other, isNull);
    });

    test('a width change is refused too', () {
      final i = index();
      i.put('a', unit(0.0));
      expect(
        SemanticIndex.fromJson(i.toJson(), modelId: 'test-model', dimensions: 4),
        isNull,
      );
    });

    test('corrupt entries are skipped, not fatal', () {
      final restored = SemanticIndex.fromJson(
        <String, dynamic>{
          'version': 1,
          'model': 'test-model',
          'dim': 2,
          'entries': <Object?>[
            <String, dynamic>{'t': 'good', 'v': 'AAA='},
            'not a map',
            <String, dynamic>{'t': 'bad width', 'v': 'AAAAAA=='},
            <String, dynamic>{'t': '', 'v': 'AAA='},
          ],
        },
        modelId: 'test-model',
        dimensions: 2,
      );
      expect(restored, isNotNull);
      expect(restored!.entries.map((e) => e.text), ['good']);
    });

    test('a non-map is not an index', () {
      expect(
        SemanticIndex.fromJson('nope', modelId: 'test-model', dimensions: 2),
        isNull,
      );
    });
  });

  group('clear', () {
    test('keeps the identity and drops the vectors', () {
      final i = index();
      i.put('a', unit(0.0));
      i.clear();
      expect(i.isEmpty, isTrue);
      expect(i.modelId, 'test-model');
    });
  });
}
