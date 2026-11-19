import 'package:isar/isar.dart';

part 'pet_state.g.dart';

@collection
class PetState {
  Id id = Isar.autoIncrement;

  late String name;

  /// `dog`, `cat` or `bunny`. Defaults to a dog rather than being `late`:
  /// every lookup that reads it already falls back to a dog, and a `late` field
  /// turned that harmless fallback into a crash on any pet constructed before
  /// onboarding finished.
  String species = 'dog';
  late DateTime birthDate;
  late DateTime lastInteraction;
  late DateTime lastFed;
  late DateTime lastPlayed;
  late DateTime lastUpdated;

  double hunger = 0.8;
  double energy = 1.0;
  double happiness = 0.7;
  double cleanliness = 1.0;
  double affection = 0.5;
  double hydration = 0.85;
  double stress = 0.15;
  double sleepDebt = 0.0;

  int evolutionStage = 0;
  int experiencePoints = 0;
  double trustLevel = 0.0;

  double posX = 100.0;
  double posY = 200.0;
  double velocityX = 0.0;
  double velocityY = 0.0;

  String currentBehavior = 'idle';
  String mood = 'neutral';

  int totalInteractions = 0;

  /// JSON-encoded on-device preference and reward profile.
  /// Kept as a String so Isar remains schema-stable across app versions.
  String learningProfileJson = '{}';
  int learningSamples = 0;

  /// **Display cache only. Never a grant.**
  ///
  /// Written by the pet provider *from* `PurchaseService.isPremium` so surfaces
  /// that already hold a `PetState` can render the paid look without reaching
  /// into the service. It used to double as proof of purchase — the wardrobe
  /// accepted it — which meant a restored backup unlocked paid content with no
  /// transaction behind it. `Unlock.isOpen` no longer reads it, and nothing may
  /// start reading it again. For the real answer, ask
  /// `PurchaseService.isPremium`, which is the only authority.
  bool isPremium = false;
  DateTime? premiumSince;

  /// Prefer the GPU inference backend for local chat. CPU (false) is stable
  /// on every phone; GPU is faster but segfaults some Mali/Adreno drivers.
  bool preferGpuChat = false;

  /// True while the pet sleeps. Sleep restores energy and pays off sleep
  /// debt; any interaction wakes it.
  bool asleep = false;

  /// `m` or `f`; drives grammatical gender in Arabic lines.
  String gender = 'm';

  /// Seed of this dog's unique look (coat, marks, ears). 0 is the classic
  /// caramel puppy every pet had before looks existed.
  int lookSeed = 0;

  /// A look chosen in the wardrobe (JSON), overriding the seed. Empty = seed.
  String lookJson = '';

  /// What the dog wears (JSON, see `DogOutfit`).
  String outfitJson = '';

  /// Personality trait id (playful, shy, lazy, curious, cheeky); empty for
  /// pets from before personalities.
  String personality = '';

  /// Snapshot copy used to publish state changes to watchers.
  ///
  /// Riverpod's StateNotifier suppresses notifications when the assigned
  /// instance is identical to the previous one, and the simulation mutates
  /// this collection in place. Publishing a clone keeps the Isar [id] while
  /// guaranteeing listeners observe every update.
  PetState clone() {
    return PetState()
      ..id = id
      ..name = name
      ..species = species
      ..birthDate = birthDate
      ..lastInteraction = lastInteraction
      ..lastFed = lastFed
      ..lastPlayed = lastPlayed
      ..lastUpdated = lastUpdated
      ..hunger = hunger
      ..energy = energy
      ..happiness = happiness
      ..cleanliness = cleanliness
      ..affection = affection
      ..hydration = hydration
      ..stress = stress
      ..sleepDebt = sleepDebt
      ..evolutionStage = evolutionStage
      ..experiencePoints = experiencePoints
      ..trustLevel = trustLevel
      ..posX = posX
      ..posY = posY
      ..velocityX = velocityX
      ..velocityY = velocityY
      ..currentBehavior = currentBehavior
      ..mood = mood
      ..totalInteractions = totalInteractions
      ..learningProfileJson = learningProfileJson
      ..learningSamples = learningSamples
      ..isPremium = isPremium
      ..premiumSince = premiumSince
      ..preferGpuChat = preferGpuChat
      ..asleep = asleep
      ..gender = gender
      ..lookSeed = lookSeed
      ..lookJson = lookJson
      ..outfitJson = outfitJson
      ..personality = personality;
  }
}
