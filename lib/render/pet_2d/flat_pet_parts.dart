import 'dart:math' as math;

import 'package:flutter/painting.dart';

/// Reusable drawing primitives shared by the flat pets.
///
/// Everything here is a pure `void` function over a `Canvas`: no state, no
/// timers, no widget access. That is what lets the whole visual layer be
/// exercised in a widget test without a device.

/// A warm, cartoon-friendly fur palette. Colours are `Color` constants rather
/// than parameters because every species shares one lighting scheme; only the
/// base hue differs per animal.
class PetPalette {
  const PetPalette({
    required this.base,
    required this.shade,
    required this.highlight,
    required this.rim,
    required this.nose,
    required this.innerEar,
  });

  final Color base;
  final Color shade;
  final Color highlight;
  final Color rim;
  final Color nose;
  final Color innerEar;

  static const PetPalette dog = PetPalette(
    base: Color(0xFFC98A46),
    shade: Color(0xFF9A6430),
    highlight: Color(0xFFE8B579),
    rim: Color(0xFFFFE3B8),
    nose: Color(0xFF3A2A22),
    innerEar: Color(0xFFD79A7A),
  );
}

/// The lit gradient covers a fixed rectangle in design space, so it is
/// compiled once per palette and shared by every part drawn from it. Eight
/// parts each built their own shader for that rectangle, every frame. The
/// returned Paint must be treated as read-only by callers.
final Map<PetPalette, Paint> _litPaints = {};

/// A vertical gradient plus a chest highlight, which is what turns a flat
/// silhouette into something that looks lit from above.
Paint bodyPaint(PetPalette palette) {
  final cached = _litPaints[palette];
  if (cached != null) return cached;
  final paint = Paint()
    ..shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [palette.highlight, palette.base, palette.shade],
      stops: const [0.0, 0.55, 1.0],
    ).createShader(const Rect.fromLTWH(-110, -70, 220, 150));
  _litPaints[palette] = paint;
  return paint;
}

/// Translucent shading overlay: [Color] with an alpha, used to carve form out
/// of a flat fill without any bitmap work.
Paint overlay(Color color, double opacity) {
  return Paint()..color = color.withValues(alpha: opacity);
}

/// The floor shadow, fading out toward its edge. The softness is in the
/// gradient itself: a `MaskFilter` would make the raster thread build an
/// offscreen mask for this shape sixty times a second.
final Paint _contactShadowPaint = Paint()
  ..shader = const RadialGradient(
    colors: [Color(0x29000000), Color(0x1C000000), Color(0x00000000)],
    stops: [0.0, 0.62, 1.0],
  ).createShader(Rect.fromCircle(center: Offset.zero, radius: 0.5));

/// A soft contact shadow on the floor. Keeping it light stops the pet from
/// looking like a sticker pasted onto the scene.
///
/// The unit-circle gradient is stretched to the requested width by the canvas
/// transform, so one Paint serves every shadow size the pose asks for.
void drawContactShadow(Canvas canvas, Offset center, double width) {
  canvas.save();
  canvas.translate(center.dx, center.dy);
  canvas.scale(width, width * 0.32);
  canvas.drawCircle(Offset.zero, 0.5, _contactShadowPaint);
  canvas.restore();
}

/// An eye: a filled iris, a dark pupil, and two specular dots. The specular
/// highlight is the single detail that makes a flat eye read as alive.
void drawEye(
  Canvas canvas, {
  required Offset center,
  required double radius,
  required double openness,
  required Offset gaze,
  required bool looking,
}) {
  final opennessClamped = openness.clamp(0.0, 1.0);
  if (opennessClamped < 0.08) {
    // Closed: a soft lash line, curved the way a real lid curves.
    final lidWidth = radius * 2.1;
    final path = Path()
      ..moveTo(center.dx - lidWidth / 2, center.dy)
      ..quadraticBezierTo(
        center.dx,
        center.dy + radius * 0.5,
        center.dx + lidWidth / 2,
        center.dy,
      )
      ..lineTo(center.dx + lidWidth / 2, center.dy - radius * 0.35)
      ..quadraticBezierTo(
        center.dx,
        center.dy - radius * 0.05,
        center.dx - lidWidth / 2,
        center.dy - radius * 0.35,
      )
      ..close();
    canvas.drawPath(path, overlay(const Color(0xFF2A1D16), 0.85));
    return;
  }

  final verticalRadius = radius * (0.35 + 0.65 * opennessClamped);

  // Sclera, so the eye is not a black hole in the fur.
  canvas.drawOval(
    Rect.fromCenter(
      center: center,
      width: radius * 2,
      height: verticalRadius * 2,
    ),
    Paint()..color = const Color(0xFFFDFBF7),
  );

  final pupilShift =
      looking ? Offset(gaze.dx, gaze.dy) * radius * 0.42 : Offset.zero;
  final irisCenter = center + pupilShift;
  canvas.drawOval(
    Rect.fromCenter(
      center: irisCenter,
      width: radius * 1.42,
      height: verticalRadius * 1.42,
    ),
    Paint()..color = const Color(0xFF4A2F20),
  );
  canvas.drawCircle(
    irisCenter,
    radius * 0.62,
    Paint()..color = const Color(0xFF1C120C),
  );
  // Two highlights: a large one up-left, a small one down-right.
  canvas.drawCircle(
    irisCenter + Offset(-radius * 0.34, -radius * 0.4),
    radius * 0.3,
    Paint()..color = const Color(0xFFFFFFFF).withValues(alpha: 0.92),
  );
  canvas.drawCircle(
    irisCenter + Offset(radius * 0.3, radius * 0.36),
    radius * 0.14,
    Paint()..color = const Color(0xFFFFFFFF).withValues(alpha: 0.6),
  );
}

