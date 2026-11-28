import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../../core/models/behavior_type.dart';
import '../pet_2d/flat_pet_layout.dart';
import '../pet_2d/pet_hit_region.dart';
import 'dog_brain.dart';
import 'dog_look.dart';
import 'dog_painter.dart';

/// Callback for a sound the dog wants, with its stereo position (-1 left,
/// +1 right).
typedef DogCueHandler = void Function(DogCue cue, double pan);

/// The dog's stage: one ticker drives the simulation, the brain and the
/// painter at the display's real frame rate, so motion has the same speed on
/// 60, 90 and 120 Hz screens and nothing in the widget tree rebuilds per frame.
///
/// Touches outside the dog's body fall through to whatever is behind it.
class DogStage extends StatefulWidget {
  const DogStage({
    super.key,
    required this.brain,
    required this.world,
    required this.velocity,
    required this.behavior,
    required this.hitRegion,
    this.scale = FlatPetLayout.defaultScale,
    this.sizeScale = 1.0,
    this.age = 0,
    this.night = false,
    this.energy,
    this.onTick,
    this.onCue,
    this.onTapPet,
    this.onStroke,
    this.onDragX,
    this.onDropped,
    this.onTouch,
    this.active = true,
    this.look = DogLook.classic,
    this.semanticLabel = 'Your pet',
  });

  /// Coat, marks, ears and outfit.
  final DogLook look;

  final DogBrain brain;

  /// Normalised position (0..1 across, 0 front .. 1 back).
  final Offset Function() world;

  /// Normalised velocity per second, same axes as [world].
  final Offset Function() velocity;
  final BehaviorType Function() behavior;
  final ValueNotifier<Rect> hitRegion;
  final double scale;

  /// Growth: a baby is drawn smaller than an adult.
  final double sizeScale;

  /// How far through its life this animal is, 0..1.
  ///
  /// Separate from [sizeScale]: a pet stops growing at adulthood and then lives
  /// for a long time, so growth says "small" and this says "old". Passing one
  /// for the other would make an old dog a puppy again.
  final double age;

  /// Whether the room is dark, so the eyes can reflect.
  final bool night;

  /// Called once per frame before the dog is stepped, with seconds elapsed.
  /// The owner moves the pet here, so motion and drawing share one clock.
  final void Function(double dt)? onTick;

  /// The pet's 0..1 energy, if the owner has it. Null leaves the last known
  /// value alone rather than resetting it, so a caller that only sometimes
  /// knows the number does not make the animal's breathing jump.
  final double? Function()? energy;
  final DogCueHandler? onCue;
  final VoidCallback? onTapPet;

  /// What a screen reader announces for the drawn pet. The animal is a
  /// CustomPaint, so without this the whole viewport is an unlabelled box.
  final String semanticLabel;

  /// The user stroked the pet (rate-limited by the receiver).
  final VoidCallback? onStroke;

  /// While carried: the new normalised x under the finger.
  final ValueChanged<double>? onDragX;
  final VoidCallback? onDropped;

  /// A finger came down on the dog: the owner should stop it walking, so it
  /// is easy to stroke or pick up.
  final VoidCallback? onTouch;

  /// False pauses the ticker (app in background, screen covered).
  final bool active;

  @override
  State<DogStage> createState() => DogStageState();
}

