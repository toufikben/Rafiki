import 'dart:math' as math;

import '../pet_2d/springs.dart';
import '../../core/models/behavior_type.dart';
import 'flat_dog_gait.dart';
import 'pet_emotion.dart';
import 'pet_gesture.dart';

/// Every number the dog painter needs for one frame.
///
/// Deliberately a bag of plain doubles: the painter must never have to know
/// why a tail is at a certain angle, only what to draw. That boundary is what
/// lets a new behaviour be added without touching drawing code.
class DogPose {
  const DogPose({
    this.bodyX = 0,
    this.bodyY = 0,
    this.bodyLean = 0,
    this.bodyDrop = 0,
    this.squash = 0,
    this.breath = 0,
    this.headTilt = 0,
    this.headTurn = 0,
    this.earDroop = 0,
    this.earFlick = 0,
    this.tailAngle = 0,
    this.tailMid = 0,
    this.tailTip = 0,
    this.eyeOpenness = 1,
    this.gazeX = 0,
    this.gazeY = 0,
    this.stride = 0,
    this.sitUp = 0,
    this.legLift = 0,
    this.reaction = 0,
    this.facing = 1,
    this.brow = 0,
    this.mouthCurve = 0,
    this.mouthOpen = 0,
    this.eyeWide = 0,
    this.tremble = 0,
    this.scratch = 0,
    this.stretch = 0,
    this.shake = 0,
  });

  static const DogPose neutral = DogPose();

  final double bodyX;
  final double bodyY;
  final double bodyLean;
  final double bodyDrop;
  final double squash;
  final double breath;
  final double headTilt;
  final double headTurn;
  final double earDroop;
  final double tailAngle;

  /// How much the middle of the tail is bent against the base, and the tip
  /// against the middle. Both are zero when the tail lies straight, and a
  /// moving animal never has them at zero: each segment is dragged by the one
  /// before it, so the bend travels outward as a wave.
  final double tailMid;
  final double tailTip;

  /// The difference between the two ears. Nothing on a live head moves in
  /// perfect lockstep with its twin, and the painter needs both numbers to stop
  /// pretending they are one.
  final double earFlick;

  double get earLeftDroop => earDroop + earFlick / 2;
  double get earRightDroop => earDroop - earFlick / 2;

  final double eyeOpenness;
  final double gazeX;
  final double gazeY;
  final double stride;
  final double sitUp;
  final double legLift;
  final double reaction;

  /// 1 faces the design-space front (right), -1 mirrors the whole dog so it
  /// walks the other way without a single drawing line changing.
  final double facing;

  /// Expression channels. The behaviour decides the shape of the dog; these
  /// decide what it looks like under that shape, and are driven by
  /// [PetEmotion] rather than by any single behaviour.
  /// Inner end of the brow: negative drives it down (anger), positive lifts it.
  final double brow;

  /// Sign and depth of the mouth curve: positive smiles, negative hangs.
  final double mouthCurve;

  /// How far the jaw is open, 0 closed to 1 gaping (pant, whine, yawn).
  final double mouthOpen;

  /// Eye aperture beyond its resting size: positive startles it wide,
  /// negative droops it half shut.
  final double eyeWide;

  /// Amplitude of the fear or irritation shake, 0..1. The motion layer folds
  /// the oscillation into [bodyX] so the painter only has to translate.
  final double tremble;

  /// Gesture channels, each 0 when the dog is not doing that thing and rising
  /// through the movement. They are amounts, not angles: the painter decides
  /// what a scratch looks like, this only says how deep into it the dog is.
  /// A hind leg working at the ear.
  final double scratch;

  /// Front legs reached forward, chest low, rear up.
  final double stretch;

  /// The whole body swung side to side, as after a shake.
  final double shake;

  bool get isFinite =>
      bodyX.isFinite &&
      bodyY.isFinite &&
      bodyLean.isFinite &&
      bodyDrop.isFinite &&
      squash.isFinite &&
      breath.isFinite &&
      headTilt.isFinite &&
      headTurn.isFinite &&
      earDroop.isFinite &&
      earFlick.isFinite &&
      tailAngle.isFinite &&
      tailMid.isFinite &&
      tailTip.isFinite &&
      eyeOpenness.isFinite &&
      gazeX.isFinite &&
      gazeY.isFinite &&
      stride.isFinite &&
      sitUp.isFinite &&
      legLift.isFinite &&
      reaction.isFinite &&
      facing.isFinite &&
      brow.isFinite &&
      mouthCurve.isFinite &&
      mouthOpen.isFinite &&
      eyeWide.isFinite &&
      tremble.isFinite &&
      scratch.isFinite &&
      stretch.isFinite &&
      shake.isFinite;

