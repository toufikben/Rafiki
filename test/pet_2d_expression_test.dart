import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/render/pet_2d/flat_pet_parts.dart';

/// Expression is drawn from three shapes: the brow angle, the mouth curve and
/// the eye aperture. Each is computed by a small pure function so the geometry
/// can be proven without a screenshot — the painter only feeds them numbers.
void main() {
  group('brow offsets', () {
    test('a calm face keeps the brow level', () {
      final offsets = browOffsets(brow: 0, radius: 12);
      expect(offsets.inner, 0);
      expect(offsets.outer, 0);
    });

    test('anger drives the inner end down, past the outer end', () {
      final offsets = browOffsets(brow: -0.85, radius: 12);
      expect(offsets.inner, greaterThan(0), reason: 'down is positive y');
      expect(offsets.inner, greaterThan(offsets.outer));
    });

    test('sadness lifts the inner end, which is the opposite of anger', () {
      final sad = browOffsets(brow: 0.6, radius: 12);
      final angry = browOffsets(brow: -0.6, radius: 12);
      expect(sad.inner, lessThan(0));
      expect(sad.inner, lessThan(angry.inner));
    });

    test('surprise lifts both ends, the inner more', () {
      final offsets = browOffsets(brow: 0.7, radius: 12);
      expect(offsets.inner, lessThan(offsets.outer));
    });

    test('the offsets scale with the eye they sit above', () {
      final small = browOffsets(brow: -0.7, radius: 6);
      final large = browOffsets(brow: -0.7, radius: 18);
      expect(large.inner, greaterThan(small.inner));
    });
  });

  group('mouth shape', () {
    const center = Offset(0, 0);

    test('a closed, uncurved mouth is a thin line', () {
      final path = mouthShape(
        center: center,
        width: 40,
        height: 30,
        curve: 0,
        open: 0,
      );
      expect(path.getBounds().height, lessThan(40 * 0.2));
    });

    test('a smile dips below a frown at the same strength', () {
      final smile = mouthShape(
        center: center,
        width: 40,
        height: 30,
        curve: 0.8,
        open: 0,
      ).getBounds();
      final frown = mouthShape(
        center: center,
        width: 40,
        height: 30,
        curve: -0.8,
        open: 0,
      ).getBounds();
      expect(smile.bottom, greaterThan(frown.bottom),
          reason: 'the smile curve must hang under the frown curve');
      expect(smile.top, greaterThan(frown.top));
    });

    test('an open mouth is taller than a closed one', () {
      final closed = mouthShape(
        center: center,
        width: 40,
        height: 30,
        curve: 0.5,
        open: 0,
      ).getBounds();
      final open = mouthShape(
        center: center,
        width: 40,
        height: 30,
        curve: 0.5,
        open: 0.6,
      ).getBounds();
      expect(open.height, greaterThan(closed.height));
    });

    test('gaping is bigger than panting', () {
      final pant = mouthShape(
        center: center,
        width: 40,
        height: 30,
        curve: 0,
        open: 0.4,
      ).getBounds();
      final gape = mouthShape(
        center: center,
        width: 40,
        height: 30,
        curve: 0,
        open: 1,
      ).getBounds();
      expect(gape.height, greaterThan(pant.height));
    });

    test('hostile inputs still produce a finite path', () {
      for (final curve in [-2.0, -1.0, 0.0, 1.0, 2.0]) {
        for (final open in [-1.0, 0.0, 0.5, 2.0]) {
          final bounds = mouthShape(
            center: center,
            width: 40,
            height: 30,
            curve: curve,
            open: open,
          ).getBounds();
          expect(
            bounds.topLeft.dx.isFinite && bounds.bottomRight.dy.isFinite,
            isTrue,
            reason: 'curve $curve open $open produced a broken path',
          );
        }
      }
    });
  });

  group('eye aperture', () {
    test('fear widens the eye beyond its base radius', () {
      expect(eyeRadiusFor(base: 10, wide: 0.9), greaterThan(10));
    });

    test('sadness and boredom narrow it, but never past a visible slit', () {
      expect(eyeRadiusFor(base: 10, wide: -0.45), lessThan(10));
      expect(eyeRadiusFor(base: 10, wide: -1), greaterThan(0));
    });

    test('a calm face is exactly the base radius', () {
      expect(eyeRadiusFor(base: 10, wide: 0), 10);
    });

    test('a hostile wide value cannot produce a negative eye', () {
      expect(eyeRadiusFor(base: 10, wide: -9), greaterThan(0));
      expect(eyeRadiusFor(base: 10, wide: 9), greaterThan(0));
    });
  });
}
