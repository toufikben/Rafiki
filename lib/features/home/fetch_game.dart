import 'dart:math' as math;

import 'package:flutter/rendering.dart';

/// Where the ball is in the fetch game.
enum FetchPhase { idle, flying, lying, carried, dropped }

/// A game of fetch in world coordinates (the same 350 x 550 world the pet
/// walks in: x across, y depth).
///
/// The game only decides where the ball is and where the dog should go; the
/// behaviour engine still moves the dog, so fetching looks like the same
/// animal walking, running and turning.
class FetchGame {
  FetchGame({math.Random? random}) : _rng = random ?? math.Random();

  final math.Random _rng;

  FetchPhase phase = FetchPhase.idle;

  /// Ball position on the ground plane, world units.
  Offset ball = Offset.zero;

  /// Height above the ground while flying, in viewport pixels.
  double height = 0;

  Offset _from = Offset.zero;
  Offset _to = Offset.zero;
  double _t = 0;
  double _droppedFor = 0;

  /// Where the dog brings the ball back to (in front of the user).
  static const Offset home = Offset(175, 60);

  static const double flightSeconds = 0.9;

  bool get active => phase != FetchPhase.idle;

  /// Throws the ball from the front of the scene to a random spot.
  void throwBall({required double worldWidth, required double worldHeight}) {
    _from = Offset(worldWidth / 2, 10);
    _to = Offset(
      30 + _rng.nextDouble() * (worldWidth - 60),
      worldHeight * (0.45 + _rng.nextDouble() * 0.45),
    );
    ball = _from;
    _t = 0;
    height = 0;
    phase = FetchPhase.flying;
  }

  /// Advances the game. [petMouth] is the pet's position (world units).
  /// Returns where the dog should head now, or null when it is free to roam.
  Offset? step(double dt, Offset petMouth,
      {void Function(FetchPhase)? onPhase}) {
    switch (phase) {
      case FetchPhase.idle:
        return null;
      case FetchPhase.flying:
        _t += dt / flightSeconds;
        final t = _t.clamp(0.0, 1.0);
        ball = Offset.lerp(_from, _to, t)!;
        height = 140 * 4 * t * (1 - t);
        if (_t >= 1) {
          height = 0;
          phase = FetchPhase.lying;
          onPhase?.call(phase);
        }
        return _to;
      case FetchPhase.lying:
        if ((petMouth - ball).distance < 22) {
          phase = FetchPhase.carried;
          onPhase?.call(phase);
          return home;
        }
        return ball;
      case FetchPhase.carried:
        ball = petMouth;
        if ((petMouth - home).distance < 24) {
          phase = FetchPhase.dropped;
          _droppedFor = 0;
          onPhase?.call(phase);
        }
        return home;
      case FetchPhase.dropped:
        _droppedFor += dt;
        if (_droppedFor > 2.5) {
          phase = FetchPhase.idle;
          onPhase?.call(phase);
        }
        return null;
    }
  }
}

/// Draws the ball at its world position (and its shadow on the floor).
class FetchBallPainter extends CustomPainter {
  FetchBallPainter(
      {required this.game, required this.facingLeft, super.repaint});

  final FetchGame game;

  /// When carried, the ball sits at the side of the mouth the dog faces.
  final bool Function() facingLeft;

  static final Paint _ball = Paint()..color = const Color(0xFF9BE15D);
  static final Paint _seam = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.6
    ..color = const Color(0xFFFFFFFF);
  static final Paint _shadow = Paint()..color = const Color(0x33000000);

  @override
  void paint(Canvas canvas, Size size) {
    if (!game.active) return;
    final depth = (game.ball.dy / 550).clamp(0.0, 1.0);
    final groundY = size.height * (0.92 - 0.34 * depth);
    final x = game.ball.dx / 350 * size.width;
    final r = 7.0 * (1 - depth * 0.35);
    var center = Offset(x, groundY - r - game.height);
    if (game.phase == FetchPhase.carried) {
      // In the mouth: up at head height, in front of the face.
      final scale = 1 - depth * 0.34;
      center =
          Offset(x + (facingLeft() ? -34 : 34) * scale, groundY - 40 * scale);
    } else {
      canvas.drawOval(
        Rect.fromCenter(
            center: Offset(x, groundY), width: r * 2.4, height: r * 0.8),
        _shadow,
      );
    }
    canvas.drawCircle(center, r, _ball);
    canvas.drawArc(
      Rect.fromCircle(center: center + Offset(-r * 0.9, 0), radius: r),
      -0.9,
      1.8,
      false,
      _seam,
    );
  }

  @override
  bool shouldRepaint(FetchBallPainter oldDelegate) => true;
}
