import 'dart:math';
import 'dart:ui';
import '../core/models/pet_state.dart';
import '../core/models/behavior_type.dart';
import '../core/models/behavior_decision.dart';
import '../ai/learning_profile.dart';

class BehaviorEngine {
  BehaviorEngine({Random? random}) : _rng = random ?? Random();

  /// Size of the world the pet roams, in logical pixels. The renderer
  /// normalises a position against this to place the pet in any viewport, so
  /// the number has exactly one owner.
  static const double worldWidth = 350.0;
  static const double worldHeight = 550.0;

  final Random _rng;
  BehaviorType _current = BehaviorType.idle;
  Duration _stateElapsed = Duration.zero;
  Duration _stateDuration = const Duration(seconds: 3);
  Offset? _wanderTarget;

  /// A behaviour imposed by something that just happened (a meal, a game),
  /// held for its duration before the pet's own choices resume.
  BehaviorType? _forced;
  Duration _forcedLeft = Duration.zero;

  BehaviorType get currentBehavior => _forced ?? _current;

  /// Shows [type] for [duration], e.g. eating right after being fed.
  void force(BehaviorType type, Duration duration) {
    _forced = type;
    _forcedLeft = duration;
    _wanderTarget = null;
  }

  BehaviorDecision tick(
    PetState pet,
    Duration delta,
    Offset cursor, {
    LearningProfile? learningProfile,
    Offset? toyAt,
  }) {
    if (_forced != null) {
      _forcedLeft -= delta;
      if (_forcedLeft <= Duration.zero) {
        _forced = null;
        _stateElapsed = _stateDuration; // choose afresh right away
      } else {
        final type = _forced!;
        _wanderTarget ??= _newWanderTarget(pet, type);
        return BehaviorDecision(
          type: type,
          targetX: _computeTargetX(type, cursor, pet, toyAt: toyAt),
          targetY: _computeTargetY(type, cursor, pet, toyAt: toyAt),
          speed: _speedFor(type),
          duration: _forcedLeft,
        );
      }
    }

    _stateElapsed += delta;

    // Sleep is owned by the needs simulation: the engine only follows it.
    final shouldSleep = pet.asleep;
    if (shouldSleep != (_current == BehaviorType.sleeping)) {
      _stateElapsed = _stateDuration;
    }

    if (_stateElapsed >= _stateDuration) {
      _current = _decideNextBehavior(pet, learningProfile);
      _stateElapsed = Duration.zero;
      _stateDuration = _randomDuration(_current);
      _wanderTarget = _newWanderTarget(pet, _current, toyAt: toyAt);
    }

    return BehaviorDecision(
      type: _current,
      targetX: _computeTargetX(_current, cursor, pet, toyAt: toyAt),
      targetY: _computeTargetY(_current, cursor, pet, toyAt: toyAt),
      speed: _speedFor(_current),
      duration: _stateDuration,
    );
  }

  BehaviorType _decideNextBehavior(PetState pet, LearningProfile? profile) {
    if (pet.asleep) return BehaviorType.sleeping;
    if (pet.hunger < 0.20 || pet.hydration < 0.20) {
      return BehaviorType.begging;
    }
    if (pet.stress > 0.82) return BehaviorType.hiding;

    switch (pet.mood) {
      case 'sad':
        return _rng.nextDouble() < 0.4
            ? BehaviorType.hiding
            : BehaviorType.idle;
      case 'lonely':
        return BehaviorType.followingCursor;
      case 'hungry':
        return BehaviorType.begging;
    }

    final choices = <BehaviorType>[
      BehaviorType.idle,
      BehaviorType.walking,
      BehaviorType.followingCursor,
      BehaviorType.playing,
      BehaviorType.celebrating,
      BehaviorType.running,
    ];
    // Energy shapes the menu: a tired pet ambles, a rested one bounds.
    final e = pet.energy;
    final baseWeights = <double>[
      0.24 + (1 - e) * 0.2,
      0.28,
      0.14,
      0.10 + e * 0.08,
      pet.mood == 'excited' ? 0.14 : 0.06,
      0.02 + e * 0.08,
    ];
    var total = 0.0;
    for (var i = 0; i < choices.length; i++) {
      final learned = profile?.behaviorBonus(choices[i]) ?? 0.0;
      baseWeights[i] = max(0.02, baseWeights[i] + learned);
      total += baseWeights[i];
    }
    var roll = _rng.nextDouble() * total;
    for (var i = 0; i < choices.length; i++) {
      roll -= baseWeights[i];
      if (roll <= 0) return choices[i];
    }
    return choices.last;
  }