/// A rounded, tapered limb that can be rotated about its top, which is how
/// legs swing without a skeleton.
void drawLimb(
  Canvas canvas, {
  required Offset hip,
  required double length,
  required double angle,
  required double width,
  required PetPalette palette,
}) {
  canvas.save();
  canvas.translate(hip.dx, hip.dy);
  canvas.rotate(angle);
  final leg = RRect.fromRectAndRadius(
    Rect.fromLTWH(-width / 2, 0, width, length),
    Radius.circular(width * 0.48),
  );
  canvas.drawRRect(leg, bodyPaint(palette));
  // A paw reads as a paw because of the darker underside.
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromLTWH(-width / 2, length - width * 0.5, width, width * 0.5),
      Radius.circular(width * 0.25),
    ),
    overlay(palette.shade, 0.55),
  );
  canvas.restore();
}

/// A floppy ear: a drooping teardrop that rotates about its base and can
/// squash when the ear is down.
void drawEar(
  Canvas canvas, {
  required Offset base,
  required double angle,
  required double droop,
  required double length,
  required PetPalette palette,
}) {
  final squash = (1 - droop * 0.35).clamp(0.4, 1.4);
  final width = length * 0.62 * squash;
  canvas.save();
  canvas.translate(base.dx, base.dy);
  canvas.rotate(angle + droop * 0.75);

  final path = Path()
    ..moveTo(-width / 2, 0)
    ..quadraticBezierTo(-width * 0.72, length * 0.6, 0, length)
    ..quadraticBezierTo(width * 0.72, length * 0.6, width / 2, 0)
    ..close();
  canvas.drawPath(path, bodyPaint(palette));
  // Inner ear, offset so it sits inside the silhouette.
  final inner = Path()
    ..moveTo(-width * 0.24, length * 0.16)
    ..quadraticBezierTo(-width * 0.34, length * 0.58, 0, length * 0.8)
    ..quadraticBezierTo(
      width * 0.34,
      length * 0.58,
      width * 0.24,
      length * 0.16,
    )
    ..close();
  canvas.drawPath(inner, overlay(palette.innerEar, 0.85));
  canvas.restore();
}

/// A tail as a tapering chain of segments, so it can curve rather than rotate
/// as one rigid stick.
void drawTail(
  Canvas canvas, {
  required Offset root,
  required double angle,
  double midBend = 0,
  double tipBend = 0,
  required double length,
  required double thickness,
  required PetPalette palette,
}) {
  const segments = 7;
  // The curl a resting tail holds, spread over the whole length. The bend
  // channels ride on top of it, so a tail at rest still looks like a tail and
  // not a stick.
  const restCurl = 1.12;
  final path = Path();
  final points = <Offset>[];
  var current = root;
  for (var i = 0; i < segments; i++) {
    final step = length / segments;
    final along = (i + 1) / segments;
    final bend = along <= 0.5
        ? midBend * (along / 0.5)
        : midBend + tipBend * ((along - 0.5) / 0.5);
    final currentAngle = angle + restCurl * along + bend;
    current =
        current + Offset(math.cos(currentAngle), math.sin(currentAngle)) * step;
    points.add(current);
  }
  path.moveTo(root.dx, root.dy);
  for (final point in points) {
    path.lineTo(point.dx, point.dy);
  }
  canvas.drawPath(
    path,
    Paint()
      ..color = palette.base
      ..style = PaintingStyle.stroke
      ..strokeWidth = thickness
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round,
  );
  // A lighter tip reads as fur catching the light.
  canvas.drawPath(
    Path()
      ..moveTo(points[points.length - 3].dx, points[points.length - 3].dy)
      ..lineTo(points.last.dx, points.last.dy),
    Paint()
      ..color = palette.highlight.withValues(alpha: 0.75)
      ..style = PaintingStyle.stroke
      ..strokeWidth = thickness * 0.72
      ..strokeCap = StrokeCap.round,
  );
}

