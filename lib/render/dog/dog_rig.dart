import 'dart:math' as math;
import 'dart:ui';

/// The dog's skeleton for one frame, in design space.
///
/// Design space: the dog stands on the ground line `y = 0`, faces `+x`, and
/// "up" is **negative y** (canvas convention). One design unit is one logical
/// pixel at scale 1; a standing dog is about 150 units long and 120 tall.
///
/// The skeleton is pure data: [DogBrain] decides it, [DogPainter] draws it,
/// and tests can check it (feet on the ground, legs the right length) without
/// a canvas.
class DogSkeleton {
  DogSkeleton({
    required this.hip,
    required this.shoulder,
    required this.arch,
    required this.headCenter,
    required this.headPitch,
    required this.headTurn,
    required this.headScale,
    required this.frontNear,
    required this.frontFar,
    required this.backNear,
    required this.backFar,
    required this.tail,
    required this.earNear,
    required this.earFar,
    required this.eyeOpen,
    required this.happyEyes,
    required this.gazeX,
    required this.gazeY,
    required this.eyeWide,
    required this.brow,
    required this.mouthOpen,
    required this.mouthCurve,
    required this.tongue,
    required this.blush,
    required this.squash,
    required this.bodyRoll,
    required this.facing,
    required this.prop,
    required this.propAmount,
    this.twitch = 0,
    this.dreamTwitch = 0,
    this.headYaw = 0,
    this.bed = 0,
    this.time = 0,
    this.earSpread = 0,
    this.pupil = 0,
    this.whisker = 0,
    this.tell = 0,
    this.tailPuff = 0,
  });

  /// 0..1 how much the sleeping bed is out: it puffs into place when the
  /// pet curls up to sleep and tucks away when it wakes.
  final double bed;

  /// Seconds since the brain started, for gentle decorative animation.
  final double time;

  /// 0..1 nose twitch (a rabbit's nose never stops; a cat's while sniffing).
  final double twitch;

  /// 0..1 a limb moving in sleep, 0 when awake.
  ///
  /// Separate from [twitch] on purpose: that one is the nose, which twitches
  /// for attention while the animal is awake, and this one is a leg or an ear
  /// moving while it is not. A sleeping animal that is perfectly still reads
  /// as a drawing; the twitch is the only thing saying it is somewhere else.
  final double dreamTwitch;

  /// Head yaw toward the thing being looked at, -1 (left) .. 1 (right).
  ///
  /// Signed, and that is the whole point: [headTurn] is a 0..1 blend between
  /// profile and front view, so it can say "looking at the viewer" but never
  /// "looking left". Without this channel a pet asked to watch a finger on its
  /// left simply kept facing forward, which reads as ignoring you.
  final double headYaw;

  /// How far the two ears splay apart, -1 (together, pointing) .. 1 (parted).
  ///
  /// Separate from `earNear`/`earFar` because those are *angles* and this is a
  /// distance: frightened ears both go back **and** part. One number could not
  /// say both, and forcing it to try is how fear used to look like sulking.
  final double earSpread;

  /// Pupil dilation, -1 (a slit) .. 1 (fully round).
  final double pupil;

  /// Whisker lift, -1 (drooped) .. 1 (fanned forward).
  final double whisker;

  /// 0..1 strength of a leaking true feeling, drawn over the composed face.
  ///
  /// Not a channel of its own - it modulates the others for a fraction of a
  /// second. A painter can use it to break the symmetry of the face, which is
  /// what makes a tell read as involuntary rather than as a new expression.
  final double tell;

  /// 0..1 how far the tail is puffed out, 0 for a normal tail.
  ///
  /// A frightened cat's tail doubles in width - the arrector muscles stand the
  /// fur up and it becomes a different object, not a tail that is a bit
  /// thicker. The brain decides; the painter multiplies. Only fear produces
  /// this, and only in a species with the anatomy for it.
  final double tailPuff;

  /// Hip and shoulder joints (spine ends).
  final Offset hip;
  final Offset shoulder;

  /// Spine curvature: positive rounds the back (curl, crouch), negative
  /// dips it (play bow, stretch).
  final double arch;

  final Offset headCenter;

  /// Head rotation in radians, positive tips the nose down.
  final double headPitch;

  /// 0 = profile, 1 = looking straight at the viewer.
  final double headTurn;

  /// Puppies have big heads; adults slightly smaller relative to the body.
  final double headScale;

  final LegPose frontNear;
  final LegPose frontFar;
  final LegPose backNear;
  final LegPose backFar;

  /// Tail joint positions, root first.
  final List<Offset> tail;

  /// Ear angles in radians from hanging straight down; positive swings back.
  final double earNear;
  final double earFar;

