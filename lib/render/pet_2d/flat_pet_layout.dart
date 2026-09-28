import 'dart:math' as math;
import 'dart:ui';

/// Where the flat pet lives inside a viewport: how big it is, where its feet
/// stand, and which touches count as touching the animal.
///
/// Pure geometry, no drawing and no animation. The painter, the gesture layer
/// and the hit region all answer to this one description, so "the pet is
/// small and over there" can never drift between them.
class FlatPetLayout {
  const FlatPetLayout({
    required this.viewport,
    required this.world,
    this.scale = defaultScale,
  });

  /// The dog is drawn from a fixed design space; this factor decides what
  /// fraction of the viewport that space occupies. A pet the user can leave
  /// alone has to be small enough to ignore.
  static const double defaultScale = 0.3;

  /// Design-space size of the dog, matching the painter's internal canvas.
  static const double designWidth = 220.0;
  static const double designHeight = 190.0;

  /// Fraction of the viewport height below the ground line. The pet walks on
  /// the lower part of the scene, clear of the status row above it.
  static const double _groundFraction = 0.88;

  /// The visible area the pet lives in.
  final Size viewport;

  /// Normalised roaming position, roughly 0..1 in each axis, as produced by
  /// the behaviour engine.
  final Offset world;

  /// How large the pet is relative to the viewport width.
  final double scale;

  double get bodyWidth => math.min(viewport.width * scale, designWidth);

  double get bodyHeight => bodyWidth * (designHeight / designWidth);

  /// Extra room around the silhouette that still counts as a hit, because a
  /// small pet would otherwise be hard to catch with a fingertip.
  double get hitPadding => math.max(18.0, bodyWidth * 0.18);

  /// The ground contact point of the pet, in viewport coordinates.
  ///
  /// The feet always stand on the ground line: a side-view pet that floats at
  /// an arbitrary height reads as a bug, not as roaming. Height comes from
  /// the pose (hops, crouches), not from the layout.
  Offset get feet {
    final groundY = viewport.height * _groundFraction;
    final half = bodyWidth / 2;
    return Offset(
      (world.dx * viewport.width).clamp(half, math.max(half, viewport.width - half)),
      groundY,
    );
  }

  /// The axis-aligned box a touch must land inside to reach the pet.
  Rect get bodyRect {
    final padding = hitPadding;
    final half = bodyWidth / 2;
    return Rect.fromLTRB(
      feet.dx - half - padding,
      feet.dy - bodyHeight - padding,
      feet.dx + half + padding,
      feet.dy + padding * 0.5,
    );
  }

  bool hitTest(Offset position) =>
      bodyWidth > 0 && bodyHeight > 0 && bodyRect.contains(position);

  /// A viewport point expressed relative to the pet's feet, +y up. Touch and
  /// particles are described in this space so they follow the pet instead of
  /// the screen.
  Offset viewportToLocal(Offset position) =>
      Offset(position.dx - feet.dx, feet.dy - position.dy);

  /// The inverse of [viewportToLocal].
  Offset localToViewport(Offset local) =>
      Offset(feet.dx + local.dx, feet.dy - local.dy);
}
