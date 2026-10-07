import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/ai/learning_profile.dart';
import 'package:rafiq/core/models/behavior_type.dart';
import 'package:rafiq/core/models/pet_state.dart';
import 'package:rafiq/engine/needs_system.dart';

/// A live session is a stream of one-second ticks. The original simulation
/// truncated each tick to whole minutes and so never moved while the app was
/// open; these tests drive it the way the phone does.
void main() {
  PetState freshPet() => PetState()
    ..name = 'Rafiq'
    ..species = 'dog'
    ..hunger = 1.0
    ..hydration = 1.0
    ..energy = 1.0
    ..sleepDebt = 0.0
    ..lastUpdated = DateTime(2026, 10, 3, 9);

  /// Runs [seconds] one-second ticks starting at [start].
  void tickFor(PetState pet, int seconds, DateTime start) {
    for (var i = 1; i <= seconds; i++) {
      NeedsSystem.update(
        pet,
        const Duration(seconds: 1),
        now: start.add(Duration(seconds: i)),
      );
    }
  }

  test('an hour of one-second ticks costs an hour of hunger', () {
    final pet = freshPet();
    tickFor(pet, 3600, DateTime(2026, 10, 3, 9));
    expect(pet.hunger, closeTo(1.0 - NeedsSystem.hungerDecayPerHour, 0.01));
    expect(pet.hydration, lessThan(0.93));
    expect(pet.energy, lessThan(1.0));
  });

  test('the same hour in one chunk and in ticks agrees', () {
    final ticked = freshPet();
    final chunked = freshPet();
    tickFor(ticked, 3600, DateTime(2026, 10, 3, 9));
    NeedsSystem.update(
      chunked,
      const Duration(hours: 1),
      now: DateTime(2026, 10, 3, 10),
    );
    expect(ticked.hunger, closeTo(chunked.hunger, 0.005));
    expect(ticked.energy, closeTo(chunked.energy, 0.005));
    expect(ticked.happiness, closeTo(chunked.happiness, 0.02));
  });

  test('an exhausted pet falls asleep and wakes up rested', () {
    final pet = freshPet()
      ..energy = 0.1
      ..sleepDebt = 0.6;
    NeedsSystem.update(
      pet,
      const Duration(minutes: 15),
      now: DateTime(2026, 10, 3, 14),
    );
    expect(pet.asleep, isTrue);
    expect(pet.mood, 'sleepy');

    NeedsSystem.update(
      pet,
      const Duration(hours: 4),
      now: DateTime(2026, 10, 3, 18, 15),
    );
    expect(pet.energy, greaterThan(0.7));
    expect(pet.sleepDebt, lessThan(0.35));
    expect(pet.asleep, isFalse, reason: 'daytime and rested enough');
  });

  test('a tired pet goes to bed at night and sleeps until rested', () {
    final pet = freshPet()
      ..energy = 0.5
      ..sleepDebt = 0.5;
    NeedsSystem.update(
      pet,
      const Duration(minutes: 15),
      now: DateTime(2026, 10, 3, 23, 30),
    );
    expect(pet.asleep, isTrue);
    NeedsSystem.update(
      pet,
      const Duration(hours: 8),
      now: DateTime(2026, 10, 4, 7, 30),
    );
    expect(pet.energy, greaterThan(0.9));
    expect(pet.asleep, isFalse);
  });

  test('a full day with nobody around keeps energy alive', () {
    final pet = freshPet();
    NeedsSystem.update(
      pet,
      const Duration(hours: 24),
      now: DateTime(2026, 10, 4, 9),
    );
    expect(pet.energy, greaterThan(0.3), reason: 'it slept during the night');
    expect(pet.sleepDebt, lessThan(0.6));
  });

  test('a month away is simulated as at most two days', () {
    final pet = freshPet();
    NeedsSystem.update(
      pet,
      const Duration(days: 30),
      now: DateTime(2026, 11, 2, 9),
    );
    final twoDays = freshPet();
    NeedsSystem.update(
      twoDays,
      NeedsSystem.maxCatchUp,
      now: DateTime(2026, 11, 2, 9),
    );
    expect(pet.hunger, closeTo(twoDays.hunger, 1e-9));
  });

  test('a full pet refuses food and earns nothing for it', () {
    final pet = freshPet()..experiencePoints = 0;
    final outcome = NeedsSystem.feed(pet);
    expect(outcome.accepted, isFalse);
    expect(outcome.reason, 'full');
    expect(outcome.reward, lessThan(0));
    expect(pet.experiencePoints, 0);
  });

  test('an exhausted pet refuses to play', () {
    final pet = freshPet()..energy = 0.1;
    final outcome = NeedsSystem.play(pet);
    expect(outcome.accepted, isFalse);
    expect(outcome.reason, 'tired');
  });

  test('a hungry pet values food more than a nearly full one', () {
    final hungry = NeedsSystem.feed(freshPet()..hunger = 0.1);
    final peckish = NeedsSystem.feed(freshPet()..hunger = 0.8);
    expect(hungry.reward, greaterThan(peckish.reward));
  });

  test('any interaction wakes a sleeping pet', () {
    final pet = freshPet()
      ..asleep = true
      ..hunger = 0.4;
    NeedsSystem.feed(pet);
    expect(pet.asleep, isFalse);
  });

  test('playing with the pet teaches it to offer play', () {
    final pet = PetState();
    final profile = LearningProfile.fromPet(pet);
    final before = profile.behaviorBonus(BehaviorType.playing);
    for (var i = 0; i < 10; i++) {
      profile.learn('play', 0.9);
    }
    expect(profile.behaviorBonus(BehaviorType.playing), greaterThan(before));
    expect(profile.behaviorBonus(BehaviorType.playing), greaterThan(0.1));
  });

  test('stroking teaches the pet to seek the hand', () {
    final profile = LearningProfile.fromPet(PetState());
    for (var i = 0; i < 10; i++) {
      profile.learn('stroke', 0.9);
    }
    expect(
      profile.behaviorBonus(BehaviorType.followingCursor),
      greaterThan(profile.behaviorBonus(BehaviorType.walking)),
    );
  });
}
