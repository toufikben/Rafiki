import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/render/pet_2d/flat_pet_layout.dart';

void main() {
  // A phone-sized viewport: narrow and tall, the case the user complained
  // about when the dog was pinned to fill the whole screen.
  const viewport = Size(360, 640);

  FlatPetLayout layoutAt(
    double worldX,
    double worldY, {
    double scale = FlatPetLayout.defaultScale,
  }) =>
      FlatPetLayout(viewport: viewport, world: Offset(worldX, worldY), scale: scale);

  group('scale', () {
    test('the body is a small fraction of the viewport, not the viewport', () {
      final layout = layoutAt(0.5, 0.5);

      expect(
        layout.bodyWidth,
        lessThan(viewport.width * 0.45),
        reason: 'the pet must leave most of the screen free',
      );
      expect(
        layout.bodyHeight,
        lessThan(viewport.height * 0.35),
        reason: 'a tiny pet can roam without covering the UI',
      );
    });

    test('a larger scale factor makes a larger pet', () {
      final small = layoutAt(0.5, 0.5, scale: 0.2);
      final large = layoutAt(0.5, 0.5, scale: 0.4);

      expect(large.bodyWidth, greaterThan(small.bodyWidth * 1.5));
    });
  });

  group('world mapping', () {
    test('the feet stand on a ground line near the bottom', () {
      final layout = layoutAt(0.0, 0.0);

      expect(layout.feet.dy, lessThan(viewport.height));
      expect(
        layout.feet.dy,
        greaterThan(viewport.height * 0.6),
        reason: 'the ground line belongs to the lower part of the scene',
      );
      expect(
        viewport.height - layout.feet.dy,
        lessThan(layout.bodyHeight),
        reason: 'the strip under the ground fits inside the body height',
      );
    });

    test('world x drives the horizontal position', () {
      final left = layoutAt(0.1, 0.5);
      final right = layoutAt(0.9, 0.5);

      expect(right.feet.dx, greaterThan(left.feet.dx + 100));
    });

    test('a world point at the right edge still keeps the body on screen', () {
      final layout = layoutAt(1.0, 0.5);

      expect(layout.feet.dx + layout.bodyWidth / 2, lessThanOrEqualTo(viewport.width));
      expect(layout.feet.dx - layout.bodyWidth / 2, greaterThanOrEqualTo(0));
    });

    test('the body never escapes the top of the viewport', () {
      final layout = layoutAt(0.5, 1.0);

      expect(layout.feet.dy - layout.bodyHeight, greaterThanOrEqualTo(0));
    });
  });

  group('hit testing', () {
    test('a point on the body is a hit', () {
      final layout = layoutAt(0.5, 0.5);
      final onBody = Offset(layout.feet.dx, layout.feet.dy - layout.bodyHeight * 0.5);

      expect(layout.hitTest(onBody), isTrue);
    });

    test('a point far from the pet is not a hit', () {
      final layout = layoutAt(0.5, 0.5);
      final far = Offset(
        layout.feet.dx + layout.bodyWidth * 4,
        layout.feet.dy - 10,
      );

      expect(layout.hitTest(far), isFalse);
    });

    test('a point above the head is not a hit', () {
      final layout = layoutAt(0.5, 0.5);
      final above = Offset(
        layout.feet.dx,
        layout.feet.dy - layout.bodyHeight - layout.hitPadding - 1,
      );

      expect(layout.hitTest(above), isFalse);
    });

    test('the hit box covers a tap just off the silhouette', () {
      final layout = layoutAt(0.5, 0.5);
      final nearEdge = Offset(
        layout.feet.dx + layout.bodyWidth / 2 + layout.hitPadding / 2,
        layout.feet.dy - layout.bodyHeight * 0.5,
      );

      expect(
        layout.hitTest(nearEdge),
        isTrue,
        reason: 'small targets need padding for a finger',
      );
    });
  });

  group('robustness', () {
    test('a zero-sized viewport produces finite geometry', () {
      const tiny = FlatPetLayout(
        viewport: Size.zero,
        world: Offset(0.5, 0.5),
      );

      expect(tiny.feet.dx.isFinite, isTrue);
      expect(tiny.feet.dy.isFinite, isTrue);
      expect(tiny.bodyWidth, greaterThanOrEqualTo(0));
      expect(tiny.hitTest(const Offset(0, 0)), isFalse);
    });

    test('a hostile world point outside 0..1 stays on screen', () {
      final layout = layoutAt(-4, 9);

      expect(layout.feet.dx, greaterThanOrEqualTo(0));
      expect(layout.feet.dy, lessThanOrEqualTo(viewport.height));
    });
  });
}
