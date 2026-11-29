import '../core/models/pet_state.dart';

class EvolutionStage {
  final int index;
  final String name;
  final int requiredXP;

  /// Days the pet must have lived before it can reach this stage: care
  /// earns the XP, but growing up also takes real time.
  final int minAgeDays;
  final double scaleFactor;
  final List<String> unlockedBehaviors;
  final String description;

  const EvolutionStage({
    required this.index,
    required this.name,
    required this.requiredXP,
    this.minAgeDays = 0,
    required this.scaleFactor,
    required this.unlockedBehaviors,
    required this.description,
  });
}

class EvolutionSystem {
  static const List<EvolutionStage> stages = [
    EvolutionStage(
      index: 0,
      name: 'Baby',
      requiredXP: 0,
      scaleFactor: 0.50,
      unlockedBehaviors: ['idle', 'sleeping', 'begging'],
      description: 'Tiny and completely dependent on you.',
    ),
    EvolutionStage(
      index: 1,
      name: 'Child',
      requiredXP: 400,
      minAgeDays: 3,
      scaleFactor: 0.75,
      unlockedBehaviors: ['walking', 'playing', 'followingCursor'],
      description: 'Starting to explore the world.',
    ),
    EvolutionStage(
      index: 2,
      name: 'Teen',
      requiredXP: 2500,
      minAgeDays: 14,
      scaleFactor: 1.00,
      unlockedBehaviors: ['running', 'hiding', 'celebrating'],
      description: 'Energetic and curious.',
    ),
    EvolutionStage(
      index: 3,
      name: 'Adult',
      requiredXP: 8000,
      minAgeDays: 45,
      scaleFactor: 1.15,
      unlockedBehaviors: ['all'],
      description: 'A mature and wise companion.',
    ),
    EvolutionStage(
      index: 4,
      name: 'Elder',
      requiredXP: 20000,
      minAgeDays: 180,
      scaleFactor: 1.22,
      unlockedBehaviors: ['all', 'calm'],
      description: 'Six months together. Quieter, slower, still here.',
    ),
  ];

  /// Whole days the pet has lived.
  static int ageDays(PetState pet, [DateTime? now]) =>
      (now ?? DateTime.now()).difference(pet.birthDate).inDays;

  /// Days still to wait before [stage] once its XP is earned (0 if none).
  static int daysUntil(PetState pet, int stage, [DateTime? now]) {
    final wait = stages[stage].minAgeDays - ageDays(pet, now);
    return wait > 0 ? wait : 0;
  }

  static bool checkEvolution(PetState pet, {DateTime? now}) {
    for (int i = stages.length - 1; i >= 0; i--) {
      if (pet.experiencePoints >= stages[i].requiredXP &&
          ageDays(pet, now) >= stages[i].minAgeDays &&
          pet.evolutionStage < i) {
        pet.evolutionStage = i;
        pet.happiness = 1.0;
        pet.trustLevel = (pet.trustLevel + 0.15).clamp(0.0, 1.0);
        return true;
      }
    }
    return false;
  }

  static EvolutionStage getStage(PetState pet) => stages[pet.evolutionStage];

  static double getScale(PetState pet) =>
      stages[pet.evolutionStage].scaleFactor;
}
