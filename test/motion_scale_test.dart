import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/render/dog/dog_brain.dart';

/// `AT-03`: the animal's own motion is a range, not a switch.
///
/// The binary `reduceMotion` switch offered "all of it" or "none of it". For a
/// child who can tolerate slow movement but not fast — which is not a rare
/// profile, it is one of the more common ones — neither of those is a setting
/// they can live with. `motionScale` is the third option.
void main() {
  final source = File('lib/render/dog/dog_brain.dart').readAsStringSync();

  group('the scale is a number the brain actually holds', () {
    test('a fresh brain moves fully', () {
      // Default 1.0, not 0.5: the app must not become calmer for everyone
      // because one child needed it calmer.
      expect(DogBrain().motionScale, 1.0);
    });

    test('the scale is clamped, not trusted', () {
      // A negative value would invert the gait and a value above 1 would make
      // the animal faster than the engine thinks it is going. The clamp is on
      // the private getter the drawing reads, so no call site has to remember.
      final brain = DogBrain()..motionScale = -5;
      expect(brain.debugMotion, 0.0);
      brain.motionScale = 12;
      expect(brain.debugMotion, 1.0);
      brain.motionScale = 0.5;
      expect(brain.debugMotion, 0.5);
    });

    test('zero on the scale is the same thing the old switch did', () {
      // One code path, not two that could disagree about what "no motion"
      // means. `_frozen` is true for either input.
      final stilled = DogBrain()..stillBody = true;
      final scaled = DogBrain()..motionScale = 0;
      expect(stilled.debugFrozen, isTrue);
      expect(scaled.debugFrozen, isTrue,
          reason: 'slider at 0 must freeze the body, not merely slow it');
      final normal = DogBrain();
      expect(normal.debugFrozen, isFalse);
    });
  });

  group('the scale reaches the gait, and only the gait', () {
    test('the gait target is multiplied by the scale', () {
      // The check is on the source because the gait target is computed inside
      // a per-frame simulation step with no seam a unit test can drive. What
      // matters is that the multiplier is applied where the target is *set*,
      // not to the spring's value after the fact — a damper corrected every
      // frame rings.
      final target = source.indexOf('_gaitAmount.target = standing');
      expect(target, isNot(-1));
      final line = source.substring(target, source.indexOf(';', target));
      expect(
        line.contains('_motion'),
        isTrue,
        reason: 'the gait ignores the slider, so half motion is still full '
            'motion',
      );
    });

    test('the gait phase rate is scaled by the same number', () {
      // Amount and phase must move together or the feet slide: a smaller
      // stride drawn at the full cadence is the classic moonwalk bug.
      final phase = source.indexOf('_gaitPhase += ground');
      expect(phase, isNot(-1));
      final line = source.substring(phase, source.indexOf(';', phase));
      expect(line.contains('_motion'), isTrue,
          reason: 'scaling the amount but not the phase makes the feet slide');
    });

    test('the animal position is not scaled', () {
      // A half-speed position is lag, not calmness. Only the drawing scales.
      final update = source.indexOf('void _updateGait');
      expect(update, isNot(-1));
      final body = source.substring(update, update + 2000);
      expect(
        body.contains('position * _motion') || body.contains('* _motion)'),
        isFalse,
        reason: 'the scale leaked into the animal\'s position',
      );
    });
  });

  group('the setting is saved and read', () {
    test('the home screen applies it, honouring the old switch', () {
      // `reduceMotion` is what a row saved by the previous build has. Taking
      // the smaller of the two is what stops an upgrade from handing full
      // motion back to someone who had turned it off.
      final home = File('lib/features/home/home_screen.dart').readAsStringSync();
      expect(home.contains('_brain.motionScale = s.motionScale'), isTrue);
      expect(
        home.contains('s.reduceMotion ? 0.0 : s.motionScale'),
        isTrue,
        reason: 'the upgrade path ignores the old switch, so a person who had '
            'motion off gets it back on update',
      );
    });

    test('the settings screen offers three values, not a switch', () {
      final settings =
          File('lib/features/settings/settings_screen.dart').readAsStringSync();
      expect(settings.contains('SegmentedButton<int>'), isTrue);
      expect(settings.contains('s.motionScale = value'), isTrue);
      // The old switch wrote `reduceMotion` alone; it must now also keep the
      // two fields in step so nothing reads one and sees a contradiction.
      expect(settings.contains('s.reduceMotion = value <= 0.0'), isTrue);
    });

    test('the schema offset of every older field is untouched', () {
      // The whole `zz`/`zzz` naming rule exists for this one assertion.
      final generated =
          File('lib/core/models/app_settings.g.dart').readAsStringSync();
      expect(generated.contains('offsets[11], object.soundEnabled'), isTrue);
      expect(generated.contains('offsets[17], object.reduceMotion'), isTrue);
      expect(generated.contains('offsets[21], object.spontaneousSounds'),
          isTrue);
      expect(generated.contains('offsets[22], object.motionScale'), isTrue);
    });
  });
}
