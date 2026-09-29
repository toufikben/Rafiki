import 'dart:math' as math;
import 'dart:ui';

import '../../core/models/behavior_type.dart';
import 'flat_dog_motion.dart';
import 'flat_pet_layout.dart';
import 'pet_emotion.dart';

/// What the user's hand is doing to the pet.
enum TouchKind { stroke, drag, flick, hover }

/// A live particle, drawn by the pet layer so a pat or a happy hop leaves
/// something behind instead of being just a pose change.
class PetParticle {
  PetParticle({
    required this.origin,
    required this.velocity,
    required this.size,
    required this.color,
    this.life = 1,
  });

  Offset origin;
  Offset velocity;
  double size;
  Color color;
  double life;

  void step(double dt) {
    // Gravity plus a little drag: a spark arcs instead of falling flat.
    velocity = Offset(velocity.dx * 0.99, velocity.dy * 0.99 - 26 * dt);
    origin += velocity * dt;
    life -= dt * 0.9;
  }

  bool get isAlive => life > 0;
}

/// Turns hand input into physical impulses on [DogMotion], and owns the
/// particle burst that sells a reaction.
///
/// This is the layer that makes the pet feel aware rather than animated: a
/// stroke is answered on the very next frame, not whenever the behaviour
/// engine next happens to tick.
class PetTouchResponse {
  PetTouchResponse({required this.motion, int seed = 5})
      : _random = math.Random(seed);

  final DogMotion motion;
  final math.Random _random;

  final List<PetParticle> _particles = [];
  List<PetParticle> get particles => List.unmodifiable(_particles);

  /// The hand was last seen here, in the pet's local space.
  Offset? _lastPointer;

  /// A flick is defined by speed rather than distance, because a slow drag
  /// across the whole screen is not a flick.
  static const double _flickSpeedThreshold = 900;

  /// How many strokes have just been answered, and how long the count stays
  /// alive. A user patting the same spot over and over is no longer being
  /// gentle, and a pet that never minds it reads as a toy.
  int _patStreak = 0;
  double _patWindow = 0;

  /// Whether the pet is asleep, which decides how eagerly a touch is
  /// answered.
  bool get isAsleep => motion.currentBehavior == BehaviorType.sleeping;

  /// Maps a viewport position into the pet's local space, where the origin is
  /// the ground contact point and +y points up. The geometry itself belongs
  /// to the layout, so a touch and a drawing can never disagree about where
  /// the pet is.
  Offset viewportToLocal(Offset position, FlatPetLayout layout) =>
      layout.viewportToLocal(position);

  /// The inverse of [viewportToLocal], so a particle spawned at the pet can be
  /// drawn where the screen says it should be.
  Offset localToViewport(Offset local, FlatPetLayout layout) =>
      layout.localToViewport(local);

  /// The hand approached the pet. Noting the user is a small alert reaction,
  /// not a full pat.
  void hover(Offset local) {
    _lastPointer = local;
    motion.gazeAt(
      (local.dx / 180).clamp(-1.0, 1.0),
      (local.dy / 180).clamp(-1.0, 1.0),
    );
    motion.lookUp();
  }

  /// Contact started on the pet.
  void beginTouch(Offset local) {
    _lastPointer = local;
  }

  /// The contact moved. Speed decides whether this is a drag or a flick.
  void updateTouch(Offset local, double dt) {
    final previous = _lastPointer;
    _lastPointer = local;
    if (previous == null) return;

    final delta = local - previous;
    final seconds = math.max(dt, 1 / 240);
    final speed = delta.distance / seconds;
    final direction = delta.dx == 0 ? 0.0 : delta.dx.sign;

    if (speed >= _flickSpeedThreshold) {
      motion.flick(direction);
      motion.flash(PetEmotion.surprise, seconds: 1.4);
      _burst(local, count: 3, tint: _sparkColor);
    } else {
      motion.drag(direction, magnitude: (delta.distance / 40).clamp(0.0, 1.5));
    }
  }

  /// Contact ended. A completed stroke is the friendly case, so it gets the
  /// full pat response and a heart burst.
  void endTouch() {
    final pointer = _lastPointer;
    if (pointer != null) {
      if (isAsleep) {
        motion.wake();
        motion.flash(PetEmotion.anger, seconds: 2.0);
      } else {
        motion.pat();
        _patStreak = _patWindow > 0 ? _patStreak + 1 : 1;
        _patWindow = 4;
        motion.flash(
          _patStreak >= 4 ? PetEmotion.anger : PetEmotion.joy,
          seconds: 2.5,
        );
      }
      _burst(pointer, count: 5, tint: _heartColor);
    }
    _lastPointer = null;
  }

  void step(double dt) {
    _patWindow = math.max(0, _patWindow - dt);
    if (_patWindow == 0) _patStreak = 0;
    for (final particle in _particles) {
      particle.step(dt);
    }
    _particles.removeWhere((particle) => !particle.isAlive);
  }

  static const Color _heartColor = Color(0xFFFF8FA3);
  static const Color _sparkColor = Color(0xFFFFD98A);

  void _burst(Offset origin, {required int count, required Color tint}) {
    for (var i = 0; i < count; i++) {
      final angle = _random.nextDouble() * math.pi * 2;
      final speed = 40 + _random.nextDouble() * 90;
      _particles.add(
        PetParticle(
          origin: origin,
          velocity: Offset(
            math.cos(angle) * speed,
            math.sin(angle) * speed - 40,
          ),
          size: 3 + _random.nextDouble() * 4,
          color: tint,
        ),
      );
    }
    // A hard cap keeps a frantic user from flooding the frame budget.
    if (_particles.length > 64) {
      _particles.removeRange(0, _particles.length - 64);
    }
  }
}
