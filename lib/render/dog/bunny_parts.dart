part of 'dog_painter.dart';

/// The rabbit, drawn on the same skeleton: a round body with big haunches,
/// long flat hind feet, small front paws, a cotton tail, long ears (upright
/// or lop) and a nose that never stops twitching.
extension _BunnyParts on DogPainter {
  Paint get _bf => DogPainter._fill;
  Paint get _bs => DogPainter._stroke;
  double get _bow => DogPainter._outlineW;

  bool get _dutch => look.marking == DogMarking.dutch;

  void _paintBunny(Canvas canvas, DogSkeleton s) {
    _bunnyLeg(canvas, s.backFar, far: true, hind: true);
    _bunnyLeg(canvas, s.frontFar, far: true, hind: false);
    _bunnyBody(canvas, s);
    _bunnyTail(canvas, s);
    _bunnyLeg(canvas, s.backNear, far: false, hind: true);
    _bunnyLeg(canvas, s.frontNear, far: false, hind: false);
    _bunnyHead(canvas, s);
  }

  void _bLine(Canvas canvas, Offset a, Offset b, double w, Color c) {
    _bs
      ..color = coat.outline
      ..strokeWidth = w + _bow * 2;
    canvas.drawLine(a, b, _bs);
    _bs
      ..color = c
      ..strokeWidth = w;
    canvas.drawLine(a, b, _bs);
  }

  void _bunnyLeg(Canvas canvas, LegPose leg,
      {required bool far, required bool hind}) {
    final fur = far ? coat.furFar : coat.fur;
    final front = _dutch ? coat.cream : fur;
    if (hind) {
      final hock = leg.hock ?? leg.knee;
      _bLine(canvas, leg.knee, hock, 11, fur);
      // The long hind foot: what makes a rabbit read as a rabbit.
      _bLine(canvas, hock, leg.paw, 10, far ? coat.creamShade : coat.cream);
      _bf.color = far ? coat.creamShade : coat.cream;
      canvas.drawCircle(leg.paw, 5.5, _bf);
    } else {
      _bLine(canvas, leg.root, leg.knee, 9, far ? coat.furFar : front);
      _bLine(canvas, leg.knee, leg.paw, 8, far ? coat.furFar : front);
      final pad = Rect.fromCenter(
          center: leg.paw + const Offset(1.5, -1), width: 9, height: 6);
      _bf.color = far ? coat.creamShade : coat.cream;
      canvas.drawOval(pad, _bf);
      _bs
        ..color = coat.outline
        ..strokeWidth = 1.3;
      canvas.drawOval(pad, _bs);
    }
  }

  void _bunnyBody(Canvas canvas, DogSkeleton s) {
    final d = s.shoulder - s.hip;
    final dir = d / math.max(d.distance, 1.0);
    final up = Offset(dir.dy, -dir.dx);
    final body = _bodyPath(s, grow: 2);
    // Big round haunch over the hind leg.
    final haunchC = s.hip - dir * 3 + up * 4;
    final haunch = Path()
      ..addOval(Rect.fromCircle(center: haunchC, radius: 25));
    final shape = Path.combine(PathOperation.union, body, haunch);
    _bf.color = coat.fur;
    canvas.drawPath(shape, _bf);
    canvas.save();
    canvas.clipPath(shape);
    _bf.color = coat.cream;
    canvas.drawOval(
      Rect.fromCenter(
          center: (s.hip + s.shoulder) / 2 - up * 22,
          width: d.distance + 16,
          height: 18),
      _bf,
    );
    if (_dutch) {
      // Dutch rabbit: the front half is white.
      _bf.color = coat.cream;
      canvas.drawCircle(s.shoulder + dir * 6, 26, _bf);
    }
    // A soft shade over the haunch.
    _bf.color = coat.furShade.withValues(alpha: 0.35);
    canvas.drawCircle(haunchC + up * 8 - dir * 4, 14, _bf);
    canvas.restore();
    _bs
      ..color = coat.outline
      ..strokeWidth = _bow;
    canvas.drawPath(shape, _bs);
    // The haunch line.
    _bs.strokeWidth = 1.4;
    canvas.drawArc(
        Rect.fromCircle(center: haunchC, radius: 17), 0.6, 1.7, false, _bs);
  }

  void _bunnyTail(Canvas canvas, DogSkeleton s) {
    final root = s.tail.first + const Offset(-6, -2);
    _bf.color = const Color(0xFFFFFFFF);
    canvas.drawCircle(root, 8.5, _bf);
    _bs
      ..color = coat.outline
      ..strokeWidth = 1.4;
    canvas.drawCircle(root, 8.5, _bs);
    _bf.color = const Color(0x22000000);
    canvas.drawCircle(root + const Offset(2, 3), 4, _bf);
  }

