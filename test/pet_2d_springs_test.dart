import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/render/pet_2d/springs.dart';

void main() {
  group('SpringDamper', () {
    test('starts at its target when seeded there and does not move', () {
      final spring = SpringDamper(target: 1);

      spring.step(1 / 60);

      expect(spring.value, closeTo(1, 1e-9));
    });

    test('a displaced spring overshoots its target before settling', () {
      final spring = SpringDamper(target: 1)..setValue(0);

      var maximum = 0.0;
      for (var i = 0; i < 120; i++) {
        spring.step(1 / 60);
        if (spring.value > maximum) maximum = spring.value;
      }

      expect(
        maximum,
        greaterThan(1.0),
        reason: 'a spring must pass its target, otherwise it reads as a slide',
      );
    });

    test('settles onto the target instead of oscillating forever', () {
      final spring = SpringDamper(target: 1)..setValue(0);

      for (var i = 0; i < 600; i++) {
        spring.step(1 / 60);
      }

      expect(spring.value, closeTo(1, 0.01));
      expect(spring.velocity, closeTo(0, 0.05));
    });

    test('a critically damped spring does not overshoot', () {
      final spring = SpringDamper(target: 1, dampingRatio: 1.0)..setValue(0);

      var maximum = 0.0;
      for (var i = 0; i < 240; i++) {
        spring.step(1 / 60);
        if (spring.value > maximum) maximum = spring.value;
      }

      expect(maximum, lessThanOrEqualTo(1.0 + 1e-9));
    });

    test('stays finite across a long run and a moving target', () {
      final spring = SpringDamper(target: 0);

      for (var i = 0; i < 3000; i++) {
        spring.target = (i % 7).toDouble();
        spring.step(1 / 60);
        expect(spring.value.isFinite, isTrue);
        expect(spring.velocity.isFinite, isTrue);
      }
    });

    test('an impulse injects velocity so a strike reads immediately', () {
      final spring = SpringDamper(target: 0);

      spring.impulse(4);

      expect(spring.velocity, greaterThan(0));
    });

    test('is deterministic: identical inputs give identical output', () {
      final a = SpringDamper(target: 0.5)..setValue(-0.2);
      final b = SpringDamper(target: 0.5)..setValue(-0.2);

      for (var i = 0; i < 90; i++) {
        a.step(1 / 60);
        b.step(1 / 60);
      }

      expect(a.value, b.value);
    });
  });

  group('Oscillator', () {
    test('stays inside its amplitude', () {
      final oscillator = Oscillator(frequencyHz: 2, amplitude: 0.25);

      var maximum = 0.0;
      for (var i = 0; i < 600; i++) {
        oscillator.step(1 / 60);
        final magnitude = oscillator.value.abs();
        if (magnitude > maximum) maximum = magnitude;
      }

      expect(maximum, lessThanOrEqualTo(0.25 + 1e-9));
    });

    test('is periodic at roughly the requested frequency', () {
      final oscillator = Oscillator(
        frequencyHz: 1,
        phase: OscillatorPhase.sine,
      );

      // One full period at 1 Hz.
      for (var i = 0; i < 60; i++) {
        oscillator.step(1 / 60);
      }

      expect(oscillator.value, closeTo(0, 0.05));
    });

    test('a different phase produces a different wave', () {
      final sine = Oscillator(frequencyHz: 1, phase: OscillatorPhase.sine);
      final triangle = Oscillator(
        frequencyHz: 1,
        phase: OscillatorPhase.triangle,
      );

      for (var i = 0; i < 7; i++) {
        sine.step(1 / 60);
        triangle.step(1 / 60);
      }

      expect(sine.value, isNot(closeTo(triangle.value, 1e-6)));
    });

    test('restarting the phase is reproducible', () {
      final oscillator = Oscillator(frequencyHz: 1.5, amplitude: 0.4);

      for (var i = 0; i < 23; i++) {
        oscillator.step(1 / 60);
      }
      final first = oscillator.value;
      oscillator.restart();

      expect(
        oscillator.value,
        Oscillator(frequencyHz: 1.5, amplitude: 0.4).value,
      );
      for (var i = 0; i < 23; i++) {
        oscillator.step(1 / 60);
      }
      expect(oscillator.value, closeTo(first, 1e-12));
    });
  });

  group('blink schedule', () {
    test('eyes are open for most of the cycle', () {
      final blink = BlinkSchedule(period: 3, duration: 0.12);

      var closedFrames = 0;
      const frames = 1800; // 30 s at 60 fps
      for (var i = 0; i < frames; i++) {
        if (blink.opennessAt(i / 60) < 0.5) closedFrames++;
      }

      expect(
        closedFrames / frames,
        lessThan(0.1),
        reason: 'blinking is punctuation, not the default',
      );
    });

    test('eyes do close inside any two periods', () {
      final blink = BlinkSchedule(period: 3, duration: 0.12);

      // The spacing jitters, so a blink is no longer guaranteed inside one
      // period; what has to hold is that the dog never stops blinking for long.
      for (var start = 0.0; start < 30; start += 3) {
        var closed = false;
        for (var t = start; t < start + 6; t += 1 / 60) {
          if (blink.opennessAt(t) < 0.2) closed = true;
        }
        expect(
          closed,
          isTrue,
          reason: 'no blink happened in the $start..${start + 6}s window',
        );
      }
    });

    test('openness never leaves 0..1', () {
      final blink = BlinkSchedule(period: 2.5, duration: 0.15);

      for (var t = 0.0; t < 60; t += 1 / 60) {
        final openness = blink.opennessAt(t);
        expect(openness, inInclusiveRange(0, 1));
      }
    });
  });

  group('squash and stretch', () {
    test('preserves area so the pet does not gain or lose mass', () {
      final deformed = deform(0.25);

      expect(deformed.scaleX * deformed.scaleY, closeTo(1, 1e-9));
    });

    test('a positive amount squashes vertically and widens', () {
      final deformed = deform(0.25);

      expect(deformed.scaleY, lessThan(1));
      expect(deformed.scaleX, greaterThan(1));
    });

    test('a negative amount stretches instead of squashing', () {
      final stretched = deform(-0.3);

      expect(stretched.scaleY, greaterThan(1));
      expect(stretched.scaleX, lessThan(1));
      expect(
        stretched.scaleX * stretched.scaleY,
        closeTo(1, 1e-9),
        reason: 'area is preserved whichever way it goes',
      );
    });

    test('squash and stretch move in opposite directions', () {
      final squashed = deform(0.3);
      final stretched = deform(-0.3);

      expect(squashed.scaleY, lessThan(1));
      expect(stretched.scaleY, greaterThan(1));
      expect(squashed.scaleY, lessThan(stretched.scaleY));
    });
  });

  group('noise', () {
    test('stays bounded', () {
      final wobble = ValueNoise(seed: 7, amplitude: 0.2);

      for (var t = 0.0; t < 20; t += 1 / 60) {
        expect(wobble.at(t), inInclusiveRange(-0.2001, 0.2001));
      }
    });

    test('is a pure function of time', () {
      final wobble = ValueNoise(seed: 3, amplitude: 0.5);

      expect(wobble.at(1.234), wobble.at(1.234));
    });

    test('different seeds decorrelate the output', () {
      final a = ValueNoise(seed: 1, amplitude: 1);
      final b = ValueNoise(seed: 2, amplitude: 1);

      final same = <bool>[];
      for (var t = 0.0; t < 10; t += 1 / 60) {
        same.add((a.at(t) - b.at(t)).abs() < 1e-9);
      }

      expect(same.where((value) => value).length, lessThan(same.length ~/ 2));
    });
  });
}