  /// Rough magnitude of the difference between two poses, used by tests to
  /// prove two behaviours do not render identically.
  double distanceFrom(DogPose other) {
    final deltas = <double>[
      bodyX - other.bodyX,
      bodyY - other.bodyY,
      bodyLean - other.bodyLean,
      bodyDrop - other.bodyDrop,
      squash - other.squash,
      breath - other.breath,
      headTilt - other.headTilt,
      headTurn - other.headTurn,
      earDroop - other.earDroop,
      earFlick - other.earFlick,
      tailAngle - other.tailAngle,
      tailMid - other.tailMid,
      tailTip - other.tailTip,
      eyeOpenness - other.eyeOpenness,
      gazeX - other.gazeX,
      gazeY - other.gazeY,
      stride - other.stride,
      sitUp - other.sitUp,
      legLift - other.legLift,
      reaction - other.reaction,
      facing - other.facing,
      brow - other.brow,
      mouthCurve - other.mouthCurve,
      mouthOpen - other.mouthOpen,
      eyeWide - other.eyeWide,
      tremble - other.tremble,
      scratch - other.scratch,
      stretch - other.stretch,
      shake - other.shake,
    ];
    var total = 0.0;
    for (final delta in deltas) {
      total += delta * delta;
    }
    return math.sqrt(total);
  }

  @override
  bool operator ==(Object other) =>
      other is DogPose && distanceFrom(other) < 1e-9;

  @override
  int get hashCode => Object.hashAll(<double>[
        bodyX,
        bodyY,
        bodyLean,
        bodyDrop,
        squash,
        breath,
        headTilt,
        headTurn,
        earDroop,
        earFlick,
        tailAngle,
        tailMid,
        tailTip,
        eyeOpenness,
        gazeX,
        gazeY,
        stride,
        sitUp,
        legLift,
        reaction,
        facing,
        brow,
        mouthCurve,
        mouthOpen,
        eyeWide,
        tremble,
        scratch,
        stretch,
        shake,
      ]);
}

/// Turns the behaviour engine's output into a pose, using the spring helpers
/// so parts lag, overshoot and settle instead of sweeping on a fixed curve.
class DogMotion {
  DogMotion({required int seed})
      : _seed = seed,
        _drift = ValueNoise(seed: seed, amplitude: 1),
        _blink = BlinkSchedule(
            period: 3.4 + (seed % 5) * 0.37, duration: 0.11, seed: seed) {
    _nextIdleGesture = _idleGap();
  }

  final int _seed;
  final ValueNoise _drift;
  final BlinkSchedule _blink;

  /// Drives when the dog fidgets and which gesture it picks. Seeded, so a
  /// given pet is the same creature every run rather than a different one.
  late final math.Random _rng = math.Random(_seed);

  late double _time = 0;
  BehaviorType _behavior = BehaviorType.idle;

  /// The behaviour driving the current pose, so callers (the touch layer, the
  /// HUD) can ask what the dog is doing without tracking it separately.
  BehaviorType get currentBehavior => _behavior;

  // Continuous drivers: the parts that should never look frozen.
  late final Oscillator _breathIdle = Oscillator(
    frequencyHz: 0.45,
    amplitude: 1,
  );
  late final Oscillator _breathSleep = Oscillator(
    frequencyHz: 0.22,
    amplitude: 1,
  );
  late final Oscillator _strideWalk = Oscillator(
    frequencyHz: 1.6,
    amplitude: 1,
    phase: OscillatorPhase.triangle,
  );
  late final Oscillator _strideRun = Oscillator(
    frequencyHz: 3.1,
    amplitude: 1,
    phase: OscillatorPhase.triangle,
  );

  // Springs: everything that reacts to something, so it can overshoot.
  final SpringDamper _tail = SpringDamper(target: 0, dampingRatio: 0.35);

  /// The tail is a chain, not a hinge. Each segment is dragged by the one
  /// before it and is looser than it, so a flick at the root arrives at the
  /// tip late and overshoots — which is what a real tail does.
  final SpringDamper _tailMid = SpringDamper(
    target: 0,
    stiffness: 120,
    dampingRatio: 0.5,
  );
  final SpringDamper _tailTip = SpringDamper(
    target: 0,
    stiffness: 80,
    dampingRatio: 0.55,
  );

