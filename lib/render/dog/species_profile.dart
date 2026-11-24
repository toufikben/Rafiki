part of 'dog_brain.dart';

class SpeciesGait {
  const SpeciesGait(this.stride, this.duty, this.lift, this.phases, this.bob);

  /// Distance one foot travels per cycle, design units.
  final double stride;

  /// Fraction of the cycle a foot is on the ground.
  final double duty;
  final double lift;

  /// Phase offsets: back near, front near, back far, front far.
  final List<double> phases;
  final double bob;

  static const walk = SpeciesGait(30, 0.64, 6, [0.0, 0.25, 0.5, 0.75], 1.4);
  static const trot = SpeciesGait(44, 0.5, 9, [0.0, 0.5, 0.5, 0.0], 2.2);
  static const gallop = SpeciesGait(70, 0.36, 15, [0.0, 0.52, 0.1, 0.62], 5.0);

  /// A cat's walk: long contact, low steps, almost no bob (stealthy).
  static const catWalk =
      SpeciesGait(26, 0.68, 4.5, [0.0, 0.25, 0.5, 0.75], 0.6);
  static const catTrot = SpeciesGait(40, 0.52, 7, [0.0, 0.5, 0.5, 0.0], 1.4);
  static const catGallop =
      SpeciesGait(68, 0.34, 14, [0.0, 0.5, 0.08, 0.6], 4.2);

  /// A rabbit hops: both hind feet push together, the front pair lands
  /// together, and the whole body rises and falls once per hop.
  static const hop = SpeciesGait(40, 0.3, 15, [0.0, 0.42, 0.04, 0.46], 11);
  static const bigHop = SpeciesGait(64, 0.24, 22, [0.0, 0.42, 0.04, 0.46], 16);
}

/// Target numbers for one posture. Blended through springs, so changing
/// posture reads as the dog shifting its weight, not as a cut.
class PostureTargets {
  const PostureTargets({
    required this.hipH,
    required this.shoulderH,
    required this.hipX,
    required this.shoulderX,
    required this.arch,
    required this.headX,
    required this.headH,
    required this.headPitch,
    required this.backPawX,
    required this.frontPawX,
    required this.frontPawH,
    required this.tail,
    required this.ears,
    required this.eyes,
  });

  final double hipH;
  final double shoulderH;
  final double hipX;
  final double shoulderX;
  final double arch;
  final double headX;
  final double headH;
  final double headPitch;

  /// Paw targets relative to their socket x.
  final double backPawX;
  final double frontPawX;

  /// Front paws can leave the ground (begging).
  final double frontPawH;
  final double tail;
  final double ears;

  /// Baseline eye openness.
  final double eyes;

  static Map<DogPosture, PostureTargets> tableFor(PetKind kind) =>
      switch (kind) {
        PetKind.cat => catTable,
        PetKind.bunny => bunnyTable,
        PetKind.dog => table,
      };

  /// This table re-measured for a body that is not yet grown.
  ///
  /// Shortening the legs without lowering the hips would leave the feet
  /// dangling: the solver has a fixed reach, so a hip height meant for adult
  /// legs is simply unreachable once those legs are shorter. Every vertical
  /// number that the legs carry therefore scales with them, and every
  /// horizontal one with the torso - which is what makes a juvenile stand on
  /// the ground instead of hanging above it.
  PostureTargets juvenile({required double legs, required double torso}) =>
      PostureTargets(
        hipH: hipH * legs,
        shoulderH: shoulderH * legs,
        hipX: hipX * torso,
        shoulderX: shoulderX * torso,
        arch: arch,
        headX: headX * torso,
        headH: headH * legs,
        headPitch: headPitch,
        backPawX: backPawX * torso,
        frontPawX: frontPawX * torso,
        frontPawH: frontPawH * legs,
        tail: tail,
        ears: ears,
        eyes: eyes,
      );

  /// This table re-measured for a body that is not yet grown **and carries a
  /// juvenile's oversized head**.
  ///
  /// Scaling the legs and torso alone is not enough once the head grows. The
  /// head's radius comes from `headScale`, which rises at birth, while every
  /// height in the table follows the legs and therefore shrinks to 0.62x. The
  /// head's *centre* is carried at `shoulderH + headH`, and with both of those
  /// scaled down the centre rises far less than the skull grows, so the head
  /// ends up sitting lower on a body that is smaller in every other direction.
  /// That is what made a newborn read as "a head with a body attached".
  ///
  /// So the centre is lifted by most of the surplus radius the juvenile head
  /// has over the adult one, which keeps the chin where it belongs instead of
  /// letting the skull eat the shoulders.
  PostureTargets juvenileWithHead({
    required double legs,
    required double torso,
    required double headScale,
    required double adultHeadScale,
  }) {
    final scaled = juvenile(legs: legs, torso: torso);
    // Both radii in paint units, from the one constant the painter uses.
    final radius = DogProportions.headBaseRadius * headScale;
    final adultRadius = DogProportions.headBaseRadius * adultHeadScale;
    final extra = radius - adultRadius;
    if (extra <= 0) return scaled;
    // The lift is the surplus radius itself, not a fraction of a ratio: the
    // centre has to rise by however much more skull there now is. Lifting by
    // less leaves the chin under the floor, which is what the test caught on a
    // newborn bunny (its adult shoulder is the lowest of the three, so a fixed
    // proportion of the *number* 1.33 lifted it 4 units short).
    final lifted = scaled.shoulderH + scaled.headH + extra;
    return PostureTargets(
      hipH: scaled.hipH,
      shoulderH: scaled.shoulderH,
      hipX: scaled.hipX,
      shoulderX: scaled.shoulderX,
      arch: scaled.arch,
      headX: scaled.headX,
      // `headH` is measured from the shoulder, so the surplus lands here.
      headH: lifted - scaled.shoulderH,
      headPitch: scaled.headPitch,
      backPawX: scaled.backPawX,
      frontPawX: scaled.frontPawX,
      frontPawH: scaled.frontPawH,
      tail: scaled.tail,
      ears: scaled.ears,
      eyes: scaled.eyes,
    );
  }

