import 'dart:math' as math;

import '../core/models/pet_state.dart';
import 'sleep_cycle.dart';

/// What happened when the user did something for the pet.
///
/// The pet is not a vending machine: feeding a full stomach or dragging an
/// exhausted animal into a game is refused, and the refusal is information the
/// reaction, the learning profile and the XP system all need.
class InteractionOutcome {
  const InteractionOutcome({
    required this.action,
    required this.accepted,
    required this.reward,
    required this.xp,
    this.reason,
  });

  /// `feed`, `play`, `pet`, `clean`, `drink`, `stroke`.
  final String action;

  /// False when the pet declined (full, exhausted, already clean…).
  final bool accepted;

  /// -1..1, how much the pet liked it. Feeds the learning profile.
  final double reward;

  /// Experience actually awarded after diminishing returns.
  final int xp;

  /// Why it was declined, as a reaction context key (`full`, `tired`,
  /// `clean`, `notThirsty`, `asleep`), or null when accepted.
  final String? reason;
}

/// Coupled vital-sign simulation for the companion.
///
/// Values are normalized to 0..1. Hunger, hydration, energy, stress,
/// cleanliness and affection influence one another instead of behaving as
/// independent progress bars. `hunger` is a *fullness* gauge: 1 is fed.
///
/// Time is integrated in chunks of at most [_chunk], so one second of a live
/// tick and three days of absence follow the same rules — including falling
/// asleep at night and waking up rested.
class NeedsSystem {
  static const double hungerDecayPerHour = 0.10;
  static const double energyDecayPerHour = 0.06;
  static const double hydrationDecayPerHour = 0.09;
  static const double cleanlinessDecayPerHour = 0.04;

  /// While asleep: how fast energy comes back and sleep debt is paid off.
  static const double energyRecoveryPerHour = 0.32;
  static const double sleepDebtRecoveryPerHour = 0.40;

  /// The longest absence that is simulated. Beyond it the pet is assumed to
  /// have been looked after by "a neighbour": coming back after a month must
  /// not mean coming back to a pet that has been starving for a month.
  static const Duration maxCatchUp = Duration(hours: 48);

  static const Duration _chunk = Duration(minutes: 15);

  /// Local hours during which a tired pet prefers to sleep.
  ///
  /// Species-neutral: the dog's core window. Kept for callers that only want a
  /// coarse "is it night" answer; the real decision is [SleepCycle].
  static bool isNight(DateTime time) => SleepCycle.dog.inCore(SleepCycle.hourOf(time));

  /// The sleep cycle of the pet's species.
  static SleepCycle cycleFor(PetState pet) => SleepCycle.of(pet.species);

  /// Advances the simulation by [elapsed], ending at [now] (wall clock, used
  /// for the day/night rhythm). Zero or negative time changes nothing.
  static PetState update(PetState pet, Duration elapsed, {DateTime? now}) {
    if (elapsed <= Duration.zero) return pet;
    final end = now ?? DateTime.now();
    var remaining = elapsed > maxCatchUp ? maxCatchUp : elapsed;
    var cursor = end.subtract(remaining);
    while (remaining > Duration.zero) {
      final step = remaining > _chunk ? _chunk : remaining;
      cursor = cursor.add(step);
      _advance(pet, step.inMicroseconds / Duration.microsecondsPerHour, cursor);
      remaining -= step;
    }
    pet.mood = _calculateMood(pet);
    pet.lastUpdated = end;
    return pet;
  }

