import 'dart:math' as math;
import 'dart:ui';

import '../../engine/behavior_engine.dart';

/// A toy lying on the floor, and what each species does with it.
///
/// `WD-07`: a cat plays with a string, a dog with a ball, a rabbit with a box —
/// and the plan is right that this is not one toy recoloured three times. A
/// string is interesting because it *moves when you look at it*; a ball is
/// interesting because it *comes back*; a box is interesting because it is a
/// place to hide. Those are three different reasons to play, so they are three
/// different objects, each with its own behaviour when the animal reaches it.
///
/// Pure state: no canvas, no clock. [step] is fed seconds, and the animal's
/// interest is computed from distance and time, so a test can run an hour of
/// play in a loop.
enum ToyKind {
  /// A ball: rolls, bounces off the wall, comes back.
  ball,

  /// A string: drifts, and stops when nobody is pulling it.
  string,

  /// A box: does not move. What it offers is *inside*.
  box,
}

/// One toy on the floor.
class Toy {
  Toy({
    required this.kind,
    required this.at,
    this.radius = 9,
  });

  final ToyKind kind;

  /// Centre, in the same world units the pet roams in.
  Offset at;

  /// How big it is drawn, in the same units.
  ///
  /// `WD-08`: the toy grows with the animal. A ball that stays the same size
  /// while the dog doubles reads as a *different, smaller* ball, and the room
  /// stops agreeing with the pet. Set from the pet's growth, never hard-coded at
  /// the call site.
  double radius;

  /// Which way it is going, for the ball. Zero for the others.
  Offset velocity = Offset.zero;

  /// How long since the animal last touched it, in seconds. A toy nobody has
  /// touched in a long time is *boring*, and a boring toy is not picked up.
  double sinceTouched = 0;

  /// Seconds of spin left, purely visual.
  double spin = 0;

  bool get isMoving => velocity.distance > 1;

  /// The toy stopped being interesting. Not deleted — it is still on the floor,
  /// because a floor that tidies itself is a floor that is not a place.
  bool get isStale => sinceTouched > 300;
}

/// The toys in the room, and the rules for playing with them.
///
/// Three species, three toys, and the pairing is the point: a dog chases, a cat
/// stalks, a rabbit hides. Offering all three to all three would be a menu; a
/// room has the toy its animal actually plays with.
class ToyBox {
  ToyBox({required this.kind, int seed = 17})
      : _rng = math.Random(seed),
        _toys = _startingToys(kind);

  /// The species whose toys these are.
  final String kind;

  final math.Random _rng;
  final List<Toy> _toys;

  /// How far a toy can travel before it bounces off the wall.
  ///
  /// Taken from [BehaviorEngine] rather than written again: the animal and its
  /// toy must agree about where the walls are, or a ball can bounce to a place
  /// the pet cannot walk.
  static const double worldWidth = BehaviorEngine.worldWidth;
  static const double worldHeight = BehaviorEngine.worldHeight;

  /// The toy this species actually plays with.
  ///
  /// A dog chases a ball, a cat plays with a string, a rabbit hides in a box.
  /// This is the whole of `WD-07`: the toy is chosen by *what the animal finds
  /// interesting*, not by what looks good on a floor.
  static ToyKind toyFor(String species) => switch (species) {
        'cat' => ToyKind.string,
        'bunny' => ToyKind.box,
        _ => ToyKind.ball,
      };

  static List<Toy> _startingToys(String species) {
    final main = toyFor(species);
    // One toy, in the middle of the room. A room with three toys in it is a toy
    // shop; a room with one toy is a room an animal lives in.
    return <Toy>[
      Toy(
        kind: main,
        at: const Offset(worldWidth * 0.5, worldHeight * 0.62),
        radius: switch (main) {
          ToyKind.ball => 9,
          ToyKind.string => 6,
          ToyKind.box => 22,
        },
      ),
    ];
  }

  List<Toy> get toys => List<Toy>.unmodifiable(_toys);

  Toy? get main => _toys.isEmpty ? null : _toys.first;

  /// Is the pet close enough to play with its toy?
  ///
  /// Generous for a ball and a string — they are meant to be chased — and tight
  /// for a box, because a rabbit has to be *at* the box to go in it.
  bool isWithinReach(Offset pet, {double slack = 0}) {
    final toy = main;
    if (toy == null) return false;
    final reach = toy.kind == ToyKind.box ? toy.radius + 10 : 40.0;
    return (pet - toy.at).distance <= reach + slack;
  }

