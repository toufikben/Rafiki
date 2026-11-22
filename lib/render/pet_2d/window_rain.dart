import 'dart:math' as math;

import 'package:flutter/painting.dart';

/// Rain running down the window.
///
/// `WD-06`: a mood the user sets, not weather the app claims to know. There is
/// no forecast here and no barometer — the plan is explicit that guessing at the
/// weather from air pressure in one room is not a forecast, and a pet app that
/// lies about the weather is worse than one that is quiet about it.
///
/// The drops are **derived from the clock**, not stored. A stored drop needs a
/// step per frame and a lifecycle, and none of that survives a widget being
/// rebuilt; deriving each drop from its index and the seconds elapsed means the
/// rain is stateless, reproducible, and can be painted into a `PictureRecorder`
/// in a test with no ticker at all.
class WindowRain {
  const WindowRain({required this.seconds});

  /// Seconds since the rain started, or any monotonically increasing number.
  ///
  /// Not a wall clock: a test can pass 0, 1, 2 and get the same picture every
  /// run, and a widget can pass the stage's elapsed time.
  final double seconds;

  /// How many drops run down the glass. Enough to read as rain, few enough that
  /// the window is still a window.
  static const int dropCount = 18;

  /// How long one drop takes to cross the glass, in seconds.
  ///
  /// Slow: rain on glass is viscous and stops and starts, unlike rain in the
  /// air. A fast drop reads as a screensaver.
  static const double _crossing = 14.0;

  /// Where drop [i] is at the current time, 0..1 across and 0..1 down.
  ///
  /// Each drop has its own lane, its own speed and its own head start, all
  /// derived from its index — no random source, so the same second always
  /// paints the same window.
  Offset positionOf(int i) {
    final seed = i * 0.6180339887; // golden ratio: lanes never line up
    final lane = seed % 1.0;
    final speed = 0.65 + (seed * 7.3 % 1.0) * 0.7;
    final offset = (seed * 13.7 % 1.0);
    final t = (seconds / _crossing * speed + offset) % 1.0;
    // Drops do not fall at a constant rate: surface tension holds them, then
    // they let go. The easing is what makes it read as water and not as a
    // particle.
    final eased = t * t * (3 - 2 * t);
    // A slight sideways drift, because glass is not perfectly vertical.
    final drift = math.sin(t * math.pi * 2 + i) * 0.02;
    return Offset((lane + drift).clamp(0.0, 1.0), eased);
  }

  /// How long the trail behind drop [i] is, 0..1 of the window height.
  double trailOf(int i) {
    final seed = i * 0.6180339887;
    final speed = 0.65 + (seed * 7.3 % 1.0) * 0.7;
    return (0.04 + speed * 0.06).clamp(0.03, 0.14);
  }

  /// Paint the rain inside [win].
  ///
  /// Static and canvas-only so a test can paint it. The drops are drawn *behind*
  /// the window frame, which is why this takes the window rect rather than the
  /// whole canvas: rain on the wall would be a leak.
  void paintOn(Canvas canvas, Rect win) {
    if (win.width <= 1 || win.height <= 1) return;
    canvas.save();
    canvas.clipRect(win);
    final paint = Paint()..style = PaintingStyle.stroke;
    for (var i = 0; i < dropCount; i++) {
      final p = positionOf(i);
      final trail = trailOf(i);
      final x = win.left + p.dx * win.width;
      final y = win.top + p.dy * win.height;
      final head = Offset(x, y);
      final tail = Offset(x, y - win.height * trail);
      // The head is brightest and the trail fades: a drop is a bead of water
      // dragging a thin film behind it, and a uniform line reads as a scratch.
      paint
        ..strokeWidth = 1.6
        ..shader = LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [
            const Color(0xFFDCEEFF).withValues(alpha: 0.55),
            const Color(0xFFDCEEFF).withValues(alpha: 0),
          ],
        ).createShader(Rect.fromPoints(tail, head));
      canvas.drawLine(tail, head, paint);
      canvas.drawCircle(
        head,
        1.5,
        Paint()..color = const Color(0xFFEAF6FF).withValues(alpha: 0.7),
      );
    }
    // A cold blue wash over the whole pane: rain does not add lines to a window,
    // it changes the light coming through it.
    canvas.drawRect(
      win,
      Paint()..color = const Color(0xFF6E8CA8).withValues(alpha: 0.10),
    );
    canvas.restore();
  }
}