  static void _advance(PetState pet, double hours, DateTime at) {
    final cycle = cycleFor(pet);
    _updateSleepState(pet, at, cycle);
    final asleep = pet.asleep;
    // A sleeping body burns slower.
    final metabolism = asleep ? 0.5 : 1.0;

    pet.hunger = _clamp(pet.hunger - hungerDecayPerHour * metabolism * hours);
    pet.hydration =
        _clamp(pet.hydration - hydrationDecayPerHour * metabolism * hours);
    pet.cleanliness =
        _clamp(pet.cleanliness - cleanlinessDecayPerHour * hours);

    if (asleep) {
      // Hunger and thirst make sleep less restful, never impossible.
      final restQuality = 0.55 + 0.45 * math.min(pet.hunger, pet.hydration);
      pet.energy = _clamp(
        pet.energy + energyRecoveryPerHour * restQuality * cycle.depth * hours,
      );
      pet.sleepDebt = _clamp(pet.sleepDebt - sleepDebtRecoveryPerHour * hours);
      pet.stress = _clamp(pet.stress - 0.10 * hours);
    } else {
      final biologicalLoad = ((1.0 - pet.hunger) * 0.38) +
          ((1.0 - pet.hydration) * 0.30) +
          ((1.0 - pet.energy) * 0.22) +
          (pet.sleepDebt * 0.10);
      pet.energy = _clamp(
        pet.energy -
            energyDecayPerHour * hours -
            biologicalLoad * 0.012 * hours,
      );
      pet.sleepDebt =
          _clamp(pet.sleepDebt + cycle.debtGainPerHour * hours);

      final discomfort = ((1.0 - pet.hunger) * 0.30) +
          ((1.0 - pet.hydration) * 0.24) +
          ((1.0 - pet.cleanliness) * 0.10) +
          (pet.sleepDebt * 0.22) +
          (pet.stress * 0.14);
      final socialBuffer = pet.affection * 0.16;
      pet.stress =
          _clamp(pet.stress + (discomfort - socialBuffer) * hours * 0.18);
      // Affection fades slowly without company.
      pet.affection = _clamp(pet.affection - 0.015 * hours);
    }

    final wellbeing = (pet.hunger * 0.22) +
        (pet.hydration * 0.18) +
        (pet.energy * 0.18) +
        (pet.cleanliness * 0.10) +
        (pet.affection * 0.16) +
        ((1.0 - pet.stress) * 0.16);
    // Time-based smoothing: happiness drifts toward wellbeing with a ~25 min
    // time constant, whether that time arrives in 1 s ticks or 15 min chunks.
    final alpha = 1 - math.exp(-hours / 0.42);
    pet.happiness = _clamp(pet.happiness + (wellbeing - pet.happiness) * alpha);
  }

  /// Falls asleep when its species says so, and wakes up rested.
  ///
  /// The whole point of [SleepCycle]: three animals with three different bodies
  /// must not live the same day. A cat naps by afternoon and will drop off on a
  /// half-full battery; a dog needs to be genuinely low and only naps briefly;
  /// a rabbit sleeps in one shallow block and is up before dawn.
  static void _updateSleepState(PetState pet, DateTime at, SleepCycle cycle) {
    final hour = SleepCycle.hourOf(at);
    final core = cycle.inCore(hour);
    if (pet.asleep) {
      // In the core window it sleeps through; only a person wakes it early.
      if (core) return;
      // Out of it, a nap ends as soon as it is no longer tired.
      final rested = pet.energy >= 0.95 && pet.sleepDebt <= 0.08;
      final okForTheDay =
          pet.energy >= 0.9 && pet.sleepDebt <= cycle.wakeDebt;
      if (rested || okForTheDay) pet.asleep = false;
      return;
    }
    final exhausted = pet.energy < 0.15 || pet.sleepDebt > 0.85;
    final bedtime =
        core && (pet.energy < cycle.bedtimeEnergy || pet.sleepDebt > cycle.bedtimeDebt);
    final nap = cycle.inNap(hour) &&
        pet.energy < cycle.napEnergy &&
        pet.sleepDebt > cycle.napDebt;
    if (exhausted || bedtime || nap) pet.asleep = true;
  }

  static String _calculateMood(PetState pet) {
    if (pet.asleep || pet.energy < 0.18 || pet.sleepDebt > 0.78) {
      return 'sleepy';
    }
    if (pet.hydration < 0.18 || pet.hunger < 0.20) return 'hungry';
    if (pet.stress > 0.78 || pet.happiness < 0.25) return 'sad';
    if (pet.affection < 0.25) return 'lonely';
    if (pet.happiness > 0.72 && pet.stress < 0.35 && pet.affection > 0.55) {
      return 'excited';
    }
    if (pet.happiness > 0.6 && pet.stress < 0.45) return 'happy';
    return 'neutral';
  }

  /// Recomputes the mood label after an interaction.
  static void refreshMood(PetState pet) => pet.mood = _calculateMood(pet);

  /// Wakes the pet (any interaction does). Woken early, it is a little grumpy.
  static void wake(PetState pet) {
    if (!pet.asleep) return;
    pet.asleep = false;
    if (pet.energy < 0.5) pet.stress = _clamp(pet.stress + 0.05);
  }

  /// Puts the pet to bed on request (the "sleep" action).
  static InteractionOutcome sleep(PetState pet) {
    if (pet.energy > 0.85 && pet.sleepDebt < 0.2) {
      return const InteractionOutcome(
        action: 'sleep',
        accepted: false,
        reward: -0.1,
        xp: 0,
        reason: 'notTired',
      );
    }
    pet.asleep = true;
    refreshMood(pet);
    return const InteractionOutcome(
      action: 'sleep',
      accepted: true,
      reward: 0.5,
      xp: 2,
    );
  }

