import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'flat_dog_gait.dart';
import 'flat_dog_motion.dart';
import 'flat_pet_layout.dart';
import 'flat_pet_parts.dart';
import 'springs.dart';

/// Draws the flat 2D dog from a [DogPose].
///
/// This painter is deliberately dumb: it consumes numbers and never computes
/// animation. Every decision about *what* a number should be lives in
/// [DogMotion], which is why adding a behaviour never requires touching this
/// file.
class FlatDogPainter extends CustomPainter {
  const FlatDogPainter({required this.pose, this.layout});

  final DogPose pose;

  /// Where the dog stands and how big it is. Null keeps the old behaviour:
  /// one centred dog filling the canvas.
  final FlatPetLayout? layout;

  static const PetPalette _palette = PetPalette.dog;
  static const double _designWidth = FlatPetLayout.designWidth;
  static const double _designHeight = FlatPetLayout.designHeight;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    // Work in a fixed design space; the layout decides where that space is
    // planted in the viewport and how small it is drawn.
    const center = Offset(_designWidth / 2, _designHeight / 2);
    final groundY = _designHeight - 26;

    canvas.save();
    if (layout != null) {
      final petLayout = layout!;
      final petScale = petLayout.bodyWidth / _designWidth;
      canvas.translate(petLayout.feet.dx, petLayout.feet.dy);
      canvas.scale(petScale * pose.facing, petScale);
      // The feet anchor sits at the design centre horizontally and near the
      // bottom vertically; aligning it to the pen keeps the translate calls
      // inside the drawing code untouched.
      canvas.translate(-center.dx, -groundY);
    } else {
      final scale = math.min(
        size.width / _designWidth,
        size.height / _designHeight,
      );
      canvas.translate(size.width / 2, size.height / 2);
      canvas.scale(scale * pose.facing, scale);
      canvas.translate(-_designWidth / 2, -_designHeight / 2);
    }

    _drawGroundContact(canvas, center, pose, groundY);

    canvas.save();
    canvas.translate(center.dx, groundY);
    canvas.translate(pose.bodyX, pose.bodyY);
    _drawDogBody(canvas, pose);
    canvas.restore();

