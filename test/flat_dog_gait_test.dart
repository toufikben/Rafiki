import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/render/pet_2d/flat_dog_gait.dart';
import 'package:rafiq/render/pet_2d/springs.dart';

/// The leg is one segment hinged at the hip, so its paw sweeps the ground at a
/// speed set by the gait clock while the body travels at a speed set by the
/// behaviour engine. Nothing tied the two together: a paw could move sideways
/// against its own step, which is what reads as skating. The gait clock has to
/// be derived from the distance the body actually covers.
void main() {
  group('gait', () {
    test('one cycle sweeps the ground the body travels in the same time', () {
      const pxPerSecond = 40.0;
      final hz = gaitFrequencyHz(pxPerSecond, scale: 1);

      expect(hz * pawGroundTravelPx(scale: 1), closeTo(pxPerSecond, 0.001));
    });

    test('a standing dog has no stride to time', () {
      expect(gaitFrequencyHz(0, scale: 1), 0);
    });

    test('the same step reads faster on a bigger animal', () {
      expect(
        gaitFrequencyHz(40, scale: 2),
        closeTo(gaitFrequencyHz(40, scale: 1) / 2, 0.001),
      );
    });

    test('a teleport does not spin the legs at an absurd rate', () {
      expect(gaitFrequencyHz(100000, scale: 1), lessThanOrEqualTo(maxGaitHz));
    });

    test('the paw sweep is measured with the leg the painter draws', () {
      // Forward over half a cycle, back over the other: four times the peak
      // swing, times the reach of the leg that carries it.
      expect(
        pawGroundTravelPx(scale: 1),
        closeTo(4 * maxLegSwingRad * legLengthPx, 0.001),
      );
    });
  });

  group('Oscillator.stepCycles', () {
    test('advances by cycles, so a distance-driven clock ignores seconds', () {
      for (final cycles in [0.1, 0.25, 0.5, 0.9]) {
        final slow =
            Oscillator(frequencyHz: 0.5, phase: OscillatorPhase.triangle)
              ..stepCycles(cycles);
        final fast = Oscillator(
          frequencyHz: 7,
          phase: OscillatorPhase.triangle,
        )..stepCycles(cycles);

        expect(slow.value, closeTo(fast.value, 0.0001));
      }
    });

    test('a whole cycle returns the wave to where it started', () {
      final oscillator = Oscillator(frequencyHz: 1.6)..step(0.37);
      final value = oscillator.value;
      oscillator.stepCycles(1);

      expect(oscillator.value, closeTo(value, 0.0001));
    });
  });
}
