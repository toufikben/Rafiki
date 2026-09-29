import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/render/pet_2d/flat_dog_motion.dart';
import 'package:rafiq/render/pet_2d/flat_dog_painter.dart';

/// Collects every Paint the painter hands to the canvas, because the cost of a
/// frame is mostly decided there: a paint carrying a blur makes the raster
/// thread build a mask, and a paint carrying a freshly built shader means a
/// gradient was compiled for that one shape instead of being reused.
class _PaintProbe implements Canvas {
  final List<Paint> paints = [];
  bool dropShadowed = false;

  int get blurred => paints.where((p) => p.maskFilter != null).length;

  /// The distinct shader-carrying paints seen so far. Paint does not override
  /// equality, so a Set compares the very objects, which is what reuse means.
  Set<Paint> get shaded =>
      paints.where((p) => p.shader != null).toSet();

  @override
  void drawPath(Path path, Paint paint) => paints.add(paint);

  @override
  void drawOval(Rect rect, Paint paint) => paints.add(paint);

  @override
  void drawCircle(Offset center, double radius, Paint paint) => paints.add(paint);

  @override
  void drawRRect(RRect rrect, Paint paint) => paints.add(paint);

  @override
  void drawArc(Rect rect, double startAngle, double sweepAngle, bool useCenter,
          Paint paint) =>
      paints.add(paint);

  @override
  void drawLine(Offset start, Offset end, Paint paint) => paints.add(paint);

  @override
  void drawShadow(Path path, Color color, double elevation,
          bool drawBehind) =>
      dropShadowed = true;

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

_PaintProbe _probe(DogPose pose) {
  final probe = _PaintProbe();
  FlatDogPainter(pose: pose).paint(probe, const Size(400, 400));
  return probe;
}

void main() {
  const resting = DogPose(bodyX: 2, tailAngle: 0.4, headTilt: 0.1);

  group('a frame costs what it should', () {
    test('nothing the dog is drawn with is blurred', () {
      final probe = _probe(resting);

      expect(probe.blurred, 0,
          reason:
              'a MaskFilter turns every shape it touches into an offscreen '
              'mask, and this runs sixty times a second on the weakest GPU '
              'the app has to survive');
    });

    test('nothing the dog is drawn with casts a shadow pass', () {
      expect(_probe(resting).dropShadowed, isFalse,
          reason: 'drawShadow is a save-layer and a blur in one call');
    });

    test('the lit gradient is built once, not once per body part', () {
      final frame = _probe(resting);

      expect(frame.shaded.length, lessThanOrEqualTo(2),
          reason:
              'eight parts each compiled their own linear gradient for the '
              'same fixed rectangle, so the shader was built eight times a '
              'frame and thrown away');
    });

    test('the next frame reuses the gradient the first one built', () {
      final painter = FlatDogPainter(pose: resting);
      final first = _PaintProbe();
      final second = _PaintProbe();

      painter.paint(first, const Size(400, 400));
      painter.paint(second, const Size(400, 400));

      expect(second.shaded.difference(first.shaded), isEmpty,
          reason: 'a steady pose should not allocate a single new shader');
    });
  });

  group('a frame that changed nothing is not painted', () {
    test('the same pose asks for no new frame', () {
      final painted = FlatDogPainter(pose: resting);

      expect(
        FlatDogPainter(pose: resting).shouldRepaint(painted),
        isFalse,
        reason: 'every tick of the clock repainted the dog even standing still',
      );
    });

    test('a pose that moved asks for one', () {
      final painted = FlatDogPainter(pose: resting);

      expect(
        FlatDogPainter(pose: const DogPose(bodyX: 9, tailAngle: 0.4, headTilt: 0.1))
            .shouldRepaint(painted),
        isTrue,
      );
    });
  });
}