  void _bunnyEar(Canvas canvas, Offset root, double angle, double r,
      {required bool far, required bool lop}) {
    canvas.save();
    canvas.translate(root.dx, root.dy);
    // Upright ears point up and lean back with the springs (a hop flings
    // them); lop ears hang down the side of the head.
    canvas.rotate(lop ? 2.75 + angle * 0.3 : -0.2 + angle * 0.8);
    final len = r * (lop ? 1.6 : 2.0);
    final w = r * 0.55;
    final ear = Path()
      ..moveTo(-w * 0.35, 0)
      ..cubicTo(-w * 0.7, -len * 0.35, -w * 0.55, -len, 0, -len)
      ..cubicTo(w * 0.55, -len, w * 0.7, -len * 0.35, w * 0.35, 0)
      ..close();
    _bf.color = far ? coat.furFar : coat.fur;
    canvas.drawPath(ear, _bf);
    _bs
      ..color = coat.outline
      ..strokeWidth = _bow;
    canvas.drawPath(ear, _bs);
    if (!far) {
      final inner = Path()
        ..moveTo(-w * 0.15, -len * 0.08)
        ..cubicTo(-w * 0.38, -len * 0.4, -w * 0.28, -len * 0.88, 0, -len * 0.88)
        ..cubicTo(
            w * 0.28, -len * 0.88, w * 0.38, -len * 0.4, w * 0.15, -len * 0.08)
        ..close();
      _bf.color = const Color(0xFFF5B3BF);
      canvas.drawPath(inner, _bf);
    }
    canvas.restore();
  }

  void _bunnyHead(Canvas canvas, DogSkeleton s) {
    final r = 23.0 * s.headScale;
    final t = s.headTurn;
    final lop = !look.perkyEars;
    canvas.save();
    canvas.translate(s.headCenter.dx, s.headCenter.dy);
    canvas.rotate(s.headPitch);

    // A rabbit's ears move independently and their spread is the loudest
    // signal it has: pinned flat and back is terror, forward and apart is
    // listening. Spread therefore moves the roots apart rather than rotating
    // them, because rotating a long ear mostly changes where the tip points and
    // the silhouette that reads at a glance is the V between the roots.
    final bunSpread = s.earSpread.clamp(-1.0, 1.0);
    _bunnyEar(
        canvas,
        Offset(_lerp(r * 0.05, r * 0.4, t) + bunSpread * r * 0.16,
            -r * 0.65 + bunSpread.abs() * r * 0.05),
        s.earFar,
        r,
        far: true,
        lop: lop);

    final skull = Rect.fromCenter(
        center: Offset(r * 0.1, 0), width: r * 2.0, height: r * 1.65);
    _bf.color = coat.fur;
    canvas.drawOval(skull, _bf);
    canvas.save();
    canvas.clipPath(Path()..addOval(skull));
    _bf.color = coat.cream;
    canvas.drawOval(
      Rect.fromCenter(
          center: Offset(_lerp(r * 0.55, r * 0.1, t), r * 0.45),
          width: r * 1.3,
          height: r * 0.85),
      _bf,
    );
    if (_dutch || look.marking == DogMarking.blaze) {
      // A white blaze down the face.
      _bf.color = _dutch ? coat.cream : const Color(0xFFFFFFFF);
      canvas.drawOval(
        Rect.fromCenter(
            center: Offset(_lerp(r * 0.8, r * 0.1, t), -r * 0.1),
            width: r * 0.45,
            height: r * 1.3),
        _bf,
      );
    }
    canvas.restore();
    _bs
      ..color = coat.outline
      ..strokeWidth = _bow;
    canvas.drawOval(skull, _bs);

    // Nose: a small pink "Y" that twitches.
    //
    // The twitch is the rabbit's tell. A rabbit that has noticed something and
    // does not want to be noticed *stops sniffing* — the nose freezes mid-tick
    // while the face holds a composed expression. Nothing else on a rabbit
    // stops that fast, so a still nose reads as alarm even when nothing else
    // has changed yet.
    final tw = s.twitch * (1 - s.tell.clamp(0.0, 1.0) * 0.92);
    final nose = Offset(_lerp(r * 1.02, r * 0.1, t), r * 0.18 - tw * 1.4);
    _bf.color = coat.nose;
    canvas.drawOval(
      Rect.fromCenter(
          center: nose,
          width: r * (0.22 + tw * 0.05),
          height: r * (0.14 + tw * 0.04)),
      _bf,
    );
    _bs
      ..color = coat.outline
      ..strokeWidth = 1.3;
    final split = nose + Offset(0, r * 0.08);
    canvas.drawLine(split, split + Offset(0, r * 0.12), _bs);
    canvas.drawLine(
        split + Offset(0, r * 0.12), split + Offset(-r * 0.12, r * 0.2), _bs);
    canvas.drawLine(
        split + Offset(0, r * 0.12), split + Offset(r * 0.12, r * 0.2), _bs);
    if (s.mouthOpen > 0.25) {
      // Two little front teeth while eating.
      _bf.color = const Color(0xFFFFFFFF);
      final tooth = Rect.fromLTWH(
          split.dx - r * 0.08, split.dy + r * 0.2, r * 0.16, r * 0.14);
      canvas.drawRect(tooth, _bf);
      canvas.drawRect(tooth, _bs);
    }

    // Whiskers.
    //
    // A rabbit's whiskers are its primary near-field sense organ: fanned
    // forward they measure the width of a gap before the body commits to it.
    // `s.whisker` drives that fan, so an animal inspecting something new
    // reaches out with them instead of only turning its head.
    final wFan = s.whisker.clamp(-1.0, 1.0);
    _bs
      ..color = coat.outline.withValues(alpha: 0.45)
      ..strokeWidth = 0.9;
    for (var i = -1; i <= 1; i++) {
      final start = nose + Offset(-r * 0.05, r * 0.08 + i * r * 0.07);
      canvas.drawLine(
        start,
        start +
            Offset(
              r * 0.75 * (1 + wFan * 0.2),
              i * r * (0.14 + wFan * 0.05),
            ),
        _bs,
      );
    }

    // Big round eye(s), high on the side of the head.
    final eyeR = r * 0.3;
    final nearEye = Offset(_lerp(r * 0.4, -r * 0.3, t), -r * 0.15);
    final farEye = Offset(_lerp(r * 0.95, r * 0.5, t), -r * 0.17);
    if (t > 0.3) _bunnyEye(canvas, farEye, eyeR * _lerp(0.55, 1.0, t), s);
    _bunnyEye(canvas, nearEye, eyeR, s);

    if (s.blush > 0.05) {
      _bf.color = coat.blush.withValues(alpha: 0.4 * s.blush);
      canvas.drawOval(
          Rect.fromCenter(
              center: nearEye + Offset(r * 0.1, eyeR * 1.6),
              width: r * 0.4,
              height: r * 0.18),
          _bf);
    }

    _bunnyEar(
        canvas,
        Offset(_lerp(-r * 0.25, -r * 0.35, t) - bunSpread * r * 0.16,
            -r * 0.62 + bunSpread.abs() * r * 0.05),
        s.earNear,
        r,
        far: false,
        lop: lop);

    _drawGlasses(canvas, nearEye, farEye, eyeR, t);
    _drawHat(canvas, r, t);
    canvas.restore();
  }