  /// How interested the animal is, 0..1.
  ///
  /// Falls with distance and with how long the toy has been sitting untouched.
  /// A toy touched a moment ago is *more* interesting, not less — an animal
  /// that has just batted something wants to bat it again. That is the opposite
  /// of a decay, and getting it backwards is why so many pet games feel dead.
  double interestOf(Offset pet, {double now = 0}) {
    final toy = main;
    if (toy == null) return 0;
    final d = (pet - toy.at).distance;
    final near = (1 - d / 220).clamp(0.0, 1.0);
    // Freshness: a toy just touched is at its most interesting, and it fades
    // over a minute of neglect. Not to zero - an abandoned ball is still a ball.
    final fresh = (1 - toy.sinceTouched / 60).clamp(0.35, 1.0);
    return (near * fresh).clamp(0.0, 1.0);
  }

  /// The animal batted, pushed or pounced on its toy.
  ///
  /// Each toy answers differently, and that difference is the feature: a ball
  /// is *sent* somewhere, a string is *pulled* and then settles, a box does not
  /// move at all because it is not the box that moved.
  void touch(Offset from, {double force = 1}) {
    final toy = main;
    if (toy == null) return;
    toy.sinceTouched = 0;
    toy.spin = 1;
    switch (toy.kind) {
      case ToyKind.ball:
        // Sent away from the animal, and it will come back off the wall.
        final away = toy.at - from;
        final dir = away.distance < 1
            ? Offset(_rng.nextDouble() - 0.5, _rng.nextDouble() - 0.5)
            : away;
        final len = math.max(dir.distance, 1.0);
        toy.velocity = Offset(
          dir.dx / len * 130 * force,
          dir.dy / len * 90 * force,
        );
      case ToyKind.string:
        // Pulled a little and released. A string does not fly; it flicks.
        final away = toy.at - from;
        final len = math.max(away.distance, 1.0);
        toy.velocity = Offset(
          away.dx / len * 46 * force,
          away.dy / len * 30 * force,
        );
      case ToyKind.box:
        // A box does not move. The rabbit went *in* it, and that is drawn by
        // the painter, not by a velocity.
        toy.velocity = Offset.zero;
    }
  }

  /// Advance the toys. Time is fed, never read.
  void step(double dt) {
    if (dt <= 0) return;
    for (final toy in _toys) {
      toy.sinceTouched += dt;
      toy.spin = math.max(0, toy.spin - dt * 1.6);
      if (toy.kind == ToyKind.box) continue;
      if (!toy.isMoving) continue;
      toy.at += toy.velocity * dt;
      // Friction: a ball rolls a long way and a string hardly at all.
      final drag = toy.kind == ToyKind.ball ? 0.55 : 2.4;
      final damp = math.exp(-drag * dt);
      toy.velocity = toy.velocity * damp;
      if (toy.velocity.distance < 3) toy.velocity = Offset.zero;
      // The wall. A ball that leaves the room is a bug the user sees once.
      if (toy.at.dx < toy.radius) {
        toy.at = Offset(toy.radius, toy.at.dy);
        toy.velocity = Offset(-toy.velocity.dx * 0.72, toy.velocity.dy);
      } else if (toy.at.dx > worldWidth - toy.radius) {
        toy.at = Offset(worldWidth - toy.radius, toy.at.dy);
        toy.velocity = Offset(-toy.velocity.dx * 0.72, toy.velocity.dy);
      }
      if (toy.at.dy < toy.radius) {
        toy.at = Offset(toy.at.dx, toy.radius);
        toy.velocity = Offset(toy.velocity.dx, -toy.velocity.dy * 0.72);
      } else if (toy.at.dy > worldHeight - toy.radius) {
        toy.at = Offset(toy.at.dx, worldHeight - toy.radius);
        toy.velocity = Offset(toy.velocity.dx, -toy.velocity.dy * 0.72);
      }
    }
  }

  /// Put the toy back where it started. Used when the pet is re-homed or the
  /// room is rebuilt, so a toy cannot end up permanently in a corner.
  void reset() {
    _toys
      ..clear()
      ..addAll(_startingToys(kind));
  }

  /// `WD-08`: resize the room's toy for an animal of [growth] (0..1).
  ///
  /// The toy scales with the pet but not linearly and not all the way. A
  /// newborn's ball is small and an adult's is bigger, but a *ball does not
  /// triple*: a puppy and a grown dog play with much the same ball, which is why
  /// the curve is gentle. The box grows more than the ball, because a rabbit
  /// outgrows its first box in a way a dog never outgrows a ball.
  ///
  /// Idempotent: call it every frame and the toy keeps its identity, its
  /// position and its velocity. Only the size changes.
  void growTo(double growth) {
    final g = growth.clamp(0.0, 1.0);
    for (final toy in _toys) {
      toy.radius = switch (toy.kind) {
        // 0.80 at birth, 1.0 as an adult.
        ToyKind.ball => 9 * (0.80 + 0.20 * g),
        ToyKind.string => 6 * (0.85 + 0.15 * g),
        // A box is a *place*: it has to keep fitting the rabbit, so it grows
        // most of all.
        ToyKind.box => 22 * (0.55 + 0.45 * g),
      };
    }
  }
}

