import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/core/models/pet_state.dart';

/// `PetState.clone()` copies its ~30 fields by hand. A field added to the
/// collection but forgotten in `clone()` is lost on every simulation tick,
/// silently: the pet simply stops remembering that value. This test walks the
/// two instances field by field so the omission fails the build instead.
void main() {
  /// A pet with a distinct, non-default value in every field.
  PetState filled() {
    final pet = PetState()
      ..id = 42
      ..name = 'Rafiq'
      ..species = 'cat'
      ..birthDate = DateTime(2026, 1, 2, 3, 4, 5)
      ..lastInteraction = DateTime(2026, 2, 3, 4, 5, 6)
      ..lastFed = DateTime(2026, 3, 4, 5, 6, 7)
      ..lastPlayed = DateTime(2026, 4, 5, 6, 7, 8)
      ..lastUpdated = DateTime(2026, 5, 6, 7, 8, 9)
      ..hunger = 0.11
      ..energy = 0.22
      ..happiness = 0.33
      ..cleanliness = 0.44
      ..affection = 0.55
      ..hydration = 0.66
      ..stress = 0.77
      ..sleepDebt = 0.88
      ..evolutionStage = 2
      ..experiencePoints = 1234
      ..trustLevel = 0.91
      ..posX = 12.5
      ..posY = 34.5
      ..velocityX = -1.5
      ..velocityY = 2.5
      ..currentBehavior = 'walking'
      ..mood = 'happy'
      ..totalInteractions = 99
      ..learningProfileJson = '{"version":1,"values":{"play":0.5},"samples":7}'
      ..learningSamples = 7
      ..isPremium = true
      ..premiumSince = DateTime(2026, 6, 7, 8, 9, 10)
      ..preferGpuChat = true
      ..asleep = true
      ..gender = 'f'
      ..lookSeed = 987654
      ..lookJson = '{"coat":"golden"}'
      ..outfitJson = '{"hat":"cap"}'
      ..personality = 'cheeky';
    return pet;
  }

  test('clone carries every field', () {
    final original = filled();
    final copy = original.clone();

    expect(copy.id, original.id);
    expect(copy.name, original.name);
    expect(copy.species, original.species);
    expect(copy.birthDate, original.birthDate);
    expect(copy.lastInteraction, original.lastInteraction);
    expect(copy.lastFed, original.lastFed);
    expect(copy.lastPlayed, original.lastPlayed);
    expect(copy.lastUpdated, original.lastUpdated);
    expect(copy.hunger, original.hunger);
    expect(copy.energy, original.energy);
    expect(copy.happiness, original.happiness);
    expect(copy.cleanliness, original.cleanliness);
    expect(copy.affection, original.affection);
    expect(copy.hydration, original.hydration);
    expect(copy.stress, original.stress);
    expect(copy.sleepDebt, original.sleepDebt);
    expect(copy.evolutionStage, original.evolutionStage);
    expect(copy.experiencePoints, original.experiencePoints);
    expect(copy.trustLevel, original.trustLevel);
    expect(copy.posX, original.posX);
    expect(copy.posY, original.posY);
    expect(copy.velocityX, original.velocityX);
    expect(copy.velocityY, original.velocityY);
    expect(copy.currentBehavior, original.currentBehavior);
    expect(copy.mood, original.mood);
    expect(copy.totalInteractions, original.totalInteractions);
    expect(copy.learningProfileJson, original.learningProfileJson);
    expect(copy.learningSamples, original.learningSamples);
    expect(copy.isPremium, original.isPremium);
    expect(copy.premiumSince, original.premiumSince);
    expect(copy.preferGpuChat, original.preferGpuChat);
    expect(copy.asleep, original.asleep);
    expect(copy.gender, original.gender);
    expect(copy.lookSeed, original.lookSeed);
    expect(copy.lookJson, original.lookJson);
    expect(copy.outfitJson, original.outfitJson);
    expect(copy.personality, original.personality);
  });

  test('clone is a distinct instance', () {
    final original = filled();
    expect(identical(original.clone(), original), isFalse);
  });

  test('mutating the clone leaves the original alone', () {
    final original = filled();
    final copy = original.clone()
      ..hunger = 0.01
      ..name = 'Other';
    expect(copy.hunger, 0.01);
    expect(original.hunger, 0.11);
    expect(original.name, 'Rafiq');
  });

  test('a default pet clones to equal values', () {
    final fresh = PetState()
      ..name = 'New'
      ..species = 'dog'
      ..birthDate = DateTime(2026, 1, 1)
      ..lastInteraction = DateTime(2026, 1, 1)
      ..lastFed = DateTime(2026, 1, 1)
      ..lastPlayed = DateTime(2026, 1, 1)
      ..lastUpdated = DateTime(2026, 1, 1);
    final copy = fresh.clone();
    expect(copy.hunger, fresh.hunger);
    expect(copy.energy, fresh.energy);
    expect(copy.asleep, fresh.asleep);
    expect(copy.premiumSince, isNull);
  });
}
