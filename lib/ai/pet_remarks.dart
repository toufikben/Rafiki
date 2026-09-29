import '../core/models/pet_state.dart';
import '../l10n/app_localizations.dart';

/// Something the pet chooses to say about itself.
///
/// The line is deliberately not a string here: this is what the pet has on its
/// mind, and the words belong to the language the user reads the app in.
enum PetRemark {
  hungry,
  thirsty,
  tired,
  lonely,
  playful,
  content,
  jokeOne,
  jokeTwo,
  jokeThree,
  jokeFour,
}

/// How long without a touch before the pet mentions it.
const Duration _aloneBeforeComplaining = Duration(minutes: 5);

/// Above this roll the pet keeps to itself.
const double _silentAboveRoll = 0.66;

/// The one thing the pet would say right now.
///
/// Needs come first, in the order a living animal would feel them. When
/// nothing hurts, [roll] (0..1) decides between settling in next to the user
/// and telling a joke, and it decides it deterministically so a caller can
/// replay a moment.
PetRemark pickRemark({
  required double hunger,
  required double hydration,
  required double energy,
  required double happiness,
  required Duration sinceInteraction,
  required double roll,
}) {
  if (hunger < 0.3) return PetRemark.hungry;
  if (hydration < 0.3) return PetRemark.thirsty;
  if (energy < 0.25) return PetRemark.tired;
  if (sinceInteraction >= _aloneBeforeComplaining) return PetRemark.lonely;
  if (happiness > 0.75) return PetRemark.playful;

  const double firstJokeRoll = 0.5;
  if (roll < firstJokeRoll) return PetRemark.content;
  const jokes = [
    PetRemark.jokeOne,
    PetRemark.jokeTwo,
    PetRemark.jokeThree,
    PetRemark.jokeFour,
  ];
  final index = (((roll - firstJokeRoll) / (1 - firstJokeRoll)) * jokes.length)
      .floor()
      .clamp(0, jokes.length - 1);
  return jokes[index];
}

/// The pet's thought, in the language the app is being read in.
String petRemarkText(
  AppLocalizations l10n,
  PetRemark remark,
  String name,
) {
  return switch (remark) {
    PetRemark.hungry => l10n.remarkHungry(name),
    PetRemark.thirsty => l10n.remarkThirsty(name),
    PetRemark.tired => l10n.remarkTired(name),
    PetRemark.lonely => l10n.remarkLonely(name),
    PetRemark.playful => l10n.remarkPlayful(name),
    PetRemark.content => l10n.remarkContent(name),
    PetRemark.jokeOne => l10n.remarkJokeOne(name),
    PetRemark.jokeTwo => l10n.remarkJokeTwo(name),
    PetRemark.jokeThree => l10n.remarkJokeThree(name),
    PetRemark.jokeFour => l10n.remarkJokeFour(name),
  };
}

/// The line the pet offers on its own at [now], or null when it stays quiet.
///
/// [roll] (0..1) is the pet's mood of the moment: a high roll and it is happy
/// to keep the user company without a sound, a low one and the need that hurts
/// most comes out first. The rest of the range is scaled onto [pickRemark] so
/// a talkative pet still gets through all of its jokes.
String? spontaneousRemark({
  required PetState pet,
  required AppLocalizations l10n,
  required DateTime now,
  required double roll,
}) {
  if (roll >= _silentAboveRoll) return null;
  final remark = pickRemark(
    hunger: pet.hunger,
    hydration: pet.hydration,
    energy: pet.energy,
    happiness: pet.happiness,
    sinceInteraction: now.difference(pet.lastInteraction),
    roll: roll / _silentAboveRoll,
  );
  return petRemarkText(l10n, remark, pet.name);
}
