import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/core/models/behavior_type.dart';
import 'package:rafiq/render/dog/dog_brain.dart';
import 'package:rafiq/render/dog/dog_rig.dart';

/// `reduceMotion` has to change the simulation, not just a stored flag.
///
/// The settings screen can write the value and the test for it can pass while
/// the pet keeps walking: a setting with no reader is decoration, and this
/// project has shipped that mistake before. So this asserts on the gait phase,
/// which only advances when the body is really moving.
void main() {
  /// Runs the brain forward at a real walking speed and returns the gait
  /// phase's fractional part, which is the thing that makes feet move.
  double phaseAfter(DogBrain brain, {int ticks = 60}) {
    for (var i = 0; i < ticks; i++) {
      brain.step(
        1 / 60,
        behavior: BehaviorType.walking,
        speed: 120,
      );
    }
    return brain.debugGaitPhase;
  }

  test('a walking pet advances its gait phase', () {
    final brain = DogBrain(seed: 11, kind: PetKind.dog);
    final before = brain.debugGaitPhase;
    phaseAfter(brain);
    expect(brain.debugGaitPhase, isNot(before));
  });

  test('stillBody freezes the gait phase despite a walking speed', () {
    final brain = DogBrain(seed: 11, kind: PetKind.dog)..stillBody = true;
    final before = brain.debugGaitPhase;
    phaseAfter(brain);
    // Exactly unchanged: the branch returns before the phase is touched, so
    // there is no drift to accumulate over a long session.
    expect(brain.debugGaitPhase, before);
  });

  test('stilling the body stops the gait amount too', () {
    final brain = DogBrain(seed: 11, kind: PetKind.dog);
    phaseAfter(brain, ticks: 30);
    expect(brain.debugGaitAmount, greaterThan(0),
        reason: 'the setup must actually get the pet walking');
    brain.stillBody = true;
    // `_gaitAmount` is a critically damped spring at stiffness 40, so its
    // value decays as (1 + wt)e^-wt with w = sqrt(40): a full second only
    // reaches 0.014, and the legs are still visibly stepping at that size.
    // Two seconds takes it under a hundredth, which is where the stride has
    // stopped being something an eye can see.
    phaseAfter(brain, ticks: 130);
    expect(brain.debugGaitAmount, lessThan(0.01),
        reason: 'the stride amplitude must fall away, or the legs keep '
            'animating on the spot');
  });

  test('clearing stillBody lets the pet move again', () {
    final brain = DogBrain(seed: 11, kind: PetKind.dog)..stillBody = true;
    phaseAfter(brain, ticks: 30);
    final frozen = brain.debugGaitPhase;
    brain.stillBody = false;
    phaseAfter(brain, ticks: 30);
    expect(brain.debugGaitPhase, isNot(frozen),
        reason: 'the setting must be reversible without rebuilding the brain');
  });

  test('the default is a moving pet', () {
    // The setting was added later; everyone who never touches it must get the
    // animal they already had.
    final brain = DogBrain(seed: 11, kind: PetKind.dog);
    expect(brain.stillBody, isFalse);
  });
}
