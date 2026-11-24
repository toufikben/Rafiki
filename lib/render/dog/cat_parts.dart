part of 'dog_painter.dart';

/// The cat, drawn on the same skeleton as the dog: a slimmer body, slender
/// legs and small paws, a long ringed tail, pointy ears, whiskers and eyes
/// with slit pupils.
extension _CatParts on DogPainter {
  Paint get _f => DogPainter._fill;
  Paint get _s => DogPainter._stroke;
  double get _ow => DogPainter._outlineW;

  bool get _points => look.marking == DogMarking.points;
  Color get _pointColor => look.markColor;

  void _paintCat(Canvas canvas, DogSkeleton s) {
    _catLeg(canvas, s.backFar, far: true, hind: true);
    _catLeg(canvas, s.frontFar, far: true, hind: false);
    _catTail(canvas, s);
    _catBody(canvas, s);
    _catLeg(canvas, s.backNear, far: false, hind: true);
    _catLeg(canvas, s.frontNear, far: false, hind: false);
    _catNeck(canvas, s);
    _catHead(canvas, s);
  }

  void _line(Canvas canvas, Offset a, Offset b, double w, Color c) {
    _s
      ..color = coat.outline
      ..strokeWidth = w + _ow * 2;
    canvas.drawLine(a, b, _s);
    _s
      ..color = c
      ..strokeWidth = w;
    canvas.drawLine(a, b, _s);
  }

  void _catLeg(Canvas canvas, LegPose leg,
      {required bool far, required bool hind}) {
    final fur = far ? coat.furFar : coat.fur;
    final paw = _points ? _pointColor : (far ? coat.creamShade : coat.cream);
    if (hind) {
      final hock = leg.hock ?? leg.knee;
      _line(canvas, leg.root, leg.knee, 17, fur);
      _line(canvas, leg.knee, hock, 10, fur);
      _line(canvas, hock, leg.paw, 9, _points ? _pointColor : fur);
      _f.color = fur;
      canvas.drawCircle(Offset.lerp(leg.root, leg.knee, 0.3)!, 11, _f);
    } else {
      _line(canvas, leg.root, leg.knee, 12, fur);
      _line(canvas, leg.knee, leg.paw, 10, _points ? _pointColor : fur);
    }
    final pad = Rect.fromCenter(
        center: leg.paw + const Offset(2, -1.5), width: 11, height: 7);
    _f.color = paw;
    canvas.drawOval(pad, _f);
    _s
      ..color = coat.outline
      ..strokeWidth = 1.4;
    canvas.drawOval(pad, _s);
  }

  void _catTail(Canvas canvas, DogSkeleton s) {
    final pts = s.tail;
    final n = pts.length - 1;
    for (var pass = 0; pass < 2; pass++) {
      for (var i = 0; i < n; i++) {
        final t = i / n;
        final w = 9 - t * 4.5;
        if (pass == 0) {
          _s
            ..color = coat.outline
            ..strokeWidth = w + _ow * 2;
        } else {
          final ring = look.marking == DogMarking.stripes && i.isOdd;
          _s
            ..color = _points
                ? Color.lerp(coat.fur, _pointColor, (t * 1.6).clamp(0.0, 1.0))!
                : ring
                    ? look.markColor
                    : coat.fur
            ..strokeWidth = w;
        }
        canvas.drawLine(pts[i], pts[i + 1], _s);
      }
    }
  }

  void _catBody(Canvas canvas, DogSkeleton s) {
    final body = _bodyPath(s, grow: -3);
    _f.color = coat.fur;
    canvas.drawPath(body, _f);
    canvas.save();
    canvas.clipPath(body);
    final d = s.shoulder - s.hip;
    final dir = d / math.max(d.distance, 1.0);
    final up = Offset(dir.dy, -dir.dx);
    _f.color = coat.cream;
    canvas.drawOval(
      Rect.fromCenter(
          center: (s.hip + s.shoulder) / 2 - up * 22,
          width: d.distance + 18,
          height: 16),
      _f,
    );
    canvas.drawCircle(s.shoulder + dir * 8 - up * 8, 13, _f);
    switch (look.marking) {
      case DogMarking.stripes:
        // Tabby stripes across the back.
        _s
          ..color = look.markColor
          ..strokeWidth = 4;
        for (var i = 0; i < 5; i++) {
          final c = Offset.lerp(s.hip, s.shoulder, 0.12 + i * 0.18)! + up * 12;
          canvas.drawLine(c - up * 2 - dir * 3, c + up * 10 + dir * 2, _s);
        }
      case DogMarking.patches:
        // Calico: an orange patch and a dark patch.
        _f.color = look.markColor;
        canvas.drawOval(
            Rect.fromCenter(
                center: Offset.lerp(s.hip, s.shoulder, 0.3)! + up * 8,
                width: 30,
                height: 20),
            _f);
        _f.color = const Color(0xFF3A3438);
        canvas.drawOval(
            Rect.fromCenter(
                center: Offset.lerp(s.hip, s.shoulder, 0.72)! + up * 10,
                width: 22,
                height: 16),
            _f);
      default:
        break;
    }
    canvas.restore();
    _s
      ..color = coat.outline
      ..strokeWidth = _ow;
    canvas.drawPath(body, _s);
  }

