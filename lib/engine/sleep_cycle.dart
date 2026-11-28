/// How one species sleeps.
///
/// Sleep is owned by the needs simulation, not by [DogBrain]: the brain follows
/// `PetState.asleep` and draws it. That boundary is why this lives in
/// `lib/engine/` and knows nothing about rendering, `PetKind` or `dart:ui`.
///
/// The previous model had one cycle for everyone - asleep between 23:00 and
/// 07:00 whenever tired - which made a cat, a dog and a rabbit wear different
/// bodies and live identical days. The differences that actually matter are:
///
/// * **when** the animal is willing to sleep (its core window, and whether it
///   naps by day at all),
/// * **how fast** sleep pressure builds while it is awake,
/// * **how deeply** it sleeps once it is there.
///
/// Those three are enough to produce the real totals without a single
/// hand-written per-species schedule: a cat builds pressure fast, offers a long
/// window and naps readily, so it clears fourteen to sixteen hours. A rabbit
/// builds it slowly and sleeps shallowly, so it clears about eight. A dog sits
/// between the two, sleeps in a shorter window and rarely naps.
///
/// Numbers are biology, not the plan document: real dogs rest far more than the
/// four to six hours the plan guessed, and real rabbits rarely reach a deep
/// sleep at all because they are prey animals.
class SleepCycle {
  const SleepCycle({
    required this.species,
    required this.coreStart,
    required this.coreEnd,
    this.napStart = 0,
    this.napEnd = 0,
    this.napEnergy = 0,
    this.napDebt = 1,
    required this.debtGainPerHour,
    required this.bedtimeEnergy,
    required this.bedtimeDebt,
    required this.wakeDebt,
    required this.depth,
  });

  /// `dog`, `cat` or `bunny`. Kept as the persisted string so the engine never
  /// imports the render layer just to read an enum.
  final String species;

  /// Core sleep window, in local hours and fractions of an hour.
  ///
  /// Wraps midnight when [coreStart] is greater than [coreEnd]; the rabbit's
  /// window and the dog's both do.
  final double coreStart;
  final double coreEnd;

  /// Optional daytime nap window. Disabled when [napEnd] is zero.
  final double napStart;
  final double napEnd;

  /// A daytime nap is taken only below this energy.
  ///
  /// A cat lies down at 0.7 - it will nap on a full battery. A dog needs to be
  /// genuinely running down first. That single number is most of the difference
  /// between "sleeps sixteen hours" and "sleeps nine".
  final double napEnergy;

  /// ...and only once sleep pressure has built past this.
  ///
  /// Stops a species that has just slept from immediately napping again, which
  /// would otherwise let a cat sleep the entire clock round.
  final double napDebt;

  /// Sleep pressure gained per waking hour, 0..1 scale.
  final double debtGainPerHour;

  /// Bedtime: in the core window, below this energy *or* above this debt.
  final double bedtimeEnergy;
  final double bedtimeDebt;

  /// Waking: outside the core window, at or above this debt is still sleepy.
  /// Lower means the animal insists on finishing its sleep.
  final double wakeDebt;

  /// Multiplier on energy recovery while asleep. A light sleeper banks less.
  final double depth;

  static const SleepCycle dog = SleepCycle(
    species: 'dog',
    coreStart: 22.5,
    coreEnd: 6.5,
    napStart: 13,
    napEnd: 15,
    napEnergy: 0.35,
    napDebt: 0.3,
    debtGainPerHour: 0.08,
    bedtimeEnergy: 0.6,
    bedtimeDebt: 0.45,
    wakeDebt: 0.2,
    depth: 1.0,
  );

  static const SleepCycle cat = SleepCycle(
    species: 'cat',
    // Cats are crepuscular: up at dawn and dusk, flat out either side of it.
    coreStart: 21,
    coreEnd: 8,
    napStart: 11,
    napEnd: 17,
    napEnergy: 0.7,
    napDebt: 0.12,
    debtGainPerHour: 0.13,
    bedtimeEnergy: 0.62,
    bedtimeDebt: 0.35,
    wakeDebt: 0.1,
    depth: 1.05,
  );

  static const SleepCycle bunny = SleepCycle(
    species: 'bunny',
    coreStart: 23,
    coreEnd: 5.5,
    napStart: 12,
    napEnd: 15,
    napEnergy: 0.55,
    napDebt: 0.2,
    debtGainPerHour: 0.05,
    bedtimeEnergy: 0.55,
    bedtimeDebt: 0.55,
    wakeDebt: 0.3,
    // A prey animal never goes under completely, so an hour of it is worth
    // four fifths of an hour of a dog's.
    depth: 0.8,
  );

  /// The cycle for a species id. Anything unknown is treated as a dog, which is
  /// what the app did before species existed.
  static SleepCycle of(String species) => switch (species) {
        'cat' => cat,
        'bunny' => bunny,
        _ => dog,
      };

  static const List<SleepCycle> all = [dog, cat, bunny];

  /// Local hour plus minutes, as a fraction, so a 22:30 window is expressible.
  static double hourOf(DateTime at) =>
      at.hour + at.minute / 60 + at.second / 3600;

  bool _within(double hour, double from, double to) {
    if (from == to) return false;
    return from < to ? hour >= from && hour < to : hour >= from || hour < to;
  }

  /// Whether [at] falls inside the core sleep window.
  bool inCore(double hour) => _within(hour, coreStart, coreEnd);

  /// Whether [at] falls inside the daytime nap window. False for a species with
  /// no nap window at all.
  bool inNap(double hour) =>
      napEnd > napStart && _within(hour, napStart, napEnd);

  @override
  String toString() => 'SleepCycle($species)';
}
