import 'dart:math' as math;
import 'dart:ui';

enum ParticleKind {
  heart,
  sparkle,
  droplet,
  crumb,
  zzz,

  /// Soil thrown out behind a digging dog.
  dust,

  /// A string of saliva. Not pretty; that is the point.
  drool,
}

class DogParticle {
  DogParticle({
    required this.kind,
    required this.position,
    required this.velocity,
    required this.size,
    required this.life,
    this.spin = 0,
  }) : maxLife = life;

  final ParticleKind kind;
  Offset position;
  Offset velocity;
  final double size;
  double life;
  final double maxLife;
  double spin;

  /// 1 when born, 0 when gone.
  double get fade => (life / maxLife).clamp(0.0, 1.0);
}

/// Small, capped particle system in the dog's design space (feet origin,
/// y down). Each kind has its own physics: hearts float up and sway, drops
/// fall, crumbs bounce once, z's drift up and grow.
class DogParticles {
  DogParticles({int seed = 11}) : _rng = math.Random(seed);

  final math.Random _rng;
  final List<DogParticle> _items = <DogParticle>[];

  static const int maxParticles = 48;

  /// Whether the bright bursts may be born at all.
  ///
  /// The `dimFlashing` setting, applied here rather than at every call site:
  /// there is exactly one kind of particle that is a *flash* — the sparkle
  /// burst — and gating it in one place means a future burst added elsewhere
  /// has to come through here to be born. Hearts, crumbs and z's are not
  /// flashes: they are slow, they are the animal's body, and turning them off
  /// would leave a pet that shows nothing.
  bool flashing = true;

  List<DogParticle> get items => _items;

  double _r(double a, double b) => a + _rng.nextDouble() * (b - a);

  void _add(DogParticle p) {
    _items.add(p);
    if (_items.length > maxParticles) {
      _items.removeRange(0, _items.length - maxParticles);
    }
  }

  void hearts(Offset at, {int count = 3}) {
    for (var i = 0; i < count; i++) {
      _add(DogParticle(
        kind: ParticleKind.heart,
        position: at + Offset(_r(-10, 10), _r(-4, 4)),
        velocity: Offset(_r(-14, 14), _r(-48, -28)),
        size: _r(7, 11),
        life: _r(1.1, 1.6),
      ));
    }
  }

  void sparkles(Offset at, {int count = 6}) {
    // The one particle that is a flash: bright, fast, many at once. Off when
    // the person asked for no flashing, and *only* this one — a heart is the
    // animal's affection and a crumb is its dinner.
    if (!flashing) return;
    for (var i = 0; i < count; i++) {
      final a = _r(0, math.pi * 2);
      final s = _r(30, 80);
      _add(DogParticle(
        kind: ParticleKind.sparkle,
        position: at,
        velocity: Offset(math.cos(a) * s, math.sin(a) * s - 20),
        size: _r(4, 8),
        life: _r(0.6, 1.0),
        spin: _r(-6, 6),
      ));
    }
  }

  void droplets(Offset at, {int count = 8}) {
    for (var i = 0; i < count; i++) {
      final a = _r(-math.pi, 0);
      final s = _r(60, 140);
      _add(DogParticle(
        kind: ParticleKind.droplet,
        position: at + Offset(_r(-20, 20), _r(-10, 10)),
        velocity: Offset(math.cos(a) * s, math.sin(a) * s),
        size: _r(2.5, 4.5),
        life: _r(0.5, 0.9),
      ));
    }
  }

  void crumbs(Offset at, {int count = 2}) {
    for (var i = 0; i < count; i++) {
      _add(DogParticle(
        kind: ParticleKind.crumb,
        position: at,
        velocity: Offset(_r(-30, 30), _r(-40, -10)),
        size: _r(1.6, 2.8),
        life: _r(0.6, 1.0),
      ));
    }
  }