  final double eyeOpen;

  /// 0..1: eyes drawn as happy upward arcs (^ ^) — bliss, laughing.
  final double happyEyes;
  final double gazeX;
  final double gazeY;
  final double eyeWide;
  final double brow;
  final double mouthOpen;
  final double mouthCurve;

  /// 0..1 how far the tongue hangs out (panting, lapping, licking).
  final double tongue;
  final double blush;

  /// Landing compression, 0..0.3.
  final double squash;

  /// Whole-body rotation in radians (dangling when picked up, shaking).
  final double bodyRoll;

  /// 1 faces right, -1 is mirrored.
  final double facing;

  /// A prop drawn in front of the dog (food bowl, water bowl), or none.
  final DogProp prop;
  final double propAmount;

  bool get isFinite {
    bool ok(Offset o) => o.dx.isFinite && o.dy.isFinite;
    return ok(hip) &&
        ok(shoulder) &&
        ok(headCenter) &&
        arch.isFinite &&
        headPitch.isFinite &&
        frontNear.isFinite &&
        frontFar.isFinite &&
        backNear.isFinite &&
        backFar.isFinite &&
        tail.every(ok) &&
        earNear.isFinite &&
        earFar.isFinite &&
        eyeOpen.isFinite &&
        mouthOpen.isFinite;
  }

  /// Rough axis-aligned bounds of the body (for hit testing and tests).
  Rect get bounds {
    final points = <Offset>[
      hip,
      shoulder,
      headCenter,
      frontNear.paw,
      backNear.paw,
      ...tail,
    ];
    var r = Rect.fromPoints(points.first, points.first);
    for (final p in points) {
      r = r.expandToInclude(Rect.fromPoints(p, p));
    }
    return r.inflate(18);
  }
}

enum DogProp { none, foodBowl, waterBowl, ball, box, circle, toy }

/// One leg: root (hip/shoulder socket), middle joint, and paw.
/// Hind legs also carry the hock, between knee and paw.
class LegPose {
  const LegPose({
    required this.root,
    required this.knee,
    required this.paw,
    this.hock,
  });

  final Offset root;
  final Offset knee;
  final Offset? hock;
  final Offset paw;

  bool get isFinite =>
      root.dx.isFinite &&
      root.dy.isFinite &&
      knee.dx.isFinite &&
      knee.dy.isFinite &&
      paw.dx.isFinite &&
      paw.dy.isFinite;
}

/// Two-bone inverse kinematics.
///
/// Places the middle joint so that `|root→joint| == upper` and
/// `|joint→end| == lower`, bending toward [bendSign] (+1 bends the joint to
/// the dog's front, -1 to its back). If [target] is out of reach the limb is
/// straightened toward it and the end lands as close as it can.
({Offset joint, Offset end}) solveTwoBone({
  required Offset root,
  required Offset target,
  required double upper,
  required double lower,
  required double bendSign,
}) {
  var toTarget = target - root;
  var distance = toTarget.distance;
  final reach = upper + lower;
  if (distance < 1e-6) {
    toTarget = const Offset(0, 1);
    distance = 1e-6;
  }
  final minReach = (upper - lower).abs() + 1e-3;
  final d = distance.clamp(minReach, reach - 1e-3);
  final dir = toTarget / distance;
  // Law of cosines: angle at the root between the target line and the upper
  // bone.
  final cosA = ((upper * upper + d * d - lower * lower) / (2 * upper * d))
      .clamp(-1.0, 1.0);
  final a = math.acos(cosA);
  // Rotate dir by ±a. In canvas space (y down) a positive rotation is
  // clockwise; for a leg pointing down, clockwise swings the joint toward -x.
  final angle = -bendSign * a;
  final c = math.cos(angle);
  final s = math.sin(angle);
  final upperDir = Offset(dir.dx * c - dir.dy * s, dir.dx * s + dir.dy * c);
  final joint = root + upperDir * upper;
  final end = root + dir * d;
  return (joint: joint, end: end);
}

/// Leg lengths and attachment, shared by the brain and the painter.
class DogProportions {
  const DogProportions._();

  /// Radius of the skull, in paint units, before `headScale`.
  ///
  /// Shared rather than repeated: the painters draw the skull at
  /// `headBaseRadius * headScale` and the posture table has to carry its centre
  /// high enough for that circle to clear the ground. When the two disagree the
  /// head is drawn through the floor — which is how a newborn bunny ended up
  /// four units underground.
  static const double headBaseRadius = 25;

  static const double frontUpper = 27;
  static const double frontLower = 29;
  static const double backThigh = 26;
  static const double backShin = 24;
  static const double backFoot = 13;

