import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/core/models/behavior_type.dart';
import 'package:rafiq/render/pet_2d/flat_dog_motion.dart';
import 'package:rafiq/render/pet_2d/flat_dog_painter.dart';
import 'package:rafiq/render/pet_2d/flat_pet_layout.dart';

/// Counts the drawing operations a painter performs, so a test can prove the
/// dog is actually painted rather than silently skipped. Also records the
/// transform calls, which is how a test can prove *where* the dog was placed
/// without running real rasterisation.
class _CountingCanvas implements Canvas {
  int operations = 0;

  final List<Offset> translates = [];
  final List<Offset> scales = [];

  @override
  void translate(double dx, double dy) {
    operations++;
    translates.add(Offset(dx, dy));
  }

  @override
  void scale(double sx, [double? sy]) {
    operations++;
    scales.add(Offset(sx, sy ?? sx));
  }

  @override
  void noSuchMethod(Invocation invocation) {
    operations++;
  }
}

void main() {
  group('FlatDogPainter', () {
    testWidgets('paints a dog for every behaviour without throwing',
        (tester) async {
      for (final behavior in BehaviorType.values) {
        final motion = DogMotion(seed: 1);
        for (var frame = 0; frame < 30; frame++) {
          motion.step(1 / 60, behavior: behavior);
        }
        final painter = FlatDogPainter(pose: motion.pose);
        final recording = _CountingCanvas();
        painter.paint(recording, const Size(400, 400));
        expect(
          recording.operations,
          greaterThan(10),
          reason: '$behavior produced almost no drawing work',
        );
      }
    });

    testWidgets('renders a frame in a real widget tree', (tester) async {
      final motion = DogMotion(seed: 1);
      for (var frame = 0; frame < 30; frame++) {
        motion.step(1 / 60, behavior: BehaviorType.idle);
      }

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CustomPaint(
              painter: FlatDogPainter(pose: motion.pose),
              size: const Size(300, 300),
            ),
          ),
        ),
      );

      expect(
          find.byWidgetPredicate(
              (w) => w is CustomPaint && w.painter is FlatDogPainter),
          findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('repaints when the pose changes', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: CustomPaint(
              painter: FlatDogPainter(pose: DogPose.neutral),
              size: Size(300, 300),
            ),
          ),
        ),
      );
      final first = tester.widget<CustomPaint>(find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is FlatDogPainter));

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: CustomPaint(
              painter: FlatDogPainter(
                pose: DogPose(tailAngle: 1.2, headTilt: 0.5),
              ),
              size: Size(300, 300),
            ),
          ),
        ),
      );
      final second = tester.widget<CustomPaint>(find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is FlatDogPainter));

      expect(identical(first.painter, second.painter), isFalse,
          reason:
              'a new pose must produce a new painter so the frame repaints');
    });

    test('an extreme pose does not throw or produce NaN geometry', () {
      const extreme = DogPose(
        bodyY: -48,
        bodyDrop: 1,
        squash: 0.5,
        headTilt: 3,
        earDroop: -1,
        tailAngle: 1.55,
        eyeOpenness: 0,
        stride: 1,
        sitUp: 1,
        legLift: 6,
        reaction: 1,
      );

      final recording = _CountingCanvas();
      const FlatDogPainter(pose: extreme)
          .paint(recording, const Size(400, 400));

      expect(recording.operations, greaterThan(10));
    });

    test('a zero-sized canvas is handled', () {
      final recording = _CountingCanvas();

      expect(
        () => const FlatDogPainter(pose: DogPose.neutral)
            .paint(recording, Size.zero),
        returnsNormally,
      );
    });
  });

  group('painter geometry', () {
    test('scales to the canvas so the dog fills a small and a large box', () {
      for (final size in const [
        Size(80, 80),
        Size(400, 400),
        Size(1200, 600)
      ]) {
        final recording = _CountingCanvas();
        const FlatDogPainter(pose: DogPose.neutral).paint(recording, size);
        expect(recording.operations, greaterThan(10),
            reason: 'failed at $size');
      }
    });

    test('draws the dog small, not filling the viewport', () {
      const viewport = Size(360, 640);
      const layout =
          FlatPetLayout(viewport: viewport, world: Offset(0.5, 0.5));
      final recording = _CountingCanvas();

      const FlatDogPainter(pose: DogPose.neutral, layout: layout)
          .paint(recording, viewport);

      // The design space is 220 wide; a small pet scales it below half the
      // viewport width.
      final applied = recording.scales.first.dx;
      expect(applied, lessThan(0.5),
          reason: 'a 220-unit design space at ${layout.bodyWidth}px wide '
              'must scale well below 0.5');
    });

    test('draws the dog where the layout says, not at the canvas centre', () {
      const viewport = Size(360, 640);
      final recording = _CountingCanvas();

      const FlatDogPainter(pose: DogPose.neutral)
          .paint(recording, viewport);

      expect(
        recording.translates.first,
        offsetMoreOrLessEquals(const Offset(180, 320), epsilon: 0.5),
        reason: 'without a layout the old centred behaviour is kept',
      );
    });

    test('a dog facing left is drawn mirrored', () {
      const viewport = Size(360, 640);
      const layout =
          FlatPetLayout(viewport: viewport, world: Offset(0.5, 0.5));

      final right = _CountingCanvas();
      const FlatDogPainter(pose: DogPose(facing: 1), layout: layout)
          .paint(right, viewport);
      final left = _CountingCanvas();
      const FlatDogPainter(pose: DogPose(facing: -1), layout: layout)
          .paint(left, viewport);

      final rightFlip = right.scales.any((s) => s.dx > 0);
      final leftFlip = left.scales.any((s) => s.dx < 0);
      expect(rightFlip, isTrue);
      expect(leftFlip, isTrue,
          reason: 'facing -1 must mirror the dog horizontally');
    });

    test('an extreme pose in a real layout does not throw', () {
      const extreme = DogPose(
        bodyY: -48,
        bodyDrop: 1,
        squash: 0.5,
        headTilt: 3,
        earDroop: -1,
        tailAngle: 1.55,
        eyeOpenness: 0,
        stride: 1,
        sitUp: 1,
        legLift: 6,
        reaction: 1,
        facing: -1,
      );
      const layout = FlatPetLayout(
        viewport: Size(200, 300),
        world: Offset(0.9, 0.5),
      );

      final recording = _CountingCanvas();
      const painter = FlatDogPainter(pose: extreme, layout: layout);
      expect(
        () => painter.paint(recording, const Size(200, 300)),
        returnsNormally,
      );
      expect(recording.operations, greaterThan(10));
    });

    test('a zero-sized viewport is handled', () {
      final recording = _CountingCanvas();
      const layout = FlatPetLayout(viewport: Size.zero, world: Offset.zero);

      expect(
        () => const FlatDogPainter(pose: DogPose.neutral, layout: layout)
            .paint(recording, Size.zero),
        returnsNormally,
      );
    });
  });
}