  /// A cat: higher hips, head carried low and forward; sits tall with the
  /// tail wrapped round; loafs with paws tucked; curls tight to sleep; crouches
  /// flat with ears back before a pounce.
  static const Map<DogPosture, PostureTargets> catTable = {
    DogPosture.stand: PostureTargets(
      hipH: 53,
      shoulderH: 49,
      hipX: -32,
      shoulderX: 30,
      arch: 0.05,
      headX: 22,
      headH: 24,
      headPitch: 0.05,
      backPawX: -1,
      frontPawX: 2,
      frontPawH: 0,
      tail: 0.9,
      ears: 0.0,
      eyes: 1,
    ),
    DogPosture.sit: PostureTargets(
      hipH: 15,
      shoulderH: 52,
      hipX: -18,
      shoulderX: 20,
      arch: 0.3,
      headX: 14,
      headH: 40,
      headPitch: -0.05,
      backPawX: 18,
      frontPawX: 0,
      frontPawH: 0,
      tail: -1.1,
      ears: 0.0,
      eyes: 1,
    ),
    DogPosture.lie: PostureTargets(
      hipH: 15,
      shoulderH: 17,
      hipX: -26,
      shoulderX: 24,
      arch: 0.25,
      headX: 20,
      headH: 20,
      headPitch: 0.05,
      backPawX: 8,
      frontPawX: 10,
      frontPawH: 0,
      tail: -0.9,
      ears: 0.05,
      eyes: 0.8,
    ),
    // `GR-01`: the loaf. A cat at rest is not a dog at rest - it folds its front
    // legs *under* its chest and tucks the hind feet forward, so the whole
    // animal becomes one shape with no visible legs at all. The hips and
    // shoulders therefore come down to the same height and the paws come back
    // toward the body rather than staying planted where they stood.
    DogPosture.loaf: PostureTargets(
      hipH: 12,
      shoulderH: 12,
      hipX: -24,
      shoulderX: 22,
      arch: 0.30,
      headX: 16,
      headH: 18,
      headPitch: 0.02,
      backPawX: -4,
      frontPawX: -6,
      frontPawH: 0,
      tail: -1.1,
      ears: 0.05,
      eyes: 0.85,
    ),
    DogPosture.sleep: PostureTargets(
      hipH: 13,
      shoulderH: 13,
      hipX: -22,
      shoulderX: 18,
      arch: 1.0,
      headX: -10,
      headH: 2,
      headPitch: 0.8,
      backPawX: 18,
      frontPawX: 8,
      frontPawH: 0,
      tail: -1.2,
      ears: 0.2,
      eyes: 0,
    ),
    DogPosture.bow: PostureTargets(
      hipH: 56,
      shoulderH: 18,
      hipX: -32,
      shoulderX: 32,
      arch: -0.55,
      headX: 26,
      headH: 14,
      headPitch: -0.2,
      backPawX: -6,
      frontPawX: 34,
      frontPawH: 0,
      tail: 1.2,
      ears: -0.1,
      eyes: 0.6,
    ),
    DogPosture.beg: PostureTargets(
      hipH: 15,
      shoulderH: 74,
      hipX: -12,
      shoulderX: 6,
      arch: 0.1,
      headX: 10,
      headH: 32,
      headPitch: -0.15,
      backPawX: 16,
      frontPawX: 14,
      frontPawH: 44,
      tail: 0.2,
      ears: -0.1,
      eyes: 1,
    ),
    DogPosture.crouch: PostureTargets(
      hipH: 24,
      shoulderH: 16,
      hipX: -30,
      shoulderX: 26,
      arch: 0.1,
      headX: 24,
      headH: 8,
      headPitch: 0.15,
      backPawX: 4,
      frontPawX: 8,
      frontPawH: 0,
      tail: -0.25,
      ears: 0.9,
      eyes: 1,
    ),
    DogPosture.dangle: PostureTargets(
      hipH: 38,
      shoulderH: 70,
      hipX: -24,
      shoulderX: 22,
      arch: 0.15,
      headX: 14,
      headH: 32,
      headPitch: -0.1,
      backPawX: 0,
      frontPawX: 2,
      frontPawH: 18,
      tail: -0.7,
      ears: 0.4,
      eyes: 1,
    ),
  };

  /// A rabbit: a round hunched back, haunches high, hind feet under the
  /// body; a "loaf" to rest, a flop on the side to sleep, up on its hind
  /// legs ("periscope") to beg, flat with ears back when frightened.
  static const Map<DogPosture, PostureTargets> bunnyTable = {
    DogPosture.stand: PostureTargets(
      hipH: 30,
      shoulderH: 25,
      hipX: -22,
      shoulderX: 18,
      arch: 0.65,
      headX: 16,
      headH: 22,
      headPitch: 0.05,
      backPawX: 12,
      frontPawX: 4,
      frontPawH: 0,
      tail: 0.0,
      ears: 0.0,
      eyes: 1,
    ),
    DogPosture.sit: PostureTargets(
      hipH: 16,
      shoulderH: 20,
      hipX: -18,
      shoulderX: 14,
      arch: 0.75,
      headX: 14,
      headH: 22,
      headPitch: 0.0,
      backPawX: 14,
      frontPawX: 6,
      frontPawH: 0,
      tail: 0.0,
      ears: 0.0,
      eyes: 1,
    ),
    DogPosture.lie: PostureTargets(
      hipH: 13,
      shoulderH: 13,
      hipX: -18,
      shoulderX: 14,
      arch: 0.8,
      headX: 14,
      headH: 16,
      headPitch: 0.1,
      backPawX: 10,
      frontPawX: 4,
      frontPawH: 0,
      tail: 0.0,
      ears: 0.35,
      eyes: 0.75,
    ),
    // `GR-01`: the flop. A rabbit at ease does not settle neatly - it drops onto
    // one side with its hind legs thrown out and its head down, which is the
    // most defenceless shape it ever makes and therefore the strongest possible
    // signal of trust. The back is flattened, the head drops almost to the
    // floor, and the ears lie back along the body rather than standing up.
    DogPosture.flopped: PostureTargets(
      hipH: 10,
      shoulderH: 9,
      hipX: -26,
      shoulderX: 20,
      arch: 0.0,
      headX: 22,
      headH: 4,
      headPitch: 0.55,
      backPawX: -14,
      frontPawX: 18,
      frontPawH: 0,
      tail: 0.0,
      ears: 1.05,
      eyes: 0.55,
    ),
    DogPosture.sleep: PostureTargets(
      hipH: 11,
      shoulderH: 10,
      hipX: -24,
      shoulderX: 20,
      arch: 0.15,
      headX: 20,
      headH: 6,
      headPitch: 0.45,
      backPawX: -12,
      frontPawX: 16,
      frontPawH: 0,
      tail: 0.0,
      ears: 0.9,
      eyes: 0,
    ),
    DogPosture.bow: PostureTargets(
      hipH: 32,
      shoulderH: 12,
      hipX: -24,
      shoulderX: 22,
      arch: -0.2,
      headX: 20,
      headH: 8,
      headPitch: -0.1,
      backPawX: 6,
      frontPawX: 16,
      frontPawH: 0,
      tail: 0.0,
      ears: 0.4,
      eyes: 0.7,
    ),
    DogPosture.beg: PostureTargets(
      hipH: 14,
      shoulderH: 50,
      hipX: -10,
      shoulderX: 4,
      arch: 0.2,
      headX: 8,
      headH: 26,
      headPitch: -0.1,
      backPawX: 14,
      frontPawX: 10,
      frontPawH: 30,
      tail: 0.0,
      ears: -0.2,
      eyes: 1,
    ),
    DogPosture.crouch: PostureTargets(
      hipH: 14,
      shoulderH: 11,
      hipX: -20,
      shoulderX: 16,
      arch: 0.45,
      headX: 16,
      headH: 8,
      headPitch: 0.2,
      backPawX: 10,
      frontPawX: 6,
      frontPawH: 0,
      tail: 0.0,
      ears: 1.2,
      eyes: 1,
    ),
    DogPosture.dangle: PostureTargets(
      hipH: 30,
      shoulderH: 48,
      hipX: -16,
      shoulderX: 12,
      arch: 0.4,
      headX: 10,
      headH: 26,
      headPitch: -0.1,
      backPawX: 0,
      frontPawX: 2,
      frontPawH: 12,
      tail: 0.0,
      ears: 0.6,
      eyes: 1,
    ),
  };