  // The two ears are the same part on the same head, and must never trace the
  // same curve: one is a shade looser than the other and each drifts on its
  // own noise, so the head reads as fur and cartilage rather than a mechanism.
  final SpringDamper _earL = SpringDamper(target: 0, dampingRatio: 0.4);
  final SpringDamper _earR =
      SpringDamper(target: 0, stiffness: 148, dampingRatio: 0.43);
  final SpringDamper _headTilt = SpringDamper(target: 0, dampingRatio: 0.5);
  final SpringDamper _bodyLift = SpringDamper(target: 0, dampingRatio: 0.45);

  /// How flat the body is right after a landing. Stiff and nearly critically
  /// damped: flesh catches a falling dog in a fraction of a second, it does not
  /// bounce it.
  final SpringDamper _landSquash =
      SpringDamper(target: 0, stiffness: 320, dampingRatio: 0.9);
  double _liftPrevious = 0;
  final SpringDamper _sit = SpringDamper(target: 0, dampingRatio: 0.7);
  final SpringDamper _reaction = SpringDamper(target: 0, dampingRatio: 0.3);

  /// Horizontal push from the user's hand, kept separate from [bodyY] so a
  /// sideways shove does not fight the hop springs.
  final SpringDamper _bodyNudge = SpringDamper(target: 0, dampingRatio: 0.42);

  // Expression springs. Deliberately stiffer than the limbs (0.55-0.9): a face
  // that bounces like a tail looks cartoonish even in a cartoon, but a face
  // that only interpolates over a few frames still reads as changing feeling.
  final SpringDamper _brow = SpringDamper(target: 0, dampingRatio: 0.55);
  final SpringDamper _mouthCurve = SpringDamper(target: 0, dampingRatio: 0.6);
  final SpringDamper _mouthOpen = SpringDamper(target: 0, dampingRatio: 0.6);
  final SpringDamper _eyeWide = SpringDamper(target: 0, dampingRatio: 0.5);
  final SpringDamper _tremble = SpringDamper(target: 0, dampingRatio: 0.9);

  /// Where the user is touching, in normalised -1..1 coordinates. Set by the
  /// gesture layer; the dog looks at it.
  double pointerX = 0;
  double pointerY = 0;

  DogPose _pose = DogPose.neutral;

  DogPose get pose => _pose;

  /// Where the dog is looking along the ground. It only changes when the dog
  /// actually travels, because a pet that spins on every footstep reads as
  /// twitchy, not alive.
  double _facing = 1;

  /// The feeling the simulation holds for the pet, and the moment that briefly
  /// overrides it. A dog can be sad all afternoon and still be startled now.
  PetEmotion _sustained = PetEmotion.calm;
  PetEmotion _flashed = PetEmotion.calm;
  double _flashLeft = 0;

  /// What the pet feels right now, as far as the face and carriage are
  /// concerned. Callers (the HUD, the sound layer) read this, never the
  /// private fields.
  PetEmotion get emotion => _flashLeft > 0 ? _flashed : _sustained;

  /// Sets the feeling the pet lives with until told otherwise.
  void feel(PetEmotion value) => _sustained = value;

  /// A brief, stronger feeling: a startle, a delight, a flash of temper. It
  /// takes over for [seconds] and then hands back to the sustained emotion.
  void flash(PetEmotion value, {double seconds = 2.5}) {
    _flashed = value;
    _flashLeft = seconds;
  }

  /// The body gesture in progress, if any. Yawning does not change the
  /// behaviour the engine reports; it is something the dog does inside it.
  PetGesture _gesture = PetGesture.none;
  double _gestureTime = 0;
  double _nextIdleGesture = 0;

  PetGesture get currentGesture => _gesture;

  /// Starts a gesture, unless the dog is already in the middle of one. A dog
  /// cannot scratch and yawn in the same second, and queueing them would show
  /// a pet working through a list.
  bool _begin(PetGesture value) {
    if (value == PetGesture.none || _gesture != PetGesture.none) return false;
    _gesture = value;
    _gestureTime = 0;
    _nextIdleGesture = _idleGap();
    return true;
  }

  void yawn() => _begin(PetGesture.yawn);
  void scratch() => _begin(PetGesture.scratch);
  void stretch() => _begin(PetGesture.stretch);
  void shakeOff() => _begin(PetGesture.shakeOff);

  double _idleGap() => 5 + _rng.nextDouble() * 9;

