import 'dart:async';
import 'dart:math' as math;

import '../render/pet_2d/pet_speech_bubble.dart';

/// The pet's own speaking schedule.
///
/// The screen and the floating stamp need the same manners: ask for a line now
/// and then, never over a line still on screen, and accept that most moments
/// have nothing to say.
class RemarkTicker {
  RemarkTicker({
    required this.speech,
    required this.nextLine,
    this.interval = const Duration(seconds: 20),
    this.holdSeconds = 6,
    math.Random? random,
  }) : _random = random ?? math.Random();

  final SpeechBubble speech;

  /// What the pet would say given its mood of the moment, or null for silence.
  final String? Function(double roll) nextLine;

  final Duration interval;
  final double holdSeconds;

  final math.Random _random;
  Timer? _timer;

  void start() {
    _timer?.cancel();
    _timer = Timer.periodic(interval, (_) => tick());
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  /// One moment of the pet's own initiative: whether it ended up speaking.
  bool tick() {
    if (speech.value != null) return false;
    final line = nextLine(_random.nextDouble());
    if (line == null || line.isEmpty) return false;
    speech.say(line, seconds: holdSeconds);
    return true;
  }
}