  static const Map<DogPosture, PostureTargets> table = {
    DogPosture.stand: PostureTargets(
      hipH: 53,
      shoulderH: 55,
      hipX: -30,
      shoulderX: 30,
      arch: 0.0,
      headX: 20,
      headH: 30,
      headPitch: 0.0,
      backPawX: -2,
      frontPawX: 3,
      frontPawH: 0,
      tail: 0.75,
      ears: 0.0,
      eyes: 1,
    ),
    DogPosture.sit: PostureTargets(
      hipH: 18,
      shoulderH: 50,
      hipX: -22,
      shoulderX: 24,
      arch: 0.25,
      headX: 16,
      headH: 38,
      headPitch: -0.05,
      backPawX: 22,
      frontPawX: 2,
      frontPawH: 0,
      tail: -0.2,
      ears: 0.0,
      eyes: 1,
    ),
    DogPosture.lie: PostureTargets(
      hipH: 16,
      shoulderH: 20,
      hipX: -30,
      shoulderX: 28,
      arch: 0.05,
      headX: 24,
      headH: 22,
      headPitch: 0.08,
      backPawX: 26,
      frontPawX: 34,
      frontPawH: 0,
      tail: -0.35,
      ears: 0.15,
      eyes: 1,
    ),
    // `GR-01`: the sphinx. A dog lying down is not the same shape as a dog
    // standing with its legs folded - the front legs stay *forward and planted*,
    // the chest rests on them, and the head stays up on watch. That upright head
    // is the whole point: a dog that lies down with its chin on the floor is
    // asleep or ill, and this posture is the one that says "I am resting but I
    // am still here with you".
    DogPosture.sphinx: PostureTargets(
      hipH: 14,
      shoulderH: 22,
      hipX: -30,
      shoulderX: 28,
      arch: 0.10,
      headX: 22,
      headH: 30,
      headPitch: 0.0,
      backPawX: 20,
      frontPawX: 38,
      frontPawH: 0,
      tail: -0.15,
      ears: 0.1,
      eyes: 1,
    ),
    DogPosture.sleep: PostureTargets(
      hipH: 14,
      shoulderH: 15,
      hipX: -26,
      shoulderX: 22,
      arch: 0.85,
      headX: -6,
      headH: 2,
      headPitch: 0.7,
      backPawX: 22,
      frontPawX: 10,
      frontPawH: 0,
      tail: -0.9,
      ears: 0.35,
      eyes: 0,
    ),
    DogPosture.bow: PostureTargets(
      hipH: 56,
      shoulderH: 22,
      hipX: -32,
      shoulderX: 30,
      arch: -0.45,
      headX: 26,
      headH: 16,
      headPitch: -0.15,
      backPawX: -4,
      frontPawX: 30,
      frontPawH: 0,
      tail: 1.05,
      ears: -0.2,
      eyes: 1,
    ),
    DogPosture.beg: PostureTargets(
      hipH: 16,
      shoulderH: 78,
      hipX: -14,
      shoulderX: 6,
      arch: 0.15,
      headX: 10,
      headH: 34,
      headPitch: -0.12,
      backPawX: 18,
      frontPawX: 12,
      frontPawH: 46,
      tail: 0.3,
      ears: -0.15,
      eyes: 1,
    ),
    DogPosture.crouch: PostureTargets(
      hipH: 30,
      shoulderH: 28,
      hipX: -30,
      shoulderX: 28,
      arch: 0.35,
      headX: 22,
      headH: 10,
      headPitch: 0.25,
      backPawX: 6,
      frontPawX: 8,
      frontPawH: 0,
      tail: -1.0,
      ears: 0.8,
      eyes: 0.7,
    ),
    DogPosture.dangle: PostureTargets(
      hipH: 40,
      shoulderH: 70,
      hipX: -26,
      shoulderX: 24,
      arch: 0.2,
      headX: 16,
      headH: 34,
      headPitch: -0.1,
      backPawX: 0,
      frontPawX: 2,
      frontPawH: 18,
      tail: -0.5,
      ears: 0.3,
      eyes: 1,
    ),
  };
}

/// The biology of one kind of animal, in one place.
///
/// This is the separator between "data that differs per species" and "code
/// that runs the same for all of them". Before it, [DogBrain] asked
/// `kind == PetKind.cat` in ten places to pick a value - a gait table, a jump
/// height, a foot angle - so a fourth species had to touch decision code in ten
/// spots and could silently miss one. Now the decisions stay put and only this
/// file grows.
///
/// A `part` rather than an import, deliberately: it keeps `SpeciesGait` and
/// `PostureTargets` in the same library as the brain, exactly as
/// `cat_parts.dart` shares the painter's paints. One library, one set of
/// invariants, no import cycle.
///
/// Every field is authored, never derived at runtime, so the tables below are
/// the whole story of what a species is.
extension type const SpeciesProfile.of(PetKind kind) {
  // --- Movement ------------------------------------------------------------