  PetGesture _pickIdleGesture() {
    final roll = _rng.nextDouble();
    if (emotion == PetEmotion.boredom) {
      return roll < 0.5 ? PetGesture.scratch : PetGesture.yawn;
    }
    if (emotion == PetEmotion.joy) {
      return roll < 0.5 ? PetGesture.shakeOff : PetGesture.stretch;
    }
    return switch (roll) {
      < 0.35 => PetGesture.yawn,
      < 0.6 => PetGesture.stretch,
      < 0.85 => PetGesture.scratch,
      _ => PetGesture.shakeOff,
    };
  }

  /// How deep into the current gesture the dog is, 0 at the ends and 1 at the
  /// peak. Scratching is pulsed: a real dog works the same spot several times
  /// instead of drawing one slow arc with a leg.
  double _gestureAmount(PetGesture kind) {
    if (_gesture != kind) return 0;
    final progress = (_gestureTime / _gesture.duration).clamp(0.0, 1.0);
    final swell = math.sin(math.pi * progress);
    if (kind == PetGesture.scratch) {
      return swell *
          (0.35 + 0.65 * (0.5 + 0.5 * math.sin(progress * math.pi * 7)));
    }
    return swell;
  }

  /// A tap on the dog: ears flick, the body reacts.
  void pat() {
    _earL.impulse(-9);
    _earR.impulse(-7.2);
    _reaction.impulse(6);
  }

  /// A tap on the floor: the dog bounces toward it.
  void hop() {
    _bodyLift.impulse(240);
    _reaction.impulse(4);
  }

  /// The hand is nearby but not touching: the dog notices and looks up. Kept
  /// smaller than [pat] so a passing finger is not read as a full stroke.
  void lookUp() {
    _headTilt.impulse(2.4);
    _earL.impulse(-2);
    _earR.impulse(-1.6);
  }

  /// Points the gaze at normalised coordinates, so the eyes lead the head.
  void gazeAt(double x, double y) {
    pointerX = x.clamp(-1.0, 1.0);
    pointerY = y.clamp(-1.0, 1.0);
  }

  /// The hand drags across the pet: the body leans into the direction and the
  /// tail swings against it, which reads as being pushed rather than obeyed.
  void drag(double direction, {double magnitude = 1}) {
    if (direction == 0) return;
    final force = direction * 60 * magnitude.clamp(0.0, 2.0);
    _bodyNudge.impulse(force);
    _tail.impulse(-direction * 4 * magnitude.clamp(0.0, 2.0));
  }

  /// A fast accidental swipe: the dog flinches, ears pin back, tail tucks.
  void flick(double direction) {
    final force = direction == 0 ? 1.0 : direction;
    _bodyNudge.impulse(force * 120);
    _earL.impulse(force * 14);
    _earR.impulse(force * 11.5);
    _tail.impulse(-force * 9);
    _reaction.impulse(-8);
  }

  /// Waking is slower than responding: a sleeping dog surfaces rather than
  /// snapping awake, so the springs do the waking.
  void wake() {
    _headTilt.target = -0.2;
    _bodyLift.impulse(60);
    _reaction.impulse(3);
  }

  /// Runs the current gesture to its end, and starts the next one when the dog
  /// has been left alone long enough. Only an idle dog fidgets by itself: a
  /// sleeping dog stays asleep and a walking dog has somewhere to be.
  void _advanceGesture(double dt, BehaviorType behavior) {
    if (_gesture != PetGesture.none) {
      _gestureTime += dt;
      if (_gestureTime >= _gesture.duration) {
        _gesture = PetGesture.none;
        _gestureTime = 0;
      }
      return;
    }
    if (behavior != BehaviorType.idle) {
      _nextIdleGesture = _idleGap();
      return;
    }
    _nextIdleGesture -= dt;
    if (_nextIdleGesture <= 0) _begin(_pickIdleGesture());
  }

