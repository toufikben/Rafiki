import 'dart:math' as math;

/// A damped harmonic oscillator integrated with semi-implicit Euler.
///
/// This is the difference between a creature that is alive and one that is
/// merely animated: the body part *lags* behind its target, *overshoots* it,
/// then settles. Keyframed or sine motion can only ever trace the path it was
/// given, so every result looks mechanical.
class SpringDamper {
  SpringDamper({
    required this.target,
    this.stiffness = 170,
    this.dampingRatio = 0.46,
    double? value,
  }) : _value = value ?? target;

  /// Resting position the spring pulls toward.
  double target;

  /// How hard the spring pulls. Higher = faster, more urgent.
  double stiffness;

  /// Damping expressed as a ratio, not a raw coefficient: 1.0 is critically
  /// damped (fastest approach that never overshoots), below 1.0 overshoots and
  /// bounces, above 1.0 crawls in. The ratio form is what callers actually
  /// reason about, and it stays correct when [stiffness] changes.
  double dampingRatio;

  double _value;
  double _velocity = 0;

  double get value => _value;
  double get velocity => _velocity;

  /// Jumps to a position without touching the velocity, used when loading a
  /// pose mid-flight (for example after a scene rebuild).
  void setValue(double next) {
    _value = next;
    _velocity = 0;
  }

  /// Kicks the spring so a contact (a tap, a landing) registers on the very
  /// next frame instead of easing in.
  void impulse(double delta) {
    _velocity += delta;
  }

  void step(double dt) {
    // Critical damping for a unit mass is 2*sqrt(k); scaling by the ratio
    // keeps the physical meaning of "critically damped" independent of k.
    final critical = 2 * math.sqrt(stiffness);
    final coefficient = critical * dampingRatio;
    // A long frame (a stalled build, a backgrounded app) must not blow the
    // integrator up, so substep instead of clamping the whole frame away.
    var remaining = dt.clamp(0.0, 0.25);
    const maxStep = 1 / 120;
    while (remaining > 0) {
      final h = math.min(maxStep, remaining);
      final acceleration =
          (target - _value) * stiffness - _velocity * coefficient;
      _velocity += acceleration * h;
      _value += _velocity * h;
      remaining -= h;
    }
  }
}

enum OscillatorPhase { sine, triangle }

/// A continuous wave used for the parts that should never stop moving:
/// breathing, idle tail sway, the slow rise and fall of a standing pet.
class Oscillator {
  Oscillator({
    required this.frequencyHz,
    this.amplitude = 1,
    this.phase = OscillatorPhase.sine,
  });

  final double frequencyHz;
  final double amplitude;
  final OscillatorPhase phase;

  double _t = 0;

  double get time => _t;

  double get value {
    final cycles = _t * frequencyHz;
    final normalised = cycles - cycles.floorToDouble();
    return switch (phase) {
      OscillatorPhase.sine => math.sin(2 * math.pi * normalised) * amplitude,
      OscillatorPhase.triangle =>
        (1 - 4 * (normalised - 0.5).abs()) * amplitude,
    };
  }

  void step(double dt) {
    _t += dt;
  }

  void restart() {
    _t = 0;
  }
}

/// Closes the eyes on a schedule an animal could plausibly be on.
///
/// Blinking is punctuation, not the default: the eyes stay open most of the
/// time and the lids close for a short beat, so the pet reads as watching
/// rather than as a static image with an occasional glitch. A fixed interval
/// would not read as either. Real lids vary their spacing and blink in pairs,
/// so [period] is the mean spacing and the actual gaps are jittered around it,
/// with a second blink following some first ones. The sequence comes from a
/// seeded generator, so a given pet keeps its own blinking rhythm.
class BlinkSchedule {
  BlinkSchedule({
    required this.period,
    required this.duration,
    this.seed = 0,
    this.slowFactor = 1.0,
  }) : _rng = math.Random(seed);

  /// Mean seconds between blinks; individual gaps land between 0.62 and 1.4
  /// times this.
  final double period;

  /// How long the lids stay shut.
  final double duration;

  /// Multiplier applied to [period] and [duration] together.
  ///
  /// `AT-01`: a stilled animal blinks *slower*, not never. Lids that stop
  /// moving entirely read as a picture, and the setting exists to calm a child
  /// rather than to convince them the pet died. Scaling both together keeps
  /// the ratio between the interval and the blink itself, so it is a slower
  /// blink and not a lazy one.
  final double slowFactor;

  final int seed;
  final math.Random _rng;

  /// Start times of the blinks generated so far, oldest first.
  final List<double> _onsets = [];

  /// The time the generated blinks cover up to.
  double _generatedTo = 0;

  /// Set when the blink just generated has a partner waiting behind it.
  bool _pairPending = false;

  /// Blinks a fourth time in a row without pairing would look like a twitch,
  /// so a pair is forced before the run gets that long.
  int _sincePair = 0;

  void _generateUpTo(double t) {
    final period = this.period * slowFactor;
    if (period <= 0) return;
    while (_generatedTo <= t) {
      if (_pairPending) {
        _pairPending = false;
        _sincePair = 0;
        _generatedTo += period * 0.11;
        _onsets.add(_generatedTo);
        continue;
      }
      _generatedTo += period * (0.62 + _rng.nextDouble() * 0.78);
      _onsets.add(_generatedTo);
      _sincePair++;
      if (_rng.nextDouble() < 0.3 || _sincePair >= 4) _pairPending = true;
    }
  }

  double opennessAt(double t) {
    if (period <= 0) return 1;
    _generateUpTo(t);

    final duration = this.duration * slowFactor;
    if (duration <= 0) return 1;

    for (final onset in _onsets.reversed) {
      if (onset > t) continue;
      final local = (t - onset) / duration;
      if (local >= 1) return 1;
      // A fast close, a brief hold, a slower reopen: real lids are not linear.
      final eased = local < 0.3 ? local / 0.3 : (1 - (local - 0.3) / 0.7);
      return (1 - eased).clamp(0.0, 1.0);
    }
    return 1;
  }
}

/// Volume-preserving deformation, so a squash never changes how much pet the
/// user is looking at. Negating [amount] stretches instead of squashing.
class Deformation {
  const Deformation(this.scaleX, this.scaleY);

  final double scaleX;
  final double scaleY;
}

Deformation deform(double amount) {
  final vertical = (1 - amount).clamp(0.05, 10.0);
  return Deformation(1 / vertical, vertical);
}

/// Smooth, seedable, time-pure noise for organic drift (a tail that is not
/// perfectly periodic, an ear that twitches on its own schedule). Kept
/// deterministic so tests can pin a frame.
class ValueNoise {
  ValueNoise({required this.seed, this.amplitude = 1});

  final int seed;
  final double amplitude;

  double at(double t) {
    final scaled = t * 2;
    final index = scaled.floor();
    final fraction = scaled - index;
    // Smoothstep between lattice values keeps the first derivative
    // continuous, so there is no visible corner between segments.
    final eased = fraction * fraction * (3 - 2 * fraction);
    final a = _lattice(index);
    final b = _lattice(index + 1);
    return (a + (b - a) * eased) * amplitude;
  }

  double _lattice(int index) {
    var hash = index ^ (seed * 0x9E3779B9);
    hash ^= hash >> 15;
    hash *= 0x85EBCA6B;
    hash ^= hash >> 13;
    return ((hash & 0xFFFF) / 0xFFFF) * 2 - 1;
  }
}