  void _bunnyEye(Canvas canvas, Offset c, double r, DogSkeleton s) {
    final open = s.eyeOpen;
    _bs
      ..color = coat.eye
      ..strokeWidth = r * 0.35;
    if (s.happyEyes > 0.5 && open > 0.1) {
      final p = Path()
        ..moveTo(c.dx - r * 0.85, c.dy + r * 0.2)
        ..quadraticBezierTo(
            c.dx, c.dy - r * 0.8, c.dx + r * 0.85, c.dy + r * 0.2);
      canvas.drawPath(p, _bs);
      return;
    }
    if (open < 0.12) {
      final p = Path()
        ..moveTo(c.dx - r * 0.85, c.dy)
        ..quadraticBezierTo(c.dx, c.dy + r * 0.5, c.dx + r * 0.85, c.dy);
      canvas.drawPath(p, _bs);
      return;
    }
    final h = r * (0.3 + 0.7 * open);
    _bf.color = coat.iris;
    canvas.drawOval(
        Rect.fromCenter(center: c, width: r * 1.7, height: h * 1.9), _bf);
    _bf.color = coat.eye;
    final pupil = c + Offset(s.gazeX * r * 0.2, s.gazeY * r * 0.15);
    // A rabbit is a prey animal with a permanently wide aperture - it has no
    // fovea to speak of and cannot narrow down to a slit. So `pupil` here is a
    // small modulation, not the cat's dramatic range. Drawing it at full range
    // would have given the rabbit a cat's eye.
    final dil = s.pupil.clamp(-1.0, 1.0);
    canvas.drawOval(
        Rect.fromCenter(
            center: pupil,
            width: r * 1.1 * (1 + dil * 0.12),
            height: h * 1.3 * (1 + dil * 0.12)),
        _bf);
    _bf.color = const Color(0xFFFFFFFF);
    canvas.drawCircle(pupil + Offset(-r * 0.3, -h * 0.4), r * 0.3, _bf);
    _bf.color = const Color(0xB3FFFFFF);
    canvas.drawCircle(pupil + Offset(r * 0.28, h * 0.3), r * 0.13, _bf);
    // `GR-18`: a rabbit's tapetum is red. Same organ as the cat's, different
    // pigment, and the difference is visible at a glance in the dark.
    if (night && dil > 0.05) {
      _bf.color =
          DogPainter.tapetumColor(PetKind.bunny).withValues(alpha: 0.55 * dil);
      canvas.drawOval(
          Rect.fromCenter(
              center: pupil,
              width: r * 1.1 * (1 + dil * 0.12),
              height: h * 1.3 * (1 + dil * 0.12)),
          _bf);
    }
  }
}
