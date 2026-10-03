import 'package:flutter/widgets.dart';

import '../../core/models/behavior_type.dart';
import 'flat_dog_gait.dart';
import 'flat_dog_motion.dart';
import 'flat_dog_painter.dart';
import 'flat_pet_layout.dart';
import 'pet_hit_region.dart';
import 'pet_touch_response.dart';

/// The pet's own stage: it draws the flat dog, answers touches that land on
/// the dog, and refuses every touch that does not.
///
/// The screen hands over live readings rather than values, because the pet
/// roams and breathes at frame rate while the surrounding widget tree is
/// rebuilt only occasionally. Keeping the reading here is what lets a test
/// drive the stage without a running behaviour engine.
class FlatDogStage extends StatelessWidget {
  const FlatDogStage({
    super.key,
    required this.motion,
    required this.touch,
    required this.animation,
    required this.behavior,
    required this.velocityX,
    required this.world,
    required this.hitRegion,
    this.scale = FlatPetLayout.defaultScale,
    this.travelPxPerSecond,
    this.onCursor,
  });

  final DogMotion motion;
  final PetTouchResponse touch;

  /// Ticked once per frame by the owning screen.
  final Listenable animation;

  /// What the behaviour engine says the dog is doing, right now.
  final BehaviorType Function() behavior;

  /// How fast the dog is travelling along the ground, which decides which way
  /// it faces.
  final double Function() velocityX;

  /// Where the dog stands, in normalised world coordinates.
  final Offset Function() world;

  /// How fast the dog crosses the ground in viewport pixels per second. This
  /// is what times the stride: the paw has to finish its sweep as the body
  /// arrives over it, or the dog skates. Null for a caller that does not
  /// track travel, which keeps the gait clock's own rhythm.
  ///
  /// Measured in pixels because that is the unit the leg is drawn in; the
  /// stamp already moves its pet in points, while the home screen's engine
  /// counts a fixed 350-point world.
  final double Function(double viewportWidth)? travelPxPerSecond;

  /// The box the dog is allowed to claim. The stage keeps it current; outside
  /// it the screen behaves as if the pet were not there.
  final ValueNotifier<Rect> hitRegion;

  final double scale;

  /// Where the hand last was, in viewport coordinates, so the behaviour
  /// engine can be asked to follow it.
  final ValueChanged<Offset>? onCursor;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final viewport = Size(constraints.maxWidth, constraints.maxHeight);
        return PetHitRegion(
          region: hitRegion,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onPanStart: (details) {
              onCursor?.call(details.localPosition);
              touch.beginTouch(_local(viewport, details.localPosition));
            },
            onPanUpdate: (details) {
              onCursor?.call(details.localPosition);
              touch.updateTouch(
                _local(viewport, details.localPosition),
                1 / 60,
              );
            },
            onPanEnd: (_) => touch.endTouch(),
            onTapDown: (details) {
              onCursor?.call(details.localPosition);
              final local = _local(viewport, details.localPosition);
              touch.hover(local);
              touch.beginTouch(local);
            },
            onTapUp: (_) => touch.endTouch(),
            onTapCancel: touch.endTouch,
            child: AnimatedBuilder(
              animation: animation,
              builder: (context, _) {
                // The pet moves without the screen rebuilding, so the layout
                // is re-derived every frame and the hit box follows it.
                final layout = _layoutFor(viewport);
                hitRegion.value = layout.bodyRect;

                motion.step(
                  1 / 60,
                  behavior: behavior(),
                  velocityX: velocityX(),
                  strideHz: gaitFrequencyHz(
                    travelPxPerSecond?.call(viewport.width) ?? 0.0,
                    scale: layout.bodyWidth / FlatPetLayout.designWidth,
                  ),
                );
                touch.step(1 / 60);

                return RepaintBoundary(
                  // The pet is the only thing moving at frame rate here. Left
                  // in the same layer as the cards above it, every one of its
                  // sixty frames blended them again for no reason.
                  child: CustomPaint(
                    painter: _FlatPetLayer(
                      pose: motion.pose,
                      particles: touch.particles,
                      layout: layout,
                    ),
                    child: const SizedBox.expand(),
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }

  Offset _local(Size viewport, Offset position) =>
      touch.viewportToLocal(position, _layoutFor(viewport));

  FlatPetLayout _layoutFor(Size viewport) => FlatPetLayout(
        viewport: viewport,
        world: world(),
        scale: scale,
      );
}

/// Draws the flat dog and any live reaction particles in one pass.
class _FlatPetLayer extends CustomPainter {
  const _FlatPetLayer({
    required this.pose,
    required this.particles,
    required this.layout,
  });

  final DogPose pose;
  final List<PetParticle> particles;
  final FlatPetLayout layout;

  @override
  void paint(Canvas canvas, Size size) {
    FlatDogPainter(pose: pose, layout: layout).paint(canvas, size);

    for (final particle in particles) {
      // The particle lives in the pet's own space; the layout is what puts it
      // back on the screen, at the pet's current feet.
      final alpha = particle.life.clamp(0.0, 1.0);
      canvas.drawCircle(
        layout.localToViewport(particle.origin),
        particle.size * (0.4 + 0.6 * alpha),
        Paint()..color = particle.color.withValues(alpha: alpha * 0.9),
      );
    }
  }

  @override
  bool shouldRepaint(_FlatPetLayer oldDelegate) => true;
}
