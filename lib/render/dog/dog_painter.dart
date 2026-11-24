import 'dart:math' as math;

import 'package:flutter/rendering.dart';

import '../pet_2d/flat_pet_layout.dart';
import 'dog_look.dart';
import 'dog_particles.dart';
import 'dog_rig.dart';
import 'pet_bed.dart';

part 'cat_parts.dart';
part 'bunny_parts.dart';

/// Colours of the puppy. One place, so a coat variant is a palette away.
class DogCoat {
  const DogCoat({
    required this.fur,
    required this.furShade,
    required this.furFar,
    required this.cream,
    required this.creamShade,
    required this.outline,
    required this.nose,
    required this.eye,
    required this.iris,
    required this.tongue,
    required this.mouth,
    required this.blush,
    required this.collar,
    required this.tag,
  });

  final Color fur;
  final Color furShade;
  final Color furFar;
  final Color cream;
  final Color creamShade;
  final Color outline;
  final Color nose;
  final Color eye;
  final Color iris;
  final Color tongue;
  final Color mouth;
  final Color blush;
  final Color collar;
  final Color tag;

  static const DogCoat caramel = DogCoat(
    fur: Color(0xFFE3A35C),
    furShade: Color(0xFFC78442),
    furFar: Color(0xFFB87638),
    cream: Color(0xFFFFF3E0),
    creamShade: Color(0xFFF1D8B6),
    outline: Color(0xFF6E4325),
    nose: Color(0xFF2B1D17),
    eye: Color(0xFF1F1410),
    iris: Color(0xFF6B4122),
    tongue: Color(0xFFF2808E),
    mouth: Color(0xFF5C2229),
    blush: Color(0xFFFF9DAC),
    collar: Color(0xFFE5484D),
    tag: Color(0xFFFFC94A),
  );
}

/// Draws a [DogSkeleton]. Stateless apart from cached [Paint]s: no shaders,
/// no blurs, no save-layers — a frame is a few dozen path fills and strokes.
class DogPainter extends CustomPainter {
  DogPainter({
    required this.skeleton,
    required this.particles,
    this.layout,
    this.look = DogLook.classic,
    this.sizeScale = 1.0,
    this.bodyScale = 1.0,
    this.lift = 0,
    this.age = 0,
    this.night = false,
    super.repaint,
  });

  final DogSkeleton skeleton;
  final List<DogParticle> particles;
  final FlatPetLayout? layout;

  /// Coat, marks, ears and outfit of this particular dog.
  final DogLook look;

  /// The coat as drawn: the pet's own, desaturated with age.
  DogCoat get coat => _agedCoat;

  /// Growth stage scale (a puppy is smaller than an adult).
  final double sizeScale;

  /// Torso thickness relative to an adult of this species, 1.0 when grown.
  ///
  /// The body outline is drawn from this rather than from [sizeScale] alone,
  /// because a young animal is round-bodied as well as small. Scaling the
  /// whole drawing uniformly gives a miniature adult, which is the one thing
  /// that makes animal art look wrong.
  final double bodyScale;

  /// Height above the ground in viewport pixels while carried or falling.
  /// The body rises; the shadow stays on the ground and shrinks.
  final double lift;

  /// How old this animal is, 0 at birth and 1 at the end of its life.
  ///
  /// Only used for the one thing age does that youth cannot: the coat loses
  /// saturation and the muzzle goes grey. Both are gradual and both start late,
  /// so a young pet is untouched.
  final double age;

  /// Whether the scene is dark.
  ///
  /// At night the eye changes in a way that has nothing to do with the animal's
  /// mood: the tapetum lucidum - the mirror behind the retina that lets a cat
  /// see at dusk - reflects back out. That is why an animal caught in a
  /// headlight has two bright discs for eyes and why the discs are green in a
  /// cat and red in a rabbit. It is not a glow effect; it is light going back
  /// the way it came.
  final bool night;

  /// How grey the muzzle is, 0..1. Nothing before a third of a life.
  double get _greyness => ageGreyness(age);

  /// The coat, desaturated with age.
  ///
  /// A single wash over the whole animal rather than per-part recolouring: the
  /// eye reads "old" from the overall dullness first and the grey muzzle
  /// second, and doing it per part would need every draw call to know the age.
  ///
  /// **Reads `look.coat`, not `coat`.** `coat` is this method's own result, so
  /// reaching for it here is direct infinite recursion — which is exactly what
  /// happened: every static assertion passed and the first real paint call
  /// overflowed the stack.
  DogCoat get _agedCoat {
    final natural = look.coat;
    final g = _greyness * 0.34;
    if (g <= 0.001) return natural;
    Color mix(Color c) => Color.lerp(c, const Color(0xFF9A9A9A), g)!;
    return DogCoat(
      fur: mix(natural.fur),
      furShade: mix(natural.furShade),
      furFar: mix(natural.furFar),
      cream: mix(natural.cream),
      creamShade: mix(natural.creamShade),
      outline: natural.outline,
      nose: natural.nose,
      eye: natural.eye,
      iris: natural.iris,
      tongue: natural.tongue,
      mouth: natural.mouth,
      blush: natural.blush,
      collar: natural.collar,
      tag: natural.tag,
    );
  }

  /// Base outline weight in design units, before depth.
  ///
  /// Not constant across the drawing any more: a line that is the same weight
  /// on the far leg as on the near one flattens the animal into a diagram. Real
  /// ink drawing thins the line where the form recedes, and that one change
  /// does more for depth than any amount of shading.
  static const double _outlineBase = 2.2;

  /// Outline weight for a part at [depth], 1 being nearest the viewer.
  ///
  /// The far side of an animal is roughly 0.55 of the near side's weight. The
  /// curve is linear rather than eased because the range is small and an eased
  /// curve at this scale is indistinguishable from a straight line.
  ///
  /// Public so the depth rule can be asserted without painting a canvas.
  static double outlineFor(double depth) =>
      _outlineBase * (0.55 + 0.45 * depth.clamp(0.0, 1.0));

  /// How grey a muzzle is at [age] (0..1 through a life), 0..1.
  ///
  /// Nothing before a third of a life, then rising on a squared curve so that
  /// middle age is only lightly touched. Public for the same reason as
  /// [outlineFor]: the curve is the item, and a canvas cannot be read.
  static double ageGreyness(double age) {
    final t = ((age - 0.33) / 0.67).clamp(0.0, 1.0);
    return t * t;
  }

  /// The colour the tapetum reflects, per species.
  ///
  /// The mirror behind the retina is pigmented differently in each animal, and
  /// that pigment is what an eye caught in a light shows: green in a cat, red
  /// in a rabbit, blue-white in a dog.
  static Color tapetumColor(PetKind kind) => switch (kind) {
        PetKind.cat => const Color(0xFF7BE87B),
        PetKind.bunny => const Color(0xFFFF7A6B),
        PetKind.dog => const Color(0xFF9BD8FF),
      };

  /// Near-side weight, the default for everything drawn at the front.
  static const double _outlineW = _outlineBase;

  // Reused paints. Colours are reassigned per draw; that is far cheaper than
  // allocating, and nothing here keeps a shader.
  static final Paint _fill = Paint()..isAntiAlias = true;
  static final Paint _stroke = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..isAntiAlias = true;