  /// How high a jump goes, in design units. A cat springs highest.
  double get jumpHeight => switch (kind) {
        PetKind.cat => 62,
        PetKind.bunny => 46,
        PetKind.dog => 54,
      };

  /// Direction of the hind foot bone, as a unit vector from the hock.
  ///
  /// A rabbit's long hind foot lies almost flat on the ground; a dog and a cat
  /// stand more upright on the ball of the foot.
  Offset get hindFootAngle => switch (kind) {
        PetKind.bunny => const Offset(-0.94, -0.34),
        _ => const Offset(-0.5, -0.866),
      };

  /// The gait for a given ground speed, in design units per second.
  ///
  /// The thresholds are per species because the same speed means different
  /// things to different bodies: 80 units/s is a trot for a cat and a walk for
  /// a dog, and a rabbit has no walk at all - it has a hop and a bigger hop.
  SpeciesGait gaitFor(double ground) => switch (kind) {
        PetKind.bunny => ground > 110 ? SpeciesGait.bigHop : SpeciesGait.hop,
        PetKind.cat => ground > 150
            ? SpeciesGait.catGallop
            : ground > 75
                ? SpeciesGait.catTrot
                : SpeciesGait.catWalk,
        PetKind.dog => ground > 150
            ? SpeciesGait.gallop
            : ground > 70
                ? SpeciesGait.trot
                : SpeciesGait.walk,
      };

  /// True when the body rises once per stride instead of twice.
  ///
  /// A walk and a trot bob twice per cycle; a hop bobs once, and a rabbit's
  /// bounce is one smooth arc rather than a sine.
  bool get bobsOncePerStride => kind == PetKind.bunny;

  /// Spine flex through a stride, in design units.
  ///
  /// A galloping dog or cat bows and extends the spine once per cycle. A rabbit
  /// has no gallop to distinguish, but its whole body compresses and extends on
  /// every hop, so it flexes at a fixed fraction of that wave. Everyone else
  /// keeps a still spine.
  double spineFlex(SpeciesGait gait, double phase, double amount) {
    final wave = math.sin(phase * math.pi * 2);
    if (gait == SpeciesGait.gallop || gait == SpeciesGait.catGallop) {
      return wave * amount;
    }
    if (kind == PetKind.bunny) return wave * amount * 0.6;
    return 0;
  }

  // --- Sound and air -------------------------------------------------------

  /// How a species breathes: panting is a dog's way of cooling down, and a cat
  /// does not do it at all.
  bool get pants => kind == PetKind.dog;

  /// How long a species can be stroked before it has had enough.
  ///
  /// The single most species-specific fact in the whole app: a dog will take
  /// affection indefinitely and lean into it, while a cat leaves after about
  /// half a minute. Getting this wrong is why petting a cat feels like petting
  /// a dog.
  Duration get strokeLimit => switch (kind) {
        PetKind.cat => const Duration(seconds: 30),
        PetKind.bunny => const Duration(seconds: 20),
        PetKind.dog => const Duration(minutes: 30),
      };

  /// How much bliss one design unit of stroking buys.
  ///
  /// A dog leans into a hand and its tail goes; a cat enjoys it but more
  /// slowly; a rabbit swings from enjoying it to startling out of it.
  double get strokeGain => switch (kind) {
        PetKind.cat => 0.012,
        PetKind.bunny => 0.024,
        PetKind.dog => 0.028,
      };

  /// Seconds of unbroken attention before the animal has had enough of it.
  ///
  /// Deliberately separate from [strokeLimit]. That one is how long the species
  /// will put up with being petted in principle; this is how long *any* animal
  /// accepts a hand that never stops. The dog's limit is effectively infinite,
  /// so without a second clock a dog could be stroked for an hour and never
  /// react at all - the interaction becomes a volume slider, not a creature.
  Duration get touchTolerance => switch (kind) {
        PetKind.cat => const Duration(seconds: 45),
        PetKind.bunny => const Duration(seconds: 30),
        PetKind.dog => const Duration(minutes: 3),
      };

  /// Unstimulated seconds before boredom turns into a nap.
  ///
  /// The difference between a cat and a dog that no amount of drawing work can
  /// produce: a cat left alone gives up and sleeps in under two minutes, a dog
  /// stays hopefully awake much longer. This is not the mood the needs system
  /// reports - it is the animal's own patience running out.
  Duration get boredomLimit => switch (kind) {
        PetKind.cat => const Duration(seconds: 100),
        PetKind.bunny => const Duration(seconds: 150),
        PetKind.dog => const Duration(seconds: 240),
      };

  /// What this species does when a hand has been on it for too long.
  ///
  /// A cat sits up and turns away; a rabbit freezes flat; a dog is spoiled and
  /// simply lies down, because for a dog there is no such thing as too much.
  DogPosture get overTouchedPosture => switch (kind) {
        PetKind.cat => DogPosture.sit,
        PetKind.bunny => DogPosture.crouch,
        PetKind.dog => DogPosture.lie,
      };

  /// Whether this species ever asks the player to play, unprompted.
  ///
  /// A dog does, constantly - it brings you things and stares at you until you
  /// understand. A cat does too, but only when it has decided you are
  /// furniture-safe, and it does it by getting underfoot rather than by
  /// bringing anything. A rabbit is the one that does not ask: a prey animal
  /// does not solicit attention from a large animal it cannot read. Modelling
  /// that difference is what stops all three from behaving like a dog with a
  /// different coat on.
  bool get asksToPlay => switch (kind) {
        PetKind.dog => true,
        PetKind.cat => true,
        PetKind.bunny => false,
      };

  /// What this species does when its patience runs out.
  ///
  /// A dog sits up and keeps hoping, because hope is most of what a dog is. A
  /// cat stops caring and lies down. A rabbit goes still and low, listening.
  DogPosture get boredPosture => switch (kind) {
        PetKind.cat => DogPosture.lie,
        PetKind.bunny => DogPosture.crouch,
        PetKind.dog => DogPosture.sit,
      };

