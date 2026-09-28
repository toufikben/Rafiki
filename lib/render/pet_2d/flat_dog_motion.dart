import 'dart:math' as math;

import '../pet_2d/springs.dart';
import '../../core/models/behavior_type.dart';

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
    this.tailAngle = 0,
    this.eyeOpenness = 1,
    this.gazeX = 0,
    this.gazeY = 0,
    this.stride = 0,
    this.sitUp = 0,
    this.legLift = 0,
    this.reaction = 0,
    this.facing = 1,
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
      tailAngle.isFinite &&
      eyeOpenness.isFinite &&
      gazeX.isFinite &&
      gazeY.isFinite &&
      stride.isFinite &&
      sitUp.isFinite &&
      legLift.isFinite &&
      reaction.isFinite &&
      facing.isFinite;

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
      tailAngle - other.tailAngle,
      eyeOpenness - other.eyeOpenness,
      gazeX - other.gazeX,
      gazeY - other.gazeY,
      stride - other.stride,
      sitUp - other.sitUp,
      legLift - other.legLift,
      reaction - other.reaction,
      facing - other.facing,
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
        tailAngle,
        eyeOpenness,
        gazeX,
        gazeY,
        stride,
        sitUp,
        legLift,
        reaction,
        facing,
      ]);
}

/// Turns the behaviour engine's output into a pose, using the spring helpers
/// so parts lag, overshoot and settle instead of sweeping on a fixed curve.
class DogMotion {
  DogMotion({required int seed})
      : _drift = ValueNoise(seed: seed, amplitude: 1),
        _blink = BlinkSchedule(period: 3.4 + (seed % 5) * 0.37, duration: 0.11);

  final ValueNoise _drift;
  final BlinkSchedule _blink;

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
  final SpringDamper _earL = SpringDamper(target: 0, dampingRatio: 0.4);
  final SpringDamper _earR = SpringDamper(target: 0, dampingRatio: 0.4);
  final SpringDamper _headTilt = SpringDamper(target: 0, dampingRatio: 0.5);
  final SpringDamper _bodyLift = SpringDamper(target: 0, dampingRatio: 0.45);
  final SpringDamper _sit = SpringDamper(target: 0, dampingRatio: 0.7);
  final SpringDamper _reaction = SpringDamper(target: 0, dampingRatio: 0.3);

  /// Horizontal push from the user's hand, kept separate from [bodyY] so a
  /// sideways shove does not fight the hop springs.
  final SpringDamper _bodyNudge = SpringDamper(target: 0, dampingRatio: 0.42);

  /// Where the user is touching, in normalised -1..1 coordinates. Set by the
  /// gesture layer; the dog looks at it.
  double pointerX = 0;
  double pointerY = 0;

  DogPose _pose = DogPose.neutral;

  DogPose get pose => _pose;

  /// The direction the dog is looking along the ground. It only changes when
  /// the dog actually travels, because a pet that spins on every footstep
  /// reads as twitchy, not alive.
  double _facing = 1;

  /// A tap on the dog: ears flick, the body reacts.
  void pat() {
    _earL.impulse(-9);
    _earR.impulse(-9);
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
    _earR.impulse(-2);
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
    _earR.impulse(force * 14);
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

  void step(double dt, {required BehaviorType behavior, double velocityX = 0}) {
    _behavior = behavior;
    _time += dt;

    // A threshold, not a sign: walking one pixel per second should not turn
    // the dog around mid-stride.
    if (velocityX.abs() > 4) {
      _facing = velocityX.sign;
    }

    _breathIdle.step(dt);
    _breathSleep.step(dt);
    _strideWalk.step(dt);
    _strideRun.step(dt);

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
                      : 2.1),
        ) *
        (running
            ? 0.35
            : playing
                ? 0.4
                : 0.3);
    _tail.target = tailTarget + sway + _drift.at(_time) * 0.12;

    // Ears follow the body a beat later, which is what gives perceived mass.
    final earTarget = switch (behavior) {
      BehaviorType.sleeping => 0.85,
      BehaviorType.hiding => 0.6,
      BehaviorType.begging => -0.35,
      BehaviorType.celebrating => -0.4,
      BehaviorType.playing => -0.3,
      _ => 0.0,
    };
    _earL.target = earTarget;
    _earR.target = earTarget;

    for (final spring in <SpringDamper>[
      _tail,
      _earL,
      _earR,
      _headTilt,
      _bodyLift,
      _sit,
      _reaction,
      _bodyNudge,
    ]) {
      spring.step(dt);
    }

    final strideWave = running
        ? _strideRun.value
        : (walking || playing || celebrating)
            ? _strideWalk.value
            : 0.0;
    final rhythmicHop = (playing || celebrating) ? strideWave * 9 : 0.0;
    final breathWave = asleep ? _breathSleep.value : _breathIdle.value;

    // Breathing is a depth cue as much as a motion one: it widens the chest
    // and lifts the head a little on the inhale.
    final breath = breathWave;

    final eyesShut = asleep || hiding;
    final eyeOpenness = eyesShut ? 0.0 : _blink.opennessAt(_time);

    // Gaze: the head follows the pointer, the eyes lead it slightly.
    final gazeAmount = following ? 1.0 : 0.35;
    final gazeX = (pointerX * gazeAmount).clamp(-1.0, 1.0);
    final gazeY = (pointerY * gazeAmount * 0.6).clamp(-1.0, 1.0);

    final lean = running
        ? 0.28
        : walking
            ? 0.1
            : eating
                ? 0.16
                : 0.0;
    final drop = hiding
        ? 0.5
        : asleep
            ? 0.22
            : 0.0;
    final squash = asleep ? 0.16 : 0.0;
    final stride = running
        ? 1.0
        : walking
            ? 0.62
            : 0.0;
    final legLift = (running || walking) ? strideWave * 6 : 0.0;

    _pose = DogPose(
      bodyX: _bodyNudge.value.clamp(-60.0, 60.0),
      bodyY: (-_bodyLift.value + rhythmicHop).clamp(-48.0, 48.0),
      bodyLean: lean,
      bodyDrop: drop,
      squash: squash,
      breath: breath,
      headTilt: _headTilt.value.clamp(-0.6, 0.6),
      headTurn: gazeX * 0.3,
      earDroop: ((_earL.value + _earR.value) / 2).clamp(-1.0, 1.0),
      tailAngle: _tail.value.clamp(-1.55, 1.55),
      eyeOpenness: eyeOpenness,
      gazeX: gazeX,
      gazeY: gazeY,
      stride: stride,
      sitUp: _sit.value.clamp(0.0, 1.0),
      legLift: legLift,
      reaction: _reaction.value.clamp(-1.0, 1.0),
      facing: _facing,
    );
  }
}
