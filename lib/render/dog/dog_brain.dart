import 'dart:math' as math;
import 'dart:ui';

import '../../core/models/behavior_type.dart';
import '../pet_2d/pet_emotion.dart';
import '../pet_2d/springs.dart';
import 'dog_particles.dart';
import 'dog_rig.dart';

/// Whole-body stances the dog blends between.
enum DogPosture { stand, sit, lie, sleep, bow, beg, crouch, dangle }

/// Short self-contained actions that ride on top of a posture.
enum DogAction {
  none,
  sniff,
  scratch,
  yawn,
  stretch,
  shake,
  lookAround,
  headTilt,
  chaseTail,
  eat,
  drink,
  jump,
  wiggle,
  bellyKick,
  startle,
  lick,

  /// The trick: lie down, roll belly-up (paws pedalling), roll back over.
  rollOver,

  /// A quick strike with the near front paw (a cat batting at a dog).
  swat,
}

/// Sounds the body asks for. The stage turns them into audio, so the brain
/// stays testable and silent.
enum DogCue {
  footstep,
  bark,
  yip,
  whine,
  happy,
  sniff,
  crunch,
  lap,
  shake,
  yawn,
  thud,
  sparkle,
  boop,
  pantOn,
  pantOff,
  snoreOn,
  snoreOff,
}

class _Gait {
  const _Gait(this.stride, this.duty, this.lift, this.phases, this.bob);

  /// Distance one foot travels per cycle, design units.
  final double stride;

  /// Fraction of the cycle a foot is on the ground.
  final double duty;
  final double lift;

  /// Phase offsets: back near, front near, back far, front far.
  final List<double> phases;
  final double bob;

  static const walk = _Gait(30, 0.64, 6, [0.0, 0.25, 0.5, 0.75], 1.4);
  static const trot = _Gait(44, 0.5, 9, [0.0, 0.5, 0.5, 0.0], 2.2);
  static const gallop = _Gait(70, 0.36, 15, [0.0, 0.52, 0.1, 0.62], 5.0);

  /// A cat's walk: long contact, low steps, almost no bob (stealthy).
  static const catWalk = _Gait(26, 0.68, 4.5, [0.0, 0.25, 0.5, 0.75], 0.6);
  static const catTrot = _Gait(40, 0.52, 7, [0.0, 0.5, 0.5, 0.0], 1.4);
  static const catGallop = _Gait(68, 0.34, 14, [0.0, 0.5, 0.08, 0.6], 4.2);

  /// A rabbit hops: both hind feet push together, the front pair lands
  /// together, and the whole body rises and falls once per hop.
  static const hop = _Gait(40, 0.3, 15, [0.0, 0.42, 0.04, 0.46], 11);
  static const bigHop = _Gait(64, 0.24, 22, [0.0, 0.42, 0.04, 0.46], 16);
}