  static InteractionOutcome feed(PetState pet, {double amount = 0.35}) {
    wake(pet);
    final before = pet.hunger;
    if (before > 0.95) {
      pet.stress = _clamp(pet.stress + 0.02);
      return const InteractionOutcome(
        action: 'feed',
        accepted: false,
        reward: -0.35,
        xp: 0,
        reason: 'full',
      );
    }
    pet.hunger = _clamp(pet.hunger + amount);
    pet.hydration = _clamp(pet.hydration + amount * 0.16);
    pet.happiness = _clamp(pet.happiness + 0.05 + 0.1 * (1 - before));
    pet.stress = _clamp(pet.stress - 0.06);
    pet.lastFed = DateTime.now();
    _addXP(pet, 5);
    refreshMood(pet);
    return InteractionOutcome(
      action: 'feed',
      accepted: true,
      reward: (0.2 + 0.8 * (1 - before)).clamp(-1.0, 1.0),
      xp: 5,
    );
  }

  static InteractionOutcome play(PetState pet) {
    wake(pet);
    if (pet.energy < 0.18) {
      return const InteractionOutcome(
        action: 'play',
        accepted: false,
        reward: -0.4,
        xp: 0,
        reason: 'tired',
      );
    }
    pet.happiness = _clamp(pet.happiness + 0.15);
    pet.energy = _clamp(pet.energy - 0.10);
    pet.affection = _clamp(pet.affection + 0.10);
    pet.stress = _clamp(pet.stress - 0.12);
    pet.sleepDebt = _clamp(pet.sleepDebt + 0.025);
    pet.hunger = _clamp(pet.hunger - 0.02);
    pet.lastPlayed = DateTime.now();
    _addXP(pet, 10);
    refreshMood(pet);
    return InteractionOutcome(
      action: 'play',
      accepted: true,
      reward: (0.35 + 0.65 * pet.energy).clamp(-1.0, 1.0),
      xp: 10,
    );
  }

  /// Petting from the button or a stroke from the user's finger.
  static InteractionOutcome pet(PetState pet, {String action = 'pet'}) {
    final wasAsleep = pet.asleep;
    wake(pet);
    pet.affection = _clamp(pet.affection + 0.08);
    pet.happiness = _clamp(pet.happiness + 0.03);
    pet.stress = _clamp(pet.stress - 0.10);
    // Interaction counting is owned by AIService.recordInteractionSync so
    // every interaction family member counts exactly once.
    _addXP(pet, 2);
    refreshMood(pet);
    return InteractionOutcome(
      action: action,
      accepted: true,
      reward: wasAsleep ? 0.1 : 0.55 + 0.4 * (1 - pet.affection),
      xp: 2,
    );
  }

  static InteractionOutcome clean(PetState pet) {
    wake(pet);
    if (pet.cleanliness > 0.92) {
      return const InteractionOutcome(
        action: 'clean',
        accepted: false,
        reward: -0.2,
        xp: 0,
        reason: 'clean',
      );
    }
    final before = pet.cleanliness;
    pet.cleanliness = 1.0;
    pet.happiness = _clamp(pet.happiness + 0.05);
    pet.stress = _clamp(pet.stress - 0.04);
    _addXP(pet, 5);
    refreshMood(pet);
    return InteractionOutcome(
      action: 'clean',
      accepted: true,
      // Dogs tolerate a bath more than they enjoy it.
      reward: (0.1 + 0.6 * (1 - before)).clamp(-1.0, 1.0),
      xp: 5,
    );
  }

  static InteractionOutcome drink(PetState pet, {double amount = 0.30}) {
    wake(pet);
    final before = pet.hydration;
    if (before > 0.95) {
      return const InteractionOutcome(
        action: 'drink',
        accepted: false,
        reward: -0.2,
        xp: 0,
        reason: 'notThirsty',
      );
    }
    pet.hydration = _clamp(pet.hydration + amount);
    pet.stress = _clamp(pet.stress - 0.03);
    pet.happiness = _clamp(pet.happiness + 0.02);
    _addXP(pet, 3);
    refreshMood(pet);
    return InteractionOutcome(
      action: 'drink',
      accepted: true,
      reward: (0.15 + 0.8 * (1 - before)).clamp(-1.0, 1.0),
      xp: 3,
    );
  }

  /// Direct rest without the sleep state machine (kept for callers and tests
  /// that need an instant nap).
  static void rest(PetState pet, {double hours = 0.25}) {
    pet.energy = _clamp(pet.energy + hours * 0.42);
    pet.sleepDebt = _clamp(pet.sleepDebt - hours * 0.55);
    pet.stress = _clamp(pet.stress - hours * 0.20);
    pet.mood = _calculateMood(pet);
  }

  static double _clamp(double value) => value.clamp(0.0, 1.0).toDouble();

  static void _addXP(PetState pet, int xp) {
    pet.experiencePoints += xp;
  }
}
