import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_overlay_window/flutter_overlay_window.dart';

import '../../core/constants/pet_species.dart';
import '../../core/models/behavior_type.dart';
import '../../core/models/pet_state.dart';
import '../dog/dog_brain.dart';
import '../dog/dog_rig.dart';
import '../dog/dog_stage.dart';
import '../pet_painter.dart';
import 'pet_emotion.dart';
import 'pet_speech_bubble.dart';
import '../dog/pet_look.dart';

/// What the floating companion is up to on the user's screen.
enum RoamMode { rest, walk, peek, sleep }

/// Moves the small overlay window around the screen, so the pet can travel
/// without a big window that would block the apps underneath.
///
/// The window is moved in dp through the plugin (it is a real Android window,
/// not a drawing), at a modest 30 Hz, and only while the pet is walking.
class FloatingRoamer {
  FloatingRoamer({
    required this.windowWidth,
    required this.windowHeight,
    this.move,
    math.Random? random,
  }) : _rng = random ?? math.Random();

  final double windowWidth;
  final double windowHeight;

  /// Moves the window; replaceable in tests.
  final Future<void> Function(double x, double y)? move;
  final math.Random _rng;

  RoamMode mode = RoamMode.rest;
  double x = 40;
  double y = 400;
  double _targetX = 40;
  double _modeLeft = 3;

  /// Horizontal speed in dp per second (signed), for the legs.
  double speed = 0;

  /// The phone's screen in dp, handed over by the main app. The overlay's
  /// own view is only the size of its window, so it cannot be measured here.
  Size? screenSize;

  Size _screen() {
    final known = screenSize;
    if (known != null) return known;
    final views = ui.PlatformDispatcher.instance.views;
    if (views.isEmpty) return const Size(400, 800);
    final view = views.first;
    return view.physicalSize / view.devicePixelRatio;
  }

  /// Advances the plan by [dt] seconds. [asleep] parks the pet.
  void step(double dt, {required bool asleep}) {
    final screen = _screen();
    final maxX = math.max(0.0, screen.width - windowWidth);
    if (asleep && mode != RoamMode.sleep) {
      mode = RoamMode.sleep;
      speed = 0;
    } else if (!asleep && mode == RoamMode.sleep) {
      mode = RoamMode.rest;
      _modeLeft = 2;
    }
    _modeLeft -= dt;
    switch (mode) {
      case RoamMode.walk:
        final dx = _targetX - x;
        final step = 70 * dt * dx.sign;
        if (dx.abs() <= step.abs() || dx.abs() < 2) {
          x = _targetX;
          speed = 0;
          _arrive(maxX);
        } else {
          x += step;
          speed = 70 * dx.sign;
          _push();
        }
      case RoamMode.rest:
      case RoamMode.peek:
        speed = 0;
        if (_modeLeft <= 0) _plan(maxX);
      case RoamMode.sleep:
        speed = 0;
    }
  }

  void _plan(double maxX) {
    final roll = _rng.nextDouble();
    if (roll < 0.25) {
      // Sneak off the left or right edge and peek back in.
      final left = _rng.nextBool();
      _targetX = left ? -windowWidth * 0.45 : maxX + windowWidth * 0.45;
    } else {
      _targetX = _rng.nextDouble() * maxX;
    }
    mode = RoamMode.walk;
  }

  void _arrive(double maxX) {
    final peeking = x < 0 || x > maxX;
    mode = peeking ? RoamMode.peek : RoamMode.rest;
    _modeLeft =
        peeking ? 5 + _rng.nextDouble() * 5 : 6 + _rng.nextDouble() * 10;
  }

  /// The user dragged the window somewhere: rest there.
  void placedAt(double newX, double newY) {
    x = newX;
    y = newY;
    _targetX = newX;
    mode = RoamMode.rest;
    _modeLeft = 6;
  }

  void _push() {
    final mover = move ??
        (double px, double py) =>
            FlutterOverlayWindow.moveOverlay(OverlayPosition(px, py));
    unawaited(mover(x, y).catchError((_) {}));
  }
}

/// The pet as it lives inside the floating overlay window.
class FloatingPetView extends StatefulWidget {
  const FloatingPetView({
    super.key,
    required this.pet,
    this.speech,
    this.roam = true,
    this.roamer,
    this.screen,
  });

  final PetState pet;
  final ValueListenable<String?>? speech;

  /// Whether the window travels around the screen.
  final bool roam;
  final FloatingRoamer? roamer;

  /// The phone's screen in dp, from the main app.
  final Size? screen;

  /// Window size in dp (the service converts to pixels).
  static const double windowWidth = 150;
  static const double windowHeight = 180;
  static const double petScale = 0.85;