  /// `GR-01`: the shape this animal makes when it settles down.
  ///
  /// Three animals at rest are three different silhouettes, and using one
  /// generic `lie` for all of them is what makes a cat read as a small dog:
  ///
  /// - A **cat** folds into a loaf - front legs tucked under the chest, hind
  ///   feet brought forward, the whole animal one shape with no legs showing.
  /// - A **dog** lies in a sphinx - front legs planted forward, chest down on
  ///   them, head still up. A dog that puts its chin on the floor is asleep.
  /// - A **rabbit** flops onto its side, hind legs thrown out, head down. It is
  ///   the most defenceless shape it makes, which is why it means trust.
  ///
  /// This is the posture the idle plan picks when it decides to lie down, and
  /// the posture the screens mean when they call `settle(DogPosture.lie)`.
  DogPosture get restPosture => switch (kind) {
        PetKind.cat => DogPosture.loaf,
        PetKind.bunny => DogPosture.flopped,
        PetKind.dog => DogPosture.sphinx,
      };

  /// How much longer this species' idle fidgets are spaced, relative to a dog.
  ///
  /// A multiplier rather than a duration, because the base interval is already
  /// randomised and scaled by personality; a species should stretch that
  /// rhythm, not replace it. A cat is still for long stretches, a rabbit is
  /// never quite still.
  double get idlePace => switch (kind) {
        PetKind.cat => 1.35,
        PetKind.bunny => 0.75,
        PetKind.dog => 1.0,
      };

  /// How readily this species lies down, relative to its personality.
  ///
  /// A cat loafs at the slightest excuse; a rabbit stays alert on its feet.
  double get settleBias => switch (kind) {
        PetKind.cat => 1.45,
        PetKind.bunny => 0.85,
        PetKind.dog => 1.0,
      };

  /// The actions this species does when it is bored, and what each is for.
  ///
  /// The *repertoire* is the species' business: a dog chases its tail and
  /// wiggles, a cat grooms almost constantly, a rabbit sniffs and twitches its
  /// ears. How often each is picked is the personality's business, applied in
  /// [idlePlan]. Splitting it this way is what makes fifteen combinations real
  /// instead of fifteen hand-written tables of arbitrary numbers.
  List<({DogAction action, _IdleDrive drive, double weight})>
      get idleRepertoire => switch (kind) {
            PetKind.dog => const [
                (
                  action: DogAction.sniff,
                  drive: _IdleDrive.watch,
                  weight: 0.26
                ),
                (
                  action: DogAction.lookAround,
                  drive: _IdleDrive.watch,
                  weight: 0.14
                ),
                (
                  action: DogAction.headTilt,
                  drive: _IdleDrive.watch,
                  weight: 0.10
                ),
                (
                  action: DogAction.yawn,
                  drive: _IdleDrive.comfort,
                  weight: 0.10
                ),
                (
                  action: DogAction.scratch,
                  drive: _IdleDrive.comfort,
                  weight: 0.09
                ),
                (
                  action: DogAction.stretch,
                  drive: _IdleDrive.comfort,
                  weight: 0.08
                ),
                (
                  action: DogAction.shake,
                  drive: _IdleDrive.comfort,
                  weight: 0.06
                ),
                (action: DogAction.lick, drive: _IdleDrive.groom, weight: 0.09),
                (
                  action: DogAction.chaseTail,
                  drive: _IdleDrive.play,
                  weight: 0.06
                ),
                (
                  action: DogAction.wiggle,
                  drive: _IdleDrive.play,
                  weight: 0.05
                ),
                (action: DogAction.jump, drive: _IdleDrive.play, weight: 0.02),
                // A dog's own two habits: it digs when it has nothing to do,
                // and it carries something around because it has it.
                (action: DogAction.dig, drive: _IdleDrive.play, weight: 0.03),
                (action: DogAction.carry, drive: _IdleDrive.play, weight: 0.02),
              ],
            PetKind.cat => const [
                // Grooming is a cat's whole day; it outweighs everything else.
                (action: DogAction.lick, drive: _IdleDrive.groom, weight: 0.28),
                (
                  action: DogAction.lookAround,
                  drive: _IdleDrive.watch,
                  weight: 0.13
                ),
                (
                  action: DogAction.watchSomething,
                  drive: _IdleDrive.watch,
                  weight: 0.11
                ),
                (
                  action: DogAction.stretch,
                  drive: _IdleDrive.comfort,
                  weight: 0.11
                ),
                (
                  action: DogAction.yawn,
                  drive: _IdleDrive.comfort,
                  weight: 0.10
                ),
                (
                  action: DogAction.scratch,
                  drive: _IdleDrive.comfort,
                  weight: 0.08
                ),
                (
                  action: DogAction.headTilt,
                  drive: _IdleDrive.watch,
                  weight: 0.07
                ),
                (
                  action: DogAction.sniff,
                  drive: _IdleDrive.watch,
                  weight: 0.05
                ),
                (
                  action: DogAction.chaseTail,
                  drive: _IdleDrive.play,
                  weight: 0.04
                ),
                // A cat's own two ideas about where to be: a box, a circle,
                // and the paws pressed into the bed before it gives in and
                // stays there.
                (
                  action: DogAction.knead,
                  drive: _IdleDrive.comfort,
                  weight: 0.03
                ),
                (
                  action: DogAction.boxSit,
                  drive: _IdleDrive.comfort,
                  weight: 0.02
                ),
                (
                  action: DogAction.circleSit,
                  drive: _IdleDrive.comfort,
                  weight: 0.01
                ),
              ],
            PetKind.bunny => const [
                (
                  action: DogAction.sniff,
                  drive: _IdleDrive.watch,
                  weight: 0.28
                ),
                // Mostly an ear twitch, which is what a rabbit does instead of
                // a head tilt.
                (
                  action: DogAction.headTilt,
                  drive: _IdleDrive.watch,
                  weight: 0.14
                ),
                (action: DogAction.lick, drive: _IdleDrive.groom, weight: 0.15),
                (
                  action: DogAction.lookAround,
                  drive: _IdleDrive.watch,
                  weight: 0.12
                ),
                (
                  action: DogAction.stretch,
                  drive: _IdleDrive.comfort,
                  weight: 0.10
                ),
                (
                  action: DogAction.yawn,
                  drive: _IdleDrive.comfort,
                  weight: 0.06
                ),
                (
                  action: DogAction.wiggle,
                  drive: _IdleDrive.play,
                  weight: 0.05
                ),
                // A rabbit's own four: up on the hind legs to look over
                // something, a hind foot past the ear, teeth that never stop
                // growing, and a flop that says it feels safe.
                (
                  action: DogAction.periscope,
                  drive: _IdleDrive.watch,
                  weight: 0.04
                ),
                (
                  action: DogAction.washEar,
                  drive: _IdleDrive.groom,
                  weight: 0.03
                ),
                (
                  action: DogAction.gnaw,
                  drive: _IdleDrive.comfort,
                  weight: 0.02
                ),
                (
                  action: DogAction.flop,
                  drive: _IdleDrive.comfort,
                  weight: 0.01
                ),
              ],
          };