  /// Standing socket heights above the ground.
  static const double shoulderHeight = 54;
  static const double hipHeight = 54;

  /// Socket x positions, relative to the dog's centre.
  static const double shoulderX = 30;
  static const double hipX = -30;

  static const double tailSegment = 7.5;
  static const int tailSegments = 6;
}

/// Which animal the rig is: the same skeleton, solver and springs drive all
/// three, with each species' own proportions, postures, gait and habits.
enum PetKind {
  dog,
  cat,
  bunny;

  static PetKind of(String species) => switch (species) {
        'cat' => PetKind.cat,
        'bunny' => PetKind.bunny,
        _ => PetKind.dog,
      };
}

/// Limb lengths and tail of one species, in design units.
class SpeciesProportions {
  const SpeciesProportions({
    required this.frontUpper,
    required this.frontLower,
    required this.backThigh,
    required this.backShin,
    required this.backFoot,
    required this.tailSegment,
    required this.tailSegments,
    required this.headScale,
    this.bodyScale = 1.0,
  });

  final double frontUpper;
  final double frontLower;
  final double backThigh;
  final double backShin;
  final double backFoot;
  final double tailSegment;
  final int tailSegments;
  final double headScale;

  /// Torso thickness relative to the adult of this species, 1.0 when grown.
  ///
  /// Kept separate from [headScale] because the two grow on different curves
  /// and the difference is what makes a juvenile read as juvenile: a young
  /// animal is round-bodied and big-headed at once, and either one alone just
  /// looks like a badly drawn adult.
  final double bodyScale;

  static const dog = SpeciesProportions(
    frontUpper: DogProportions.frontUpper,
    frontLower: DogProportions.frontLower,
    backThigh: DogProportions.backThigh,
    backShin: DogProportions.backShin,
    backFoot: DogProportions.backFoot,
    tailSegment: DogProportions.tailSegment,
    tailSegments: DogProportions.tailSegments,
    headScale: 1.12,
  );

  /// Slender legs, high hips, a long expressive tail.
  static const cat = SpeciesProportions(
    frontUpper: 24,
    frontLower: 27,
    backThigh: 25,
    backShin: 25,
    backFoot: 12,
    tailSegment: 7.5,
    tailSegments: 9,
    headScale: 1.0,
  );

  /// Short front legs, strong haunches, long hind feet, a puff of a tail.
  static const bunny = SpeciesProportions(
    frontUpper: 14,
    frontLower: 14,
    backThigh: 20,
    backShin: 15,
    backFoot: 20,
    tailSegment: 3,
    tailSegments: 2,
    headScale: 1.05,
  );

  static SpeciesProportions of(PetKind kind) => switch (kind) {
        PetKind.cat => cat,
        PetKind.bunny => bunny,
        PetKind.dog => dog,
      };

  /// This body at [growth] of the way from newborn to adult, 0..1.
  ///
  /// Not a uniform scale, and that is the whole point: a puppy is not a small
  /// dog. It has disproportionately short legs, a big head and a short body,
  /// and those three change at *different rates* as it grows. Scaling the
  /// whole drawing by 0.7 gives a miniature adult, which is the single most
  /// recognisable thing about bad animal art.
  ///
  /// The curves are the standard allometric ones: head and torso reach adult
  /// size early, legs keep growing long after. At `growth` 0 a dog's front leg
  /// is 62% of adult length and its head is 42% oversized; both reach 1.0
  /// together only at adulthood.
  SpeciesProportions at(double growth) {
    final g = growth.clamp(0.0, 1.0);
    // Legs: slow at first, then the growth spurt. A pup's legs look stubby
    // because they are, not because the artist forgot them.
    final leg = 0.62 + 0.38 * (g * g * (3 - 2 * g));
    // Head: born large, evens out. The allometric head/body ratio for a puppy
    // is about 1.25x the adult's *by body length*, and this is applied on top of
    // a base `headScale` that is already the adult's — so 1.42 here compounds
    // to 1.59x on a dog and 1.42x on a cat, at the same moment the legs are only
    // 0.62 of their length. That combination is what made a newborn read as a
    // head with a body attached, so the surplus is held to the real figure.
    final head = 1.27 - 0.27 * g;
    // Torso: grows faster than the legs early and slower than them late.
    final torso = 0.70 + 0.30 * math.sqrt(g);
    return SpeciesProportions(
      frontUpper: frontUpper * leg,
      frontLower: frontLower * leg,
      backThigh: backThigh * leg,
      backShin: backShin * leg,
      backFoot: backFoot * (0.75 + 0.25 * leg),
      tailSegment: tailSegment * torso,
      tailSegments: tailSegments,
      headScale: headScale * head,
      bodyScale: torso,
    );
  }
}