/// Target numbers for one posture. Blended through springs, so changing
/// posture reads as the dog shifting its weight, not as a cut.
class _PostureTargets {
  const _PostureTargets({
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

  static Map<DogPosture, _PostureTargets> tableFor(PetKind kind) => switch (kind) {
        PetKind.cat => catTable,
        PetKind.bunny => bunnyTable,
        PetKind.dog => table,
      };

  /// A cat: higher hips, head carried low and forward; sits tall with the
  /// tail wrapped round; loafs with paws tucked; curls tight to sleep; crouches
  /// flat with ears back before a pounce.
  static const Map<DogPosture, _PostureTargets> catTable = {
    DogPosture.stand: _PostureTargets(
      hipH: 53, shoulderH: 49, hipX: -32, shoulderX: 30, arch: 0.05,
      headX: 22, headH: 24, headPitch: 0.05, backPawX: -1, frontPawX: 2,
      frontPawH: 0, tail: 0.9, ears: 0.0, eyes: 1,
    ),
    DogPosture.sit: _PostureTargets(
      hipH: 15, shoulderH: 52, hipX: -18, shoulderX: 20, arch: 0.3,
      headX: 14, headH: 40, headPitch: -0.05, backPawX: 18, frontPawX: 0,
      frontPawH: 0, tail: -1.1, ears: 0.0, eyes: 1,
    ),
    DogPosture.lie: _PostureTargets(
      hipH: 15, shoulderH: 17, hipX: -26, shoulderX: 24, arch: 0.25,
      headX: 20, headH: 20, headPitch: 0.05, backPawX: 8, frontPawX: 10,
      frontPawH: 0, tail: -0.9, ears: 0.05, eyes: 0.8,
    ),
    DogPosture.sleep: _PostureTargets(
      hipH: 13, shoulderH: 13, hipX: -22, shoulderX: 18, arch: 1.0,
      headX: -10, headH: 2, headPitch: 0.8, backPawX: 18, frontPawX: 8,
      frontPawH: 0, tail: -1.2, ears: 0.2, eyes: 0,
    ),
    DogPosture.bow: _PostureTargets(
      hipH: 56, shoulderH: 18, hipX: -32, shoulderX: 32, arch: -0.55,
      headX: 26, headH: 14, headPitch: -0.2, backPawX: -6, frontPawX: 34,
      frontPawH: 0, tail: 1.2, ears: -0.1, eyes: 0.6,
    ),
    DogPosture.beg: _PostureTargets(
      hipH: 15, shoulderH: 74, hipX: -12, shoulderX: 6, arch: 0.1,
      headX: 10, headH: 32, headPitch: -0.15, backPawX: 16, frontPawX: 14,
      frontPawH: 44, tail: 0.2, ears: -0.1, eyes: 1,
    ),
    DogPosture.crouch: _PostureTargets(
      hipH: 24, shoulderH: 16, hipX: -30, shoulderX: 26, arch: 0.1,
      headX: 24, headH: 8, headPitch: 0.15, backPawX: 4, frontPawX: 8,
      frontPawH: 0, tail: -0.25, ears: 0.9, eyes: 1,
    ),
    DogPosture.dangle: _PostureTargets(
      hipH: 38, shoulderH: 70, hipX: -24, shoulderX: 22, arch: 0.15,
      headX: 14, headH: 32, headPitch: -0.1, backPawX: 0, frontPawX: 2,
      frontPawH: 18, tail: -0.7, ears: 0.4, eyes: 1,
    ),
  };

  /// A rabbit: a round hunched back, haunches high, hind feet under the
  /// body; a "loaf" to rest, a flop on the side to sleep, up on its hind
  /// legs ("periscope") to beg, flat with ears back when frightened.
  static const Map<DogPosture, _PostureTargets> bunnyTable = {
    DogPosture.stand: _PostureTargets(
      hipH: 30, shoulderH: 25, hipX: -22, shoulderX: 18, arch: 0.65,
      headX: 16, headH: 22, headPitch: 0.05, backPawX: 12, frontPawX: 4,
      frontPawH: 0, tail: 0.0, ears: 0.0, eyes: 1,
    ),
    DogPosture.sit: _PostureTargets(
      hipH: 16, shoulderH: 20, hipX: -18, shoulderX: 14, arch: 0.75,
      headX: 14, headH: 22, headPitch: 0.0, backPawX: 14, frontPawX: 6,
      frontPawH: 0, tail: 0.0, ears: 0.0, eyes: 1,
    ),
    DogPosture.lie: _PostureTargets(
      hipH: 13, shoulderH: 13, hipX: -18, shoulderX: 14, arch: 0.8,
      headX: 14, headH: 16, headPitch: 0.1, backPawX: 10, frontPawX: 4,
      frontPawH: 0, tail: 0.0, ears: 0.35, eyes: 0.75,
    ),
    DogPosture.sleep: _PostureTargets(
      hipH: 11, shoulderH: 10, hipX: -24, shoulderX: 20, arch: 0.15,
      headX: 20, headH: 6, headPitch: 0.45, backPawX: -12, frontPawX: 16,
      frontPawH: 0, tail: 0.0, ears: 0.9, eyes: 0,
    ),
    DogPosture.bow: _PostureTargets(
      hipH: 32, shoulderH: 12, hipX: -24, shoulderX: 22, arch: -0.2,
      headX: 20, headH: 8, headPitch: -0.1, backPawX: 6, frontPawX: 16,
      frontPawH: 0, tail: 0.0, ears: 0.4, eyes: 0.7,
    ),
    DogPosture.beg: _PostureTargets(
      hipH: 14, shoulderH: 50, hipX: -10, shoulderX: 4, arch: 0.2,
      headX: 8, headH: 26, headPitch: -0.1, backPawX: 14, frontPawX: 10,
      frontPawH: 30, tail: 0.0, ears: -0.2, eyes: 1,
    ),
    DogPosture.crouch: _PostureTargets(
      hipH: 14, shoulderH: 11, hipX: -20, shoulderX: 16, arch: 0.45,
      headX: 16, headH: 8, headPitch: 0.2, backPawX: 10, frontPawX: 6,
      frontPawH: 0, tail: 0.0, ears: 1.2, eyes: 1,
    ),
    DogPosture.dangle: _PostureTargets(
      hipH: 30, shoulderH: 48, hipX: -16, shoulderX: 12, arch: 0.4,
      headX: 10, headH: 26, headPitch: -0.1, backPawX: 0, frontPawX: 2,
      frontPawH: 12, tail: 0.0, ears: 0.6, eyes: 1,
    ),
  };

  static const Map<DogPosture, _PostureTargets> table = {
    DogPosture.stand: _PostureTargets(
      hipH: 53, shoulderH: 55, hipX: -30, shoulderX: 30, arch: 0.0,
      headX: 20, headH: 30, headPitch: 0.0, backPawX: -2, frontPawX: 3,
      frontPawH: 0, tail: 0.75, ears: 0.0, eyes: 1,
    ),
    DogPosture.sit: _PostureTargets(
      hipH: 18, shoulderH: 50, hipX: -22, shoulderX: 24, arch: 0.25,
      headX: 16, headH: 38, headPitch: -0.05, backPawX: 22, frontPawX: 2,
      frontPawH: 0, tail: -0.2, ears: 0.0, eyes: 1,
    ),
    DogPosture.lie: _PostureTargets(
      hipH: 16, shoulderH: 20, hipX: -30, shoulderX: 28, arch: 0.05,
      headX: 24, headH: 22, headPitch: 0.08, backPawX: 26, frontPawX: 34,
      frontPawH: 0, tail: -0.35, ears: 0.15, eyes: 1,
    ),
    DogPosture.sleep: _PostureTargets(
      hipH: 14, shoulderH: 15, hipX: -26, shoulderX: 22, arch: 0.85,
      headX: -6, headH: 2, headPitch: 0.7, backPawX: 22, frontPawX: 10,
      frontPawH: 0, tail: -0.9, ears: 0.35, eyes: 0,
    ),
    DogPosture.bow: _PostureTargets(
      hipH: 56, shoulderH: 22, hipX: -32, shoulderX: 30, arch: -0.45,
      headX: 26, headH: 16, headPitch: -0.15, backPawX: -4, frontPawX: 30,
      frontPawH: 0, tail: 1.05, ears: -0.2, eyes: 1,
    ),
    DogPosture.beg: _PostureTargets(
      hipH: 16, shoulderH: 78, hipX: -14, shoulderX: 6, arch: 0.15,
      headX: 10, headH: 34, headPitch: -0.12, backPawX: 18, frontPawX: 12,
      frontPawH: 46, tail: 0.3, ears: -0.15, eyes: 1,
    ),
    DogPosture.crouch: _PostureTargets(
      hipH: 30, shoulderH: 28, hipX: -30, shoulderX: 28, arch: 0.35,
      headX: 22, headH: 10, headPitch: 0.25, backPawX: 6, frontPawX: 8,
      frontPawH: 0, tail: -1.0, ears: 0.8, eyes: 0.7,
    ),
    DogPosture.dangle: _PostureTargets(
      hipH: 40, shoulderH: 70, hipX: -26, shoulderX: 24, arch: 0.2,
      headX: 16, headH: 34, headPitch: -0.1, backPawX: 0, frontPawX: 2,
      frontPawH: 18, tail: -0.5, ears: 0.3, eyes: 1,
    ),
  };
}

/// Decides, frame by frame, where every part of the dog is.
///
/// Feet are planted: the gait clock advances with the distance actually
/// travelled, so a paw on the ground stays where it was put while the body
/// passes over it. Everything that reacts (posture, ears, tail, face) goes
/// through springs, so it lags, overshoots and settles like flesh.
class DogBrain {
  DogBrain({int seed = 7, this.kind = PetKind.dog})
      : _prop = SpeciesProportions.of(kind),
        _rng = math.Random(seed),
        _drift = ValueNoise(seed: seed),
        _blink = BlinkSchedule(
          period: 3.6 + (seed % 5) * 0.31,
          duration: 0.12,
          seed: seed,
        ) {
    _nextIdleAction = 3 + _rng.nextDouble() * 4;
    for (final p in _table[DogPosture.stand]!._fields) {
      _post.add(SpringDamper(target: p, stiffness: 60, dampingRatio: 0.9));
    }
  }

  /// Dog, cat or bunny: one engine, each species' own body and habits.
  final PetKind kind;
  final SpeciesProportions _prop;
  Map<DogPosture, _PostureTargets> get _table => _PostureTargets.tableFor(kind);

  /// A rabbit's twisting happy leap: seconds left.
  double _binky = 0;

  final math.Random _rng;
  final ValueNoise _drift;
  final BlinkSchedule _blink;
  final DogParticles particles = DogParticles();
  final List<DogCue> _cues = <DogCue>[];

  double _time = 0;
  double get time => _time;

  // --- State -----------------------------------------------------------------
  BehaviorType _behavior = BehaviorType.idle;
  BehaviorType get behavior => _behavior;

  DogPosture _posture = DogPosture.stand;
  DogPosture get posture => _posture;

  /// A posture chosen by the dog itself while idle (sit for a while, lie
  /// down), with how long it keeps it.
  DogPosture? _idlePosture;
  double _idlePostureLeft = 0;

  DogAction _action = DogAction.none;
  double _actionTime = 0;
  double _actionLength = 0;
  DogAction get action => _action;

  double _nextIdleAction = 4;
  bool _pickedUp = false;
  bool get pickedUp => _pickedUp;

  PetEmotion _emotion = PetEmotion.calm;
  PetEmotion _flash = PetEmotion.calm;
  double _flashLeft = 0;
  PetEmotion get emotion => _flashLeft > 0 ? _flash : _emotion;

  /// Seconds of bliss left after a stroke (eyes ^ ^, leaning in).
  double _bliss = 0;
  bool _stroking = false;

  double _facing = 1;
  double get facing => _facing;
  final SpringDamper _turn = SpringDamper(target: 1, stiffness: 90, dampingRatio: 0.85);

  /// The bed puffs out (a little overshoot) when the pet goes to sleep.
  final SpringDamper _bed = SpringDamper(target: 0, stiffness: 70, dampingRatio: 0.6);

  /// How far through a turn the body is: 0 = side on, 1 = facing the viewer.
  double get _turning => (1 - _turn.value.abs()).clamp(0.0, 1.0);

  /// Gait clock (cycles) and how strongly the gait is applied (0..1).
  double _gaitPhase = 0;
  final SpringDamper _gaitAmount =
      SpringDamper(target: 0, stiffness: 40, dampingRatio: 1);
  _Gait _gait = _Gait.walk;
  final List<bool> _footDown = [true, true, true, true];

  final List<SpringDamper> _post = <SpringDamper>[];

  // Secondary motion.
  final SpringDamper _earNear =
      SpringDamper(target: 0, stiffness: 120, dampingRatio: 0.32);
  final SpringDamper _earFar =
      SpringDamper(target: 0, stiffness: 104, dampingRatio: 0.36);
  late final List<SpringDamper> _tail = List.generate(
    _prop.tailSegments,
    (i) => SpringDamper(
      target: 0,
      // Stiff at the root, loose at the tip, whatever the tail's length (a
      // fixed step per segment went negative on a cat's long tail).
      stiffness: 260 - i * (170 / math.max(1, _prop.tailSegments - 1)),
      dampingRatio: 0.42 + i * 0.03,
    ),
  );
  final SpringDamper _headTurn =
      SpringDamper(target: 0, stiffness: 70, dampingRatio: 0.8);
  final SpringDamper _lean =
      SpringDamper(target: 0, stiffness: 90, dampingRatio: 0.55);
  final SpringDamper _lift =
      SpringDamper(target: 0, stiffness: 150, dampingRatio: 0.45);
  final SpringDamper _squash =
      SpringDamper(target: 0, stiffness: 320, dampingRatio: 0.85);
  final SpringDamper _brow =
      SpringDamper(target: 0, stiffness: 120, dampingRatio: 0.7);
  final SpringDamper _mouthCurve =
      SpringDamper(target: 0, stiffness: 120, dampingRatio: 0.7);
  final SpringDamper _eyeWide =
      SpringDamper(target: 0, stiffness: 140, dampingRatio: 0.6);
  double _liftPrev = 0;

  // The authored jump: has it left the ground, has it landed yet.
  bool _jumpTookOff = true;
  bool _jumpLanded = true;

  /// How high a jump goes, in design units (a cat springs highest).
  double get _jumpHeight => switch (kind) {
        PetKind.cat => 62,
        PetKind.bunny => 46,
        PetKind.dog => 54,
      };

  /// Where the user's finger is, in design space relative to the dog's feet,
  /// or null when there is nothing to look at.
  Offset? _lookTarget;
  double _lookHold = 0;

  /// Exertion builds while running and makes the dog pant.
  double _exertion = 0;
  bool _panting = false;
  bool _snoring = false;

  DogSkeleton? _skeleton;
  DogSkeleton get skeleton => _skeleton ??= _solve(0);

  /// Sounds requested since the last call.
  List<DogCue> drainCues() {
    if (_cues.isEmpty) return const <DogCue>[];
    final out = List<DogCue>.of(_cues);
    _cues.clear();
    return out;
  }

  // --- Inputs ------------------------------------------------------------------

  void feel(PetEmotion value) => _emotion = value;

  /// No fidgeting on its own (breathing together, calm corner).
  bool quiet = false;

  /// playful, shy, lazy, curious, cheeky, or empty for none.
  String personality = '';

  /// Seconds of dizziness left after the phone was shaken.
  double _dizzy = 0;
  bool get dizzy => _dizzy > 0;

  /// Seconds of dancing left (music in the headphones).
  double _dance = 0;
  bool get dancing => _dance > 0;

  /// The phone was shaken: the dog wobbles, eyes rolling, then shakes it off.
  void makeDizzy({double seconds = 3.5}) {
    _idlePosture = DogPosture.sit;
    _idlePostureLeft = seconds;
    _dizzy = seconds;
    flash(PetEmotion.surprise, seconds: 1.0);
    _cues.add(DogCue.whine);
  }

  /// A rabbit's happy twisting leap.
  void binky() {
    perform(DogAction.jump);
    _binky = 0.6;
    flash(PetEmotion.joy, seconds: 2);
  }

  /// A rabbit thumps a hind foot when something startles it.
  void thump() {
    _idlePosture = DogPosture.crouch;
    _idlePostureLeft = 1.5;
    _cues.add(DogCue.thud);
    flash(PetEmotion.fear, seconds: 1.5);
  }

  /// What a cat or a rabbit does when nothing is going on.
  DogAction? _speciesIdle(PetEmotion mood) {
    final r = _rng.nextDouble();
    if (kind == PetKind.cat) {
      if (_idlePosture == null && r < 0.3) {
        // Cats settle often: a loaf, or sitting tall to watch.
        _idlePosture = _rng.nextDouble() < 0.55 ? DogPosture.lie : DogPosture.sit;
        _idlePostureLeft = 10 + _rng.nextDouble() * 20;
        return null;
      }
      return switch (_rng.nextDouble()) {
        < 0.3 => DogAction.lick, // grooming
        < 0.42 => DogAction.stretch,
        < 0.54 => DogAction.yawn,
        < 0.64 => DogAction.scratch,
        < 0.8 => DogAction.lookAround,
        < 0.9 => DogAction.headTilt,
        _ => DogAction.sniff,
      };
    }
    // Bunny.
    if (mood == PetEmotion.fear && r < 0.4) {
      thump();
      return null;
    }
    if (mood == PetEmotion.joy && r < 0.25) {
      binky();
      return null;
    }
    if (_idlePosture == null && r < 0.35) {
      _idlePosture = _rng.nextDouble() < 0.2 ? DogPosture.beg : DogPosture.lie;
      _idlePostureLeft = _idlePosture == DogPosture.beg ? 2.5 : 12 + _rng.nextDouble() * 16;
      return null;
    }
    return switch (_rng.nextDouble()) {
      < 0.35 => DogAction.sniff,
      < 0.5 => DogAction.headTilt, // ear twitch
      < 0.68 => DogAction.lick, // washing its face
      < 0.82 => DogAction.lookAround,
      < 0.92 => DogAction.stretch,
      _ => DogAction.yawn,
    };
  }

  /// A happy bark (or two), on command.
  void bark({int times = 2}) {
    for (var i = 0; i < times; i++) {
      _cues.add(DogCue.bark);
    }
    flash(PetEmotion.joy, seconds: 1.5);
  }

  /// Dances on the spot for [seconds] (bobbing, wagging, little hops).
  void dance({double seconds = 8}) {
    _dance = seconds;
    flash(PetEmotion.joy, seconds: seconds);
  }

  /// Settles into [posture] for [seconds] while idle.
  void settle(DogPosture posture, {double seconds = 20}) {
    _idlePosture = posture;
    _idlePostureLeft = seconds;
  }

  void flash(PetEmotion value, {double seconds = 2.0}) {
    _flash = value;
    _flashLeft = seconds;
  }

  /// Starts [action] unless a more important one is running.
  bool perform(DogAction action, {double? seconds}) {
    if (_action != DogAction.none &&
        _priority(action) < _priority(_action)) {
      return false;
    }
    _action = action;
    _actionTime = 0;
    _actionLength = seconds ?? _defaultLength(action);
    switch (action) {
      case DogAction.jump:
        _jumpTookOff = false;
        _jumpLanded = false;
        _cues.add(DogCue.yip);
      case DogAction.shake:
        _cues.add(DogCue.shake);
      case DogAction.yawn:
        _cues.add(DogCue.yawn);
      case DogAction.sniff:
        _cues.add(DogCue.sniff);
      case DogAction.startle:
        _lift.impulse(-120);
        _earNear.impulse(18);
        _earFar.impulse(15);
        flash(PetEmotion.surprise, seconds: 1.2);
      case DogAction.wiggle:
        flash(PetEmotion.joy, seconds: 2.5);
      default:
        break;
    }
    return true;
  }

  static int _priority(DogAction a) => switch (a) {
        DogAction.eat || DogAction.drink => 3,
        DogAction.startle ||
        DogAction.jump ||
        DogAction.bellyKick ||
        DogAction.rollOver ||
        DogAction.swat =>
          2,
        DogAction.shake || DogAction.wiggle || DogAction.lick => 2,
        _ => 1,
      };

  static double _defaultLength(DogAction a) => switch (a) {
        DogAction.sniff => 2.2,
        DogAction.scratch => 2.4,
        DogAction.yawn => 1.7,
        DogAction.stretch => 2.0,
        DogAction.shake => 1.3,
        DogAction.lookAround => 2.6,
        DogAction.headTilt => 1.4,
        DogAction.chaseTail => 3.2,
        DogAction.eat => 4.0,
        DogAction.drink => 3.2,
        DogAction.jump => 0.8,
        DogAction.wiggle => 1.4,
        DogAction.bellyKick => 1.6,
        DogAction.startle => 0.9,
        DogAction.lick => 1.0,
        DogAction.rollOver => 2.4,
        DogAction.swat => 0.7,
        DogAction.none => 0,
      };

  /// The finger is at [local] (design space, feet origin): look at it.
  void lookAt(Offset local, {double hold = 2.5}) {
    _lookTarget = local;
    _lookHold = hold;
  }

  /// A tap on the dog. [local] decides what was touched.
  void tap(Offset local) {
    lookAt(local);
    if (_posture == DogPosture.sleep) {
      // Woken up: grumpy for a second, then a yawn and a stretch.
      flash(PetEmotion.anger, seconds: 1.5);
      perform(DogAction.yawn);
      _idlePosture = null;
      return;
    }
    final head = skeleton.headCenter;
    final onHead = (local - head).distance < 30 * skeleton.headScale;
    _earNear.impulse(-9);
    _earFar.impulse(-7);
    if (onHead) {
      _headTurn.impulse(3);
      _bliss = math.max(_bliss, 1.2);
      perform(DogAction.wiggle);
      particles.hearts(head + const Offset(0, -26), count: 3);
      _cues.add(DogCue.happy);
    } else {
      _lean.impulse(-2.5);
      perform(DogAction.wiggle);
      particles.hearts(local, count: 2);
      _cues.add(DogCue.boop);
    }
  }

  /// A double tap: the dog does its trick.
  void trick() {
    if (_posture == DogPosture.sleep) return tap(skeleton.headCenter);
    _idlePosture = null;
    perform(DogAction.jump);
    particles.sparkles(skeleton.headCenter, count: 6);
    _cues.add(DogCue.sparkle);
  }

  void strokeStart(Offset local) {
    _stroking = true;
    lookAt(local);
  }

  /// The hand moves along the dog. Belly rubs on a lying dog make it kick.
  void strokeMove(Offset local, Offset delta) {
    _stroking = true;
    _bliss = math.min(2.5, _bliss + delta.distance * 0.02);
    _lean.impulse(-delta.dx.sign * 0.4);
    _lookHold = 0;
    if ((_posture == DogPosture.lie || _posture == DogPosture.sleep) &&
        local.dy > skeleton.hip.dy - 6 &&
        _rng.nextDouble() < 0.04) {
      perform(DogAction.bellyKick);
    }
    if (_rng.nextDouble() < 0.06) particles.hearts(local, count: 1);
  }

  void strokeEnd() => _stroking = false;

  /// A fast swipe across the dog.
  void flick(double direction) {
    perform(DogAction.startle);
    _lean.impulse(direction * 6);
    _cues.add(DogCue.yip);
  }

  void pickUp() {
    _pickedUp = true;
    _idlePosture = null;
    _action = DogAction.none;
    flash(PetEmotion.surprise, seconds: 0.8);
  }

  /// Let go at [height] design units above the ground; the stage animates the
  /// fall and calls [land].
  void drop() {
    _pickedUp = false;
  }

  void land(double impactSpeed) {
    _squash.impulse((impactSpeed * 0.004).clamp(0.0, 4.0));
    _cues.add(DogCue.thud);
    flash(PetEmotion.joy, seconds: 1.0);
  }

  /// Something happened to the pet in the simulation; show it.
  void react(String action) {
    _idlePosture = null;
    switch (action) {
      case 'feed':
        perform(DogAction.eat);
      case 'drink':
        perform(DogAction.drink);
      case 'clean':
        perform(DogAction.shake);
        particles.droplets(skeleton.shoulder, count: 14);
      case 'play':
        switch (kind) {
          case PetKind.cat:
            // Crouch, wiggle the rear, pounce.
            _idlePosture = DogPosture.crouch;
            _idlePostureLeft = 0.9;
            perform(DogAction.jump, seconds: 1.2);
          case PetKind.bunny:
            binky();
          case PetKind.dog:
            _idlePosture = DogPosture.bow;
            _idlePostureLeft = 1.2;
            _cues.add(DogCue.bark);
        }
        flash(PetEmotion.joy, seconds: 3);
      case 'pet':
      case 'stroke':
        _bliss = math.max(_bliss, 2);
        particles.hearts(skeleton.headCenter + const Offset(0, -24), count: 4);
        _cues.add(DogCue.happy);
      case 'sleep':
        _idlePosture = DogPosture.lie;
        _idlePostureLeft = 1.5;
      case 'refuse':
        perform(DogAction.headTilt);
        _cues.add(DogCue.whine);
      case 'evolved':
        perform(DogAction.jump);
        particles.sparkles(skeleton.headCenter, count: 16);
        _cues.add(DogCue.sparkle);
    }
  }

  // --- Simulation ----------------------------------------------------------------

  /// Advances the dog by [dt] seconds.
  ///
  /// [speed] is the horizontal ground speed in design units per second
  /// (signed: positive is toward +x of the screen), [depthSpeed] the speed
  /// toward or away from the viewer, used only to keep the legs walking.
  void step(
    double dt, {
    required BehaviorType behavior,
    double speed = 0,
    double depthSpeed = 0,
  }) {
    if (dt <= 0) return;
    dt = math.min(dt, 0.05);
    _time += dt;
    _behavior = behavior;
    _bed.target = _posture == DogPosture.sleep ? 1 : 0;
    _bed.step(dt);
    _flashLeft = math.max(0, _flashLeft - dt);
    if (_binky > 0) _binky = math.max(0, _binky - dt);
    if (_dizzy > 0) {
      _dizzy = math.max(0, _dizzy - dt);
      if (_dizzy == 0) perform(DogAction.shake);
    }
    if (_dance > 0) {
      _dance = math.max(0, _dance - dt);
      // A little hop on every other beat.
      if (_action == DogAction.none && (_time * 2.2).floor() % 4 == 0 &&
          ((_time - dt) * 2.2).floor() % 4 == 3) {
        perform(DogAction.jump);
      }
    }
    _bliss = math.max(0, _bliss - dt * (_stroking ? 0.2 : 0.8));
    _lookHold = math.max(0, _lookHold - dt);
    if (_lookHold == 0) _lookTarget = null;
    particles.step(dt);

    if (speed.abs() > 6) _facing = speed.sign;
    // Turning round is a motion, not a flip: the drawn facing swings through
    // the front while the head looks at the viewer on the way.
    _turn.target = _facing;
    _turn.step(dt);

    _advanceAction(dt);
    _choosePosture(dt);
    _updateGait(dt, speed, depthSpeed);
    _updateSounds(dt, speed);
    _skeleton = _solve(dt);
  }

  void _advanceAction(double dt) {
    if (_action != DogAction.none) {
      _actionTime += dt;
      if (_action == DogAction.eat && _cycleCrossed(dt, 2.6)) {
        _cues.add(DogCue.crunch);
        particles.crumbs(skeleton.headCenter + const Offset(14, 14), count: 2);
      }
      if (_action == DogAction.drink && _cycleCrossed(dt, 3.4)) {
        _cues.add(DogCue.lap);
      }
      if (_action == DogAction.shake && _rng.nextDouble() < 0.5) {
        particles.droplets(skeleton.shoulder + const Offset(-20, -10), count: 1);
      }
      if (_actionTime >= _actionLength) {
        _action = DogAction.none;
        _actionTime = 0;
      }
      return;
    }
    // Only an idle dog fidgets on its own.
    final idle = _behavior == BehaviorType.idle && !_pickedUp && !quiet;
    if (!idle) {
      _nextIdleAction = math.max(_nextIdleAction, 2.5);
      return;
    }
    _nextIdleAction -= dt;
    if (_nextIdleAction > 0) return;
    // Character shows in the little things: how often it fidgets, how often
    // it settles down, and what it does when it is bored.
    final pace = switch (personality) {
      'lazy' => 1.5,
      'playful' || 'cheeky' => 0.75,
      _ => 1.0,
    };
    _nextIdleAction = (4 + _rng.nextDouble() * 7) * pace;

    final roll = _rng.nextDouble();
    final mood = emotion;
    final settleChance = switch (personality) {
      'lazy' => 0.5,
      'shy' => 0.38,
      'playful' => 0.18,
      _ => 0.28,
    };
    if (_idlePosture == null && roll < settleChance) {
      // Settle down for a while.
      final lieChance = personality == 'lazy' ? 0.8 : 0.45;
      _idlePosture = _rng.nextDouble() < lieChance ? DogPosture.lie : DogPosture.sit;
      _idlePostureLeft = (8 + _rng.nextDouble() * 14) * (personality == 'lazy' ? 1.6 : 1.0);
      return;
    }
    // Cats and rabbits have habits of their own.
    if (kind != PetKind.dog) {
      final own = _speciesIdle(mood);
      if (own != null) perform(own);
      return;
    }
    final r = _rng.nextDouble();
    final DogAction choice;
    switch (personality) {
      case 'playful' when r < 0.3:
        choice = r < 0.15 ? DogAction.chaseTail : DogAction.wiggle;
      case 'curious' when r < 0.4:
        choice = r < 0.2 ? DogAction.sniff : (r < 0.3 ? DogAction.lookAround : DogAction.headTilt);
      case 'cheeky' when r < 0.25:
        _cues.add(DogCue.bark);
        choice = r < 0.12 ? DogAction.jump : DogAction.wiggle;
      case 'shy' when r < 0.3:
        choice = DogAction.lookAround;
      case 'lazy' when r < 0.35:
        choice = r < 0.2 ? DogAction.yawn : DogAction.stretch;
      default:
        choice = switch (_rng.nextDouble()) {
          < 0.2 => DogAction.sniff,
          < 0.34 => DogAction.lookAround,
          < 0.46 => DogAction.headTilt,
          < 0.58 => DogAction.scratch,
          < 0.7 => DogAction.yawn,
          < 0.8 => DogAction.stretch,
          < 0.9 => mood == PetEmotion.joy ? DogAction.chaseTail : DogAction.shake,
          _ => DogAction.lick,
        };
    }
    if (_idlePosture == DogPosture.lie &&
        (choice == DogAction.chaseTail || choice == DogAction.stretch)) {
      return;
    }
    perform(choice);
  }

  /// True once per [hz] beat while an action runs.
  bool _cycleCrossed(double dt, double hz) {
    final before = ((_actionTime - dt) * hz).floor();
    final after = (_actionTime * hz).floor();
    return after > before;
  }

  void _choosePosture(double dt) {
    if (_idlePosture != null) {
      _idlePostureLeft -= dt;
      final keep = _behavior == BehaviorType.idle ||
          (_idlePosture == DogPosture.bow && _idlePostureLeft > 0);
      if (_idlePostureLeft <= 0 || !keep) _idlePosture = null;
    }
    final posture = _pickedUp
        ? DogPosture.dangle
        : switch (_behavior) {
            BehaviorType.sleeping => DogPosture.sleep,
            BehaviorType.hiding => DogPosture.crouch,
            BehaviorType.begging => DogPosture.beg,
            BehaviorType.eating => DogPosture.stand,
            _ => _action == DogAction.stretch
                ? DogPosture.bow
                : _action == DogAction.bellyKick
                    ? DogPosture.lie
                    : (_idlePosture ?? DogPosture.stand),
          };
    if (posture != _posture) {
      if (posture == DogPosture.sleep) _cues.add(DogCue.snoreOn);
      if (_posture == DogPosture.sleep) _cues.add(DogCue.snoreOff);
      _posture = posture;
    }
    final targets = _table[posture]!._fields;
    final quick = posture == DogPosture.dangle || _action == DogAction.jump;
    for (var i = 0; i < _post.length; i++) {
      _post[i]
        ..target = targets[i]
        ..stiffness = quick ? 160 : 55;
      _post[i].step(dt);
    }
  }

  void _updateGait(double dt, double speed, double depthSpeed) {
    final ground = math.sqrt(speed * speed + depthSpeed * depthSpeed * 0.5);
    final standing = _posture == DogPosture.stand && !_pickedUp;
    _gait = switch (kind) {
      PetKind.bunny => ground > 110 ? _Gait.bigHop : _Gait.hop,
      PetKind.cat => ground > 150
          ? _Gait.catGallop
          : ground > 75
              ? _Gait.catTrot
              : _Gait.catWalk,
      PetKind.dog => ground > 150
          ? _Gait.gallop
          : ground > 70
              ? _Gait.trot
              : _Gait.walk,
    };
    _gaitAmount.target = standing ? (ground / 25).clamp(0.0, 1.0) : 0;
    _gaitAmount.step(dt);
    if (standing && ground > 1) {
      // Planted feet: phase rate = speed * duty / stride, so a stance foot
      // moves back exactly as fast as the body moves forward.
      _gaitPhase += ground * _gait.duty / _gait.stride * dt;
    }
    _exertion = (_exertion +
            dt * (ground > 120 ? 0.25 : ground > 50 ? 0.04 : -0.08))
        .clamp(0.0, 1.0);
  }

  void _updateSounds(double dt, double speed) {
    final shouldPant = _exertion > 0.45 ||
        (_behavior == BehaviorType.playing && _exertion > 0.2);
    if (shouldPant != _panting) {
      _panting = shouldPant;
      _cues.add(shouldPant ? DogCue.pantOn : DogCue.pantOff);
    }
    final shouldSnore = _posture == DogPosture.sleep;
    if (shouldSnore != _snoring) {
      _snoring = shouldSnore;
      if (shouldSnore && _time > 0.5) particles.zzz(skeleton.headCenter);
    }
    if (_snoring && (_time * 0.4).floor() != ((_time - dt) * 0.4).floor()) {
      particles.zzz(skeleton.headCenter + const Offset(8, -18));
    }
  }

  // --- Solve -------------------------------------------------------------------

  double _p(int field) => _post[field].value;

  DogSkeleton _solve(double dt) {
    final mood = emotion;
    final face = mood.face;
    final carriage = mood.carriage;
    final gaitAmp = _gaitAmount.value;
    final g = _gait;

    // Action envelope: 0 at the ends, 1 at the peak.
    final actionProgress =
        _actionLength > 0 ? (_actionTime / _actionLength).clamp(0.0, 1.0) : 0.0;
    final envelope = math.sin(math.pi * actionProgress);
    double act(DogAction a) => _action == a ? envelope : 0.0;

    // Body bob from the gait (twice per cycle for walk/trot). A rabbit rises
    // once per hop: up while the hind feet are off the ground.
    final bobWave = kind == PetKind.bunny
        ? math.max(0.0, math.sin(math.pi * 2 * ((_gaitPhase - g.duty * 0.5) % 1.0)))
        : math.cos(_gaitPhase * math.pi * 4);
    final bob = gaitAmp * g.bob * bobWave;
    final gallopFlex = (g == _Gait.gallop || g == _Gait.catGallop)
        ? math.sin(_gaitPhase * math.pi * 2) * gaitAmp
        : kind == PetKind.bunny
            ? math.sin(_gaitPhase * math.pi * 2) * gaitAmp * 0.6
            : 0.0;

    // Breathing: faster when panting, slow and deep asleep.
    final breathHz = _posture == DogPosture.sleep
        ? 0.25
        : _panting
            ? 2.6
            : 0.45;
    final breath = math.sin(_time * math.pi * 2 * breathHz);

    // Jump/lift and landing squash.
    _lift.step(dt);
    _squash.step(dt);
    if (_liftPrev < -6 && _lift.value >= -6) {
      _squash.impulse(_lift.velocity.abs() * 0.006);
      _cues.add(DogCue.thud);
    }
    _liftPrev = _lift.value;

    // An authored jump, timed on the action: gather into a crouch, spring
    // up in an arc (nose up rising, nose down falling, front paws tucked,
    // hind legs trailing then drawn in), and land into a squash.
    var jumpH = 0.0;
    var crouch = 0.0;
    var pitch = 0.0;
    var tuck = 0.0;
    var airU = 0.0;
    if (_action == DogAction.jump && _actionLength > 0) {
      const takeoff = 0.22, touchdown = 0.8;
      final t = (_actionTime / _actionLength).clamp(0.0, 1.0);
      if (t < takeoff) {
        crouch = math.sin(t / takeoff * math.pi / 2);
      } else if (t < touchdown) {
        final u = (t - takeoff) / (touchdown - takeoff);
        airU = u;
        jumpH = _jumpHeight * 4 * u * (1 - u);
        pitch = math.cos(math.pi * u);
        tuck = math.sin(math.pi * u);
        crouch = math.max(0.0, 1 - u * 5);
        if (!_jumpTookOff) {
          _jumpTookOff = true;
          // The ears lag behind the spring upward.
          _earNear.impulse(16);
          _earFar.impulse(14);
        }
      } else {
        if (!_jumpLanded) {
          _jumpLanded = true;
          _squash.impulse(1.6);
          _earNear.impulse(-10);
          _earFar.impulse(-9);
          _cues.add(DogCue.thud);
        }
      }
    }
    final lift = math.min(0.0, _lift.value) - jumpH;

    // Shake-off and chase-tail spin are whole-body motions.
    final shake = act(DogAction.shake) * math.sin(_time * 32) * 0.12;
    // Spin (chasing its tail): the body turns round twice in place, passing
    // through the front view each half turn, with quick little steps.
    var spinFacing = 1.0;
    var spinSteps = 0.0;
    if (_action == DogAction.chaseTail && _actionLength > 0) {
      final u = (_actionTime / _actionLength).clamp(0.0, 1.0);
      final eased = u * u * (3 - 2 * u);
      spinFacing = math.cos(eased * math.pi * 2 * 2);
      spinSteps = math.sin(math.pi * u);
    }

    // Roll-over: once lying, the body rolls belly-up, holds there with the
    // paws pedalling, and rolls on back over.
    var roll = 0.0;
    var pedal = 0.0;
    if (_action == DogAction.rollOver && _actionLength > 0) {
      final u = (_actionTime / _actionLength).clamp(0.0, 1.0);
      double ease(double x) => x * x * (3 - 2 * x);
      if (u < 0.2) {
        roll = 0;
      } else if (u < 0.45) {
        roll = math.pi * ease((u - 0.2) / 0.25);
      } else if (u < 0.65) {
        roll = math.pi;
        pedal = math.sin((u - 0.45) / 0.2 * math.pi);
      } else if (u < 0.9) {
        roll = math.pi + math.pi * ease((u - 0.65) / 0.25);
      } else {
        roll = 0;
      }
    }

    final spin = _action == DogAction.chaseTail
        ? math.sin(_actionTime * 7) * 0.5 * envelope
        : 0.0;

    _lean.target = carriage.lean + (_bliss > 0 ? 0.08 : 0);
    _lean.step(dt);

    final squashAmt = _squash.value.clamp(0.0, 0.3);
    final drop = carriage.drop * 18;
    final hipH = _p(0) - drop - squashAmt * 20 + bob - gallopFlex * 3 -
        crouch * 13 - pitch * tuck * 4;
    final shoulderH = _p(1) - drop * 0.7 - squashAmt * 16 + bob * 0.8 +
        gallopFlex * 3 - crouch * 8 + pitch * tuck * 7;
    final hip = Offset(_p(2) - gallopFlex * 4, -hipH + lift);
    final shoulder = Offset(_p(3) + gallopFlex * 4, -shoulderH + lift);
    final arch = _p(4) + act(DogAction.stretch) * -0.4 + gallopFlex * 0.25;

    // --- Head --------------------------------------------------------------
    final look = _lookTarget;
    _headTurn.target = (_bliss > 0.6 || look != null || _stroking)
        ? 0.75
        : (_action == DogAction.lookAround
            ? (math.sin(_actionTime * 2.4) * 0.5 + 0.5)
            : 0.0);
    _headTurn.step(dt);

    var headPitch = _p(7) + carriage.lean * 0.4;
    var headX = _p(5);
    var headH = _p(6);
    if (_action == DogAction.sniff || _action == DogAction.eat ||
        _action == DogAction.drink) {
      final down = envelope.clamp(0.0, 1.0);
      final k = (_action == DogAction.sniff ? 0.8 : 1.0) * math.min(1.0, down * 3);
      headPitch += 0.9 * k;
      headH -= 34 * k;
      headX += 10 * k;
      if (_action == DogAction.eat) headPitch += math.sin(_time * 14) * 0.06 * k;
      if (_action == DogAction.sniff) headX += math.sin(_time * 18) * 1.5 * k;
    }
    final tilt = act(DogAction.headTilt) * 0.35 +
        (look != null ? 0.0 : _drift.at(_time * 0.3) * 0.04);
    if (look != null) {
      final rel = look - (shoulder + Offset(headX, -headH));
      headPitch += (rel.dy / 160).clamp(-0.35, 0.35);
    }
    headPitch += act(DogAction.yawn) * -0.25 + act(DogAction.scratch) * 0.2;
    // Crouching it eyes the spot; in the air it looks up, then ahead.
    headPitch += crouch * 0.12 - pitch * tuck * 0.15;
    final headCenter = shoulder +
        Offset(headX + act(DogAction.scratch) * -4, -headH) +
        Offset(0, breath * 0.6 + shake * 30);

    // --- Legs ----------------------------------------------------------------
    final groundY = lift; // a jumping dog's feet leave the ground with it
    final legs = <LegPose>[];
    final order = [0, 1, 2, 3]; // back near, front near, back far, front far
    for (final i in order) {
      final isFront = i == 1 || i == 3;
      final far = i >= 2;
      final socket = isFront
          ? shoulder + Offset(far ? 3 : 0, far ? -2 : 0)
          : hip + Offset(far ? 3 : 0, far ? -2 : 0);
      final neutral = socket.dx + (isFront ? _p(9) : _p(8));
      var paw = Offset(neutral, groundY);

      // Gait offsets.
      if (gaitAmp > 0.001) {
        final phase = (_gaitPhase + g.phases[i]) % 1.0;
        double dx;
        double dy;
        if (phase < g.duty) {
          dx = g.stride * (0.5 - phase / g.duty);
          dy = 0;
        } else {
          final s = (phase - g.duty) / (1 - g.duty);
          final eased = s * s * (3 - 2 * s);
          dx = g.stride * (-0.5 + eased);
          dy = -g.lift * math.sin(math.pi * s);
        }
        paw += Offset(dx * gaitAmp, dy * gaitAmp);
        final down = phase < g.duty;
        if (down && !_footDown[i] && gaitAmp > 0.5) _cues.add(DogCue.footstep);
        _footDown[i] = down;
      }

      // In a jump the front paws tuck under the chest and the hind legs
      // trail back on take-off, then draw forward for the landing.
      if (tuck > 0.01) {
        final tucked = isFront
            ? socket + const Offset(14, 24)
            : socket + Offset(-20 + 18 * airU, 32);
        paw = Offset.lerp(paw, tucked, tuck * (isFront ? 0.85 : 0.7))!;
      }

      // Begging lifts the front paws; dangling lets every leg hang.
      if (isFront && _p(10) > 0.5) {
        // Paws tucked up in front of the chest.
        final up = (_p(10) / 46).clamp(0.0, 1.0);
        final tucked = Offset(socket.dx + 12, socket.dy + 22);
        paw = Offset.lerp(paw, tucked, up)!;
      }
      if (_pickedUp) {
        final swing = math.sin(_time * 5 + i) * 4;
        paw = socket + Offset(2 + swing, isFront ? 50 : 46);
      }
      // Scratch: the near hind leg comes up to the ear and kicks.
      if (!isFront && !far && act(DogAction.scratch) > 0) {
        final kick = math.sin(_actionTime * 26) * 5;
        paw = Offset.lerp(
          paw,
          headCenter + Offset(-22 + kick, 10),
          act(DogAction.scratch).clamp(0.0, 0.85),
        )!;
      }
      // Belly kick: the near hind leg pedals.
      // Swat: the near front paw shoots forward and up, twice, fast.
      if (isFront && !far && _action == DogAction.swat) {
        final strike = math.max(0.0, math.sin(_actionTime * math.pi * 2 / 0.35));
        paw = Offset.lerp(paw, socket + const Offset(44, -8), strike * envelope.clamp(0.0, 1.0) * 1.2)!;
      }
      // Spinning: quick alternating steps as it turns.
      if (spinSteps > 0.01) {
        final step = math.sin(_actionTime * 26 + (isFront ? 0 : math.pi) + (far ? math.pi / 2 : 0));
        paw += Offset(step * 6 * spinSteps, -math.max(0.0, step) * 7 * spinSteps);
      }
      // Belly-up in a roll: all four paws pedal in the air.
      if (pedal > 0.01) {
        final kick = math.sin(_actionTime * 20 + i * 1.7);
        paw += Offset(kick * 9 * pedal, -10 * pedal);
      }
      if (!isFront && !far && _action == DogAction.bellyKick) {
        paw += Offset(math.sin(_actionTime * 22) * 10 * envelope,
            -8 * envelope);
      }

      if (isFront) {
        final r = solveTwoBone(
          root: socket,
          target: paw,
          upper: _prop.frontUpper,
          lower: _prop.frontLower,
          bendSign: -1,
        );
        legs.add(LegPose(root: socket, knee: r.joint, paw: r.end));
      } else {
        // Hind leg: thigh + shin by IK down to the hock, foot to the paw.
        // Exactly one foot length up and back from the paw, so the foot bone
        // lands the paw on the ground instead of just above it.
        // A rabbit's long hind foot lies almost flat on the ground.
        final footAngle = kind == PetKind.bunny
            ? const Offset(-0.94, -0.34)
            : const Offset(-0.5, -0.866);
        final hockTarget = paw + footAngle * _prop.backFoot;
        final r = solveTwoBone(
          root: socket,
          target: hockTarget,
          upper: _prop.backThigh,
          lower: _prop.backShin,
          bendSign: 1,
        );
        final footDir = paw - r.end;
        final footLen = footDir.distance;
        final pawPos = footLen < 1e-3
            ? r.end + Offset(0, _prop.backFoot)
            : r.end + footDir / footLen * _prop.backFoot;
        legs.add(
          LegPose(root: socket, knee: r.joint, hock: r.end, paw: pawPos),
        );
      }
    }

    // --- Tail ------------------------------------------------------------------
    // A dog wags; a cat swishes slowly (faster when annoyed) and holds its
    // tail up like a question mark when content; a rabbit's tail barely moves.
    final wagHz = switch (kind) {
      PetKind.cat => mood == PetEmotion.anger ? 1.6 : 0.45,
      PetKind.bunny => 0.0,
      PetKind.dog => (_posture == DogPosture.sleep ? 0.0 : 1.4) +
          carriage.wag +
          (_bliss > 0 ? 2.2 : 0) +
          (_behavior == BehaviorType.playing ? 2.0 : 0),
    };
    final wagAmp = switch (kind) {
      PetKind.cat => _posture == DogPosture.sleep ? 0.02 : (mood == PetEmotion.anger ? 0.3 : 0.12),
      PetKind.bunny => 0.0,
      PetKind.dog => _posture == DogPosture.sleep
          ? 0.03
          : (0.18 + (carriage.wag > 0 || _bliss > 0 ? 0.32 : 0.0)),
    };
    final base = _p(11) +
        (kind == PetKind.bunny ? 0.0 : carriage.tail) +
        (kind == PetKind.cat && (_bliss > 0 || mood == PetEmotion.joy) ? 0.35 : 0) +
        (_pickedUp ? -0.4 : 0);
    final root = hip + Offset(-12, -10 - arch * 4);
    final tailPoints = <Offset>[root];
    // Angles in the maths convention (counter-clockwise, y up), starting from
    // straight back (-x). Lifting the tail turns it clockwise from there, so
    // each lift is subtracted.
    var angle = math.pi;
    for (var i = 0; i < _tail.length; i++) {
      final wave = math.sin(_time * math.pi * 2 * wagHz - i * 0.55) * wagAmp;
      // A happy puppy tail curls up toward the back; asleep it wraps round.
      final curl = switch (kind) {
        // A cat's tail tip hooks over when it is up; wraps round asleep.
        PetKind.cat => _posture == DogPosture.sleep
            ? -0.3
            : (i >= _tail.length - 3 ? -0.45 : 0.06),
        PetKind.bunny => 0.0,
        PetKind.dog => _posture == DogPosture.sleep ? -0.32 : 0.22 + carriage.wag * 0.04,
      };
      _tail[i].target = (i == 0 ? base : curl) + wave + spin * 0.3;
      _tail[i].step(dt);
      angle -= i == 0 ? _tail[i].value : _tail[i].value * 0.6;
      final dir = Offset(math.cos(angle), -math.sin(angle));
      final next = tailPoints.last + dir * _prop.tailSegment;
      // The tail lies on the floor at most; it never sinks into it.
      tailPoints.add(Offset(next.dx, math.min(next.dy, -1.5)));
    }

    // --- Ears ----------------------------------------------------------------
    final earTarget = _p(12) +
        carriage.ear +
        (_pickedUp ? 0.4 : 0) +
        (look != null ? -0.2 : 0);
    // Ears respond to how the head is moving: a hop flings them.
    _earNear.target = earTarget + _drift.at(_time + 0.4) * 0.06;
    _earFar.target = earTarget + _drift.at(_time + 3.1) * 0.06;
    _earNear.impulse(-_lift.velocity * 0.0008 + shake * 2);
    _earFar.impulse(-_lift.velocity * 0.0007 + shake * 1.6);
    _earNear.step(dt);
    _earFar.step(dt);

    // --- Face ----------------------------------------------------------------
    _brow.target = face.brow;
    _mouthCurve.target = face.mouthCurve + (_bliss > 0 ? 0.5 : 0);
    _eyeWide.target = face.eyeWide;
    _brow.step(dt);
    _mouthCurve.step(dt);
    _eyeWide.step(dt);

    final yawnAmt = act(DogAction.yawn);
    final baseEyes = _p(13);
    var eyeOpen = baseEyes * _blink.opennessAt(_time) * (1 - yawnAmt * 0.9);
    if (_posture == DogPosture.sleep) eyeOpen = 0;
    final happy = (_bliss / 1.2).clamp(0.0, 1.0) *
        (_posture == DogPosture.sleep ? 0 : 1);

    var mouthOpen = math.max(face.mouthOpen * 0.6, yawnAmt);
    var tongue = 0.0;
    if (_panting && _posture != DogPosture.sleep) {
      mouthOpen = math.max(mouthOpen, 0.55 + breath * 0.12);
      tongue = 0.75 + breath * 0.15;
    }
    if (_action == DogAction.eat) {
      mouthOpen = math.max(mouthOpen, (math.sin(_time * 14) * 0.5 + 0.5) * 0.5);
    }
    if (_action == DogAction.drink) {
      tongue = math.max(tongue, (math.sin(_time * 21) * 0.5 + 0.5));
      mouthOpen = math.max(mouthOpen, 0.3);
    }
    if (_action == DogAction.lick) {
      tongue = math.max(tongue, envelope);
      mouthOpen = math.max(mouthOpen, envelope * 0.5);
    }

    final gaze = look == null
        ? Offset(_drift.at(_time * 0.5 + 9) * 0.25, 0)
        : Offset(
            ((look.dx - headCenter.dx) * _facing / 90).clamp(-1.0, 1.0),
            ((look.dy - headCenter.dy) / 90).clamp(-1.0, 1.0),
          );

    final prop = switch (_action) {
      DogAction.eat => DogProp.foodBowl,
      DogAction.drink => DogProp.waterBowl,
      _ => DogProp.none,
    };

    return DogSkeleton(
      hip: hip,
      shoulder: shoulder,
      arch: arch,
      headCenter: headCenter,
      headPitch: headPitch + tilt * 0.0,
      headTurn: math.max(
        math.max(_headTurn.value, _turning * 1.3),
        (1 - spinFacing.abs()) * 1.3,
      ).clamp(0.0, 1.0),
      headScale: _prop.headScale,
      frontNear: legs[1],
      frontFar: legs[3],
      backNear: legs[0],
      backFar: legs[2],
      tail: tailPoints,
      earNear: _earNear.value.clamp(-0.9, 1.4) + tilt,
      earFar: _earFar.value.clamp(-0.9, 1.4) - tilt * 0.5,
      eyeOpen: eyeOpen.clamp(0.0, 1.0),
      happyEyes: happy,
      gazeX: gaze.dx,
      gazeY: gaze.dy,
      eyeWide: _eyeWide.value.clamp(-1.0, 1.0),
      brow: _brow.value.clamp(-1.0, 1.0) + tilt,
      mouthOpen: mouthOpen.clamp(0.0, 1.0),
      mouthCurve: _mouthCurve.value.clamp(-1.0, 1.0),
      tongue: tongue.clamp(0.0, 1.0),
      blush: (0.25 + _bliss * 0.3 + (mood == PetEmotion.joy ? 0.2 : 0))
          .clamp(0.0, 1.0),
      squash: squashAmt,
      bodyRoll: shake +
          spin * 0.15 +
          (_pickedUp ? math.sin(_time * 3) * 0.05 : 0) +
          // Dizzy: a slow circling wobble; dancing: a bob to the beat.
          (_dizzy > 0 ? math.sin(_time * 7) * 0.14 * math.min(1.0, _dizzy) : 0) +
          (_dance > 0 ? math.sin(_time * 2.2 * math.pi) * 0.09 : 0) +
          // A rabbit's binky: a twist in mid-air.
          (_binky > 0 ? math.sin(_binky * 18) * 0.3 * (_binky / 0.6) : 0),
      // Never paper-thin: the body narrows to 45% at the middle of a turn.
      facing: _action == DogAction.chaseTail
          ? (spinFacing.abs() < 1e-3 ? _facing : spinFacing.sign * _facing) *
              math.max(0.45, spinFacing.abs())
          : (_turn.value.abs() < 1e-3 ? _facing : _turn.value.sign) *
              math.max(0.45, _turn.value.abs()),
      roll: roll,
      prop: prop,
      propAmount: prop == DogProp.none ? 0 : math.min(1.0, actionProgress * 6),
      twitch: switch (kind) {
        PetKind.bunny => _posture == DogPosture.sleep
            ? 0.0
            : (math.sin(_time * (_action == DogAction.sniff ? 34 : 22)) * 0.5 + 0.5),
        _ => _action == DogAction.sniff ? (math.sin(_time * 30) * 0.5 + 0.5) : 0.0,
      },
      bed: _bed.value.clamp(0.0, 1.3),
      time: _time,
    );
  }
}

extension on _PostureTargets {
  List<double> get _fields => [
        hipH, // 0
        shoulderH, // 1
        hipX, // 2
        shoulderX, // 3
        arch, // 4
        headX, // 5
        headH, // 6
        headPitch, // 7
        backPawX, // 8
        frontPawX, // 9
        frontPawH, // 10
        tail, // 11
        ears, // 12
        eyes, // 13
      ];
}

/// Exposed for tests and the stage: the design-space ground speed a planted
/// foot must move at for a given gait clock rate.
double plantedFootSpeed(double phaseRate, {required double stride, required double duty}) =>
    phaseRate * stride / duty;