class DogStageState extends State<DogStage>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_onFrame);
  final ValueNotifier<int> _frame = ValueNotifier<int>(0);
  Duration _last = Duration.zero;
  Size _viewport = Size.zero;

  /// Height above the ground line in viewport pixels (carried or falling).
  double _height = 0;
  double _heightVelocity = 0;
  bool _carrying = false;
  Offset? _lastStroke;

  @override
  void initState() {
    super.initState();
    if (widget.active) _ticker.start();
  }

  @override
  void didUpdateWidget(DogStage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    } else if (!widget.active && _ticker.isActive) {
      _ticker.stop();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  FlatPetLayout _layout(Size viewport) => FlatPetLayout(
        viewport: viewport,
        world: widget.world(),
        scale: widget.scale * widget.sizeScale,
      );

  /// Design units per viewport pixel for the current layout.
  double _designPerPixel(FlatPetLayout layout) =>
      FlatPetLayout.designWidth / math.max(layout.bodyWidth, 1);

  void _onFrame(Duration elapsed) {
    final dt = _last == Duration.zero
        ? 1 / 60
        : ((elapsed - _last).inMicroseconds / 1e6).clamp(0.0, 0.1);
    _last = elapsed;
    if (_viewport.isEmpty) return;

    widget.onTick?.call(dt);

    // Falling after being dropped.
    if (!_carrying && _height > 0) {
      _heightVelocity += 2200 * dt;
      _height -= _heightVelocity * dt;
      if (_height <= 0) {
        widget.brain
            .land(_heightVelocity * _designPerPixel(_layout(_viewport)));
        _height = 0;
        _heightVelocity = 0;
      }
    }

    final layout = _layout(_viewport);
    final v = widget.velocity();
    final k = _designPerPixel(layout);
    widget.brain.step(
      dt,
      behavior: widget.behavior(),
      speed: _carrying ? 0 : v.dx * _viewport.width * k,
      depthSpeed: _carrying ? 0 : v.dy * _viewport.height * k,
      energy: widget.energy?.call(),
    );

    final cues = widget.brain.drainCues();
    if (cues.isNotEmpty && widget.onCue != null) {
      final pan = (layout.feet.dx / _viewport.width) * 2 - 1;
      for (final cue in cues) {
        widget.onCue!(cue, pan.clamp(-1.0, 1.0));
      }
    }

    widget.hitRegion.value = _skeletonRect(layout).shift(Offset(0, -_height));
    _frame.value++;
  }

  /// The touch box from the skeleton actually drawn this frame (sitting,
  /// lying, jumping, carried), with a fingertip's worth of padding.
  Rect _skeletonRect(FlatPetLayout layout) {
    final b = widget.brain.skeleton.bounds;
    final scale = layout.bodyWidth / FlatPetLayout.designWidth;
    final facing = widget.brain.facing;
    final x1 = layout.feet.dx + b.left * scale * facing;
    final x2 = layout.feet.dx + b.right * scale * facing;
    final rect = Rect.fromLTRB(
      math.min(x1, x2),
      layout.feet.dy + b.top * scale,
      math.max(x1, x2),
      layout.feet.dy + b.bottom * scale,
    );
    return rect.inflate(math.max(8.0, 14 * scale));
  }

  Offset _toLocal(Offset viewportPoint) {
    final layout = _layout(_viewport);
    final k = _designPerPixel(layout);
    final rel = viewportPoint - layout.feet - Offset(0, -_height);
    return Offset(rel.dx * k * widget.brain.facing, rel.dy * k);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        _viewport = Size(constraints.maxWidth, constraints.maxHeight);
        return PetHitRegion(
          region: widget.hitRegion,
          // The pet is drawn, not built from widgets, so a screen reader sees
          // an empty box where the animal is. This label is what makes the
          // whole app reachable without sight: it names the pet, says what it
          // is doing, and offers the one gesture that matters.
          child: Semantics(
            label: widget.semanticLabel,
            button: true,
            onTap: widget.onTapPet,
            excludeSemantics: true,
            child: Listener(
              onPointerDown: (_) => widget.onTouch?.call(),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (d) {
                  widget.brain.tap(_toLocal(d.localPosition));
                  widget.onTapPet?.call();
                },
                onDoubleTap: widget.brain.trick,
                onPanStart: (d) {
                  _lastStroke = d.localPosition;
                  widget.brain.strokeStart(_toLocal(d.localPosition));
                },
                onPanUpdate: (d) {
                  final prev = _lastStroke ?? d.localPosition;
                  _lastStroke = d.localPosition;
                  final k = _designPerPixel(_layout(_viewport));
                  widget.brain.strokeMove(
                    _toLocal(d.localPosition),
                    (d.localPosition - prev) * k,
                  );
                  widget.onStroke?.call();
                },
                onPanEnd: (d) {
                  widget.brain.strokeEnd();
                  final speed = d.velocity.pixelsPerSecond.distance;
                  if (speed > 1600) {
                    widget.brain.flick(d.velocity.pixelsPerSecond.dx.sign);
                  }
                },
                onLongPressStart: (d) {
                  _carrying = true;
                  widget.brain.pickUp();
                },
                onLongPressMoveUpdate: (d) {
                  final layout = _layout(_viewport);
                  final ground = layout.feet.dy;
                  _height = math.max(0, ground - d.localPosition.dy - 20);
                  widget.onDragX?.call(
                    (d.localPosition.dx / _viewport.width).clamp(0.0, 1.0),
                  );
                },
                onLongPressEnd: (_) {
                  _carrying = false;
                  _heightVelocity = 0;
                  widget.brain.drop();
                  if (_height <= 2) widget.brain.land(0);
                  widget.onDropped?.call();
                },
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: _StagePainter(this),
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _StagePainter extends CustomPainter {
  _StagePainter(this.state) : super(repaint: state._frame);

  final DogStageState state;

  @override
  void paint(Canvas canvas, Size size) {
    final brain = state.widget.brain;
    final layout = state._layout(size);
    DogPainter(
      skeleton: brain.skeleton,
      particles: brain.particles.items,
      layout: layout,
      lift: state._height,
      look: state.widget.look,
      bodyScale: brain.bodyScale,
      age: state.widget.age,
      night: state.widget.night,
    ).paint(canvas, size);
  }

  @override
  bool shouldRepaint(_StagePainter oldDelegate) => oldDelegate.state != state;
}
