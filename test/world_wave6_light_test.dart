import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/core/models/behavior_type.dart';
import 'package:rafiq/render/dog/dog_brain.dart';
import 'package:rafiq/render/dog/dog_particles.dart';
import 'package:rafiq/render/pet_2d/room_light.dart';

/// Wave 6, world half — `WD-03` dust thrown by a moving body and `WD-05` the
/// light that moves across the floor during the day.
///
/// Both are things the *room* does, not things the animal does, and both are
/// tested the same way: sweep the input (speed, hour) and assert the output
/// changes in the direction the physical world would change it.
void main() {
  group('WD-03 dust', () {
    /// Run the brain at a steady speed for a few seconds and count puffs.
    int dustAfter({required double speed, required double seconds}) {
      final brain = DogBrain(seed: 3);
      final before = brain.particles.items
          .where((p) => p.kind == ParticleKind.dust)
          .length;
      var t = 0.0;
      const dt = 1 / 60;
      while (t < seconds) {
        brain.step(
          dt,
          behavior: BehaviorType.running,
          speed: speed,
          depthSpeed: 0,
          energy: 1,
        );
        t += dt;
      }
      final after = brain.particles.items
          .where((p) => p.kind == ParticleKind.dust)
          .length;
      return after - before;
    }

    test('a walking animal throws no dust', () {
      // Dust behind a walk reads as a broken floor, not as speed.
      expect(dustAfter(speed: 40, seconds: 4), 0);
    });

    test('a running animal throws dust', () {
      expect(dustAfter(speed: 320, seconds: 4), greaterThan(0));
    });

    test('dust comes in puffs per stride, not a cloud per frame', () {
      // Four seconds of running at 60 fps is 240 frames. A per-frame emitter
      // would fill the particle cap; a per-stride one produces a handful.
      final puffs = dustAfter(speed: 320, seconds: 4);
      expect(puffs, lessThan(40), reason: 'a continuous cloud is a cartoon');
      expect(puffs, greaterThan(0));
    });

    test('standing still throws none however long it stands', () {
      expect(dustAfter(speed: 0, seconds: 10), 0);
    });

    test('a hard landing throws dust outwards from the feet', () {
      final brain = DogBrain(seed: 5);
      brain.step(
        1 / 60,
        behavior: BehaviorType.idle,
        speed: 0,
        depthSpeed: 0,
        energy: 1,
      );
      brain.land(900);
      final dust =
          brain.particles.items.where((p) => p.kind == ParticleKind.dust);
      expect(dust, isNotEmpty);
      // Outwards, not up: the floor reacted, the animal did not dig.
      expect(
          dust.any((p) => p.velocity.dx.abs() > p.velocity.dy.abs()), isTrue);
    });

    test('being set down gently throws no dust', () {
      // Placed, not dropped. A puff for it would say the animal fell.
      final brain = DogBrain(seed: 5);
      brain.step(
        1 / 60,
        behavior: BehaviorType.idle,
        speed: 0,
        depthSpeed: 0,
        energy: 1,
      );
      brain.land(40);
      expect(
        brain.particles.items.where((p) => p.kind == ParticleKind.dust),
        isEmpty,
      );
    });

    test('dust settles and disappears', () {
      final particles = DogParticles(seed: 2);
      particles.dust(Offset.zero, count: 5);
      expect(particles.items, isNotEmpty);
      for (var i = 0; i < 120; i++) {
        particles.step(1 / 60);
      }
      expect(particles.items, isEmpty);
    });
  });

  group('WD-05 the light in the room', () {
    test('there is no sunlight at three in the morning', () {
      const light = RoomLight(hour: 3, minute: 0);
      expect(light.isDaylight, isFalse);
      expect(light.strength, 0);
      expect(light.poolOpacity, 0);
    });

    test('the pool of light crosses the floor as the day passes', () {
      // A room whose light never moves is a picture of a room.
      const morning = RoomLight(hour: 7, minute: 0);
      const noon = RoomLight(hour: 12, minute: 30);
      const evening = RoomLight(hour: 18, minute: 0);
      expect(morning.poolX, greaterThan(noon.poolX));
      expect(evening.poolX, lessThan(noon.poolX));
    });

    test('noon is brighter than either end of the day', () {
      const morning = RoomLight(hour: 7, minute: 0);
      const noon = RoomLight(hour: 12, minute: 30);
      const evening = RoomLight(hour: 18, minute: 30);
      expect(noon.strength, greaterThan(morning.strength));
      expect(noon.strength, greaterThan(evening.strength));
    });

    test('low sun reaches further into the room than high sun', () {
      // The shape changes as well as the brightness, or the light is just a
      // fading circle.
      const dawn = RoomLight(hour: 6, minute: 30);
      const noon = RoomLight(hour: 12, minute: 30);
      expect(dawn.poolReach, greaterThan(noon.poolReach));
    });

    test('the light is warm at the edges of the day and white at noon', () {
      const dawn = RoomLight(hour: 6, minute: 30);
      const noon = RoomLight(hour: 12, minute: 30);
      // Red channel higher than blue at dawn; near-equal at noon.
      final dawnGap = dawn.tint.r - dawn.tint.b;
      final noonGap = noon.tint.r - noon.tint.b;
      expect(dawnGap, greaterThan(noonGap));
    });

    test('the pool is dim enough to be light and not paint', () {
      const noon = RoomLight(hour: 12, minute: 30);
      expect(noon.poolOpacity, lessThan(0.25));
      expect(noon.poolOpacity, greaterThan(0.05));
    });

    test('minutes move the light, so it creeps instead of jumping', () {
      const a = RoomLight(hour: 10, minute: 0);
      const b = RoomLight(hour: 10, minute: 30);
      expect(a.poolX, isNot(closeTo(b.poolX, 0.001)));
      // But only slightly: half an hour is a creep, not a jump.
      expect((a.poolX - b.poolX).abs(), lessThan(0.06));
    });

    test('the pool is painted, not just computed', () {
      // The Wave 5 lesson: a painter nobody paints is a painter nobody tested.
      Picture paint(RoomLight light) {
        final recorder = PictureRecorder();
        final canvas = Canvas(recorder);
        light.paintOn(canvas, const Size(400, 700));
        return recorder.endRecording();
      }

      expect(
          () => paint(const RoomLight(hour: 12, minute: 0)), returnsNormally);
      expect(() => paint(const RoomLight(hour: 3, minute: 0)), returnsNormally);
      expect(() => paint(const RoomLight(hour: 6, minute: 0)), returnsNormally);
      expect(
          () => paint(const RoomLight(hour: 18, minute: 59)), returnsNormally);
    });

    test('a degenerate viewport does not throw', () {
      const light = RoomLight(hour: 12, minute: 0);
      for (final size in const [Size.zero, Size(1, 1), Size(0, 500)]) {
        final recorder = PictureRecorder();
        expect(
          () => light.paintOn(Canvas(recorder), size),
          returnsNormally,
        );
      }
    });
  });
}
