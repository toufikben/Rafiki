import 'dart:math' as math;
import 'dart:ui';

/// What the pet sleeps on. The first four are earned by playing and
/// growing; the last four come with AnimAi+.
enum DogBed {
  none,
  cushion,
  plaid,
  heart,
  donut,
  cloud,
  royal,
  nightSky,
  strawberry
}

/// Draws a [DogBed] centred on the ground at the origin, in the pet's design
/// units (a dog's body is about 140 wide). The pet lies on it: everything
/// behind the pet is drawn with `front: false` before the pet, and the few
/// parts in front of it (a donut bed's front rim, tassels) with `front: true`
/// after.
///
/// [time] drives the gentle sparkle of the premium beds.
class BedPainter {
  BedPainter._();

  static final Paint _p = Paint()..isAntiAlias = true;
  static final Paint _line = Paint()
    ..isAntiAlias = true
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  static const Color _outline = Color(0xFF2B2235);

  static void paint(
    Canvas canvas,
    DogBed bed, {
    required double halfWidth,
    double time = 0,
    bool front = false,
  }) {
    if (bed == DogBed.none) return;
    final w = halfWidth;
    if (!front) _groundShadow(canvas, w);
    switch (bed) {
      case DogBed.none:
        return;
      case DogBed.cushion:
        if (!front) _cushion(canvas, w);
      case DogBed.plaid:
        if (!front) _plaid(canvas, w);
      case DogBed.heart:
        if (!front) _heart(canvas, w);
      case DogBed.donut:
        _donut(canvas, w, front);
      case DogBed.cloud:
        _cloud(canvas, w, time, front);
      case DogBed.royal:
        _royal(canvas, w, time, front);
      case DogBed.nightSky:
        _nightSky(canvas, w, time, front);
      case DogBed.strawberry:
        if (!front) _strawberry(canvas, w);
    }
  }

  /// Whether a bed is part of AnimAi+.
  static bool isPremium(DogBed bed) =>
      bed == DogBed.cloud ||
      bed == DogBed.royal ||
      bed == DogBed.nightSky ||
      bed == DogBed.strawberry;

  // --- shared shapes -------------------------------------------------------

  static void _groundShadow(Canvas canvas, double w) {
    _p
      ..shader = null
      ..color = const Color(0x2A000000);
    canvas.drawOval(
        Rect.fromCenter(
            center: const Offset(0, 12), width: w * 2.2, height: 18),
        _p);
  }

  /// The classic pillow: four puffed corners, edges pulled in.
  static Path _pillow(double w, double h,
      {double cy = -2, double pinch = 0.35}) {
    final k = h * pinch * 2;
    final top = cy - h, bottom = cy + h;
    return Path()
      ..moveTo(-w, top)
      ..quadraticBezierTo(0, top + k, w, top)
      ..quadraticBezierTo(w - k * 1.4, cy, w, bottom)
      ..quadraticBezierTo(0, bottom - k * 0.6, -w, bottom)
      ..quadraticBezierTo(-w + k * 1.4, cy, -w, top)
      ..close();
  }

  static void _fillPath(Canvas canvas, Path path, Color color) {
    _p
      ..shader = null
      ..color = color;
    canvas.drawPath(path, _p);
  }

  static void _shade(
      Canvas canvas, Path path, Rect bounds, Color top, Color bottom) {
    _p
      ..color = const Color(0xFFFFFFFF)
      ..shader =
          Gradient.linear(bounds.topCenter, bounds.bottomCenter, [top, bottom]);
    canvas.drawPath(path, _p);
    _p.shader = null;
  }

  static void _outlinePath(Canvas canvas, Path path,
      {double width = 2.4, Color color = _outline}) {
    _line
      ..color = color
      ..strokeWidth = width;
    canvas.drawPath(path, _line);
  }