  void _catNeck(Canvas canvas, DogSkeleton s) {
    final base = s.shoulder + const Offset(6, -8);
    final top = s.headCenter + const Offset(-6, 10);
    _strokeLine(canvas, [base, top], 18, coat.fur);
    _f.color = coat.cream;
    canvas.drawCircle(
        Offset.lerp(base, top, 0.45)! + const Offset(5, 4), 7, _f);
    final c = Offset.lerp(base, top, 0.6)!;
    final neck = top - base;
    final angle = math.atan2(neck.dy, neck.dx) + math.pi / 2;
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(angle);
    final band = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset.zero, width: 21, height: 5),
      const Radius.circular(2.5),
    );
    _f.color = look.outfit.collarColor;
    canvas.drawRRect(band, _f);
    _s
      ..color = coat.outline
      ..strokeWidth = 1.2;
    canvas.drawRRect(band, _s);
    canvas.restore();
    // A little bell.
    final bell = c + const Offset(1, 6);
    _f.color = const Color(0xFFFFC94A);
    canvas.drawCircle(bell, 3.2, _f);
    canvas.drawCircle(bell, 3.2, _s);
  }

  void _catEar(Canvas canvas, Offset root, double angle, double r,
      {required bool far}) {
    canvas.save();
    canvas.translate(root.dx, root.dy);
    canvas.rotate(angle * 0.5);
    final w = r * 0.78;
    final h = r * 0.95;
    final ear = Path()
      ..moveTo(-w / 2, 0)
      ..quadraticBezierTo(-w * 0.2, -h * 0.7, w * 0.05, -h)
      ..quadraticBezierTo(w * 0.35, -h * 0.55, w / 2, 0)
      ..close();
    _f.color = _points ? _pointColor : (far ? coat.furFar : coat.fur);
    canvas.drawPath(ear, _f);
    _s
      ..color = coat.outline
      ..strokeWidth = _ow;
    canvas.drawPath(ear, _s);
    if (!far) {
      final inner = Path()
        ..moveTo(-w * 0.25, -h * 0.08)
        ..quadraticBezierTo(-w * 0.08, -h * 0.55, w * 0.04, -h * 0.75)
        ..quadraticBezierTo(w * 0.2, -h * 0.4, w * 0.27, -h * 0.08)
        ..close();
      _f.color = const Color(0xFFF7B6C2);
      canvas.drawPath(inner, _f);
    }
    canvas.restore();
  }

  void _catHead(Canvas canvas, DogSkeleton s) {
    final r = DogProportions.headBaseRadius * s.headScale;
    final t = s.headTurn;
    canvas.save();
    canvas.translate(s.headCenter.dx, s.headCenter.dy);
    canvas.rotate(s.headPitch);

    // The ears part as well as rotate. `earSpread` moves each root outward
    // along the skull, which is what a frightened cat does that a merely
    // angry one does not: anger pins them back against the head, fear flattens
    // them *and* separates them, giving the wide flat silhouette.
    final catSpread = s.earSpread.clamp(-1.0, 1.0) * r * 0.18;
    // The tell, in cat: one ear twitches a few degrees out of agreement with
    // the other. A cat's face is famously unreadable because the ears are the
    // only part that cannot lie, and even they are usually symmetrical.
    final catTell = s.tell * 0.22;
    _catEar(canvas, Offset(_lerp(r * 0.35, r * 0.62, t) - catSpread, -r * 0.6),
        _lerp(0.25, 0.3, t) + s.earFar - catTell * 0.4, r,
        far: true);

    final skull =
        Rect.fromCenter(center: Offset.zero, width: r * 2.0, height: r * 1.8);
    _f.color = coat.fur;
    canvas.drawOval(skull, _f);
    _s
      ..color = coat.outline
      ..strokeWidth = _ow;
    canvas.drawOval(skull, _s);

    canvas.save();
    canvas.clipPath(Path()..addOval(skull));
    // Fluffy cream cheeks.
    _f.color = coat.cream;
    canvas.drawOval(
      Rect.fromCenter(
          center: Offset(_lerp(r * 0.45, 0, t), r * 0.5),
          width: _lerp(r * 1.2, r * 1.5, t),
          height: r * 0.8),
      _f,
    );
    if (_points) {
      // Siamese mask.
      _f.color = _pointColor.withValues(alpha: 0.85);
      canvas.drawOval(
        Rect.fromCenter(
            center: Offset(_lerp(r * 0.75, 0, t), r * 0.25),
            width: r * 1.0,
            height: r * 0.85),
        _f,
      );
    }
    if (look.marking == DogMarking.stripes) {
      // The tabby "M" on the forehead.
      _s
        ..color = look.markColor
        ..strokeWidth = 2.6;
      final fx = _lerp(r * 0.3, 0, t);
      for (final dx in [-r * 0.22, 0.0, r * 0.22]) {
        canvas.drawLine(
            Offset(fx + dx, -r * 0.82), Offset(fx + dx * 0.7, -r * 0.45), _s);
      }
    }
    if (look.marking == DogMarking.patches) {
      _f.color = look.markColor;
      canvas.drawCircle(
          Offset(_lerp(-r * 0.3, -r * 0.5, t), -r * 0.4), r * 0.55, _f);
    }
    canvas.restore();

    // Small muzzle with a pink triangle nose.
    final muzzleC = Offset(_lerp(r * 0.82, 0, t), _lerp(r * 0.3, r * 0.38, t));
    final muzzle = Rect.fromCenter(
        center: muzzleC, width: _lerp(r * 0.78, r * 0.8, t), height: r * 0.5);
    _f.color = _points ? Color.lerp(coat.cream, _pointColor, 0.6)! : coat.cream;
    canvas.drawOval(muzzle, _f);
    final nose = Offset(_lerp(muzzle.right - r * 0.1, 0, t),
        muzzle.top + r * 0.06 - s.twitch * 0.8);
    final noseP = Path()
      ..moveTo(nose.dx - r * 0.12, nose.dy - r * 0.05)
      ..lineTo(nose.dx + r * 0.12, nose.dy - r * 0.05)
      ..lineTo(nose.dx, nose.dy + r * 0.08)
      ..close();
    _f.color = coat.nose;
    canvas.drawPath(noseP, _f);

    // Mouth: a little "ω", or open for a meow.
    final mouthTop = nose + Offset(0, r * 0.1);
    _s
      ..color = coat.outline
      ..strokeWidth = 1.5;
    if (s.mouthOpen > 0.2) {
      final m = Rect.fromCenter(
          center: mouthTop + Offset(0, r * 0.14),
          width: r * 0.3,
          height: r * 0.28 * s.mouthOpen + 2);
      _f.color = coat.mouth;
      canvas.drawOval(m, _f);
      if (s.tongue > 0.1) {
        _f.color = coat.tongue;
        canvas.drawOval(
            Rect.fromCenter(
                center: m.center + Offset(0, m.height * 0.2),
                width: m.width * 0.6,
                height: m.height * 0.5),
            _f);
      }
    } else {
      final w = Path()
        ..moveTo(mouthTop.dx - r * 0.16, mouthTop.dy + r * 0.04)
        ..quadraticBezierTo(mouthTop.dx - r * 0.08, mouthTop.dy + r * 0.14,
            mouthTop.dx, mouthTop.dy)
        ..quadraticBezierTo(mouthTop.dx + r * 0.08, mouthTop.dy + r * 0.14,
            mouthTop.dx + r * 0.16, mouthTop.dy + r * 0.04);
      canvas.drawPath(w, _s);
    }

    // Whiskers.
    //
    // `s.whisker` fans them forward (+) or droops them (-). A cat's whiskers
    // are held forward when it is interested and pulled back flat against the
    // muzzle when it is afraid; that is a different motion from the ear, which
    // is why it needs its own channel rather than another ear offset.
    final wFan = s.whisker.clamp(-1.0, 1.0);
    _s
      ..color = coat.outline.withValues(alpha: 0.55)
      ..strokeWidth = 1.0;
    for (var i = -1; i <= 1; i++) {
      final y = muzzleC.dy + i * r * 0.1;
      final spread = i * r * (0.18 + wFan * 0.12);
      final reach = r * (0.95 * (1 + wFan * 0.18));
      final start = Offset(muzzleC.dx + r * 0.05, y);
      canvas.drawLine(start, start + Offset(reach, spread - r * 0.04), _s);
      if (t > 0.3) {
        final ls = Offset(muzzleC.dx - r * 0.05, y);
        canvas.drawLine(ls, ls + Offset(-reach, spread - r * 0.04), _s);
      }
    }

    // Eyes: almond, coloured iris, slit pupil.
    final eyeR = r * 0.26;
    final nearEye = Offset(_lerp(r * 0.3, -r * 0.4, t), -r * 0.12);
    final farEye = Offset(_lerp(r * 0.92, r * 0.4, t), -r * 0.14);
    _catEye(canvas, farEye, eyeR * _lerp(0.55, 1.0, t), s);
    _catEye(canvas, nearEye, eyeR, s);

    if (s.blush > 0.05) {
      _f.color = coat.blush.withValues(alpha: 0.4 * s.blush);
      canvas.drawOval(
          Rect.fromCenter(
              center: nearEye + Offset(0, eyeR * 1.7),
              width: r * 0.4,
              height: r * 0.2),
          _f);
    }

    _catEar(
        canvas,
        Offset(_lerp(-r * 0.35, -r * 0.62, t) + catSpread, -r * 0.58),
        _lerp(-0.25, -0.3, t) + s.earNear + catTell,
        r,
        far: false);

    _drawGlasses(canvas, nearEye, farEye, eyeR, t);
    _drawHat(canvas, r, t);
    canvas.restore();
  }

  void _catEye(Canvas canvas, Offset c, double r, DogSkeleton s) {
    final open = s.eyeOpen;
    _s
      ..color = coat.eye
      ..strokeWidth = r * 0.38;
    if (s.happyEyes > 0.5 && open > 0.1) {
      final p = Path()
        ..moveTo(c.dx - r * 0.9, c.dy + r * 0.2)
        ..quadraticBezierTo(
            c.dx, c.dy - r * 0.8, c.dx + r * 0.9, c.dy + r * 0.2);
      canvas.drawPath(p, _s);
      return;
    }
    if (open < 0.12) {
      final p = Path()
        ..moveTo(c.dx - r * 0.9, c.dy)
        ..quadraticBezierTo(c.dx, c.dy + r * 0.55, c.dx + r * 0.9, c.dy);
      canvas.drawPath(p, _s);
      return;
    }
    final h = r * (0.2 + 0.7 * open);
    final almond = Path()
      ..moveTo(c.dx - r, c.dy)
      ..quadraticBezierTo(c.dx, c.dy - h * 1.5, c.dx + r, c.dy - h * 0.15)
      ..quadraticBezierTo(c.dx, c.dy + h * 1.3, c.dx - r, c.dy)
      ..close();
    _f.color = coat.iris;
    canvas.drawPath(almond, _f);
    _s
      ..color = coat.outline
      ..strokeWidth = 1.6;
    canvas.drawPath(almond, _s);
    // The pupil widens when excited or scared, a slit when calm.
    //
    // Driven by `s.pupil`, not `s.eyeWide`. The eyelid and the aperture are
    // different muscles: a cat can stare wide-eyed through a slit, and that
    // combination is exactly what it does while deciding whether to bolt. The
    // old line tied them together, so every wide eye was an open pupil and the
    // fright silhouette was impossible to draw.
    final dil = s.pupil.clamp(-1.0, 1.0);
    final pupilW = r * (0.18 + (dil * 0.5 + 0.5) * 0.62);
    final pupil = c + Offset(s.gazeX * r * 0.3, s.gazeY * r * 0.15);
    _f.color = coat.eye;
    canvas.drawOval(
        Rect.fromCenter(center: pupil, width: pupilW, height: h * 1.6), _f);
    _f.color = const Color(0xFFFFFFFF);
    canvas.drawCircle(pupil + Offset(-r * 0.25, -h * 0.4), r * 0.18, _f);
    // `GR-18`: the cat's tapetum is green, and it is the strongest of the
    // three - which is why a cat's eyes are the ones people notice at night.
    if (night && dil > 0.05) {
      _f.color =
          DogPainter.tapetumColor(PetKind.cat).withValues(alpha: 0.6 * dil);
      canvas.drawOval(
        Rect.fromCenter(center: pupil, width: pupilW, height: h * 1.6),
        _f,
      );
    }
  }
}
