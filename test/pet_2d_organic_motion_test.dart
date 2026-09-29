import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/core/models/behavior_type.dart';
import 'package:rafiq/render/pet_2d/flat_dog_motion.dart';
import 'package:rafiq/render/pet_2d/flat_dog_painter.dart';
import 'package:rafiq/render/pet_2d/springs.dart';

/// Records every path a painter draws and returns how much ground they cover,
/// so a test can prove a pose channel reached the canvas without rasterising
/// anything. Two poses that differ only in one channel must move ink.
class _PathAreaCanvas implements Canvas {
  double _area = 0;
  double _rightMost = -double.infinity;

  double get paintedArea => _area;

  /// The front edge of everything drawn. The muzzle is the dog's rightmost part
  /// in the design space, so this is where its nose ended up.
  double get frontEdge => _rightMost;

  @override
  void drawPath(Path path, Paint paint) {
    final bounds = path.getBounds();
    _area += bounds.width * bounds.height;
    if (bounds.right > _rightMost) _rightMost = bounds.right;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

double _inkFor(DogPose pose) {
  final canvas = _PathAreaCanvas();
  FlatDogPainter(pose: pose).paint(canvas, const Size(400, 400));
  return canvas.paintedArea;
}

/// How far forward the dog's ink reaches, in the 400x400 canvas the tests paint
/// into. Bigger means the nose is further forward.
double _frontFor(DogPose pose) {
  final canvas = _PathAreaCanvas();
  FlatDogPainter(pose: pose).paint(canvas, const Size(400, 400));
  return canvas.frontEdge;
}

/// The moments a blink starts, sampled at 60 fps.
List<double> _blinkOnsets(BlinkSchedule blink, {double seconds = 90}) {
  final onsets = <double>[];
  var open = true;
  for (var t = 0.0; t < seconds; t += 1 / 60) {
    final isOpen = blink.opennessAt(t) > 0.5;
    if (open && !isOpen) onsets.add(t);
    open = isOpen;
  }
  return onsets;
}

void main() {
  group('blinking is not a clock', () {
    test('consecutive blinks are not evenly spaced', () {
      final blink = BlinkSchedule(period: 3.4, duration: 0.11, seed: 7);

      final onsets = _blinkOnsets(blink);
      expect(onsets.length, greaterThan(8),
          reason: 'a 90 s window should hold several blinks');

      final gaps = <double>[];
      for (var i = 1; i < onsets.length; i++) {
        gaps.add(onsets[i] - onsets[i - 1]);
      }
      final spread = gaps.reduce(math.max) - gaps.reduce(math.min);

      expect(
        spread,
        greaterThan(0.6),
        reason: 'gaps $gaps are a metronome, not an animal',
      );
    });

    test('a blink is sometimes followed straight away by another', () {
      final blink = BlinkSchedule(period: 3.4, duration: 0.11, seed: 7);

      final onsets = _blinkOnsets(blink);
      var shortest = double.infinity;
      for (var i = 1; i < onsets.length; i++) {
        shortest =
            onsets[i] - onsets[i - 1] < shortest ? onsets[i] - onsets[i - 1] : shortest;
      }

      expect(
        shortest,
        lessThan(1.0),
        reason: 'no double blink in 90 s; real lids blink in pairs',
      );
    });

    test('the eyes still close often enough to read as awake', () {
      final blink = BlinkSchedule(period: 3.4, duration: 0.11, seed: 7);

      final onsets = _blinkOnsets(blink, seconds: 60);
      var longestGap = onsets.first;
      for (var i = 1; i < onsets.length; i++) {
        longestGap =
            onsets[i] - onsets[i - 1] > longestGap ? onsets[i] - onsets[i - 1] : longestGap;
      }

      expect(longestGap, lessThan(3.4 * 2.2),
          reason: 'jitter may stretch a gap, not swallow the blink');
    });
  });

  group('the two sides of the dog are not mirrors', () {
    test('the ears never move in lockstep', () {
      final motion = DogMotion(seed: 1);
      var apart = 0.0;
      for (var frame = 0; frame < 600; frame++) {
        if (frame == 120) motion.pat();
        motion.step(1 / 60, behavior: BehaviorType.idle);
        apart = motion.pose.earFlick.abs() > apart
            ? motion.pose.earFlick.abs()
            : apart;
      }

      expect(
        apart,
        greaterThan(0.05),
        reason: 'both ears trace one curve, so the head reads as a wind-up toy',
      );
    });
  });

  group('a tail is a chain, not a hinge', () {
    test('the base of the tail moves before the tip', () {
      final motion = DogMotion(seed: 1);
      for (var frame = 0; frame < 120; frame++) {
        motion.step(1 / 60, behavior: BehaviorType.idle);
      }
      final base = motion.pose.tailAngle;
      final tip = motion.pose.tailTip;

      motion.drag(1);
      motion.step(1 / 60, behavior: BehaviorType.idle);

      expect(
        (motion.pose.tailAngle - base).abs(),
        greaterThan((motion.pose.tailTip - tip).abs() * 3),
        reason: 'the whole tail swings as one rigid piece',
      );
    });

    test('the tip lags the base through a wag', () {
      final motion = DogMotion(seed: 1);
      var peaksLater = false;
      var previousBase = 0.0;
      var previousTip = 0.0;
      for (var frame = 0; frame < 240; frame++) {
        if (frame % 40 == 0) motion.drag(frame.isOdd ? 1 : -1);
        motion.step(1 / 60, behavior: BehaviorType.idle);
        final base = motion.pose.tailAngle;
        final tip = motion.pose.tailTip;
        // The base has already turned round while the tip is still travelling
        // after it — that reversal against each other is the wave.
        if ((base - previousBase) * (tip - previousTip) < 0 &&
            (base - previousBase).abs() > 1e-4) {
          peaksLater = true;
        }
        previousBase = base;
        previousTip = tip;
      }

      expect(peaksLater, isTrue,
          reason: 'no frame ever shows the tip moving against the base');
    });

    test('the painter bends the tail where the pose says', () {
      // tailMid and tailTip are bends against the segment before them, so a
      // pose without them lies along the resting curl and a pose with them
      // has to put ink somewhere else.
      const relaxed = DogPose(tailAngle: 0.8, headTilt: 0.2);
      const lashed = DogPose(
          tailAngle: 0.8, tailMid: -0.6, tailTip: -0.9, headTilt: 0.2);

      expect(_inkFor(lashed), isNot(closeTo(_inkFor(relaxed), 1.0)),
          reason: 'tailMid and tailTip never reach the canvas');
    });
  });

  group('a pat leaves a mark', () {
    test('the reaction channel reaches the canvas', () {
      const resting = DogPose();
      const startled = DogPose(reaction: 0.7);

      expect(
        _inkFor(startled),
        isNot(closeTo(_inkFor(resting), 1.0)),
        reason: 'nothing draws pose.reaction, so a pat is invisible',
      );
    });

    test('a flinch draws the nose back and a shove sends it forward', () {
      // The sign is the whole meaning of the channel: pat() impulses it
      // positive and drag() negative, so positive has to read as the head
      // pulling away from the hand and negative as leaning into the pull.
      final resting = _frontFor(const DogPose());

      expect(_frontFor(const DogPose(reaction: 0.7)), lessThan(resting),
          reason: 'a flinch should take the muzzle away from the hand');
      expect(_frontFor(const DogPose(reaction: -0.7)), greaterThan(resting),
          reason: 'being dragged should lean the dog into the pull');
    });
  });
}