  /// Contact shadows at eight opacities, built once.
  ///
  /// A shadow that only changes size does not read as height: a lifted body
  /// casts a *fainter, wider* shadow, and that difference is most of what
  /// sells the jump. Rebuilding a gradient shader per frame would allocate on
  /// every tick, so the eight steps are precomputed and the frame picks one.
  static final List<Paint> _shadowSteps = List<Paint>.generate(8, (i) {
    final a = (i + 1) / 8;
    return Paint()
      ..shader = RadialGradient(
        colors: [
          Color.fromRGBO(0, 0, 0, 0.20 * a),
          Color.fromRGBO(0, 0, 0, 0.10 * a),
          const Color(0x00000000),
        ],
        stops: const [0.0, 0.6, 1.0],
      ).createShader(Rect.fromCircle(center: Offset.zero, radius: 0.5));
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || !skeleton.isFinite) return;
    final s = skeleton;
    canvas.save();
    final l = layout;
    if (l != null) {
      final scale = l.bodyWidth / FlatPetLayout.designWidth * sizeScale;
      canvas.translate(l.feet.dx, l.feet.dy);
      canvas.scale(scale * s.facing, scale);
    } else {
      final scale = math.min(size.width / 230, size.height / 200) * sizeScale;
      canvas.translate(size.width / 2, size.height * 0.85);
      canvas.scale(scale * s.facing, scale);
    }

    final liftDesign = lift <= 0
        ? 0.0
        : lift /
            (l != null
                ? l.bodyWidth / FlatPetLayout.designWidth * sizeScale
                : math.min(size.width / 230, size.height / 200) * sizeScale);
    final bed = look.outfit.bed;
    final showBed = bed != DogBed.none && s.bed > 0.02 && liftDesign <= 0;
    if (showBed) {
      _drawBed(canvas, s, bed, front: false);
    } else {
      _paintContactShadow(canvas, s, liftDesign);
    }
    if (liftDesign > 0) canvas.translate(0, -liftDesign);
    // On its bed the pet rests on the cushion, not the floor.
    if (showBed) canvas.translate(0, -10 * s.bed.clamp(0.0, 1.0));
    if (s.prop != DogProp.none) _drawProp(canvas, s, behind: true);

    canvas.save();
    // Roll and squash about the feet.
    canvas.rotate(s.bodyRoll);
    canvas.scale(1 + s.squash * 0.6, 1 - s.squash);

    switch (look.kind) {
      case PetKind.cat:
        _paintCat(canvas, s);
      case PetKind.bunny:
        _paintBunny(canvas, s);
      case PetKind.dog:
        _drawLeg(canvas, s.backFar, far: true, hind: true);
        _drawLeg(canvas, s.frontFar, far: true, hind: false);
        _drawTail(canvas, s);
        _drawBody(canvas, s);
        _drawLeg(canvas, s.backNear, far: false, hind: true);
        _drawLeg(canvas, s.frontNear, far: false, hind: false);
        _drawNeck(canvas, s);
        _drawHead(canvas, s);
    }
    canvas.restore();

    if (s.prop != DogProp.none) _drawProp(canvas, s, behind: false);
    if (showBed) {
      canvas.translate(0, 10 * s.bed.clamp(0.0, 1.0));
      _drawBed(canvas, s, bed, front: true);
      canvas.translate(0, -10 * s.bed.clamp(0.0, 1.0));
    }
    _drawParticles(canvas, s);
    canvas.restore();
  }

  /// The bed under the sleeping pet, sized to its body and grown from the
  /// floor as it puffs into place.
  void _drawBed(Canvas canvas, DogSkeleton s, DogBed bed,
      {required bool front}) {
    final centreX = (s.hip.dx + s.shoulder.dx) / 2;
    final half = (s.shoulder.dx - s.hip.dx).abs() / 2 + 52;
    canvas.save();
    canvas.translate(centreX, 4);
    canvas.scale(s.bed, s.bed);
    BedPainter.paint(canvas, bed, halfWidth: half, time: s.time, front: front);
    canvas.restore();
  }

  // --- Pieces ------------------------------------------------------------------

  void _paintContactShadow(Canvas canvas, DogSkeleton s, [double lift = 0]) {
    final airborne =
        ((-math.min(s.hip.dy + 54, 0)) + lift * 0.5).clamp(0.0, 100.0);
    // Height fades the shadow as well as spreading it: a body on the floor
    // sits in a dark pool, one in mid-air in a pale smudge. Without the fade
    // a jump reads as the pet shrinking rather than leaving the ground.
    final fade = (1 - airborne / 120).clamp(0.0, 1.0);
    final step = _shadowSteps[(fade * (_shadowSteps.length - 1)).round()];
    final width = (s.shoulder.dx - s.hip.dx + 90) * (1 - airborne / 140);
    canvas.save();
    canvas.translate((s.hip.dx + s.shoulder.dx) / 2, 2);
    canvas.scale(width, width * 0.22);
    canvas.drawCircle(Offset.zero, 0.5, step);
    canvas.restore();
  }

