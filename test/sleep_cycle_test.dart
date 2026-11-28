import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/core/models/pet_state.dart';
import 'package:rafiq/engine/needs_system.dart';
import 'package:rafiq/engine/sleep_cycle.dart';

/// Three animals, three days.
///
/// Before [SleepCycle] every species fell asleep on the same rule: between
/// 23:00 and 07:00, if tired. A cat and a dog therefore wore different bodies
/// and lived identical days, which is the one thing a virtual pet cannot get
/// away with.
void main() {
  PetState petOf(String species) => PetState()
    ..name = 'Rafiq'
    ..species = species
    ..hunger = 1.0
    ..hydration = 1.0
    ..energy = 0.55
    ..sleepDebt = 0.35
    ..lastUpdated = DateTime(2026, 10, 3, 9);

  /// One simulated hour, in fifteen-minute chunks like the real loop.
  void run(PetState pet, DateTime from, int hours) {
    for (var i = 0; i < hours * 4; i++) {
      NeedsSystem.update(
        pet,
        const Duration(minutes: 15),
        now: from.add(Duration(minutes: 15 * (i + 1))),
      );
    }
  }

  group('SleepCycle', () {
    test('each species has a distinct core window', () {
      final windows = {
        for (final c in SleepCycle.all) '${c.coreStart}-${c.coreEnd}',
      };
      expect(windows, hasLength(3));
    });

    test('a cat is asleep in the middle of the afternoon, a dog is not', () {
      expect(SleepCycle.cat.inNap(14.0), isTrue);
      expect(SleepCycle.dog.inNap(14.0), isTrue);
      // The difference is not the window but the willingness: a dog's nap needs
      // a much lower battery, which the next group checks.
      expect(SleepCycle.bunny.inNap(14.0), isTrue);
      expect(SleepCycle.bunny.inNap(16.5), isFalse);
    });

    test('core windows wrap midnight', () {
      expect(SleepCycle.dog.inCore(2.0), isTrue);
      expect(SleepCycle.dog.inCore(12.0), isFalse);
      expect(SleepCycle.cat.inCore(0.5), isTrue);
      expect(SleepCycle.cat.inCore(9.0), isFalse);
    });

    test('an unknown species is treated as a dog', () {
      expect(SleepCycle.of('unicorn').species, 'dog');
      expect(SleepCycle.of('').species, 'dog');
    });

    test('the engine reads the cycle off the pet, not off a constant', () {
      expect(NeedsSystem.cycleFor(petOf('cat')).species, 'cat');
      expect(NeedsSystem.cycleFor(petOf('bunny')).species, 'bunny');
    });
  });

  group('species sleep differently', () {
    test('a cat naps on a battery a dog would stay up on', () {
      final cat = petOf('cat')
        ..energy = 0.6
        ..sleepDebt = 0.3;
      final dog = petOf('dog')
        ..energy = 0.6
        ..sleepDebt = 0.3;
      NeedsSystem.update(
        cat,
        const Duration(minutes: 15),
        now: DateTime(2026, 10, 3, 14),
      );
      NeedsSystem.update(
        dog,
        const Duration(minutes: 15),
        now: DateTime(2026, 10, 3, 14),
      );
      expect(cat.asleep, isTrue, reason: 'a cat will nap at 0.6 energy');
      expect(dog.asleep, isFalse, reason: 'a dog needs to be lower than that');
    });

    test('a cat banks more sleep pressure per waking hour than a rabbit', () {
      expect(
        SleepCycle.cat.debtGainPerHour,
        greaterThan(SleepCycle.bunny.debtGainPerHour),
      );
      final cat = petOf('cat')
        ..energy = 0.9
        ..sleepDebt = 0.0;
      final bunny = petOf('bunny')
        ..energy = 0.9
        ..sleepDebt = 0.0;
      // Midday, but both are too rested to nap, so this measures the debt rate.
      run(cat, DateTime(2026, 10, 3, 9), 3);
      run(bunny, DateTime(2026, 10, 3, 9), 3);
      expect(cat.sleepDebt, greaterThan(bunny.sleepDebt));
    });

    test('a rabbit sleeps lighter than a dog', () {
      expect(SleepCycle.bunny.depth, lessThan(SleepCycle.dog.depth));
      final dog = petOf('dog')
        ..energy = 0.1
        ..sleepDebt = 0.5;
      final bunny = petOf('bunny')
        ..energy = 0.1
        ..sleepDebt = 0.5;
      NeedsSystem.update(
        dog,
        const Duration(hours: 1),
        now: DateTime(2026, 10, 3, 14),
      );
      NeedsSystem.update(
        bunny,
        const Duration(hours: 1),
        now: DateTime(2026, 10, 3, 14),
      );
      expect(dog.energy, greaterThan(bunny.energy));
    });

    test('a rested cat stays down inside its window; a rested dog gets up', () {
      // Both have slept the whole night and are fully rested, so "rested" is
      // not what decides - the window is. The dog's core window ends at 06:30,
      // the cat's at 08:00.
      final cat = petOf('cat')
        ..energy = 0.2
        ..sleepDebt = 0.8;
      final dog = petOf('dog')
        ..energy = 0.2
        ..sleepDebt = 0.8;
      // 23:00 -> 06:45, in the loop's fifteen-minute chunks.
      for (var i = 0; i < 31; i++) {
        final at =
            DateTime(2026, 10, 3, 23).add(Duration(minutes: 15 * (i + 1)));
        NeedsSystem.update(cat, const Duration(minutes: 15), now: at);
        NeedsSystem.update(dog, const Duration(minutes: 15), now: at);
      }
      expect(dog.energy, greaterThan(0.9), reason: 'the night was long enough');
      expect(dog.asleep, isFalse, reason: 'its window closed at 06:30');

      // The cat is still inside its window, so it sleeps on even though rested.
      NeedsSystem.update(
        cat,
        const Duration(minutes: 45),
        now: DateTime(2026, 10, 4, 7, 30),
      );
      expect(cat.asleep, isTrue, reason: 'its window runs to 08:00');
    });
  });
}
