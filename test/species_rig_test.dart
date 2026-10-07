import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/core/models/behavior_type.dart';
import 'package:rafiq/render/dog/dog_brain.dart';
import 'package:rafiq/render/dog/dog_look.dart';
import 'package:rafiq/render/dog/dog_rig.dart';

void main() {
  for (final kind in PetKind.values) {
    group(kind.name, () {
      test('standing still, the paws rest on the ground', () {
        final b = DogBrain(seed: 2, kind: kind);
        for (var i = 0; i < 120; i++) {
          b.step(1 / 60, behavior: BehaviorType.idle);
        }
        final s = b.skeleton;
        expect(s.isFinite, isTrue);
        for (final leg in [s.frontNear, s.backNear]) {
          expect(leg.paw.dy, closeTo(0, 2.5), reason: '${kind.name} paw on the ground');
        }
      });

      test('every gait, posture and action keeps the skeleton sane', () {
        final b = DogBrain(seed: 5, kind: kind);
        for (final behavior in BehaviorType.values) {
          for (var i = 0; i < 90; i++) {
            b.step(1 / 60, behavior: behavior, speed: behavior == BehaviorType.running ? 170 : 60);
            expect(b.skeleton.isFinite, isTrue, reason: '${kind.name} $behavior');
          }
        }
        for (final a in ['feed', 'drink', 'play', 'pet', 'clean', 'sleep', 'refuse', 'evolved']) {
          b.react(a);
          for (var i = 0; i < 60; i++) {
            b.step(1 / 60, behavior: BehaviorType.idle);
          }
          expect(b.skeleton.isFinite, isTrue, reason: '${kind.name} $a');
        }
        expect(b.skeleton.tail.length, SpeciesProportions.of(kind).tailSegments + 1);
      });
    });
  }

  test('a rabbit rises and falls with every hop', () {
    final b = DogBrain(seed: 3, kind: PetKind.bunny);
    var low = 0.0;
    var high = -1000.0;
    for (var i = 0; i < 240; i++) {
      b.step(1 / 60, behavior: BehaviorType.walking, speed: 60);
      if (i < 60) continue;
      final h = -b.skeleton.hip.dy;
      low = low == 0 ? h : (h < low ? h : low);
      high = h > high ? h : high;
    }
    expect(high - low, greaterThan(5), reason: 'the hop lifts the body');
  });

  test('looks: each species gets its own coats; old pets stay classic', () {
    expect(DogLook.fromSeed(-9223372036854775808).coatId, 'caramel');
    expect(DogLook.coatsFor(PetKind.cat).map((c) => c.id), contains('siamese'));
    expect(DogLook.fromSeed(42, kind: PetKind.cat).kind, PetKind.cat);
    expect(DogLook.fromSeed(42, kind: PetKind.cat).perkyEars, isTrue);
    expect(DogLook.fromSeed(7, kind: PetKind.bunny).kind, PetKind.bunny);
    expect(PetKind.of('cat'), PetKind.cat);
    expect(PetKind.of('anything'), PetKind.dog);
  });
}
