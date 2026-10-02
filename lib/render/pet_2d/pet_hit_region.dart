import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Claims touches only inside [region]; everywhere else the screen behaves as
/// if the pet were not there.
///
/// A small roaming pet cannot sit under a viewport-wide opaque gesture
/// detector: that detector would swallow every tap meant for the rest of the
/// UI. This wrapper keeps the detector full-size (so the pet's hit box can
/// move every frame without rebuilding anything) and narrows what it is
/// allowed to claim.
class PetHitRegion extends SingleChildRenderObjectWidget {
  const PetHitRegion({
    super.key,
    required this.region,
    super.child,
  });

  /// The pet's hit box, in this widget's local coordinates. A notifier so a
  /// moving pet does not rebuild the tree; only the render object listens.
  final ValueListenable<Rect> region;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenderPetHitRegion(region);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderPetHitRegion renderObject,
  ) {
    renderObject.region = region;
  }
}

class RenderPetHitRegion extends RenderProxyBox {
  RenderPetHitRegion(this._region) {
    _region.addListener(_regionChanged);
  }

  ValueListenable<Rect> _region;

  set region(ValueListenable<Rect> value) {
    if (value == _region) return;
    _region.removeListener(_regionChanged);
    _region = value;
    _region.addListener(_regionChanged);
  }

  void _regionChanged() => markNeedsSemanticsUpdate();

  @override
  void detach() {
    _region.removeListener(_regionChanged);
    super.detach();
  }

  @override
  void dispose() {
    _region.removeListener(_regionChanged);
    super.dispose();
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    // Outside the pet, the whole subtree is transparent to touch.
    if (!_region.value.contains(position)) return false;
    return super.hitTest(result, position: position);
  }
}