  @override
  State<FloatingPetView> createState() => FloatingPetViewState();
}

class FloatingPetViewState extends State<FloatingPetView>
    with SingleTickerProviderStateMixin {
  late final DogBrain _brain = DogBrain(
    seed: widget.pet.name.hashCode.abs() % 4096,
    kind: PetKind.of(widget.pet.species),
  );
  late final FloatingRoamer _roamer = widget.roamer ??
      FloatingRoamer(
        windowWidth: FloatingPetView.windowWidth,
        windowHeight: FloatingPetView.windowHeight,
      );
  final ValueNotifier<Rect> _hitRegion = ValueNotifier<Rect>(Rect.zero);
  late final AnimationController _legacyClock = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 14),
  );
  Timer? _roamTimer;

  @override
  void initState() {
    super.initState();
    _roamer.screenSize = widget.screen;
    _applyMood();
    // Every known species lives on the procedural rig.
    if (!PetSpecies.all.contains(widget.pet.species)) _legacyClock.repeat();
    if (widget.roam) {
      unawaited(_syncPosition());
      _roamTimer = Timer.periodic(const Duration(milliseconds: 33), (_) {
        _roamer.step(0.033, asleep: widget.pet.asleep);
      });
    }
  }

  Future<void> _syncPosition() async {
    try {
      final p = await FlutterOverlayWindow.getOverlayPosition();
      _roamer.placedAt(p.x, p.y);
    } catch (_) {}
  }

  @override
  void didUpdateWidget(FloatingPetView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.screen != null) _roamer.screenSize = widget.screen;
    if (oldWidget.pet.mood != widget.pet.mood ||
        oldWidget.pet.stress != widget.pet.stress) {
      _applyMood();
    }
  }

  void _applyMood() {
    _brain.feel(emotionFor(mood: widget.pet.mood, stress: widget.pet.stress));
  }

  @override
  void dispose() {
    _roamTimer?.cancel();
    _legacyClock.dispose();
    _hitRegion.dispose();
    super.dispose();
  }

  BehaviorType _behavior() {
    if (widget.pet.asleep || _roamer.mode == RoamMode.sleep) {
      return BehaviorType.sleeping;
    }
    if (_roamer.mode == RoamMode.walk) return BehaviorType.walking;
    if (_roamer.mode == RoamMode.peek) return BehaviorType.hiding;
    return BehaviorType.idle;
  }

  @override
  Widget build(BuildContext context) {
    final pet = widget.pet;
    return LayoutBuilder(
      builder: (context, constraints) {
        final viewport = Size(constraints.maxWidth, constraints.maxHeight);
        final Widget stage;
        if (!PetSpecies.all.contains(pet.species)) {
          stage = AnimatedBuilder(
            animation: _legacyClock,
            builder: (context, _) => CustomPaint(
              painter: PetPainter(
                pet: pet,
                behavior: _behavior(),
                animationTime: _legacyClock.value * 14,
                scale: 1.0,
              ),
              child: const SizedBox.expand(),
            ),
          );
        } else {
          stage = DogStage(
            brain: _brain,
            look: pet.look,
            world: () => const Offset(0.5, 0),
            // The window moves, not the dog inside it: feed the legs the
            // window's own speed so the paws keep pace with the travel.
            velocity: () => Offset(
              _roamer.speed / math.max(viewport.width, 1),
              0,
            ),
            behavior: _behavior,
            hitRegion: _hitRegion,
            scale: FloatingPetView.petScale,
            onTapPet: () {
              _brain.react('pet');
              _roamer.mode = RoamMode.rest;
            },
          );
        }
        final speech = widget.speech;
        // The user can drag the whole window; afterwards the pet stays where
        // it was put instead of snapping back to its old plan.
        final touchable = Listener(
          behavior: HitTestBehavior.translucent,
          onPointerUp: (_) => Future<void>.delayed(
            const Duration(milliseconds: 120),
            _syncPosition,
          ),
          child: stage,
        );
        if (speech == null) return touchable;
        return Stack(
          fit: StackFit.expand,
          children: [
            touchable,
            ValueListenableBuilder<Rect>(
              valueListenable: _hitRegion,
              builder: (context, region, _) => SpeechBubbleLayer(
                speech: speech,
                target: region == Rect.zero
                    ? Rect.fromCenter(
                        center:
                            Offset(viewport.width / 2, viewport.height * 0.6),
                        width: 90,
                        height: 70,
                      )
                    : region,
                viewport: viewport,
              ),
            ),
          ],
        );
      },
    );
  }
}