  void zzz(Offset at) {
    _add(DogParticle(
      kind: ParticleKind.zzz,
      position: at + const Offset(10, -20),
      velocity: Offset(_r(6, 14), _r(-20, -14)),
      size: _r(6, 9),
      life: 2.2,
    ));
  }

  /// Soil from a digging dog: thrown backwards and out, then falls.
  ///
  /// Fired in a fan behind the animal rather than straight down, because a
  /// digging dog throws dirt between its hind legs - the direction is what
  /// makes the action read as digging rather than as scratching.
  ///
  /// [spread] shifts the fan sideways, so successive puffs alternate instead of
  /// landing on top of each other and reading as one grey smear.
  void dust(Offset at, {int count = 3, double back = -1, double spread = 0}) {
    for (var i = 0; i < count; i++) {
      _add(DogParticle(
        kind: ParticleKind.dust,
        position: at + Offset(_r(-8, 8), _r(-4, 4)),
        velocity: Offset(
          back * _r(40, 130) + spread * _r(10, 45),
          _r(-150, -70),
        ),
        size: _r(2.5, 5.5),
        life: _r(0.5, 0.9),
      ));
    }
  }

  /// Dust thrown out sideways by an impact — the animal landing on the floor.
  ///
  /// Unlike digging dust this goes *out in a ring* from the contact point and
  /// barely upward: something hit the ground here, and the floor reacted. A
  /// vertical fan would look like the animal had dug.
  void impact(Offset at, {int count = 6}) {
    for (var i = 0; i < count; i++) {
      final a = _r(-math.pi * 0.85, -math.pi * 0.15);
      final s = _r(50, 120);
      _add(DogParticle(
        kind: ParticleKind.dust,
        position: at + Offset(_r(-6, 6), _r(-2, 2)),
        velocity: Offset(math.cos(a) * s * 1.6, math.sin(a) * s * 0.45),
        size: _r(2.0, 4.5),
        life: _r(0.4, 0.75),
      ));
    }
  }

  /// A drop of saliva, hanging and then falling.
  ///
  /// Slow, and it does not fly: drool hangs off the jaw and lets go. A fast
  /// particle here would look like a sneeze.
  void drool(Offset at, {int count = 1}) {
    for (var i = 0; i < count; i++) {
      _add(DogParticle(
        kind: ParticleKind.drool,
        position: at + Offset(_r(-4, 4), _r(0, 3)),
        velocity: Offset(_r(-4, 4), _r(10, 30)),
        size: _r(2.0, 3.4),
        life: _r(0.7, 1.2),
      ));
    }
  }

  void step(double dt) {
    for (final p in _items) {
      p.life -= dt;
      switch (p.kind) {
        case ParticleKind.heart:
          p.velocity = Offset(
            p.velocity.dx * 0.98 + math.sin(p.life * 6) * 6 * dt,
            p.velocity.dy * 0.99,
          );
        case ParticleKind.sparkle:
          p.velocity = p.velocity * 0.94;
          p.spin *= 0.98;
        case ParticleKind.droplet:
          p.velocity = Offset(p.velocity.dx * 0.99, p.velocity.dy + 420 * dt);
        case ParticleKind.crumb:
          var v = Offset(p.velocity.dx * 0.97, p.velocity.dy + 300 * dt);
          if (p.position.dy > 0 && v.dy > 0) {
            v = Offset(v.dx * 0.5, -v.dy * 0.3);
          }
          p.velocity = v;
        case ParticleKind.zzz:
          break;
        case ParticleKind.dust:
          // Thrown soil: heavy, and it settles almost at once.
          p.velocity = Offset(
            p.velocity.dx * 0.93,
            p.velocity.dy + 520 * dt,
          );
        case ParticleKind.drool:
          // Saliva accelerates slowly - it is viscous.
          p.velocity = Offset(p.velocity.dx * 0.99, p.velocity.dy + 260 * dt);
      }
      p.position += p.velocity * dt;
    }
    _items.removeWhere((p) => p.life <= 0);
  }

  void clear() => _items.clear();
}