  Duration _randomDuration(BehaviorType type) {
    switch (type) {
      case BehaviorType.sleeping:
        return Duration(seconds: 20 + _rng.nextInt(20));
      case BehaviorType.playing:
        return Duration(seconds: 4 + _rng.nextInt(5));
      case BehaviorType.idle:
        return Duration(seconds: 3 + _rng.nextInt(5));
      case BehaviorType.running:
        return Duration(seconds: 2 + _rng.nextInt(3));
      default:
        return Duration(seconds: 3 + _rng.nextInt(5));
    }
  }

  double _speedFor(BehaviorType type) {
    switch (type) {
      case BehaviorType.running:
        return 170.0;
      case BehaviorType.walking:
        return 55.0;
      case BehaviorType.followingCursor:
        return 110.0;
      case BehaviorType.playing:
        return 95.0;
      case BehaviorType.celebrating:
        return 40.0;
      case BehaviorType.hiding:
        return 80.0;
      default:
        return 0.0;
    }
  }

  Offset _newWanderTarget(PetState pet, BehaviorType type, {Offset? toyAt}) {
    if (type == BehaviorType.hiding) {
      // Toward the nearest back corner rather than always the same one.
      return Offset(pet.posX < worldWidth / 2 ? 24 : worldWidth - 24, 24);
    }
    if (type == BehaviorType.idle ||
        type == BehaviorType.sleeping ||
        type == BehaviorType.eating ||
        type == BehaviorType.begging) {
      return Offset(pet.posX, pet.posY);
    }
    // `WD-07`: playing means going to the toy. Without this the room had a
    // ball on the floor that the animal never once went to — it only ever
    // touched it if a random wander happened to pass within reach, which on a
    // 350 x 550 floor is rare enough that the ball read as scenery. The toy is
    // a place the animal chooses, so it belongs in the wander target rather
    // than in a separate steering system.
    if (type == BehaviorType.playing && toyAt != null) {
      return toyAt;
    }
    final radius = type == BehaviorType.running ? 180.0 : 110.0;
    final angle = _rng.nextDouble() * 2 * pi;
    final distance = 50 + _rng.nextDouble() * radius;
    return Offset(
      (pet.posX + cos(angle) * distance).clamp(20.0, worldWidth - 40),
      (pet.posY + sin(angle) * distance).clamp(20.0, worldHeight - 40),
    );
  }

  static bool _travels(BehaviorType type) =>
      type == BehaviorType.walking ||
      type == BehaviorType.running ||
      type == BehaviorType.playing ||
      type == BehaviorType.celebrating ||
      type == BehaviorType.hiding;

  double? _computeTargetX(
    BehaviorType type,
    Offset cursor,
    PetState pet, {
    Offset? toyAt,
  }) {
    if (type == BehaviorType.followingCursor) return cursor.dx - 40;
    // Not cached: a ball rolls, and a cached target would leave the animal
    // standing where the ball used to be.
    if (type == BehaviorType.playing && toyAt != null) return toyAt.dx;
    if (_travels(type)) {
      return (_wanderTarget ??= _newWanderTarget(pet, type, toyAt: toyAt)).dx;
    }
    return null;
  }

  double? _computeTargetY(
    BehaviorType type,
    Offset cursor,
    PetState pet, {
    Offset? toyAt,
  }) {
    if (type == BehaviorType.followingCursor) return cursor.dy - 40;
    if (type == BehaviorType.playing && toyAt != null) return toyAt.dy;
    if (_travels(type)) {
      return (_wanderTarget ??= _newWanderTarget(pet, type, toyAt: toyAt)).dy;
    }
    return null;
  }
}