  /// What this animal will do when it is bored, with [personality] applied.
  ///
  /// One plan rather than four separate lookups, so a caller cannot pick the
  /// actions from one source and the pacing from another and end up with a
  /// lazy animal that fidgets like a playful one.
  IdlePlan idlePlan(String personality) {
    final t = _temperaments[personality] ?? const _Temperament();
    final actions = <({DogAction action, double weight})>[
      for (final entry in idleRepertoire)
        if (t.drive(entry.drive) > 0)
          (action: entry.action, weight: entry.weight * t.drive(entry.drive)),
    ];
    return IdlePlan(
      actions: actions,
      pace: idlePace * t.pace,
      settleChance: (0.28 * settleBias * t.settle).clamp(0.0, 0.85),
      lieChance: t.lie,
      restLength: t.rest,
    );
  }

  /// Whether the tail is a signalling organ at all.
  ///
  /// A rabbit's tail is a stub that does nothing; a cat's is the most
  /// expressive part of it and moves almost independently; a dog's is a flag.
  bool get wagsTail => kind != PetKind.bunny;

  /// Whether fear doubles the tail's width.
  ///
  /// Only a cat has the anatomy for a bottle-brush: the arrector pili muscles
  /// in a cat's tail are strong enough to stand the fur up along its whole
  /// length. A dog's hackles are on its shoulders and back, not its tail, and
  /// a rabbit's tail is too small to read either way - so this is modelled per
  /// species instead of being a shared "fear makes it bigger" effect.
  bool get puffsTail => kind == PetKind.cat;

  /// The tail's swing this frame: how fast, and how far.
  ///
  /// A record rather than two getters, because the two always travel together
  /// and a species that passes one to a caller and forgets the other is a bug
  /// waiting to happen. The mood inputs are passed in rather than read, so the
  /// profile stays pure data with no reference to brain state.
  ({double hz, double amp}) tailWag({
    required PetEmotion mood,
    required bool asleep,
    required double carriageWag,
    required bool blissful,
    required bool playing,
  }) {
    switch (kind) {
      case PetKind.cat:
        // A slow swish that speeds up and widens when annoyed. A sleeping cat
        // keeps its tail almost dead still - hence the 0.02.
        return (
          hz: mood == PetEmotion.anger ? 1.6 : 0.45,
          amp: asleep ? 0.02 : (mood == PetEmotion.anger ? 0.3 : 0.12),
        );
      case PetKind.bunny:
        // A scut, not a tail: it does not swing.
        return (hz: 0.0, amp: 0.0);
      case PetKind.dog:
        // Sleep stops it dead, and everything good speeds it up.
        return (
          hz: (asleep ? 0.0 : 1.4) +
              carriageWag +
              (blissful ? 2.2 : 0) +
              (playing ? 2.0 : 0),
          amp: asleep
              ? 0.03
              : (0.18 + (carriageWag > 0 || blissful ? 0.32 : 0.0)),
        );
    }
  }

  /// How much a content animal lifts its tail above the carriage default.
  ///
  /// A cat asks a question with its tail when it is happy; a dog and a rabbit
  /// do not, and a rabbit ignores its carriage setting entirely because the
  /// scut has no lift to give.
  double tailLiftBonus({
    required PetEmotion mood,
    required bool blissful,
  }) {
    if (kind == PetKind.bunny) return 0;
    if (kind == PetKind.cat && (blissful || mood == PetEmotion.joy)) {
      return 0.35;
    }
    return 0;
  }

  /// The per-segment curl of the tail, in radians.
  ///
  /// A happy dog curls its tail up toward its back and wraps it round asleep;
  /// a cat's tip hooks over when the tail is raised; a rabbit's does neither.
  double tailCurl({
    required bool asleep,
    required int index,
    required int segments,
    required double carriageWag,
  }) {
    switch (kind) {
      case PetKind.cat:
        return asleep ? -0.3 : (index >= segments - 3 ? -0.45 : 0.06);
      case PetKind.bunny:
        return 0.0;
      case PetKind.dog:
        return asleep ? -0.32 : 0.22 + carriageWag * 0.04;
    }
  }

  /// How much a love bite is part of this species' warning.
  ///
  /// A cat has a low threshold and a soft mouth: past its patience it turns and
  /// nips, without breaking skin and without meaning it. A dog would only ever
  /// lick; a rabbit goes rigid instead. This is the single behaviour that most
  /// separates "an animal that tolerates you" from "an animal that is a
  /// machine".
  bool get nipsWhenOverTouched => kind == PetKind.cat;

  // --- Habits --------------------------------------------------------------

  /// Whether a greeting is a tail held straight up.
  ///
  /// A cat walks toward a friend with its tail vertical and the tip hooked: it
  /// is the clearest single signal in cat body language. A dog's tail says the
  /// same thing by wagging low and wide, and a rabbit's says nothing.
  bool get greetsWithTailUp => kind == PetKind.cat;

  /// How much the back arches into a stretch.
  ///
  /// A cat's wake-up stretch is a long bow with the spine pulled up and the
  /// rump in the air; a dog stretches forward instead, and a rabbit's stretch
  /// is short because its body is already folded.
  double get stretchArch => switch (kind) {
        PetKind.cat => -0.62,
        PetKind.bunny => -0.3,
        PetKind.dog => -0.4,
      };

  /// Whether this species kneads with its front paws before settling.
  ///
  /// Pressing the paws alternately into something soft is a kitten behaviour a
  /// cat keeps for life, and it does it on a bed it means to stay on. Only the
  /// cat does this; there is nothing like it in a dog or a rabbit.
  bool get kneadsBeforeRest => kind == PetKind.cat;

  /// Whether an idle animal hunts rather than fidgets.
  ///
  /// A cat's idle play is a full sequence - flatten, stare, wiggle the rump,
  /// launch - because that is what its body is for. A dog chases its own tail
  /// and calls it play. Letting each species name its own action keeps the
  /// sequence honest instead of bending one animal into the shape of another.
  bool get stalksPrey => kind == PetKind.cat;