/// A thin lit edge along the top of a shape. This is the rim light: it is the
/// difference between a flat sticker and a lit form.
///
/// It is a plain arc, not a blurred one. Blurring it made the raster thread
/// build an offscreen mask twice a frame, and at the size the pet is drawn the
/// difference between the two is a few pixels of edge.
void drawRim(
  Canvas canvas, {
  required Path shape,
  required Rect bounds,
  required PetPalette palette,
  double width = 2.2,
}) {
  canvas.save();
  canvas.clipPath(shape);
  final rim = Paint()
    ..color = palette.rim.withValues(alpha: 0.55)
    ..style = PaintingStyle.stroke
    ..strokeWidth = width * 1.4;
  canvas.drawArc(bounds, -math.pi * 0.95, math.pi * 0.9, false, rim);
  canvas.restore();
}

/// A muzzle: a lighter rounded patch with a nose and a mouth, the small
/// details that make an animal's face readable at phone size.
///
/// [curve] bends the lip line (-1 hangs, +1 smiles) and [open] drops the jaw
/// (0 shut, 1 gaping). Both are expression amounts the motion layer owns; this
/// function only turns them into geometry.
void drawMuzzle(
  Canvas canvas, {
  required Offset center,
  required double width,
  required double height,
  required PetPalette palette,
  required double curve,
  required double open,
}) {
  canvas.drawOval(
    Rect.fromCenter(center: center, width: width, height: height),
    Paint()..color = palette.highlight.withValues(alpha: 0.92),
  );
  final noseSize = width * 0.19;
  final nose = Path()
    ..moveTo(center.dx - noseSize, center.dy - noseSize * 0.5)
    ..quadraticBezierTo(
      center.dx,
      center.dy - noseSize * 1.25,
      center.dx + noseSize,
      center.dy - noseSize * 0.5,
    )
    ..quadraticBezierTo(
      center.dx,
      center.dy + noseSize * 0.85,
      center.dx - noseSize,
      center.dy - noseSize * 0.5,
    )
    ..close();
  canvas.drawPath(nose, Paint()..color = palette.nose);

  final mouth = mouthShape(
    center: center,
    width: width,
    height: height,
    curve: curve,
    open: open,
  );
  if (open.clamp(0.0, 1.0) > 0.02) {
    // An open jaw is a dark shape, not a thicker line: panting, whining and
    // yawning are all read from the hole, and a stroke alone looks like a grin.
    canvas.drawPath(mouth, Paint()..color = const Color(0xFF3A1F18));
    final tongue = mouth.getBounds();
    canvas.drawOval(
      Rect.fromLTWH(
        tongue.center.dx - tongue.width * 0.3,
        tongue.bottom - tongue.height * 0.55,
        tongue.width * 0.6,
        tongue.height * 0.45,
      ),
      Paint()..color = const Color(0xFFD9726B),
    );
  }
  canvas.drawPath(
    mouth,
    Paint()
      ..color = palette.nose.withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = width * 0.055
      ..strokeCap = StrokeCap.round,
  );
}

/// Where the inner and outer ends of a brow sit, relative to the brow's
/// baseline. Canvas y grows downward, so a positive offset drops that end.
///
/// Anger is a negative brow: the inner corner comes down over the eye into a
/// V. Sadness and surprise are positive: the inner corner lifts, which is the
/// single most readable "poor me" mark a flat face can carry.
({double inner, double outer}) browOffsets({
  required double brow,
  required double radius,
}) {
  final lean = brow.clamp(-1.0, 1.0);
  return (inner: -lean * radius * 1.15, outer: lean * radius * 0.35);
}

/// The eye radius an expression asks for. A startle widens it, heavy lids
/// narrow it, and a calm face is exactly the base size.
double eyeRadiusFor({required double base, required double wide}) {
  final lean = wide.clamp(-1.0, 1.0);
  return base * (1.0 + 0.3 * lean);
}

/// The mouth as a path: a lip line curved by [curve] and, when [open] is above
/// zero, closed into a jaw by a second curve below it.
Path mouthShape({
  required Offset center,
  required double width,
  required double height,
  required double curve,
  required double open,
}) {
  final lean = curve.clamp(-1.0, 1.0);
  final gap = open.clamp(0.0, 1.0);
  final half = width * 0.2;
  final baselineY = center.dy + height * 0.24;
  final apexY = baselineY + lean * height * 0.34 + gap * height * 0.3;

  final path = Path()
    ..moveTo(center.dx - half, baselineY)
    ..quadraticBezierTo(center.dx, apexY, center.dx + half, baselineY);
  if (gap > 0.02) {
    path
      ..quadraticBezierTo(
        center.dx,
        apexY + gap * height * 0.5,
        center.dx - half,
        baselineY,
      )
      ..close();
  }
  return path;
}