/// Draws the room's toy on the floor.
///
/// Lives here rather than in the screen so it can be painted into a
/// `PictureRecorder` in a test — the Wave 5 lesson, where a painter that threw
/// on its first real paint passed 27 value-level tests.
///
/// The toy is drawn in the pet's own world coordinates (350 x 550, the same box
/// the animal roams in), so the animal and its toy cannot disagree about where
/// the floor is.
class ToyPainter {
  const ToyPainter._();

  /// Map a world point onto the floor, the same way the pet is mapped.
  ///
  /// Deliberately the same arithmetic as `FlatPetLayout.feet`: x across the
  /// viewport, y from the back of the scene (0.58) to the front (0.92).
  static Offset toViewport(Offset world, Size size) => Offset(
        world.dx / ToyBox.worldWidth * size.width,
        size.height *
            (0.92 - 0.34 * (world.dy / ToyBox.worldHeight).clamp(0.0, 1.0)),
      );

  /// How large a toy is drawn at its depth, so a toy at the back is smaller.
  static double scaleAt(Offset world) =>
      1 - 0.34 * (world.dy / ToyBox.worldHeight).clamp(0.0, 1.0);

  static void paintOn(Canvas canvas, ToyBox box, Size size) {
    if (size.width <= 1 || size.height <= 1) return;
    final toy = box.main;
    if (toy == null) return;
    final center = toViewport(toy.at, size);
    final k = scaleAt(toy.at);
    final r = toy.radius * k;
    final shadow = Paint()
      ..color = const Color(0x33000000)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2);
    canvas.drawOval(
      Rect.fromCenter(
        center: center + Offset(0, r * 0.15),
        width: r * 2.3,
        height: r * 0.8,
      ),
      shadow,
    );
    switch (toy.kind) {
      case ToyKind.ball:
        canvas.drawCircle(center, r, Paint()..color = const Color(0xFF9BE15D));
        // A seam, and it turns while the ball rolls: a ball that never turns is
        // a circle that moved.
        canvas.drawArc(
          Rect.fromCircle(center: center, radius: r * 0.82),
          toy.spin * 6.0,
          1.7,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6
            ..color = const Color(0xFFFFFFFF),
        );
      case ToyKind.string:
        // A loose end of wool: a squiggle, not a line. Straight string reads as
        // a scratch on the floor.
        final path = Path()..moveTo(center.dx - r * 2.4, center.dy + r);
        for (var i = 0; i < 4; i++) {
          final x0 = center.dx - r * 2.4 + (i + 0.5) * r * 1.2;
          final y0 = center.dy + (i.isEven ? -r * 0.7 : r * 1.6);
          path.quadraticBezierTo(
            x0,
            y0,
            center.dx - r * 2.4 + (i + 1) * r * 1.2,
            center.dy + r,
          );
        }
        canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.2
            ..strokeCap = StrokeCap.round
            ..color = const Color(0xFFE58BB0),
        );
      case ToyKind.box:
        // A cardboard box, drawn as a cube in perspective: a rabbit that hides
        // in a square is hiding in a flat shape.
        final w = r * 1.5;
        final h = r * 1.1;
        final depth = r * 0.5;
        final front = Rect.fromCenter(
          center: center,
          width: w,
          height: h,
        );
        final side = Path()
          ..moveTo(front.right, front.top)
          ..lineTo(front.right + depth, front.top - depth * 0.8)
          ..lineTo(front.right + depth, front.bottom - depth * 0.8)
          ..lineTo(front.right, front.bottom)
          ..close();
        final top = Path()
          ..moveTo(front.left, front.top)
          ..lineTo(front.left + depth, front.top - depth * 0.8)
          ..lineTo(front.right + depth, front.top - depth * 0.8)
          ..lineTo(front.right, front.top)
          ..close();
        canvas.drawRect(front, Paint()..color = const Color(0xFFC68B5A));
        canvas.drawPath(side, Paint()..color = const Color(0xFF9C6A42));
        canvas.drawPath(top, Paint()..color = const Color(0xFFD9A276));
        // The opening. Dark, and the only thing in the room that is *inside*.
        canvas.drawRect(
          Rect.fromLTRB(
            front.left + w * 0.14,
            front.top + h * 0.10,
            front.right - w * 0.14,
            front.top + h * 0.42,
          ),
          Paint()..color = const Color(0xFF4A3628),
        );
    }
  }
}