  /// The height of a pounce, as a fraction of this species' jump.
  ///
  /// A cat leaves the ground flat and fast - more forward than up - which is
  /// why its pounce reads differently from its jump even though both are
  /// airborne. A dog has no pounce at all.
  double get pounceRise => kind == PetKind.cat ? 0.55 : 1.0;

  /// Whether this animal turns only its head toward something, never its body.
  ///
  /// This is the mechanism behind the oldest cat joke there is: point at
  /// something and the dog goes to the thing, while the cat looks at your
  /// finger. Measured in dogs and cats repeatedly, and visible in any living
  /// room. Here the app has no pointing gesture, so the honest version of the
  /// fact is the underlying difference it comes from: a dog commits its whole
  /// body to what it is looking at, and a cat commits its head alone.
  bool get tracksWithHeadOnly => kind == PetKind.cat;

  /// How many licks one grooming bout runs for.
  ///
  /// A cat grooms in long runs - five, six strokes of the tongue in one go -
  /// and spends a third of its waking life at it. A dog licks once and stops.
  int get groomBout => switch (kind) {
        PetKind.cat => 5,
        PetKind.bunny => 3,
        PetKind.dog => 2,
      };

  /// How long a settled animal waits before its contentment becomes audible.
  ///
  /// A cat purrs when it feels safe - not when it is playing, and not when it
  /// has just been startled. Tying the purr to *security* rather than to joy is
  /// what makes it mean something: it is the sound of a cat that has decided
  /// nothing is going to happen. Zero means the species has no such sound.
  Duration get purrAfterSettling =>
      kind == PetKind.cat ? const Duration(seconds: 12) : Duration.zero;

  /// How strongly this species keeps away from water.
  ///
  /// Most cats will drink, but they drink badly: head high, quick laps, and a
  /// shake afterwards, because water on the paws is unbearable. The bowl is
  /// still the answer to thirst - this only changes the body. 0 is a dog
  /// drinking normally.
  double get waterAversion => kind == PetKind.cat ? 1.0 : 0.0;

  // --- Dog habits ----------------------------------------------------------

  /// Whether this animal answers a tap on the floor by going to it.
  ///
  /// This is the other half of `tracksWithHeadOnly`, and together they are the
  /// honest version of "the dog follows your point and the cat looks at your
  /// finger". The app has exactly one pointing gesture - a tap on the floor -
  /// and the two species already do different things with it: the dog walks to
  /// the spot, the cat lifts its head and stares at where the finger went.
  bool get followsTheTap => kind == PetKind.dog;

  /// Whether this animal digs with its front paws.
  ///
  /// Digging is a dog's displacement behaviour: bored, excited, or burying
  /// something, the front paws go alternately into the ground and the soil
  /// comes out behind. No cat does this and no rabbit does it this way - a
  /// rabbit's burrowing is a whole-body job, not a paw job.
  bool get digs => kind == PetKind.dog;

  /// Whether this animal carries something around in its mouth.
  ///
  /// A dog carries a toy the way a child carries a trophy: visibly, and for no
  /// reason except that it has it. Cats carry prey, silently, to somewhere
  /// private - which is a different behaviour and not this one.
  bool get carriesThings => kind == PetKind.dog;

  /// Whether this animal turns in circles before lying down.
  ///
  /// Three turns, then down. Nobody knows why dogs do it; every dog does. It
  /// is the last thing that happens before sleep, so it belongs to the moment
  /// the posture becomes a sleeping one.
  bool get circlesBeforeSleep => kind == PetKind.dog;

  /// Whether a sudden noise produces a bark.
  ///
  /// All three startle. Only the dog also says something about it, which is
  /// why a quiet house with a rabbit in it feels different from a house with a
  /// dog in it.
  bool get barksAtNoise => kind == PetKind.dog;

  /// Whether this animal leans its weight against a person's leg.
  ///
  /// A dog's lean is not affection in the abstract: it is the whole body's
  /// weight given to you, and it is one of the few unambiguous things a dog
  /// does. Cats rub; rabbits nudge. Only the dog leans.
  bool get leansOnPeople => kind == PetKind.dog;

  /// Whether excitement makes this animal's mouth water.
  ///
  /// A dog that is wound up - food coming, play starting - pants and drools.
  /// It is not pretty and it is not optional: it is the same autonomic
  /// response Pavlov measured.
  bool get droolsWhenExcited => kind == PetKind.dog;

  /// How long a sniffing bout runs when the animal arrives somewhere new.
  ///
  /// A dog reads a new room through its nose for several seconds before it
  /// does anything else. This is the length of that read, and it is the reason
  /// a dog that has just walked somewhere is not immediately distractible.
  Duration get sniffBout => switch (kind) {
        PetKind.dog => const Duration(milliseconds: 3400),
        PetKind.bunny => const Duration(milliseconds: 2400),
        PetKind.cat => const Duration(milliseconds: 1900),
      };

  // --- Rabbit habits -------------------------------------------------------

  /// Whether this animal has a slow blink at all.
  ///
  /// Cats and dogs both do it; rabbits do not, and giving a rabbit a cat's
  /// trust signal would be the exact sort of borrowing this whole wave exists
  /// to stop. A rabbit shows trust by flopping over, which is its own language.
  bool get slowBlinks => kind == PetKind.cat || kind == PetKind.dog;

  /// Whether an unknown sound stops this animal completely.
  ///
  /// This is not the same as being startled. A dog is startled and then looks;
  /// a rabbit goes rigid, because a rabbit's only defence in the open is to
  /// stop being seen moving. The freeze is longer than any other species'
  /// startle and it overrides everything.
  bool get freezesAtUnknownSound => kind == PetKind.bunny;

  /// How long a freeze lasts when something is heard and not identified.
  Duration get freezeLength => kind == PetKind.bunny
      ? const Duration(milliseconds: 2600)
      : Duration.zero;

  /// Whether this animal stands up on its hind legs to look over things.
  ///
  /// A rabbit's periscope: it goes vertical, front paws tucked to the chest,
  /// ears forward, and holds it. Nothing else in the app does this, and it is
  /// the single most rabbit-shaped thing a rabbit does.
  bool get periscopes => kind == PetKind.bunny;

