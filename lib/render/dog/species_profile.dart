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
  static const catWalk = SpeciesGait(26, 0.68, 4.5, [0.0, 0.25, 0.5, 0.75], 0.6);
  static const catTrot = SpeciesGait(40, 0.52, 7, [0.0, 0.5, 0.5, 0.0], 1.4);
  static const catGallop = SpeciesGait(68, 0.34, 14, [0.0, 0.5, 0.08, 0.6], 4.2);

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

  static Map<DogPosture, PostureTargets> tableFor(PetKind kind) => switch (kind) {
        PetKind.cat => catTable,
        PetKind.bunny => bunnyTable,
        PetKind.dog => table,
      };

  /// A cat: higher hips, head carried low and forward; sits tall with the
  /// tail wrapped round; loafs with paws tucked; curls tight to sleep; crouches
  /// flat with ears back before a pounce.
  static const Map<DogPosture, PostureTargets> catTable = {
    DogPosture.stand: PostureTargets(
      hipH: 53, shoulderH: 49, hipX: -32, shoulderX: 30, arch: 0.05,
      headX: 22, headH: 24, headPitch: 0.05, backPawX: -1, frontPawX: 2,
      frontPawH: 0, tail: 0.9, ears: 0.0, eyes: 1,
    ),
    DogPosture.sit: PostureTargets(
      hipH: 15, shoulderH: 52, hipX: -18, shoulderX: 20, arch: 0.3,
      headX: 14, headH: 40, headPitch: -0.05, backPawX: 18, frontPawX: 0,
      frontPawH: 0, tail: -1.1, ears: 0.0, eyes: 1,
    ),
    DogPosture.lie: PostureTargets(
      hipH: 15, shoulderH: 17, hipX: -26, shoulderX: 24, arch: 0.25,
      headX: 20, headH: 20, headPitch: 0.05, backPawX: 8, frontPawX: 10,
      frontPawH: 0, tail: -0.9, ears: 0.05, eyes: 0.8,
    ),
    DogPosture.sleep: PostureTargets(
      hipH: 13, shoulderH: 13, hipX: -22, shoulderX: 18, arch: 1.0,
      headX: -10, headH: 2, headPitch: 0.8, backPawX: 18, frontPawX: 8,
      frontPawH: 0, tail: -1.2, ears: 0.2, eyes: 0,
    ),
    DogPosture.bow: PostureTargets(
      hipH: 56, shoulderH: 18, hipX: -32, shoulderX: 32, arch: -0.55,
      headX: 26, headH: 14, headPitch: -0.2, backPawX: -6, frontPawX: 34,
      frontPawH: 0, tail: 1.2, ears: -0.1, eyes: 0.6,
    ),
    DogPosture.beg: PostureTargets(
      hipH: 15, shoulderH: 74, hipX: -12, shoulderX: 6, arch: 0.1,
      headX: 10, headH: 32, headPitch: -0.15, backPawX: 16, frontPawX: 14,
      frontPawH: 44, tail: 0.2, ears: -0.1, eyes: 1,
    ),
    DogPosture.crouch: PostureTargets(
      hipH: 24, shoulderH: 16, hipX: -30, shoulderX: 26, arch: 0.1,
      headX: 24, headH: 8, headPitch: 0.15, backPawX: 4, frontPawX: 8,
      frontPawH: 0, tail: -0.25, ears: 0.9, eyes: 1,
    ),
    DogPosture.dangle: PostureTargets(
      hipH: 38, shoulderH: 70, hipX: -24, shoulderX: 22, arch: 0.15,
      headX: 14, headH: 32, headPitch: -0.1, backPawX: 0, frontPawX: 2,
      frontPawH: 18, tail: -0.7, ears: 0.4, eyes: 1,
    ),
  };

  /// A rabbit: a round hunched back, haunches high, hind feet under the
  /// body; a "loaf" to rest, a flop on the side to sleep, up on its hind
  /// legs ("periscope") to beg, flat with ears back when frightened.
  static const Map<DogPosture, PostureTargets> bunnyTable = {
    DogPosture.stand: PostureTargets(
      hipH: 30, shoulderH: 25, hipX: -22, shoulderX: 18, arch: 0.65,
      headX: 16, headH: 22, headPitch: 0.05, backPawX: 12, frontPawX: 4,
      frontPawH: 0, tail: 0.0, ears: 0.0, eyes: 1,
    ),
    DogPosture.sit: PostureTargets(
      hipH: 16, shoulderH: 20, hipX: -18, shoulderX: 14, arch: 0.75,
      headX: 14, headH: 22, headPitch: 0.0, backPawX: 14, frontPawX: 6,
      frontPawH: 0, tail: 0.0, ears: 0.0, eyes: 1,
    ),
    DogPosture.lie: PostureTargets(
      hipH: 13, shoulderH: 13, hipX: -18, shoulderX: 14, arch: 0.8,
      headX: 14, headH: 16, headPitch: 0.1, backPawX: 10, frontPawX: 4,
      frontPawH: 0, tail: 0.0, ears: 0.35, eyes: 0.75,
    ),
    DogPosture.sleep: PostureTargets(
      hipH: 11, shoulderH: 10, hipX: -24, shoulderX: 20, arch: 0.15,
      headX: 20, headH: 6, headPitch: 0.45, backPawX: -12, frontPawX: 16,
      frontPawH: 0, tail: 0.0, ears: 0.9, eyes: 0,
    ),
    DogPosture.bow: PostureTargets(
      hipH: 32, shoulderH: 12, hipX: -24, shoulderX: 22, arch: -0.2,
      headX: 20, headH: 8, headPitch: -0.1, backPawX: 6, frontPawX: 16,
      frontPawH: 0, tail: 0.0, ears: 0.4, eyes: 0.7,
    ),
    DogPosture.beg: PostureTargets(
      hipH: 14, shoulderH: 50, hipX: -10, shoulderX: 4, arch: 0.2,
      headX: 8, headH: 26, headPitch: -0.1, backPawX: 14, frontPawX: 10,
      frontPawH: 30, tail: 0.0, ears: -0.2, eyes: 1,
    ),
    DogPosture.crouch: PostureTargets(
      hipH: 14, shoulderH: 11, hipX: -20, shoulderX: 16, arch: 0.45,
      headX: 16, headH: 8, headPitch: 0.2, backPawX: 10, frontPawX: 6,
      frontPawH: 0, tail: 0.0, ears: 1.2, eyes: 1,
    ),
    DogPosture.dangle: PostureTargets(
      hipH: 30, shoulderH: 48, hipX: -16, shoulderX: 12, arch: 0.4,
      headX: 10, headH: 26, headPitch: -0.1, backPawX: 0, frontPawX: 2,
      frontPawH: 12, tail: 0.0, ears: 0.6, eyes: 1,
    ),
  };

  static const Map<DogPosture, PostureTargets> table = {
    DogPosture.stand: PostureTargets(
      hipH: 53, shoulderH: 55, hipX: -30, shoulderX: 30, arch: 0.0,
      headX: 20, headH: 30, headPitch: 0.0, backPawX: -2, frontPawX: 3,
      frontPawH: 0, tail: 0.75, ears: 0.0, eyes: 1,
    ),
    DogPosture.sit: PostureTargets(
      hipH: 18, shoulderH: 50, hipX: -22, shoulderX: 24, arch: 0.25,
      headX: 16, headH: 38, headPitch: -0.05, backPawX: 22, frontPawX: 2,
      frontPawH: 0, tail: -0.2, ears: 0.0, eyes: 1,
    ),
    DogPosture.lie: PostureTargets(
      hipH: 16, shoulderH: 20, hipX: -30, shoulderX: 28, arch: 0.05,
      headX: 24, headH: 22, headPitch: 0.08, backPawX: 26, frontPawX: 34,
      frontPawH: 0, tail: -0.35, ears: 0.15, eyes: 1,
    ),
    DogPosture.sleep: PostureTargets(
      hipH: 14, shoulderH: 15, hipX: -26, shoulderX: 22, arch: 0.85,
      headX: -6, headH: 2, headPitch: 0.7, backPawX: 22, frontPawX: 10,
      frontPawH: 0, tail: -0.9, ears: 0.35, eyes: 0,
    ),
    DogPosture.bow: PostureTargets(
      hipH: 56, shoulderH: 22, hipX: -32, shoulderX: 30, arch: -0.45,
      headX: 26, headH: 16, headPitch: -0.15, backPawX: -4, frontPawX: 30,
      frontPawH: 0, tail: 1.05, ears: -0.2, eyes: 1,
    ),
    DogPosture.beg: PostureTargets(
      hipH: 16, shoulderH: 78, hipX: -14, shoulderX: 6, arch: 0.15,
      headX: 10, headH: 34, headPitch: -0.12, backPawX: 18, frontPawX: 12,
      frontPawH: 46, tail: 0.3, ears: -0.15, eyes: 1,
    ),
    DogPosture.crouch: PostureTargets(
      hipH: 30, shoulderH: 28, hipX: -30, shoulderX: 28, arch: 0.35,
      headX: 22, headH: 10, headPitch: 0.25, backPawX: 6, frontPawX: 8,
      frontPawH: 0, tail: -1.0, ears: 0.8, eyes: 0.7,
    ),
    DogPosture.dangle: PostureTargets(
      hipH: 40, shoulderH: 70, hipX: -26, shoulderX: 24, arch: 0.2,
      headX: 16, headH: 34, headPitch: -0.1, backPawX: 0, frontPawX: 2,
      frontPawH: 18, tail: -0.5, ears: 0.3, eyes: 1,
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
    if (gait == SpeciesGait.gallop || gait == SpeciesGait.catGallop) return wave * amount;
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

  /// Whether the tail is a signalling organ at all.
  ///
  /// A rabbit's tail is a stub that does nothing; a cat's is the most
  /// expressive part of it and moves almost independently; a dog's is a flag.
  bool get wagsTail => kind != PetKind.bunny;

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
          amp: asleep ? 0.03 : (0.18 + (carriageWag > 0 || blissful ? 0.32 : 0.0)),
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
    if (kind == PetKind.cat && (blissful || mood == PetEmotion.joy)) return 0.35;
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

  // --- Posture -------------------------------------------------------------

  /// The authored geometry of every posture for this species.
  Map<DogPosture, PostureTargets> get postures =>
      PostureTargets.tableFor(kind);
}
