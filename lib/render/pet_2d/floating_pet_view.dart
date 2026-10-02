import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../../core/constants/pet_species.dart';
import '../../core/models/behavior_type.dart';
import '../../core/models/pet_state.dart';
import '../pet_painter.dart';
import 'flat_dog_motion.dart';
import 'flat_dog_stage.dart';
import 'pet_emotion.dart';
import 'pet_speech_bubble.dart';
import 'pet_touch_response.dart';

/// The pet as it lives inside the floating overlay window.
///
/// The window is a stamp on top of whatever the user is doing, so this view
/// owns its own clock and its own small world: the dog roams across the window
/// by itself, and the only part of the window it may claim for touches is the
/// box its body actually occupies.
class FloatingPetView extends StatefulWidget {
  const FloatingPetView({super.key, required this.pet, this.speech});

  final PetState pet;

  /// What the pet has to say, owned by whoever keeps the overlay alive. The
  /// stamp is barely bigger than the animal, so the line is anchored to the
  /// pet's own touch box and clamped inside the same square: words that do not
  /// fit the window are words the phone simply cannot show.
  final ValueListenable<String?>? speech;

  /// The pet fills most of the stamp. Scaling it against the window
  /// rather than the screen is what keeps a roaming pet inside a window the
  /// user can still see past.
  static const double petScale = 0.7;

  /// The stamp shows the companion at the front of its scene. The window is a
  /// sticker, not a yard: shrinking the pet for distance would only make the
  /// thing the user could not read even smaller.
  static const double frontDepth = 0.0;

  /// Seconds for one there-and-back shuffle.
  static const double wanderPeriod = 14.0;

  /// Half of the roaming span, in world coordinates. Small on purpose: the
  /// window is barely wider than the pet, so a long stride would walk it out
  /// of the stamp.
  static const double wanderSpan = 0.13;

  @override
  State<FloatingPetView> createState() => FloatingPetViewState();
}

class FloatingPetViewState extends State<FloatingPetView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _clock = AnimationController(
    vsync: this,
    duration: Duration(seconds: FloatingPetView.wanderPeriod.toInt()),
  )..repeat();

  late final DogMotion _motion =
      DogMotion(seed: widget.pet.name.hashCode.abs() % 4096);
  late final PetTouchResponse _touch = PetTouchResponse(motion: _motion);

  /// Kept here rather than in the stage because the stage is recreated when
  /// the species changes, and a pet's springs must survive that.
  final ValueNotifier<Rect> _hitRegion = ValueNotifier<Rect>(Rect.zero);

  /// The window is barely wider than the pet, so the roam is measured in points
  /// per second against its width; the layout is what reports that width.
  double _viewportWidth = 240;

  double get _phase => _clock.value * 2 * math.pi;

  double get _speed => wanderSpanX(_viewportWidth) * math.cos(_phase);

  /// Horizontal speed of the world position, in points per second.
  static double wanderSpanX(double viewportWidth) =>
      FloatingPetView.wanderSpan *
      viewportWidth *
      2 *
      math.pi /
      FloatingPetView.wanderPeriod;

  @override
  void initState() {
    super.initState();
    _applyMood();
  }

  @override
  void didUpdateWidget(FloatingPetView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pet.mood != widget.pet.mood ||
        oldWidget.pet.stress != widget.pet.stress) {
      _applyMood();
    }
  }

  void _applyMood() {
    _motion.feel(
      emotionFor(mood: widget.pet.mood, stress: widget.pet.stress),
    );
  }

  @override
  void dispose() {
    _clock.dispose();
    _hitRegion.dispose();
    super.dispose();
  }

  BehaviorType _behavior() {
    final speed = _speed.abs();
    if (speed > 22) return BehaviorType.running;
    if (speed > 6) return BehaviorType.walking;
    return BehaviorType.idle;
  }

  @override
  Widget build(BuildContext context) {
    final pet = widget.pet;
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth.isFinite) {
          _viewportWidth = constraints.maxWidth;
        }

        if (pet.species != PetSpecies.dog) {
          // The other species still use the renderer they shipped with; the
          // flat stage is the dog's for now.
          return AnimatedBuilder(
            animation: _clock,
            builder: (context, _) => CustomPaint(
              painter: PetPainter(
                pet: pet,
                behavior: _behavior(),
                animationTime: _clock.value * FloatingPetView.wanderPeriod,
                scale: 1.0,
              ),
              child: const SizedBox.expand(),
            ),
          );
        }

        final stage = FlatDogStage(
          motion: _motion,
          touch: _touch,
          animation: _clock,
          behavior: _behavior,
          velocityX: () => _speed,
          travelPxPerSecond: (_) => _speed,
          world: () => Offset(
            0.5 + FloatingPetView.wanderSpan * math.sin(_phase),
            FloatingPetView.frontDepth,
          ),
          hitRegion: _hitRegion,
          scale: FloatingPetView.petScale,
        );
        final speech = widget.speech;
        if (speech == null) return stage;
        return _withSpeech(
          stage,
          Size(constraints.maxWidth, constraints.maxHeight),
          speech,
        );
      },
    );
  }

  /// The words go above the head the user is already looking at. Only the flat
  /// stage knows where that head is: the legacy renderer draws the pet as big
  /// as the window, so it has no room of its own to speak into.
  Widget _withSpeech(
    Widget stage,
    Size viewport,
    ValueListenable<String?> speech,
  ) {
    return Stack(
      fit: StackFit.expand,
      children: [
        stage,
        // The stage publishes the pet's box while it is building, and this
        // layer is its sibling: listening to the box itself would mark this
        // subtree dirty in the middle of that build. Ticking with the same
        // clock the stage ticks reads the box while it is still fresh.
        AnimatedBuilder(
          animation: _clock,
          builder: (context, _) => SpeechBubbleLayer(
            speech: speech,
            target: _hitRegion.value,
            viewport: viewport,
          ),
        ),
      ],
    );
  }
}
