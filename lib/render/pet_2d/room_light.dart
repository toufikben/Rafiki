import 'dart:math' as math;

import 'package:flutter/painting.dart';

/// Where the light in the room is coming from, at a given hour.
///
/// `WD-05`: the room is not lit by a lamp that is always on. It is lit by one
/// window, and the sun moves across it, so the pool of light on the floor
/// travels from one side of the room to the other during the day and then
/// disappears. That movement is the whole point: a room whose light never moves
/// is a picture of a room, and the app is trying to be a place.
///
/// This is pure geometry and pure arithmetic — no canvas, no clock. The hour is
/// passed in, so a test can sweep a whole day in a loop and a widget can ask for
/// the current one every frame without either of them agreeing on what time it
/// is.
class RoomLight {
  const RoomLight({required this.hour, required this.minute});

  /// 0..23.
  final int hour;

  /// 0..59. Minutes matter because the patch should creep, not jump on the
  /// hour: a light that moves once an hour reads as a glitch.
  final int minute;

  factory RoomLight.at(DateTime now) =>
      RoomLight(hour: now.hour, minute: now.minute);

  /// Fraction of the day, 0 at midnight, 0.5 at noon.
  double get dayFraction => (hour + minute / 60) / 24;

  /// Is the sun up at all?
  ///
  /// The room is lit from 06:00 to 19:00. Outside that the window shows the
  /// night and the floor has no pool of light — a moonbeam is a different
  /// picture, and pretending the sun still reaches in would flatten the
  /// difference between evening and night.
  bool get isDaylight => hour >= 6 && hour < 19;

  /// How far the sun has travelled from sunrise to sunset, 0..1.
  ///
  /// 0 at 06:00, 1 at 19:00. Used as the phase of the arc, not as brightness.
  double get sunPhase {
    if (!isDaylight) return 0;
    final t = ((hour + minute / 60) - 6) / 13;
    return t.clamp(0.0, 1.0);
  }

  /// Where the pool of light sits across the floor, 0..1.
  ///
  /// A window on the right of the room throws its light to the left in the
  /// morning and to the right in the evening, because the sun comes in from the
  /// opposite side. So the pool starts at the far side of the room, crosses the
  /// middle at noon, and ends on the near side — which is what makes the room
  /// read as having a real window in a real wall.
  double get poolX {
    final p = sunPhase;
    // At 06:00 the light is far left, at 19:00 far right. The pool crosses the
    // floor once, which is the honest path of a shadow from one window.
    return (1 - p).clamp(0.0, 1.0);
  }

  /// How far down the floor the pool reaches, 0..1.
  ///
  /// Low sun reaches far into the room, high sun sits near the wall. So the
  /// pool is deepest at dawn and dusk and shortest at noon — the reverse of its
  /// brightness, which is what makes the shape change and not just the size.
  double get poolReach {
    if (!isDaylight) return 0;
    final p = sunPhase;
    // The exact complement of the sun's height: low sun reaches far, high sun
    // sits near the wall. Written as `1 - sin` rather than a second cosine so
    // reach and strength can never both peak at once, which would be a light
    // that is bright *and* long and would read as a lamp.
    return (1 - math.sin(p * math.pi)).clamp(0.0, 1.0);
  }

  /// How strong the light is, 0..1.
  ///
  /// Brightest at noon, faint at the edges of the day. Squared so the middle of
  /// the day is clearly brighter than the shoulder hours rather than evenly
  /// grey.
  double get strength {
    if (!isDaylight) return 0;
    final p = sunPhase;
    final arc = math.sin(p * math.pi).clamp(0.0, 1.0);
    return arc * arc;
  }

  /// The colour of the light: warm at the edges, white at noon.
  ///
  /// This is the same physical fact as [strength] — light that has travelled
  /// through more air is redder — but it is drawn separately because a warm
  /// *weak* light and a warm *strong* light are different pictures, and noon in
  /// August is neither.
  Color get tint {
    final p = sunPhase;
    // 0 at the edges (dawn orange), 1 at noon (white).
    final t = math.sin(p * math.pi).clamp(0.0, 1.0);
    return Color.lerp(
      const Color(0xFFFFB066),
      const Color(0xFFFFF4DC),
      t,
    )!;
  }

  /// Opacity of the pool on the floor, 0..1.
  ///
  /// Deliberately low: a window's light is a *brightening* of the floor, not a
  /// second floor painted on top of the first. Anything above about a fifth and
  /// the room looks like it has a stain.
  double get poolOpacity => (strength * 0.22).clamp(0.0, 0.22);

  /// Where a mote of dust would be, 0..1 across and 0..1 down the pool.
  ///
  /// Only visible inside the light, which is why it takes the pool's own
  /// coordinates: a dust mote outside the beam is invisible, and drawing it
  /// everywhere would just be noise on the floor.
  bool isInLight(double x, double y) {
    if (!isDaylight) return false;
    final cx = poolX;
    final halfW = 0.16 + 0.10 * poolReach;
    final dx = (x - cx).abs() / halfW;
    final dy = (y - 0.62).abs() / (0.10 + 0.30 * poolReach);
    return dx * dx + dy * dy <= 1.0;
  }

  /// Paint the pool of light on the floor, in viewport coordinates.
  ///
  /// The pool is a parallelogram rather than an ellipse: it is a *window*
  /// projected onto the floor, and a window has corners. An ellipse reads as a
  /// spotlight, which is a lamp and not a window.
  ///
  /// Static and canvas-only so it can be painted into a `PictureRecorder` in a
  /// test. A painter that only ever runs inside a build is a painter nobody has
  /// proved works — the Wave 5 lesson.
  void paintOn(Canvas canvas, Size size) {
    if (!isDaylight || poolOpacity <= 0.001) return;
    final horizon = size.height * 0.55;
    final floorH = size.height - horizon;
    if (floorH <= 0 || size.width <= 0) return;

    final cx = poolX * size.width;
    final reach = 0.12 + 0.55 * poolReach;
    final halfW = size.width * (0.10 + 0.09 * poolReach);
    // The beam widens as it leaves the window and narrows where it meets the
    // wall, so the far edge is the wide one.
    final top = horizon + floorH * (1 - reach) * 0.55;
    final bottom = horizon + floorH * (1 - reach * 0.25);
    final path = Path()
      ..moveTo(cx - halfW * 0.55, top)
      ..lineTo(cx + halfW * 0.55, top)
      ..lineTo(cx + halfW, bottom)
      ..lineTo(cx - halfW, bottom)
      ..close();

    final rect = Rect.fromLTRB(
      cx - halfW,
      top,
      cx + halfW,
      math.max(bottom, top + 1),
    );
    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            tint.withValues(alpha: poolOpacity),
            tint.withValues(alpha: poolOpacity * 0.45),
            tint.withValues(alpha: 0),
          ],
          stops: const [0.0, 0.55, 1.0],
        ).createShader(rect),
    );
  }
}
