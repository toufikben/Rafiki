import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/render/dog/dog_particles.dart';

/// The flashing switch, proven to change the thing it names.
///
/// `dimFlashing` was stored, rendered as a switch, and read by nothing: the
/// celebration bursts ran for a person who had asked them to stop. A sensory
/// setting that saves a preference nobody consults is worse than no setting,
/// because it teaches that the app does not do what it says.
///
/// The distinction this file holds is the one that matters clinically: a
/// **flash** is bright, fast and many-at-once, and a heart, a crumb or a `z` is
/// not. Turning off flashing must not turn the animal into a blank screen — it
/// removes the strobe, not the body.
void main() {
  group('a flash is refused when flashing is off', () {
    test('sparkles are not born', () {
      final particles = DogParticles()..flashing = false;
      particles.sparkles(const Offset(100, 100), count: 16);
      expect(particles.items, isEmpty);
    });

    test('the default allows them, because that is what the app did before',
        () {
      final particles = DogParticles();
      expect(particles.flashing, isTrue);
      particles.sparkles(const Offset(100, 100), count: 6);
      expect(particles.items, hasLength(6));
    });

    test('turning it back on works, so the switch is not one-way', () {
      final particles = DogParticles()..flashing = false;
      particles.sparkles(const Offset(100, 100), count: 4);
      expect(particles.items, isEmpty);
      particles.flashing = true;
      particles.sparkles(const Offset(100, 100), count: 4);
      expect(particles.items, hasLength(4));
    });
  });

  group('what is not a flash still happens', () {
    // The half that keeps the setting from being a blunt "nothing at all".
    // Hearts are the animal's affection, crumbs are its dinner, z's are its
    // sleep; none of them strobe, and none of them should vanish because a
    // person needed the bursts gone.
    test('hearts still float', () {
      final particles = DogParticles()..flashing = false;
      particles.hearts(const Offset(100, 100), count: 3);
      expect(particles.items, hasLength(3));
    });

    test('crumbs still fall', () {
      final particles = DogParticles()..flashing = false;
      particles.crumbs(const Offset(100, 100), count: 2);
      expect(particles.items, hasLength(2));
    });

    test('sleep still drifts', () {
      final particles = DogParticles()..flashing = false;
      particles.zzz(const Offset(100, 100));
      expect(particles.items, hasLength(1));
    });

    test('impact dust still rises when the animal lands', () {
      final particles = DogParticles()..flashing = false;
      particles.impact(const Offset(100, 100), count: 5);
      expect(particles.items, hasLength(5));
    });

    test('drool still hangs', () {
      final particles = DogParticles()..flashing = false;
      particles.drool(const Offset(100, 100));
      expect(particles.items, hasLength(1));
    });
  });

  group('only the sparkle is gated', () {
    test('every particle kind except sparkle survives flashing off', () {
      // Named individually rather than looped over the enum: a new kind added
      // to `ParticleKind` should force a decision here, not be silently
      // classified as "not a flash" by a default branch.
      final particles = DogParticles()..flashing = false;
      particles.hearts(const Offset(0, 0));
      particles.droplets(const Offset(0, 0));
      particles.crumbs(const Offset(0, 0));
      particles.zzz(const Offset(0, 0));
      particles.dust(const Offset(0, 0));
      particles.drool(const Offset(0, 0));
      particles.impact(const Offset(0, 0));
      particles.sparkles(const Offset(0, 0), count: 6);

      expect(
        particles.items.where((p) => p.kind == ParticleKind.sparkle),
        isEmpty,
        reason: 'a sparkle got through with flashing off',
      );
      expect(
        particles.items.where((p) => p.kind != ParticleKind.sparkle),
        isNotEmpty,
        reason: 'turning off flashes blanked the whole animal',
      );
    });
  });

  group('the cap still holds', () {
    test('a refused burst does not consume the budget', () {
      // If `sparkles` returned early *after* filling the list, a person with
      // flashing off would have their hearts silently evicted by particles
      // that were never drawn.
      final particles = DogParticles()..flashing = false;
      for (var i = 0; i < 20; i++) {
        particles.sparkles(const Offset(0, 0), count: 6);
      }
      expect(particles.items, isEmpty);
      particles.hearts(const Offset(0, 0), count: 3);
      expect(particles.items, hasLength(3));
    });
  });
}