    canvas.restore();
  }

  void _drawGroundContact(
    Canvas canvas,
    Offset center,
    DogPose pose,
    double groundY,
  ) {
    // A pet that crouches or hides should shrink its shadow, which is a cheap
    // but very effective grounding cue.
    final contactWidth =
        150 * (1 - pose.bodyDrop * 0.45) * (1 - pose.sitUp * 0.15);
    drawContactShadow(canvas, Offset(center.dx, groundY + 8), contactWidth);
  }

  void _drawDogBody(Canvas canvas, DogPose pose) {
    // Everything below is expressed relative to the ground contact point, so
    // a pose change only shifts what it is supposed to shift.
    final breathe = pose.breath;
    final bodyLift = -pose.sitUp * 26 - pose.bodyDrop * 30;
    final squash = deform(pose.squash + pose.breath.abs() * 0.012);

    canvas.save();
    canvas.translate(0, bodyLift);
    canvas.scale(squash.scaleX, squash.scaleY);
    canvas.rotate(pose.bodyLean * 0.12);

    const bodyCenter = Offset(0, -58.0);
    final bodyWidth = 132 + breathe * 2.4;
    final bodyHeight = 78 + breathe * 3.0;

    // --- Tail (behind the body) -------------------------------------------
    drawTail(
      canvas,
      root: Offset(-bodyWidth * 0.46, bodyCenter.dy - 6),
      // The tail hangs down and to the back; positive angle lifts it.
      angle: math.pi * 0.5 - pose.tailAngle,
      // The painter's angle grows clockwise, the pose's lifts, so the bend
      // channels arrive negated.
      midBend: -pose.tailMid,
      tipBend: -pose.tailTip,
      length: 74,
      thickness: 17,
      palette: _palette,
    );

    // --- Far legs ----------------------------------------------------------
    const legLength = legLengthPx;
    final stride = pose.stride;
    final legSwing = pose.legLift * legSwingPerLift;
    final hindSwing = -legSwing * stride;
    final foreSwing = legSwing * stride;

    drawLimb(
      canvas,
      hip: Offset(-bodyWidth * 0.28, bodyCenter.dy + bodyHeight * 0.24),
      length: legLength,
      angle: hindSwing,
      width: 21,
      palette: _palette,
    );
    drawLimb(
      canvas,
      hip: Offset(bodyWidth * 0.26, bodyCenter.dy + bodyHeight * 0.24),
      length: legLength,
      angle: foreSwing,
      width: 21,
      palette: _palette,
    );

    // --- Body --------------------------------------------------------------
    final bodyRect = Rect.fromCenter(
      center: bodyCenter,
      width: bodyWidth,
      height: bodyHeight,
    );
    final bodyPath = Path()
      ..addRRect(
        RRect.fromRectAndRadius(bodyRect, Radius.circular(bodyHeight * 0.5)),
      );
    canvas.drawPath(bodyPath, bodyPaint(_palette));

    // Chest highlight: the light source is above and slightly in front.
    canvas.drawOval(
      Rect.fromCenter(
        center: bodyCenter + Offset(bodyWidth * 0.06, -bodyHeight * 0.16),
        width: bodyWidth * 0.5,
        height: bodyHeight * 0.55,
      ),
      overlay(const Color(0xFFFFFFFF), 0.10),
    );
    // Belly shading.
    canvas.drawOval(
      Rect.fromCenter(
        center: bodyCenter + Offset(0, bodyHeight * 0.34),
        width: bodyWidth * 0.86,
        height: bodyHeight * 0.5,
      ),
      overlay(const Color(0xFF000000), 0.07),
    );
    drawRim(canvas, shape: bodyPath, bounds: bodyRect, palette: _palette);

    // --- Near legs (in front of the body) ---------------------------------
    final sitBlend = pose.sitUp.clamp(0.0, 1.0);
    final scratch = pose.scratch.clamp(0.0, 1.0);
    final stretch = pose.stretch.clamp(0.0, 1.0);
    // Scratching is the hind leg answering the ear: it comes up under the head
    // and kicks. pose.scratch already pulses, so this reads as several quick
    // strokes rather than one slow wave of a leg.
    drawLimb(
      canvas,
      hip: Offset(-bodyWidth * 0.16, bodyCenter.dy + bodyHeight * 0.3),
      length: legLength * (1 - sitBlend * 0.55 - scratch * 0.25),
      angle: -hindSwing * 0.35 - sitBlend * 1.15 - scratch * 1.9,
      width: 23,
      palette: _palette,
    );
    // Stretching sends the front legs forward and keeps the paws on the ground
    // while the chest drops, which is why bodyDrop rises with the same channel.
    drawLimb(
      canvas,
      hip: Offset(
        bodyWidth * (0.34 + stretch * 0.3),
        bodyCenter.dy + bodyHeight * (0.26 - stretch * 0.1),
      ),
      length: legLength * (1 - sitBlend * 0.75 + stretch * 0.3),
      angle: foreSwing * 0.35 - sitBlend * 1.32 - stretch * 0.75,
      width: 23,
      palette: _palette,
    );

    // --- Head --------------------------------------------------------------
    _drawHead(canvas, pose, bodyCenter, bodyWidth, bodyHeight, breathe);

    canvas.restore();
  }

  void _drawHead(
    Canvas canvas,
    DogPose pose,
    Offset bodyCenter,
    double bodyWidth,
    double bodyHeight,
    double breathe,
  ) {
    final sitBlend = pose.sitUp.clamp(0.0, 1.0);
    final headSize = 52.0 - sitBlend * 6;
    // The reaction channel is what a hand on the head does to it: positive is a
    // pat, so the head draws back and down off the neck and the ears pin
    // against the skull; negative is a pull, so it leans into the hand and the
    // ears come up. It is the loudest thing the dog can say about being touched
    // without changing its mind, which is why it must not sit unread.
    final flinch = pose.reaction.clamp(-1.0, 1.0);

    // The head sits forward and high, and turns toward whatever the dog is
    // following.
    final headCenter = Offset(
      bodyWidth * 0.34 + pose.headTurn * 26 - flinch * 9,
      bodyCenter.dy -
          bodyHeight * 0.52 -
          headSize * 0.28 +
          pose.headTilt * 16 +
          flinch.abs() * 3,
    );

    canvas.save();
    canvas.translate(headCenter.dx, headCenter.dy);
    canvas.rotate(pose.headTilt * 0.16 - flinch * 0.12);

    // --- Ears (behind the skull) ------------------------------------------
    final earLength = 54;
    // Ears are the loosest thing on the dog, so they are the last to follow a
    // shake and the first to fly when one ends.
    final shakeLag = pose.shake.clamp(0.0, 1.0) * 0.45;
    drawEar(
      canvas,
      base: Offset(-headSize * 0.42, -headSize * 0.18),
      angle: -0.34,
      droop: pose.earLeftDroop + shakeLag + flinch * 0.3,
      length: earLength * (1 - sitBlend * 0.1),
      palette: _palette,
    );
    drawEar(
      canvas,
      base: Offset(-headSize * 0.02, -headSize * 0.34),
      angle: 0.16,
      droop: pose.earRightDroop + shakeLag + flinch * 0.24,
      length: earLength * 0.92,
      palette: _palette,
    );

    // --- Skull -------------------------------------------------------------
    final headRect = Rect.fromCenter(
      center: Offset.zero,
      width: headSize * 1.16,
      height: headSize * 1.08,
    );
    final headPath = Path()..addOval(headRect);
    canvas.drawPath(headPath, bodyPaint(_palette));
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(headSize * 0.1, -headSize * 0.2),
        width: headSize * 0.66,
        height: headSize * 0.6,
      ),
      overlay(const Color(0xFFFFFFFF), 0.09),
    );
    drawRim(
      canvas,
      shape: headPath,
      bounds: headRect.deflate(-2),
      palette: _palette,
    );

    // --- Muzzle ------------------------------------------------------------
    final muzzleWidth = headSize * 0.78;
    drawMuzzle(
      canvas,
      center: Offset(headSize * 0.26, headSize * 0.22),
      width: muzzleWidth,
      height: muzzleWidth * 0.72,
      palette: _palette,
      curve: pose.mouthCurve,
      open: pose.mouthOpen,
    );

    // --- Eyes --------------------------------------------------------------
    final eyeY = -headSize * 0.1;
    final eyeDX = headSize * 0.3;
    final eyeRadius =
        eyeRadiusFor(base: headSize * 0.17, wide: pose.eyeWide);
    final gaze = Offset(pose.gazeX, pose.gazeY);
    drawEye(
      canvas,
      center: Offset(-eyeDX * 0.42, eyeY),
      radius: eyeRadius,
      openness: pose.eyeOpenness,
      gaze: gaze,
      looking: true,
    );
    drawEye(
      canvas,
      center: Offset(eyeDX * 0.72, eyeY),
      radius: eyeRadius,
      openness: pose.eyeOpenness,
      gaze: gaze,
      looking: true,
    );

    // Brows carry the feeling when the muzzle is only a few pixels wide, so
    // they move with the expression value and not with the ears.
    final browBase = eyeY - eyeRadius * 1.6;
    final browShift = browOffsets(brow: pose.brow, radius: eyeRadius);
    final brow = Paint()
      ..color = _palette.shade.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(-eyeDX * 0.75, browBase + browShift.outer),
      Offset(-eyeDX * 0.1, browBase + browShift.inner),
      brow,
    );
    canvas.drawLine(
      Offset(eyeDX * 0.4, browBase + browShift.inner),
      Offset(eyeDX * 1.02, browBase + browShift.outer),
      brow,
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(FlatDogPainter oldDelegate) =>
      oldDelegate.pose != pose || oldDelegate.layout != layout;
}