  /// Whether this animal gnaws on wood and cardboard.
  ///
  /// A rabbit's teeth grow continuously, so chewing is not a habit - it is
  /// maintenance. Modelled as a long, quiet action with small debris.
  bool get gnaws => kind == PetKind.bunny;

  /// Whether this animal flops onto its side without warning.
  ///
  /// The flop is the loudest thing a rabbit's body language can say: it means
  /// the animal has decided this is the safest place it knows. It only
  /// happens when it is genuinely at ease, so it is gated on security, not on
  /// a dice roll.
  bool get flopsOver => kind == PetKind.bunny;

  /// Whether this animal cleans its ears with its hind feet.
  ///
  /// A rabbit washes its face and ears with wet front paws, then turns its
  /// head sideways and rakes a hind foot past the ear. A cat licks a paw and
  /// wipes; the hind-foot rake is the rabbit's own.
  bool get cleansEarsWithHindFeet => kind == PetKind.bunny;

  /// Whether this animal retreats to a corner when it is afraid.
  ///
  /// A frightened rabbit backs into the nearest enclosed space and stays
  /// there. It is not hiding in the sense of a game; it is the behaviour of an
  /// animal that wants a wall behind it.
  bool get retreatsToCorner => kind == PetKind.bunny;

  /// Nose twitches per second when calm, and when paying attention.
  ///
  /// A rabbit's nose is its instrument: it runs continuously, and it speeds up
  /// when the animal is interested and nearly stops when it is terrified. The
  /// rate is a readout of attention, which is why it is worth modelling rather
  /// than drawing as decoration.
  double get noseTwitchCalm => kind == PetKind.bunny ? 3.5 : 0.0;
  double get noseTwitchAlert => kind == PetKind.bunny ? 7.5 : 0.0;

  // --- Posture -------------------------------------------------------------
  /// The authored geometry of every posture for this species.
  Map<DogPosture, PostureTargets> get postures => PostureTargets.tableFor(kind);
}

/// What pulls an animal to do something when nothing is happening.
///
/// A flat weighted list of actions cannot express character: "sleepy dog" and
/// "sleepy cat" would then differ only in which actions exist, not in how much
/// the animal reaches for them. Grouping the repertoire by drive lets a
/// personality scale one drive without disturbing the others - a lazy animal
/// yawns more and chases its tail less, while both stay in the same species.
enum _IdleDrive {
  /// Paying attention to the world: sniffing, looking, listening.
  watch,

  /// Looking after the body: yawning, scratching, stretching.
  comfort,

  /// Cleaning itself.
  groom,

  /// Burning energy for the fun of it.
  play,
}

/// One personality's effect on an idle plan.
///
/// Multipliers rather than values, so a species' authored repertoire survives
/// intact and personality only bends it. All default to 1.0, so an unknown or
/// empty personality is simply an average animal rather than a broken one.
class _Temperament {
  const _Temperament({
    this.pace = 1.0,
    this.settle = 1.0,
    this.lie = 0.45,
    this.rest = 1.0,
    this.watch = 1.0,
    this.comfort = 1.0,
    this.groom = 1.0,
    this.play = 1.0,
  });

  /// How long between fidgets. Above 1 is a stiller animal.
  final double pace;

  /// How readily it lies down instead of fidgeting at all.
  final double settle;

  /// Given a rest, how likely it is a lie rather than a sit.
  final double lie;

  /// How long a rest lasts.
  final double rest;

  final double watch;
  final double comfort;
  final double groom;
  final double play;

  double drive(_IdleDrive d) => switch (d) {
        _IdleDrive.watch => watch,
        _IdleDrive.comfort => comfort,
        _IdleDrive.groom => groom,
        _IdleDrive.play => play,
      };
}

/// The five personalities the app creates pets with, as temperaments.
///
/// These are the numbers that make "playful" and "cheeky" different animals
/// rather than two labels on the same animal. A cheeky one is not merely
/// playful: it plays a little less and watches a lot more, because the
/// interesting part of cheek is noticing what it can get away with.
const Map<String, _Temperament> _temperaments = {
  // Rarely still, spends its energy, rests briefly.
  'playful': _Temperament(
    pace: 0.75,
    settle: 0.6,
    lie: 0.30,
    rest: 0.8,
    play: 3.2,
    comfort: 0.8,
    watch: 0.9,
  ),
  // Withdraws: watches, keeps still, avoids drawing attention, plays least.
  'shy': _Temperament(
    pace: 1.15,
    settle: 1.45,
    lie: 0.7,
    rest: 1.3,
    watch: 1.5,
    play: 0.35,
    groom: 1.2,
  ),
  // The opposite pole: slow, mostly lying down, fewest fidgets.
  'lazy': _Temperament(
    pace: 1.6,
    settle: 1.8,
    lie: 0.85,
    rest: 1.7,
    comfort: 1.6,
    play: 0.2,
    watch: 0.7,
  ),
  // Investigates everything; nose first, comfort last.
  'curious': _Temperament(
    pace: 0.9,
    settle: 0.85,
    lie: 0.35,
    rest: 0.9,
    watch: 2.4,
    play: 1.3,
    comfort: 0.7,
  ),
  // Notices, tests the limits, and is bolder about it than merely playful.
  'cheeky': _Temperament(
    pace: 0.8,
    settle: 0.7,
    lie: 0.35,
    rest: 0.85,
    watch: 1.7,
    play: 2.1,
    comfort: 0.6,
    groom: 0.8,
  ),
};

/// The resolved idle behaviour for one species and one personality.
class IdlePlan {
  const IdlePlan({
    required this.actions,
    required this.pace,
    required this.settleChance,
    required this.lieChance,
    required this.restLength,
  });

  /// Weighted actions, already scaled by personality. Never empty.
  final List<({DogAction action, double weight})> actions;

  /// Multiplier on the gap between fidgets.
  final double pace;

  /// Probability of lying down instead of fidgeting.
  final double settleChance;

  /// Given a rest, the probability it is a lie rather than a sit.
  final double lieChance;

  /// Multiplier on how long a rest lasts.
  final double restLength;

  /// Picks an action from the weighted list. Returns null only if the list is
  /// somehow empty, which a caller should treat as "do nothing".
  DogAction? pick(double roll) {
    final total = actions.fold<double>(0, (a, e) => a + e.weight);
    if (total <= 0) return null;
    var t = roll * total;
    for (final entry in actions) {
      t -= entry.weight;
      if (t <= 0) return entry.action;
    }
    return actions.last.action;
  }
}