  void _strokeLine(Canvas canvas, List<Offset> pts, double width, Color color,
      {bool outline = true}) {
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 1; i < pts.length; i++) {
      path.lineTo(pts[i].dx, pts[i].dy);
    }
    if (outline) {
      _stroke
        ..color = coat.outline
        ..strokeWidth = width + _outlineW * 2;
      canvas.drawPath(path, _stroke);
    }
    _stroke
      ..color = color
      ..strokeWidth = width;
    canvas.drawPath(path, _stroke);
  }

  void _drawLeg(Canvas canvas, LegPose leg,
      {required bool far, required bool hind}) {
    final fur = far ? coat.furFar : coat.fur;
    // `GR-10`: white feet. A sock is not a marking on the leg, it is the leg
    // *becoming a different colour* at a fixed height — so it replaces the
    // lower segment's colour rather than being drawn over it, and it stops at
    // the wrist instead of fading. The far legs get it too: a tuxedo cat with
    // socks on the near side only looks like it is standing in paint.
    final socks = look.marking == DogMarking.socks;
    final sock = socks
        ? (far ? const Color(0xFFE8E4DE) : const Color(0xFFFFFFFF))
        : (far ? coat.creamShade : coat.cream);
    // A far leg is drawn with a thinner line as well as a darker coat. The
    // darker coat alone was not enough: at this scale a limb reads as behind
    // mostly through the weight of its outline.
    final outline = outlineFor(far ? 0.0 : 1.0);
    if (hind) {
      final hock = leg.hock ?? leg.knee;
      // Outline pass for the whole leg first so the joints fuse.
      _stroke
        ..color = coat.outline
        ..strokeWidth = 22 + outline * 2;
      canvas.drawLine(leg.root, leg.knee, _stroke);
      _stroke.strokeWidth = 13 + outline * 2;
      canvas.drawLine(leg.knee, hock, _stroke);
      _stroke.strokeWidth = 12 + outline * 2;
      canvas.drawLine(hock, leg.paw, _stroke);
      _stroke
        ..color = fur
        ..strokeWidth = 22;
      canvas.drawLine(leg.root, leg.knee, _stroke);
      _stroke.strokeWidth = 13;
      canvas.drawLine(leg.knee, hock, _stroke);
      _stroke
        ..color = sock
        ..strokeWidth = 12;
      canvas.drawLine(hock, leg.paw, _stroke);
      // Big round thigh: what makes a hind leg read as a dog's.
      _fill.color = fur;
      canvas.drawCircle(Offset.lerp(leg.root, leg.knee, 0.35)!, 14, _fill);
    } else {
      _stroke
        ..color = coat.outline
        ..strokeWidth = 16 + outline * 2;
      canvas.drawLine(leg.root, leg.knee, _stroke);
      _stroke.strokeWidth = 14 + outline * 2;
      canvas.drawLine(leg.knee, leg.paw, _stroke);
      _stroke
        ..color = fur
        ..strokeWidth = 16;
      canvas.drawLine(leg.root, leg.knee, _stroke);
      _stroke
        ..color = fur
        ..strokeWidth = 14;
      canvas.drawLine(leg.knee, Offset.lerp(leg.knee, leg.paw, 0.55)!, _stroke);
      _stroke.color = sock;
      canvas.drawLine(Offset.lerp(leg.knee, leg.paw, 0.5)!, leg.paw, _stroke);
    }
    // Paw pad.
    final paw = Rect.fromCenter(
      center: leg.paw + const Offset(2.5, -1.5),
      width: 14,
      height: 8,
    );
    _fill.color = sock;
    canvas.drawOval(paw, _fill);
    _stroke
      ..color = coat.outline
      ..strokeWidth = 1.6 * (far ? 0.7 : 1.0);
    canvas.drawOval(paw, _stroke);
    if (!far) {
      // Toe lines.
      _stroke.strokeWidth = 1.1;
      canvas.drawLine(paw.center + const Offset(1, -1),
          paw.center + const Offset(1, 3), _stroke);
      canvas.drawLine(paw.center + const Offset(4.5, -1),
          paw.center + const Offset(4.5, 3), _stroke);
    }
  }

  void _drawTail(Canvas canvas, DogSkeleton s) {
    final pts = s.tail;
    // Tapered: thick root, thin tip, cream tip.
    //
    // The puff multiplies the whole taper rather than widening one section: a
    // bottle-brush is a tail that has become a different object, and a cat
    // whose tail is only thicker at the base reads as fat, not frightened.
    final puff = 1 + s.tailPuff * 1.05;
    for (var i = 0; i < pts.length - 1; i++) {
      final t = i / (pts.length - 1);
      final w = (12 - t * 7) * puff;
      _stroke
        ..color = coat.outline
        ..strokeWidth = w + _outlineW * 2;
      canvas.drawLine(pts[i], pts[i + 1], _stroke);
    }
    for (var i = 0; i < pts.length - 1; i++) {
      final t = i / (pts.length - 1);
      final w = (12 - t * 7) * puff;
      _stroke
        ..color = t > 0.65 ? coat.cream : coat.fur
        ..strokeWidth = w;
      canvas.drawLine(pts[i], pts[i + 1], _stroke);
    }
    // `GR-11`: the tip of the tail is the last place an animal can show a
    // different colour without it reading as a paint spill. Drawn as a short
    // segment over the existing tail rather than by recolouring the last
    // segment, because the last segment is not always a whole tail-tip's worth.
    if (look.marking == DogMarking.tailTip) {
      final n = pts.length;
      _stroke
        ..color = look.markColor
        ..strokeWidth = (12 - 0.85 * 7) * puff;
      canvas.drawLine(pts[n - 2], pts[n - 1], _stroke);
    }
  }

  /// Extra torso thickness for an animal that is not grown.
  ///
  /// Tapered along the body: a young animal's roundness is in the middle and
  /// the rump, not at the shoulder, and putting it everywhere makes the chest
  /// look swollen instead of the belly looking full.
  double _torsoPad(double t) => (bodyScale - 1.0) * 26 * math.sin(math.pi * t);

  /// Body as a thick spine: a curve from hip to shoulder, offset up by the
  /// back profile and down by the belly profile, then smoothed.
  Path _bodyPath(DogSkeleton s, {double grow = 0}) {
    final hip = s.hip;
    final shoulder = s.shoulder;
    final d = shoulder - hip;
    final len = math.max(d.distance, 1.0);
    final dir = d / len;
    final up = Offset(dir.dy, -dir.dx);
    final mid = (hip + shoulder) / 2 + up * (s.arch * 26);

    Offset spine(double t) {
      final a = Offset.lerp(hip, mid, t)!;
      final b = Offset.lerp(mid, shoulder, t)!;
      return Offset.lerp(a, b, t)!;
    }

    Offset normal(double t) {
      final ahead = spine(math.min(1, t + 0.02));
      final behind = spine(math.max(0, t - 0.02));
      final tangent = ahead - behind;
      final l = math.max(tangent.distance, 1e-6);
      return Offset(tangent.dy / l, -tangent.dx / l);
    }

    // Back (above spine) and belly (below) half-thickness along the body.
    // The juvenile factor widens the torso without lengthening it: a puppy is
    // round before it is long, and that difference is most of what separates a
    // young animal from a small one.
    double back(double t) =>
        15 + 3 * math.sin(math.pi * t) + grow + _torsoPad(t);
    double belly(double t) =>
        20 +
        5 * math.sin(math.pi * (t * 0.9 + 0.05)) +
        t * 6 +
        grow +
        _torsoPad(t);

    const n = 10;
    final top = <Offset>[];
    final bottom = <Offset>[];
    for (var i = 0; i <= n; i++) {
      final t = i / n;
      final p = spine(t);
      final nn = normal(t);
      top.add(p + nn * back(t));
      bottom.add(p - nn * belly(t));
    }
    // Round caps: rump behind the hip, chest in front of the shoulder.
    final rump = hip - dir * (17 + grow) + up * 2;
    final chest = shoulder + dir * (15 + grow) - up * 6;

    final pts = <Offset>[...top, chest, ...bottom.reversed, rump];
    final path = Path();
    Offset m(Offset a, Offset b) => (a + b) / 2;
    path.moveTo(m(pts.last, pts.first).dx, m(pts.last, pts.first).dy);
    for (var i = 0; i < pts.length; i++) {
      final p = pts[i];
      final next = pts[(i + 1) % pts.length];
      final mm = m(p, next);
      path.quadraticBezierTo(p.dx, p.dy, mm.dx, mm.dy);
    }
    path.close();
    return path;
  }

  void _drawBody(Canvas canvas, DogSkeleton s) {
    final body = _bodyPath(s);
    _fill.color = coat.fur;
    canvas.drawPath(body, _fill);

    // Cream belly and chest, clipped to the body.
    canvas.save();
    canvas.clipPath(body);
    final d = s.shoulder - s.hip;
    final dir = d / math.max(d.distance, 1.0);
    final up = Offset(dir.dy, -dir.dx);
    _fill.color = coat.cream;
    final bellyCenter = (s.hip + s.shoulder) / 2 - up * 24;
    canvas.drawOval(
      Rect.fromCenter(center: bellyCenter, width: d.distance + 30, height: 22),
      _fill,
    );
    canvas.drawCircle(s.shoulder + dir * 10 - up * 10, 17, _fill);
    // `GR-11`: a pale belly is the same oval as the cream one, but larger and
    // whiter. Drawing it as an *addition* rather than a different colour is the
    // point: a cat with a white front is not a cat with a paler front, the
    // white has an edge you can see.
    if (look.marking == DogMarking.belly) {
      _fill.color = const Color(0xFFFFFFFF);
      canvas.drawOval(
        Rect.fromCenter(
          center: bellyCenter + up * 6,
          width: d.distance + 18,
          height: 26,
        ),
        _fill,
      );
      canvas.drawCircle(s.shoulder + dir * 6 - up * 8, 15, _fill);
    }
    // Spots on the back.
    if (look.marking == DogMarking.backSpots) {
      _fill.color = look.markColor;
      final mid = (s.hip + s.shoulder) / 2;
      canvas.drawOval(
          Rect.fromCenter(
              center: mid + up * 12 - dir * 8, width: 26, height: 16),
          _fill);
      canvas.drawOval(
          Rect.fromCenter(
              center: s.hip + up * 10 + dir * 6, width: 16, height: 11),
          _fill);
    }
    // Soft back shade.
    _fill.color = coat.furShade.withValues(alpha: 0.35);
    canvas.drawOval(
      Rect.fromCenter(
        center: (s.hip + s.shoulder) / 2 + up * 14,
        width: d.distance + 10,
        height: 12,
      ),
      _fill,
    );
    // `GR-14`: the specular. A body of one flat colour reads as a paper cut-out
    // however good its outline is, because nothing on it is closer to the light
    // than anything else. One elongated highlight along the top of the back is
    // enough: it is the cheapest, most convincing sign of a curved surface, and
    // it has to sit *above* the shade line or it reads as a stripe.
    _fill.color = const Color(0xFFFFFFFF).withValues(alpha: 0.20);
    canvas.drawOval(
      Rect.fromCenter(
        center: (s.hip + s.shoulder) / 2 - up * 9 - dir * 4,
        width: d.distance * 0.62,
        height: 9,
      ),
      _fill,
    );
    // `GR-15`: ambient occlusion. Where two masses meet, the crevice receives
    // light from less of the sky than the open surface does, so it darkens even
    // when both masses are the same colour. Without it the neck fuses into the
    // shoulder and the belly fuses into the ground.
    final occl = coat.outline.withValues(alpha: 0.16);
    _fill.color = occl;
    // Under the shoulder, where the neck mass meets the body.
    canvas.drawOval(
      Rect.fromCenter(
        center: s.shoulder + dir * 6 + up * 4,
        width: 30,
        height: 14,
      ),
      _fill,
    );
    // Along the underside, where the body meets the legs and the floor.
    canvas.drawOval(
      Rect.fromCenter(
        center: (s.hip + s.shoulder) / 2 + up * 34,
        width: d.distance + 6,
        height: 12,
      ),
      _fill,
    );
    canvas.restore();

    // `GR-17`: the fur fringe. A long-haired animal is not a short-haired one
    // with softer edges - its silhouette is *broken*, and that brokenness is
    // the whole read. Tufts are drawn outside the body path, on the belly line
    // only, because a fringe on the back would just thicken the back and read
    // as fat rather than as fur.
    if (look.fluffy) {
      _stroke
        ..color = coat.fur
        ..strokeWidth = 3.2;
      for (var i = 0; i <= 7; i++) {
        final t = i / 7;
        final p = Offset.lerp(s.hip, s.shoulder, t)!;
        final drop = 26 + math.sin(math.pi * t) * 8;
        // Alternating length, so the edge reads as hair rather than a hem.
        final len = 5.0 + (i.isEven ? 3.5 : 0.0) + math.sin(t * 9) * 1.5;
        _stroke.color = i.isEven ? coat.fur : coat.furShade;
        canvas.drawLine(
            p + Offset(0, drop), p + Offset(0, drop + len), _stroke);
      }
      // A shoulder tuft and a rump tuft: the two places a long coat clumps.
      _stroke.color = coat.fur;
      canvas.drawLine(s.shoulder + const Offset(-2, 12),
          s.shoulder + const Offset(1, 22), _stroke);
      canvas.drawLine(
          s.hip + const Offset(4, 14), s.hip + const Offset(8, 24), _stroke);
    }

    _stroke
      ..color = coat.outline
      ..strokeWidth = _outlineW;
    canvas.drawPath(body, _stroke);
  }

  void _drawNeck(Canvas canvas, DogSkeleton s) {
    final base = s.shoulder + const Offset(8, -10);
    final top = s.headCenter + const Offset(-6, 10);
    _strokeLine(canvas, [base, top], 24, coat.fur);
    // Fluffy cream bib on the front of the neck.
    _fill.color = coat.cream;
    final bib = Offset.lerp(base, top, 0.45)! + const Offset(7, 4);
    canvas.drawCircle(bib, 9, _fill);
    // Collar.
    final collarCenter = Offset.lerp(base, top, 0.62)!;
    final neck = top - base;
    final angle = math.atan2(neck.dy, neck.dx) + math.pi / 2;
    canvas.save();
    canvas.translate(collarCenter.dx, collarCenter.dy);
    canvas.rotate(angle);
    final band = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset.zero, width: 27, height: 6),
      const Radius.circular(3),
    );
    _fill.color = look.outfit.collarColor;
    canvas.drawRRect(band, _fill);
    _stroke
      ..color = coat.outline
      ..strokeWidth = 1.4;
    canvas.drawRRect(band, _stroke);
    canvas.restore();
    final tag = collarCenter + Offset(math.cos(angle - math.pi / 2) * -2, 7);
    switch (look.outfit.neck) {
      case DogNeckwear.bandana:
        // A folded triangle hanging from the collar.
        final p = Path()
          ..moveTo(collarCenter.dx - 13, collarCenter.dy + 1)
          ..lineTo(collarCenter.dx + 13, collarCenter.dy + 3)
          ..lineTo(collarCenter.dx + 3, collarCenter.dy + 19)
          ..close();
        _fill.color = const Color(0xFFE5484D);
        canvas.drawPath(p, _fill);
        _fill.color = const Color(0xCCFFFFFF);
        for (final d in const [Offset(-4, 5), Offset(4, 6), Offset(1, 12)]) {
          canvas.drawCircle(collarCenter + d, 1.6, _fill);
        }
        _stroke
          ..color = coat.outline
          ..strokeWidth = 1.4;
        canvas.drawPath(p, _stroke);
      case DogNeckwear.bowtie:
        final c = collarCenter + const Offset(2, 5);
        final bow = Path()
          ..moveTo(c.dx, c.dy)
          ..lineTo(c.dx - 10, c.dy - 6)
          ..lineTo(c.dx - 10, c.dy + 6)
          ..close()
          ..moveTo(c.dx, c.dy)
          ..lineTo(c.dx + 10, c.dy - 6)
          ..lineTo(c.dx + 10, c.dy + 6)
          ..close();
        _fill.color = const Color(0xFF3E8BFF);
        canvas.drawPath(bow, _fill);
        _stroke
          ..color = coat.outline
          ..strokeWidth = 1.4;
        canvas.drawPath(bow, _stroke);
        _fill.color = const Color(0xFF2B6BD6);
        canvas.drawCircle(c, 3, _fill);
      case DogNeckwear.scarf:
        canvas.save();
        canvas.translate(collarCenter.dx, collarCenter.dy);
        canvas.rotate(angle);
        final wrap = RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: 31, height: 11),
          const Radius.circular(5),
        );
        _fill.color = const Color(0xFF2FBF71);
        canvas.drawRRect(wrap, _fill);
        _fill.color = const Color(0xFFFFFFFF).withValues(alpha: 0.5);
        for (var i = -1; i <= 1; i++) {
          canvas.drawRect(
              Rect.fromCenter(center: Offset(i * 9.0, 0), width: 3, height: 11),
              _fill);
        }
        _stroke
          ..color = coat.outline
          ..strokeWidth = 1.4;
        canvas.drawRRect(wrap, _stroke);
        canvas.restore();
        // The loose end hangs down the chest.
        final tail = RRect.fromRectAndRadius(
          Rect.fromLTWH(collarCenter.dx - 2, collarCenter.dy + 2, 9, 18),
          const Radius.circular(3),
        );
        _fill.color = const Color(0xFF27A862);
        canvas.drawRRect(tail, _fill);
        canvas.drawRRect(tail, _stroke);
      case DogNeckwear.none:
        _fill.color = coat.tag;
        canvas.drawCircle(tag, 3.6, _fill);
        _stroke.strokeWidth = 1.2;
        canvas.drawCircle(tag, 3.6, _stroke);
    }
  }

  void _drawEar(Canvas canvas, Offset root, double angle, double r,
      {required bool far}) {
    canvas.save();
    canvas.translate(root.dx, root.dy);
    // Perky ears stand up and lean back instead of hanging.
    canvas.rotate(look.perkyEars ? angle * 0.5 + math.pi * 0.92 : angle);
    final len = look.perkyEars ? r * 0.95 : r * 1.25;
    final w = look.perkyEars ? r * 0.7 : r * 0.62;
    final ear = Path()
      ..moveTo(-w * 0.45, 0)
      ..cubicTo(-w * 0.8, len * 0.45, -w * 0.55, len, 0, len)
      ..cubicTo(w * 0.55, len, w * 0.65, len * 0.4, w * 0.45, 0)
      ..close();
    _fill.color = far ? coat.furFar : coat.furShade;
    canvas.drawPath(ear, _fill);
    _stroke
      ..color = coat.outline
      ..strokeWidth = _outlineW;
    canvas.drawPath(ear, _stroke);
    canvas.restore();
  }

  double _lerp(double a, double b, double t) => a + (b - a) * t;

  void _drawHead(Canvas canvas, DogSkeleton s) {
    final r = DogProportions.headBaseRadius * s.headScale;
    final t = s.headTurn;
    canvas.save();
    canvas.translate(s.headCenter.dx, s.headCenter.dy);
    canvas.rotate(s.headPitch);
    // Yaw: the muzzle swings to the side it is looking at, and the near eye
    // comes round with it. Drawn as a skew of the whole head rather than a
    // rotation, because a head turning left and right pivots about the neck,
    // not about the middle of the skull.
    final yaw = s.headYaw.clamp(-1.0, 1.0);
    if (yaw.abs() > 0.01) canvas.skew(-yaw * 0.20, 0);

    // Far ear sits behind the skull in profile; both ears frame the face when
    // the dog looks at the viewer.
    final farEarRoot = Offset(_lerp(r * 0.25, r * 0.78, t), -r * 0.62);
    // Ear spread parts the two ears. It is drawn as a widening of the far ear's
    // root rather than a change of angle, because frightened ears do both go
    // back *and* part, and only one of those can come from the angle.
    final spread = s.earSpread.clamp(-1.0, 1.0);
    final farRootSpread = Offset(
      farEarRoot.dx - spread * r * 0.22,
      farEarRoot.dy + spread.abs() * r * 0.1,
    );
    // Facing the viewer, both ears hang down the sides of the head.
    _drawEar(canvas, farRootSpread, _lerp(-0.35, -0.12, t) + s.earFar * 0.8, r,
        far: true);

    // Skull.
    final skull = Rect.fromCenter(
      center: Offset.zero,
      width: r * 2.1,
      height: r * 1.9,
    );
    _fill.color = coat.fur;
    canvas.drawOval(skull, _fill);
    _stroke
      ..color = coat.outline
      ..strokeWidth = _outlineW;
    canvas.drawOval(skull, _stroke);
    // Cream cheeks / mask.
    _fill.color = coat.cream;
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(_lerp(r * 0.55, 0, t), r * 0.42),
        width: _lerp(r * 1.25, r * 1.55, t),
        height: r * 0.95,
      ),
      _fill,
    );
    // Marks on the face, clipped to the skull.
    if (look.marking == DogMarking.eyePatch ||
        look.marking == DogMarking.blaze ||
        look.marking == DogMarking.mask) {
      canvas.save();
      canvas.clipPath(Path()..addOval(skull));
      if (look.marking == DogMarking.eyePatch) {
        _fill.color = look.markColor;
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(_lerp(r * 0.38, -r * 0.42, t), -r * 0.12),
            width: r * 0.85,
            height: r * 0.78,
          ),
          _fill,
        );
      } else if (look.marking == DogMarking.mask) {
        // A band across both eyes and the bridge of the nose. One shape, not
        // two patches: a mask is continuous, and two circles over the eyes
        // read as a panda instead.
        _fill.color = look.markColor;
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(_lerp(r * 0.05, 0, t), -r * 0.14),
            width: r * 1.7,
            height: r * 0.62,
          ),
          _fill,
        );
      } else {
        _fill.color = coat.cream;
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(_lerp(r * 0.7, 0, t), -r * 0.45),
            width: r * 0.32,
            height: r * 0.9,
          ),
          _fill,
        );
      }
      canvas.restore();
    }

    // Muzzle.
    final muzzleCenter =
        Offset(_lerp(r * 0.95, 0, t), _lerp(r * 0.38, r * 0.45, t));
    final muzzle = Rect.fromCenter(
      center: muzzleCenter,
      width: _lerp(r * 1.15, r * 0.92, t),
      height: _lerp(r * 0.72, r * 0.62, t),
    );
    _fill.color = coat.cream;
    canvas.drawOval(muzzle, _fill);
    // `GR-12`: the muzzle goes grey before anything else does, and it is the
    // single most legible sign of an old dog. Drawn over the cream rather than
    // replacing it, so the shape of the muzzle survives the colour change.
    if (_greyness > 0.01) {
      _fill.color = const Color(0xFFB9B4AE).withValues(alpha: _greyness * 0.75);
      canvas.drawOval(muzzle, _fill);
    }
    _stroke
      ..color = coat.outline
      ..strokeWidth = 1.6;
    canvas.drawArc(muzzle, _lerp(-0.6, 0.15, t), _lerp(2.3, math.pi - 0.3, t),
        false, _stroke);

    // Mouth: open shape + tongue, then the lip line.
    final nose = Offset(
      _lerp(muzzle.right - r * 0.12, 0, t),
      muzzle.top + r * 0.12,
    );
    final mouthTop = nose + Offset(_lerp(-r * 0.1, 0, t), r * 0.2);
    if (s.mouthOpen > 0.03) {
      final open = s.mouthOpen * r * 0.45;
      final mouthRect = Rect.fromCenter(
        center: mouthTop + Offset(_lerp(-r * 0.22, 0, t), open * 0.55),
        width: _lerp(r * 0.55, r * 0.5, t),
        height: open + 2,
      );
      _fill.color = coat.mouth;
      canvas.drawOval(mouthRect, _fill);
    }
    if (s.tongue > 0.03) {
      final hang = s.tongue * r * 0.55;
      final tongue = RRect.fromRectAndCorners(
        Rect.fromLTWH(
          mouthTop.dx - r * 0.15 + _lerp(-r * 0.12, 0, t),
          mouthTop.dy + s.mouthOpen * r * 0.2,
          r * 0.32,
          hang + 3,
        ),
        bottomLeft: Radius.circular(r * 0.16),
        bottomRight: Radius.circular(r * 0.16),
      );
      _fill.color = coat.tongue;
      canvas.drawRRect(tongue, _fill);
      _stroke
        ..color = coat.outline
        ..strokeWidth = 1.2;
      canvas.drawRRect(tongue, _stroke);
    }
    _drawMouthLine(canvas, mouthTop, r, s, t);

    // Nose with a highlight.
    final noseRect =
        Rect.fromCenter(center: nose, width: r * 0.42, height: r * 0.3);
    _fill.color = coat.nose;
    canvas.drawRRect(
      RRect.fromRectAndRadius(noseRect, Radius.circular(r * 0.14)),
      _fill,
    );
    _fill.color = const Color(0xCCFFFFFF);
    canvas.drawOval(
      Rect.fromCenter(
        center: nose + Offset(-r * 0.06, -r * 0.05),
        width: r * 0.14,
        height: r * 0.07,
      ),
      _fill,
    );

    // Eyes.
    final eyeR = r * 0.24 * (1 + s.eyeWide * 0.25);
    final nearEye = Offset(_lerp(r * 0.38, -r * 0.42, t), -r * 0.1);
    final farEye = Offset(_lerp(r * 0.98, r * 0.42, t), -r * 0.12);
    final farScale = _lerp(0.55, 1.0, t);
    _drawEye(canvas, farEye, eyeR * farScale, s, faded: t < 0.3);
    _drawEye(canvas, nearEye, eyeR, s);

    // Brows.
    //
    // The brow is the one part of the face that can be pulled in opposite
    // directions at once, and that asymmetry is what makes a tell read as
    // involuntary. When the true feeling is leaking through, one brow lifts a
    // fraction higher than the other for a few frames - too small to name, big
    // enough that the face stops looking composed.
    _stroke
      ..color = coat.outline.withValues(alpha: 0.75)
      ..strokeWidth = 2.0;
    final tellSkew = s.tell * eyeR * 0.5;
    for (final e in [nearEye, if (t > 0.25) farEye]) {
      final lift = s.brow * eyeR * 0.6;
      final skew = e == nearEye ? tellSkew : -tellSkew * 0.4;
      canvas.drawLine(
        e + Offset(-eyeR * 0.8, -eyeR * 1.45 + lift * 0.4 - skew),
        e + Offset(eyeR * 0.6, -eyeR * 1.55 - lift),
        _stroke,
      );
    }

    // Blush.
    if (s.blush > 0.05) {
      _fill.color = coat.blush.withValues(alpha: 0.45 * s.blush);
      canvas.drawOval(
        Rect.fromCenter(
          center: nearEye + Offset(-r * 0.05, eyeR * 1.7),
          width: r * 0.45,
          height: r * 0.22,
        ),
        _fill,
      );
      if (t > 0.3) {
        canvas.drawOval(
          Rect.fromCenter(
            center: farEye + Offset(r * 0.05, eyeR * 1.7),
            width: r * 0.45,
            height: r * 0.22,
          ),
          _fill,
        );
      }
    }

    // Near ear hangs over the side of the head.
    final nearEarRoot = Offset(_lerp(-r * 0.35, -r * 0.78, t), -r * 0.6);
    _drawEar(canvas, nearEarRoot, _lerp(0.25, 0.12, t) + s.earNear * 0.8, r,
        far: false);

    _drawGlasses(canvas, nearEye, farEye, eyeR, t);
    _drawHat(canvas, r, t);

    canvas.restore();
  }

  void _drawGlasses(
      Canvas canvas, Offset near, Offset far, double eyeR, double t) {
    final g = look.outfit.glasses;
    if (g == DogGlasses.none) return;
    final lens = eyeR * 1.35;
    final dark = g == DogGlasses.sunglasses;
    _stroke
      ..color = dark ? const Color(0xFF111111) : const Color(0xFF3A2A20)
      ..strokeWidth = 2.0;
    _fill.color = dark ? const Color(0xE6151515) : const Color(0x33BFE6FF);
    final farLens = lens * _lerp(0.55, 1.0, t);
    for (final (c, rr) in [(far, farLens), (near, lens)]) {
      if (dark) {
        canvas.drawRRect(
            RRect.fromRectAndRadius(
                Rect.fromCenter(center: c, width: rr * 2.1, height: rr * 1.5),
                Radius.circular(rr * 0.6)),
            _fill);
      } else {
        canvas.drawCircle(c, rr, _fill);
        canvas.drawCircle(c, rr, _stroke);
      }
    }
    canvas.drawLine(
        near + Offset(lens * 0.9, 0), far - Offset(farLens * 0.9, 0), _stroke);
    if (dark) {
      _fill.color = const Color(0x66FFFFFF);
      canvas.drawOval(
          Rect.fromCenter(
              center: near + Offset(-lens * 0.35, -lens * 0.3),
              width: lens * 0.6,
              height: lens * 0.25),
          _fill);
    }
  }

  void _drawHat(Canvas canvas, double r, double t) {
    final hat = look.outfit.hat;
    if (hat == DogHat.none) return;
    canvas.save();
    // Sits on the crown of the skull, tipped a little toward the face.
    canvas.translate(_lerp(r * 0.15, 0, t), -r * 0.82);
    canvas.rotate(_lerp(0.18, 0.0, t));
    _stroke
      ..color = coat.outline
      ..strokeWidth = 1.6;
    switch (hat) {
      case DogHat.party:
        final cone = Path()
          ..moveTo(-r * 0.55, 0)
          ..lineTo(r * 0.55, 0)
          ..lineTo(r * 0.05, -r * 1.35)
          ..close();
        _fill.color = const Color(0xFFB36BFF);
        canvas.drawPath(cone, _fill);
        canvas.save();
        canvas.clipPath(cone);
        _fill.color = const Color(0xFFFFC94A);
        for (var i = 0; i < 3; i++) {
          canvas.drawRect(
              Rect.fromLTWH(-r, -r * (0.3 + i * 0.4), r * 2, r * 0.13), _fill);
        }
        canvas.restore();
        canvas.drawPath(cone, _stroke);
        _fill.color = const Color(0xFFFF6B8A);
        canvas.drawCircle(Offset(r * 0.05, -r * 1.38), r * 0.16, _fill);
      case DogHat.crown:
        final crown = Path()
          ..moveTo(-r * 0.6, 0)
          ..lineTo(-r * 0.6, -r * 0.55)
          ..lineTo(-r * 0.3, -r * 0.3)
          ..lineTo(0, -r * 0.7)
          ..lineTo(r * 0.3, -r * 0.3)
          ..lineTo(r * 0.6, -r * 0.55)
          ..lineTo(r * 0.6, 0)
          ..close();
        _fill.color = const Color(0xFFFFC94A);
        canvas.drawPath(crown, _fill);
        canvas.drawPath(crown, _stroke);
        _fill.color = const Color(0xFFE5484D);
        canvas.drawCircle(Offset(0, -r * 0.2), r * 0.1, _fill);
        _fill.color = const Color(0xFF3E8BFF);
        canvas.drawCircle(Offset(-r * 0.38, -r * 0.15), r * 0.07, _fill);
        canvas.drawCircle(Offset(r * 0.38, -r * 0.15), r * 0.07, _fill);
      case DogHat.beanie:
        final dome = Rect.fromCenter(
            center: Offset(0, -r * 0.05), width: r * 1.5, height: r * 1.1);
        _fill.color = const Color(0xFFE5484D);
        canvas.drawArc(dome, math.pi, math.pi, true, _fill);
        canvas.drawArc(dome, math.pi, math.pi, true, _stroke);
        final band = RRect.fromRectAndRadius(
            Rect.fromCenter(
                center: Offset(0, -r * 0.02), width: r * 1.6, height: r * 0.32),
            Radius.circular(r * 0.12));
        _fill.color = const Color(0xFFF7F3EE);
        canvas.drawRRect(band, _fill);
        canvas.drawRRect(band, _stroke);
        canvas.drawCircle(Offset(0, -r * 0.65), r * 0.2, _fill);
        canvas.drawCircle(Offset(0, -r * 0.65), r * 0.2, _stroke);
      case DogHat.cap:
        final dome = Rect.fromCenter(
            center: Offset.zero, width: r * 1.45, height: r * 1.0);
        _fill.color = const Color(0xFF3E8BFF);
        canvas.drawArc(dome, math.pi, math.pi, true, _fill);
        canvas.drawArc(dome, math.pi, math.pi, true, _stroke);
        // The visor points where the dog looks.
        final visor = Path()
          ..moveTo(_lerp(r * 0.2, -r * 0.5, t), 0)
          ..quadraticBezierTo(_lerp(r * 1.1, 0, t), _lerp(r * 0.05, r * 0.2, t),
              _lerp(r * 1.2, r * 0.5, t), 0)
          ..close();
        _fill.color = const Color(0xFF2B6BD6);
        canvas.drawPath(visor, _fill);
        canvas.drawPath(visor, _stroke);
      case DogHat.flower:
        for (var i = 0; i < 5; i++) {
          final a = i * math.pi * 2 / 5;
          _fill.color = const Color(0xFFFF8FC7);
          canvas.drawCircle(
              Offset(math.cos(a) * r * 0.22, -r * 0.1 + math.sin(a) * r * 0.22),
              r * 0.16,
              _fill);
        }
        _fill.color = const Color(0xFFFFC94A);
        canvas.drawCircle(Offset(0, -r * 0.1), r * 0.13, _fill);
      case DogHat.none:
        break;
    }
    canvas.restore();
  }

  void _drawMouthLine(
      Canvas canvas, Offset top, double r, DogSkeleton s, double t) {
    _stroke
      ..color = coat.outline
      ..strokeWidth = 1.7;
    final smile = s.mouthCurve;
    // Profile: a short drop from the nose, then a smile line back along the
    // muzzle. Front: the "ω" every cartoon puppy has.
    if (t < 0.95) {
      _stroke.color = coat.outline.withValues(alpha: 1 - t);
      final p = Path()
        ..moveTo(top.dx, top.dy - r * 0.08)
        ..lineTo(top.dx, top.dy + r * 0.05)
        ..quadraticBezierTo(
          top.dx - r * 0.25,
          top.dy + r * 0.12 + smile * r * 0.12,
          top.dx - r * 0.5,
          top.dy - smile * r * 0.06,
        );
      canvas.drawPath(p, _stroke);
    }
    if (t > 0.05) {
      _stroke.color = coat.outline.withValues(alpha: t);
      final w = r * 0.22;
      final p = Path()
        ..moveTo(top.dx, top.dy - r * 0.08)
        ..lineTo(top.dx, top.dy + r * 0.02)
        ..moveTo(top.dx - w, top.dy - smile * r * 0.04)
        ..quadraticBezierTo(top.dx - w / 2,
            top.dy + r * 0.14 + smile * r * 0.06, top.dx, top.dy + r * 0.02)
        ..quadraticBezierTo(
            top.dx + w / 2,
            top.dy + r * 0.14 + smile * r * 0.06,
            top.dx + w,
            top.dy - smile * r * 0.04);
      canvas.drawPath(p, _stroke);
    }
  }

  void _drawEye(Canvas canvas, Offset c, double r, DogSkeleton s,
      {bool faded = false}) {
    final open = s.eyeOpen;
    _stroke
      ..color = coat.eye
      ..strokeWidth = r * 0.42;
    if (s.happyEyes > 0.5 && open > 0.1) {
      // ^ ^ : the happiest face a dog can make.
      final p = Path()
        ..moveTo(c.dx - r * 0.9, c.dy + r * 0.25)
        ..quadraticBezierTo(
            c.dx, c.dy - r * 0.9, c.dx + r * 0.9, c.dy + r * 0.25);
      canvas.drawPath(p, _stroke);
      return;
    }
    if (open < 0.12) {
      // Closed: a gentle downward lid line.
      final p = Path()
        ..moveTo(c.dx - r * 0.9, c.dy)
        ..quadraticBezierTo(c.dx, c.dy + r * 0.6, c.dx + r * 0.9, c.dy);
      canvas.drawPath(p, _stroke);
      return;
    }
    final h = r * (0.25 + 0.75 * open);
    // `GR-08`: the eye sits in a socket, not on a flat face. A soft ring of the
    // coat's own shade colour, slightly larger than the eye and drawn before it,
    // is what separates the eye from the fur around it. Without it a pale dog's
    // eye disappears into a pale face, and every species reads as a mask.
    _fill.color = coat.furShade.withValues(alpha: 0.55);
    canvas.drawOval(
      Rect.fromCenter(center: c, width: r * 2.5, height: h * 2.6 + r * 0.7),
      _fill,
    );
    final eye = Rect.fromCenter(center: c, width: r * 1.8, height: h * 2);
    _fill.color = faded ? coat.eye.withValues(alpha: 0.85) : coat.eye;
    canvas.drawOval(eye, _fill);
    final pupil = c + Offset(s.gazeX * r * 0.25, s.gazeY * r * 0.2);
    _fill.color = coat.iris;
    canvas.drawOval(
      Rect.fromCenter(center: pupil, width: r * 1.2, height: h * 1.3),
      _fill,
    );
    // The pupil is not a fixed dot. Narrow in bright light and concentration,
    // wide when the animal is excited or frightened - which are the same
    // widening for the same reason: the body is preparing to act on whatever
    // it is looking at. Where the two diverge is the *body*, and that is drawn
    // elsewhere. Here it is only the aperture.
    final pupilScale = 0.8 + s.pupil.clamp(-1.0, 1.0) * 0.55;
    _fill.color = coat.eye;
    canvas.drawOval(
      Rect.fromCenter(
        center: pupil,
        width: r * 0.8 * pupilScale,
        height: h * 0.9 * pupilScale,
      ),
      _fill,
    );
    // Two catchlights: the single detail that makes eyes look alive.
    _fill.color = const Color(0xFFFFFFFF);
    canvas.drawCircle(pupil + Offset(-r * 0.32, -h * 0.38), r * 0.3, _fill);
    _fill.color = const Color(0xB3FFFFFF);
    canvas.drawCircle(pupil + Offset(r * 0.3, h * 0.32), r * 0.14, _fill);
    // `GR-18`: the tapetum. Green in a cat, red in a rabbit, and only when the
    // pupil is wide - a tapetum behind a slit pupil reflects a slit, and the
    // bright-disc-in-a-headlight look only happens in the dark.
    if (night && s.pupil > 0.05) {
      _fill.color = tapetumColor(look.kind)
          .withValues(alpha: 0.55 * s.pupil.clamp(0.0, 1.0));
      canvas.drawOval(
        Rect.fromCenter(
          center: pupil,
          width: r * 1.05 * pupilScale,
          height: h * 1.1 * pupilScale,
        ),
        _fill,
      );
    }
  }

  void _drawProp(Canvas canvas, DogSkeleton s, {required bool behind}) {
    switch (s.prop) {
      case DogProp.box:
        _drawBox(canvas, s, behind: behind);
        return;
      case DogProp.circle:
        _drawCircleMark(canvas, s, behind: behind);
        return;
      case DogProp.none:
        return;
      case DogProp.foodBowl:
      case DogProp.waterBowl:
      case DogProp.ball:
        break;
      case DogProp.toy:
        _drawToy(canvas, s, behind: behind);
        return;
    }
    final x = s.headCenter.dx + 24;
    final bowl = Rect.fromCenter(center: Offset(x, -7), width: 40, height: 15);
    if (behind) {
      // Food or water surface.
      _fill.color = s.prop == DogProp.waterBowl
          ? const Color(0xFF7FC8F8)
          : const Color(0xFFA8642E);
      canvas.drawOval(
        Rect.fromCenter(center: Offset(x, -13), width: 34, height: 7),
        _fill,
      );
      if (s.prop == DogProp.foodBowl) {
        _fill.color = const Color(0xFF8A4F22);
        for (var i = 0; i < 5; i++) {
          canvas.drawCircle(
              Offset(x - 10 + i * 5.0, -14 + (i % 2) * 1.5), 2.4, _fill);
        }
      }
      return;
    }
    final front = Path()
      ..moveTo(bowl.left, bowl.top)
      ..lineTo(bowl.right, bowl.top)
      ..lineTo(bowl.right - 4, bowl.bottom)
      ..lineTo(bowl.left + 4, bowl.bottom)
      ..close();
    _fill.color = s.prop == DogProp.waterBowl
        ? const Color(0xFF4F8FD9)
        : const Color(0xFFE5484D);
    canvas.drawPath(front, _fill);
    _stroke
      ..color = coat.outline
      ..strokeWidth = 1.6;
    canvas.drawPath(front, _stroke);
  }

  /// A cardboard box the cat has decided is furniture.
  ///
  /// Drawn in two passes like the bowls: the inside and back wall before the
  /// pet, the near flaps after it, so the animal reads as being *inside* the
  /// box rather than standing in front of a picture of one.
  void _drawBox(Canvas canvas, DogSkeleton s, {required bool behind}) {
    final cx = s.hip.dx + 8;
    const w = 96.0;
    const h = 46.0;
    final top = -h;
    if (behind) {
      // The inside back wall and floor: darker than the outside, which is what
      // makes the near flaps read as nearer.
      final inner = Rect.fromLTWH(cx - w / 2 + 4, top + 6, w - 8, h - 10);
      _fill.color = const Color(0xFF9A6B3F);
      canvas.drawRect(inner, _fill);
      _fill.color = const Color(0x33803F1C);
      canvas.drawRect(
          Rect.fromLTWH(inner.left, inner.top, inner.width, 10), _fill);
      return;
    }
    // Outside walls.
    final outer = Rect.fromLTWH(cx - w / 2, top, w, h);
    _fill.color = const Color(0xFFC08A55);
    canvas.drawRect(outer, _fill);
    _stroke
      ..color = coat.outline
      ..strokeWidth = 1.8;
    canvas.drawRect(outer, _stroke);
    // Near flaps, splayed outward.
    for (final dir in [-1.0, 1.0]) {
      final flap = Path()
        ..moveTo(cx + dir * (w / 2), top)
        ..lineTo(cx + dir * (w / 2 + 14), top - 12)
        ..lineTo(cx + dir * (w / 2 - 22), top - 6)
        ..close();
      _fill.color = const Color(0xFFD3A06B);
      canvas.drawPath(flap, _fill);
      canvas.drawPath(flap, _stroke);
    }
  }

  /// A toy held in the mouth: a stubby bone, drawn at the muzzle so it moves
  /// with the head instead of hovering beside it.
  ///
  /// In the mouth is the point. A toy drawn on the floor next to the dog would
  /// be a prop; a toy drawn *between the jaws* is the behaviour.
  void _drawToy(Canvas canvas, DogSkeleton s, {required bool behind}) {
    if (behind) return;
    final r = DogProportions.headBaseRadius * s.headScale;
    final mouth = s.headCenter + Offset(r * 0.72, r * 0.5);
    canvas.save();
    canvas.translate(mouth.dx, mouth.dy);
    canvas.rotate(-0.35);
    // Two knuckles and a shaft: a bone, which is the one object everyone
    // recognises as a dog's.
    _fill.color = const Color(0xFFF2E3C8);
    final bone = Rect.fromCenter(center: Offset.zero, width: 26, height: 7);
    canvas.drawRRect(
      RRect.fromRectAndRadius(bone, const Radius.circular(3)),
      _fill,
    );
    for (final dir in [-1.0, 1.0]) {
      canvas.drawCircle(Offset(dir * 12, -2.5), 4.2, _fill);
      canvas.drawCircle(Offset(dir * 12, 2.5), 4.2, _fill);
    }
    _stroke
      ..color = coat.outline
      ..strokeWidth = 1.4;
    canvas.drawRRect(
      RRect.fromRectAndRadius(bone, const Radius.circular(3)),
      _stroke,
    );
    canvas.restore();
  }

  /// A circle chalked on the floor.
  ///
  /// Cats sit in circles: not for any reason anyone has been able to explain,
  /// but reliably enough to be a joke with a Wikipedia page. Drawn flat, wide
  /// and low so it lies on the ground plane instead of hovering.
  void _drawCircleMark(Canvas canvas, DogSkeleton s, {required bool behind}) {
    if (behind) return;
    final centre = Offset(s.hip.dx + 6, -5);
    _stroke
      ..color = const Color(0x99FFE7A8)
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke;
    canvas.drawOval(
      Rect.fromCenter(center: centre, width: 116, height: 34),
      _stroke,
    );
    _stroke.style = PaintingStyle.stroke;
  }

  void _drawParticles(Canvas canvas, DogSkeleton s) {
    for (final p in particles) {
      final a = p.fade;
      switch (p.kind) {
        case ParticleKind.heart:
          _fill.color = const Color(0xFFFF6B8B).withValues(alpha: a);
          canvas.drawPath(_heart(p.position, p.size * (0.6 + 0.4 * a)), _fill);
        case ParticleKind.sparkle:
          _fill.color = const Color(0xFFFFD45E).withValues(alpha: a);
          canvas.drawPath(_star(p.position, p.size, p.spin * (1 - a)), _fill);
        case ParticleKind.droplet:
          _fill.color = const Color(0xFF8FD3FF).withValues(alpha: a * 0.9);
          canvas.drawOval(
            Rect.fromCenter(
                center: p.position, width: p.size, height: p.size * 1.4),
            _fill,
          );
        case ParticleKind.crumb:
          _fill.color = const Color(0xFF9A5A26).withValues(alpha: a);
          canvas.drawCircle(p.position, p.size, _fill);
        case ParticleKind.zzz:
          _stroke
            ..color = const Color(0xFF9DB4FF).withValues(alpha: a)
            ..strokeWidth = 2;
          canvas.drawPath(_z(p.position, p.size * (1.4 - a * 0.4)), _stroke);
        case ParticleKind.dust:
          // Earthy and dull: soil, not glitter.
          _fill.color = const Color(0xFF7A5A3C).withValues(alpha: a * 0.85);
          canvas.drawCircle(p.position, p.size, _fill);
        case ParticleKind.drool:
          // Slightly translucent, and it stretches as it falls.
          _fill.color = const Color(0xFFD8E8F0).withValues(alpha: a * 0.75);
          canvas.drawOval(
            Rect.fromCenter(
              center: p.position,
              width: p.size,
              height: p.size * (1.6 + (1 - a) * 1.4),
            ),
            _fill,
          );
      }
    }
  }

  static Path _heart(Offset c, double size) {
    final w = size;
    return Path()
      ..moveTo(c.dx, c.dy + w * 0.35)
      ..cubicTo(c.dx - w * 1.1, c.dy - w * 0.35, c.dx - w * 0.45,
          c.dy - w * 1.05, c.dx, c.dy - w * 0.45)
      ..cubicTo(c.dx + w * 0.45, c.dy - w * 1.05, c.dx + w * 1.1,
          c.dy - w * 0.35, c.dx, c.dy + w * 0.35)
      ..close();
  }

  static Path _star(Offset c, double r, double rot) {
    final path = Path();
    for (var i = 0; i < 8; i++) {
      final rr = i.isEven ? r : r * 0.38;
      final a = rot + i * math.pi / 4;
      final p = c + Offset(math.cos(a) * rr, math.sin(a) * rr);
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    return path..close();
  }

  static Path _z(Offset c, double s) => Path()
    ..moveTo(c.dx - s / 2, c.dy - s / 2)
    ..lineTo(c.dx + s / 2, c.dy - s / 2)
    ..lineTo(c.dx - s / 2, c.dy + s / 2)
    ..lineTo(c.dx + s / 2, c.dy + s / 2);

  @override
  bool shouldRepaint(DogPainter oldDelegate) => true;
}