  void step(
    double dt, {
    required BehaviorType behavior,
    double velocityX = 0,
    double strideHz = 0,
  }) {
    _behavior = behavior;
    _time += dt;
    _flashLeft = math.max(0, _flashLeft - dt);
    _advanceGesture(dt, behavior);

    // A threshold, not a sign: walking one pixel per second should not turn
    // the dog around mid-stride.
    if (velocityX.abs() > 4) {
      _facing = velocityX.sign;
    }

    _breathIdle.step(dt);
    _breathSleep.step(dt);
    // The stride is timed by the ground the caller measured ([strideHz]), so a
    // paw finishes its sweep as the body arrives over it. Without a travel
    // reading the wave keeps its own rhythm — a dog stepping in place.
    if (strideHz > 0) {
      _strideWalk.stepCycles(strideHz * dt);
      _strideRun.stepCycles(strideHz * dt);
    } else {
      _strideWalk.step(dt);
      _strideRun.step(dt);
    }

    // Per-behaviour rest targets. The springs do the travelling, so a
    // behaviour change reads as the dog shifting its weight.
    final asleep = behavior == BehaviorType.sleeping;
    final walking = behavior == BehaviorType.walking;
    final running = behavior == BehaviorType.running;
    final hiding = behavior == BehaviorType.hiding;
    final begging = behavior == BehaviorType.begging;
    final eating = behavior == BehaviorType.eating;
    final playing = behavior == BehaviorType.playing;
    final celebrating = behavior == BehaviorType.celebrating;
    final following = behavior == BehaviorType.followingCursor;

    // The feeling sets the face and colours the posture; the behaviour sets the
    // posture underneath. Calm is all zeroes, so a pet nobody has felt anything
    // about is drawn exactly as before emotions existed.
    final face = emotion.face;
    final carriage = emotion.carriage;
    _brow.target = face.brow;
    _mouthCurve.target = face.mouthCurve;
    _mouthOpen.target = face.mouthOpen;
    _eyeWide.target = face.eyeWide;
    _tremble.target = face.tremble;

    _headTilt.target = switch (behavior) {
      BehaviorType.eating => 0.42,
      BehaviorType.sleeping => 0.3,
      BehaviorType.begging => -0.18,
      BehaviorType.hiding => 0.1,
      _ => 0.0,
    };
    // Playing and celebrating should feel buoyant, not levitating. The hop is
    // a rhythmic transient built from the stride wave (applied to the pose
    // below), and a permanent rest target of 26 would leave the dog airborne.
    _bodyLift.target = 0;
    _sit.target = begging ? 1 : 0;

    // The tail keeps a slow idle sway even at rest: a pet whose tail stops is
    // a prop, not a creature.
    final tailTarget = switch (behavior) {
      BehaviorType.sleeping => 0.55,
      BehaviorType.begging => -0.75,
      BehaviorType.celebrating => 1.1,
      BehaviorType.playing => 0.85,
      BehaviorType.hiding => 0.4,
      _ => 0.25,
    };
    final sway = math.sin(
          _time *
              (running
                  ? 7.5
                  : playing
                      ? 6.0
                      : 2.1 + carriage.wag),
        ) *
        (running
            ? 0.35
            : playing
                ? 0.4
                : 0.3);
    _tail.target = tailTarget + carriage.tail + sway + _drift.at(_time) * 0.12;
    // Each segment chases the one in front of it. Its own stiffness is lower,
    // so it arrives later and further behind: the bend travels outward instead
    // of the whole tail hinging at the root.
    _tailMid.target = _tail.value;
    _tailTip.target = _tailMid.value;

    // Ears follow the body a beat later, which is what gives perceived mass.
    final earTarget = switch (behavior) {
      BehaviorType.sleeping => 0.85,
      BehaviorType.hiding => 0.6,
      BehaviorType.begging => -0.35,
      BehaviorType.celebrating => -0.4,
      BehaviorType.playing => -0.3,
      _ => 0.0,
    };
    _earL.target =
        earTarget + carriage.ear + _drift.at(_time + 0.31) * 0.07;
    _earR.target =
        earTarget + carriage.ear + _drift.at(_time + 4.77) * 0.07;

    for (final spring in <SpringDamper>[
      _tail,
      _tailMid,
      _tailTip,
      _earL,
      _earR,
      _headTilt,
      _bodyLift,
      _sit,
      _reaction,
      _bodyNudge,
      _brow,
      _mouthCurve,
      _mouthOpen,
      _eyeWide,
      _tremble,
      _landSquash,
    ]) {
      spring.step(dt);
    }

    // The landing, not the leap, is what sells weight: the moment the body
    // falls back through the ground line it has to be caught compressing, and
    // how fast it was dropping decides how flat it goes. Four units is that
    // ground line — a tap-hop only ever lifts the body to about nine.
    if (_liftPrevious > 4 && _bodyLift.value <= 4) {
      _landSquash.impulse(_bodyLift.velocity.abs() * 0.12);
    }
    _liftPrevious = _bodyLift.value;

    // A gait belongs to travel, not to a label. The cursor-following dog moves
    // at walking speed and has to step like it, and once it arrives at the
    // finger it stands still instead of marching in place.
    final trotting = following && velocityX.abs() > 8;
    final strideWave = running
        ? _strideRun.value
        : (walking || playing || celebrating || trotting)
            ? _strideWalk.value
            : 0.0;
    final rhythmicHop = (playing || celebrating) ? strideWave * 9 : 0.0;
    final breathWave = asleep ? _breathSleep.value : _breathIdle.value;

    // Breathing is a depth cue as much as a motion one: it widens the chest
    // and lifts the head a little on the inhale.
    final breath = breathWave;

    final eyesShut = asleep || hiding;
    final yawnAmount = _gestureAmount(PetGesture.yawn);
    final scratchAmount = _gestureAmount(PetGesture.scratch);
    final stretchAmount = _gestureAmount(PetGesture.stretch);
    final shakeAmount = _gestureAmount(PetGesture.shakeOff);
    final eyeOpenness =
        (eyesShut ? 0.0 : _blink.opennessAt(_time)) * (1 - yawnAmount);

    // Gaze: the head follows the pointer, the eyes lead it slightly.
    final gazeAmount = following ? 1.0 : 0.35;
    final gazeX = (pointerX * gazeAmount).clamp(-1.0, 1.0);
    final gazeY = (pointerY * gazeAmount * 0.6).clamp(-1.0, 1.0);

    final lean = (running
            ? 0.28
            : walking
                ? 0.1
                : eating
                    ? 0.16
                    : 0.0) +
        carriage.lean;
    final drop = (hiding
            ? 0.5
            : asleep
                ? 0.22
                : 0.0) +
        carriage.drop;
    final squash = (asleep ? 0.16 : 0.0) + _landSquash.value.clamp(0.0, 0.3);
    final stride = running
        ? 1.0
        : (walking || trotting)
            ? 0.62
            : 0.0;
    final legLift = (running || walking || trotting)
        ? strideWave * legLiftAmplitude
        : 0.0;

    // A shake is a body movement, not a face shape, so the tremble amplitude is
    // turned into real displacement here. The painter only ever sees one more
    // push on bodyX.
    final trembleAmp = _tremble.value.clamp(0.0, 1.0);
    final shakeOffset = shakeAmount * math.sin(_time * 28) * 9.0;
    final scratchTilt = scratchAmount * 0.35;
    // The head leads a shake-off and overshoots the body, which is what makes
    // the whole animal look wet rather than merely sliding sideways.
    final shakeTilt = shakeAmount * 0.32 * math.sin(_time * 28);

    _pose = DogPose(
      bodyX: (_bodyNudge.value +
              trembleAmp * math.sin(_time * 34) * 7.0 +
              shakeOffset)
          .clamp(-60.0, 60.0),
      bodyY: (-_bodyLift.value + rhythmicHop).clamp(-48.0, 48.0),
      bodyLean: lean.clamp(-0.4, 0.4),
      bodyDrop: (drop + stretchAmount * 0.18).clamp(0.0, 0.7),
      squash: squash,
      breath: breath,
      headTilt: (_headTilt.value + scratchTilt + shakeTilt).clamp(-0.6, 0.6),
      headTurn: gazeX * 0.3,
      earDroop: ((_earL.value + _earR.value) / 2).clamp(-1.0, 1.0),
      earFlick: (_earL.value - _earR.value).clamp(-1.0, 1.0),
      tailAngle: _tail.value.clamp(-1.55, 1.55),
      tailMid: (_tailMid.value - _tail.value).clamp(-1.55, 1.55),
      tailTip: (_tailTip.value - _tailMid.value).clamp(-1.55, 1.55),
      eyeOpenness: eyeOpenness,
      gazeX: gazeX,
      gazeY: gazeY,
      stride: stride,
      sitUp: _sit.value.clamp(0.0, 1.0),
      legLift: legLift,
      reaction: _reaction.value.clamp(-1.0, 1.0),
      facing: _facing,
      brow: _brow.value.clamp(-1.0, 1.0),
      mouthCurve: _mouthCurve.value.clamp(-1.0, 1.0),
      mouthOpen: math.max(_mouthOpen.value.clamp(0.0, 1.0), yawnAmount),
      eyeWide: _eyeWide.value.clamp(-1.0, 1.0),
      tremble: trembleAmp,
      scratch: scratchAmount,
      stretch: stretchAmount,
      shake: shakeAmount,
    );
  }
}