  static void _dashedPillowStitch(
      Canvas canvas, double w, double h, Color color) {
    _line
      ..color = color
      ..strokeWidth = 1.3;
    final inner = _pillow(w - 9, h - 6);
    for (final metric in inner.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 7) {
        final seg = metric.extractPath(d, math.min(d + 3.5, metric.length));
        canvas.drawPath(seg, _line);
      }
    }
  }

  static void _sparkle(Canvas canvas, Offset c, double r, double time,
      double seed, Color color) {
    final t = (math.sin(time * 2.4 + seed * 7.3) * 0.5 + 0.5);
    if (t < 0.15) return;
    final size = r * (0.5 + t * 0.7);
    _p
      ..shader = null
      ..color = color.withValues(alpha: 0.35 + t * 0.65);
    final path = Path()
      ..moveTo(c.dx, c.dy - size)
      ..quadraticBezierTo(c.dx, c.dy, c.dx + size, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + size)
      ..quadraticBezierTo(c.dx, c.dy, c.dx - size, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - size)
      ..close();
    canvas.drawPath(path, _p);
  }

  static Path _star(Offset c, double r) {
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final a = -math.pi / 2 + i * math.pi / 5;
      final rr = i.isEven ? r : r * 0.45;
      final p = c + Offset(math.cos(a) * rr, math.sin(a) * rr);
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    return path..close();
  }

  // --- free beds ------------------------------------------------------------

  static void _cushion(Canvas canvas, double w) {
    const h = 21.0;
    final path = _pillow(w, h);
    final b = path.getBounds();
    _shade(canvas, path, b, const Color(0xFF9CC7FF), const Color(0xFF5B8FD9));
    _dashedPillowStitch(canvas, w, h, const Color(0xCCFFFFFF));
    // Top highlight.
    _p.color = const Color(0x40FFFFFF);
    canvas.drawOval(
        Rect.fromCenter(
            center: Offset(-w * 0.3, -h * 0.55), width: w * 0.8, height: 6),
        _p);
    // Centre tuft.
    _p.color = const Color(0xFF4A7BC4);
    canvas.drawCircle(const Offset(0, -1), 3.2, _p);
    _outlinePath(canvas, path);
  }

  static void _plaid(Canvas canvas, double w) {
    const h = 21.0;
    final path = _pillow(w, h);
    final b = path.getBounds();
    _shade(canvas, path, b, const Color(0xFFE5675F), const Color(0xFFB83F3A));
    canvas.save();
    canvas.clipPath(path);
    _p.color = const Color(0x55541A1A);
    for (var x = -w; x < w; x += 22) {
      canvas.drawRect(Rect.fromLTWH(x, b.top, 9, b.height), _p);
    }
    for (var y = b.top + 4; y < b.bottom; y += 13) {
      canvas.drawRect(Rect.fromLTWH(-w, y, w * 2, 5), _p);
    }
    _line
      ..color = const Color(0x88FFE7A8)
      ..strokeWidth = 1;
    for (var x = -w + 15; x < w; x += 22) {
      canvas.drawLine(Offset(x, b.top), Offset(x, b.bottom), _line);
    }
    canvas.restore();
    _outlinePath(canvas, path);
  }

  static void _heart(Canvas canvas, double w) {
    // A heart lying flat: the classic shape squashed in height.
    final s = w / 1.05;
    final path = Path()
      ..moveTo(0, 13)
      ..cubicTo(-s * 0.55, 6, -s * 1.05, -2, -s * 0.85, -12)
      ..cubicTo(-s * 0.65, -22, -s * 0.2, -22, 0, -12)
      ..cubicTo(s * 0.2, -22, s * 0.65, -22, s * 0.85, -12)
      ..cubicTo(s * 1.05, -2, s * 0.55, 6, 0, 13)
      ..close();
    final b = path.getBounds();
    _shade(canvas, path, b, const Color(0xFFFF9EC4), const Color(0xFFE0558F));
    _p.color = const Color(0x55FFFFFF);
    canvas.drawOval(
        Rect.fromCenter(
            center: Offset(-s * 0.5, -14), width: s * 0.45, height: 5),
        _p);
    _outlinePath(canvas, path);
  }

  static void _donut(Canvas canvas, double w, bool front) {
    final outer = Rect.fromCenter(
        center: const Offset(0, -2), width: w * 2.1, height: 40);
    final inner = Rect.fromCenter(
        center: const Offset(0, -4), width: w * 1.55, height: 22);
    const rim = Color(0xFFB98A5E),
        rimDark = Color(0xFF8C6240),
        fluff = Color(0xFFD9B48C);
    if (!front) {
      // Back half of the rim, then the soft centre.
      final back = Path()..addOval(outer);
      _shade(canvas, back, outer, fluff, rimDark);
      _outlinePath(canvas, back);
      final centre = Path()..addOval(inner);
      _shade(canvas, centre, inner, const Color(0xFFFFF1DC),
          const Color(0xFFE8CFA9));
      _outlinePath(canvas, centre, width: 1.6, color: rimDark);
      return;
    }
    // Front lip: the lower part of the ring, in front of the sleeping pet.
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(outer.left - 4, inner.center.dy + 3,
        outer.right + 4, outer.bottom + 4));
    final lip = Path()
      ..addOval(outer)
      ..addOval(inner.inflate(1))
      ..fillType = PathFillType.evenOdd;
    _shade(canvas, lip, outer, rim, rimDark);
    // Fluffy tufts along the lip.
    _p.color = fluff;
    for (var i = -4; i <= 4; i++) {
      final a = math.pi / 2 + i * 0.3;
      final c = outer.center +
          Offset(math.cos(a) * outer.width * 0.44,
              math.sin(a) * outer.height * 0.38);
      canvas.drawCircle(c, 4.5, _p);
    }
    _outlinePath(canvas, Path()..addOval(outer));
    canvas.restore();
  }

  // --- AnimAi+ beds ----------------------------------------------------------

  static void _cloud(Canvas canvas, double w, double time, bool front) {
    if (front) {
      // Little stars drifting above the cloud.
      for (var i = 0; i < 4; i++) {
        final x = -w * 0.8 + i * w * 0.55;
        final y = -38 - 8 * math.sin(time * 0.8 + i * 1.7);
        _sparkle(canvas, Offset(x, y), 4.5, time, i.toDouble(),
            const Color(0xFFFFE9A8));
      }
      return;
    }
    // Soft glow.
    _p
      ..color = const Color(0xFFFFFFFF)
      ..shader = Gradient.radial(
        const Offset(0, -4),
        w * 1.25,
        [const Color(0x55BFD8FF), const Color(0x00BFD8FF)],
      );
    canvas.drawCircle(const Offset(0, -4), w * 1.25, _p);
    _p.shader = null;
    // Puffs.
    final cloud = Path();
    final puffs = <(double, double, double)>[
      (-0.82, -2.0, 15.0),
      (-0.5, -12.0, 20.0),
      (-0.1, -16.0, 23.0),
      (0.32, -13.0, 21.0),
      (0.7, -5.0, 17.0),
      (0.88, 4.0, 12.0),
      (-0.9, 6.0, 11.0),
      (0.0, 4.0, 20.0),
    ];
    for (final (x, y, r) in puffs) {
      cloud.addOval(Rect.fromCircle(center: Offset(x * w, y), radius: r));
    }
    final flat = Path()
      ..addRRect(RRect.fromRectAndRadius(
          Rect.fromLTRB(-w * 0.95, -4, w * 0.95, 13),
          const Radius.circular(10)));
    final shape = Path.combine(PathOperation.union, cloud, flat);
    final b = shape.getBounds();
    _shade(canvas, shape, b, const Color(0xFFFFFFFF), const Color(0xFFD5E2FA));
    _p.color = const Color(0x66A9C1EE);
    canvas.drawOval(
        Rect.fromCenter(center: const Offset(0, 9), width: w * 1.6, height: 6),
        _p);
    _outlinePath(canvas, shape, color: const Color(0xFF6E7FA8));
    // Rosy cheeks and a sleepy smile: the cloud dozes too.
    _p.color = const Color(0x55FF9EC4);
    canvas.drawCircle(Offset(-w * 0.62, 2), 3.5, _p);
    canvas.drawCircle(Offset(w * 0.62, 2), 3.5, _p);
    _line
      ..color = const Color(0xFF6E7FA8)
      ..strokeWidth = 1.4;
    canvas.drawArc(
        Rect.fromCenter(center: Offset(-w * 0.7, -2), width: 6, height: 4),
        0.2,
        math.pi - 0.4,
        false,
        _line);
    canvas.drawArc(
        Rect.fromCenter(center: Offset(w * 0.7, -2), width: 6, height: 4),
        0.2,
        math.pi - 0.4,
        false,
        _line);
  }

  static void _royal(Canvas canvas, double w, double time, bool front) {
    const h = 22.0;
    const gold = Color(0xFFFFC94A), goldDark = Color(0xFFB8862A);
    if (front) {
      // Gold tassels on the two front corners.
      for (final x in [-w, w]) {
        final c = Offset(x, h - 2);
        _line
          ..color = goldDark
          ..strokeWidth = 1.6;
        for (var i = -2; i <= 2; i++) {
          canvas.drawLine(c, c + Offset(i * 1.6, 11), _line);
        }
        _p
          ..shader = null
          ..color = gold;
        canvas.drawCircle(c, 3.6, _p);
        _outlinePath(
            canvas, Path()..addOval(Rect.fromCircle(center: c, radius: 3.6)),
            width: 1.2, color: goldDark);
      }
      _sparkle(canvas, Offset(-w * 0.6, -h - 8), 5, time, 1,
          const Color(0xFFFFF4C2));
      _sparkle(canvas, Offset(w * 0.55, -h - 12), 4, time, 2.3,
          const Color(0xFFFFF4C2));
      return;
    }
    final path = _pillow(w, h);
    final b = path.getBounds();
    // Velvet: a sheen across deep purple.
    _p
      ..color = const Color(0xFFFFFFFF)
      ..shader = Gradient.linear(
        b.topLeft,
        b.bottomRight,
        [
          const Color(0xFF8E4BD6),
          const Color(0xFFB57CFF),
          const Color(0xFF5A2A99)
        ],
        [0.0, 0.35, 1.0],
      );
    canvas.drawPath(path, _p);
    _p.shader = null;
    // Gold piping.
    _outlinePath(canvas, _pillow(w - 4, h - 3), width: 2, color: gold);
    // Embroidered crown in the middle.
    final crown = Path()
      ..moveTo(-10, 2)
      ..lineTo(-10, -6)
      ..lineTo(-5, -1)
      ..lineTo(0, -9)
      ..lineTo(5, -1)
      ..lineTo(10, -6)
      ..lineTo(10, 2)
      ..close();
    _fillPath(canvas, crown, gold);
    _outlinePath(canvas, crown, width: 1.1, color: goldDark);
    _p.color = const Color(0xFFFF6B9A);
    canvas.drawCircle(const Offset(0, -2), 1.6, _p);
    _outlinePath(canvas, path);
  }

  static void _nightSky(Canvas canvas, double w, double time, bool front) {
    const h = 21.0;
    if (front) {
      _sparkle(canvas, Offset(w * 0.8, -h - 10), 5, time, 0.5,
          const Color(0xFFFFE9A8));
      _sparkle(canvas, Offset(-w * 0.85, -h - 4), 3.5, time, 1.9,
          const Color(0xFFFFE9A8));
      return;
    }
    // A soft moonlit halo.
    _p
      ..color = const Color(0xFFFFFFFF)
      ..shader = Gradient.radial(const Offset(0, -6), w * 1.2,
          [const Color(0x334E6BFF), const Color(0x004E6BFF)]);
    canvas.drawCircle(const Offset(0, -6), w * 1.2, _p);
    _p.shader = null;
    final path = _pillow(w, h);
    final b = path.getBounds();
    _shade(canvas, path, b, const Color(0xFF2E3A8C), const Color(0xFF151B4D));
    canvas.save();
    canvas.clipPath(path);
    // Fixed constellation; each star twinkles on its own beat.
    final rnd = math.Random(11);
    for (var i = 0; i < 14; i++) {
      final c = Offset((rnd.nextDouble() * 2 - 1) * w * 0.9,
          b.top + 4 + rnd.nextDouble() * (b.height - 8));
      final tw = math.sin(time * 2 + i * 1.3) * 0.5 + 0.5;
      _p.color = Color.fromARGB((120 + tw * 135).round(), 255, 236, 170);
      canvas.drawPath(_star(c, 1.6 + rnd.nextDouble() * 1.6), _p);
    }
    canvas.restore();
    // Embroidered crescent moon.
    final moon = Path.combine(
      PathOperation.difference,
      Path()..addOval(Rect.fromCircle(center: Offset(w * 0.45, -3), radius: 8)),
      Path()
        ..addOval(Rect.fromCircle(center: Offset(w * 0.45 + 4, -5), radius: 7)),
    );
    _fillPath(canvas, moon, const Color(0xFFFFE08A));
    _outlinePath(canvas, path, color: const Color(0xFF0C1030));
    _outlinePath(canvas, _pillow(w - 4, h - 3),
        width: 1.2, color: const Color(0x88FFE08A));
  }

  static void _strawberry(Canvas canvas, double w) {
    // A round, plump cushion with seeds and a leafy cap at one end.
    final body = Path()
      ..moveTo(-w, -2)
      ..cubicTo(-w, -22, w * 0.6, -24, w * 0.95, -8)
      ..cubicTo(w * 1.05, 4, w * 0.7, 14, 0, 14)
      ..cubicTo(-w * 0.7, 14, -w, 10, -w, -2)
      ..close();
    final b = body.getBounds();
    _shade(canvas, body, b, const Color(0xFFFF6F7D), const Color(0xFFD63A4D));
    _p.color = const Color(0x55FFFFFF);
    canvas.drawOval(
        Rect.fromCenter(
            center: Offset(-w * 0.35, -13), width: w * 0.6, height: 6),
        _p);
    final rnd = math.Random(5);
    _p.color = const Color(0xFFFFE27A);
    for (var i = 0; i < 18; i++) {
      final c = Offset(
          (rnd.nextDouble() * 1.7 - 0.85) * w, -14 + rnd.nextDouble() * 22);
      if (!body.contains(c)) continue;
      canvas.drawOval(Rect.fromCenter(center: c, width: 2.4, height: 3.6), _p);
    }
    _outlinePath(canvas, body);
    // Leaves at the left end.
    const leaf = Color(0xFF4CB86A);
    for (var i = 0; i < 5; i++) {
      final a = math.pi + (i - 2) * 0.45;
      final tip = Offset(-w + 4 + math.cos(a) * 14, -4 + math.sin(a) * 12);
      final leafPath = Path()
        ..moveTo(-w + 6, -4)
        ..quadraticBezierTo((tip.dx + -w) / 2, tip.dy - 5, tip.dx, tip.dy)
        ..quadraticBezierTo((tip.dx + -w) / 2 + 3, tip.dy + 4, -w + 6, -4)
        ..close();
      _fillPath(canvas, leafPath, leaf);
      _outlinePath(canvas, leafPath,
          width: 1.4, color: const Color(0xFF256B3A));
    }
  }
}
