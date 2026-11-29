import 'dart:math' as math;

/// Decides when a person has stopped talking.
///
/// ## Why the platform's own timeout is not enough
///
/// `speech_to_text` has `pauseFor`, and it is not a voice activity detector:
/// it ends the session after *that many seconds of no recognition result*.
/// The two are not the same thing. A person who says "أنا..." and then thinks
/// for three seconds has been silent but has not finished; a person in a noisy
/// room can keep the recogniser producing results from background noise for a
/// long time after they stopped. The first case closes the microphone too early
/// and the second keeps it open, and neither is under this app's control.
///
/// This class reads the microphone *level* the recogniser already reports
/// (`onSoundLevelChange`) and answers one question: has there been nothing but
/// room noise for long enough that waiting further is pointless?
///
/// ## The three states
///
/// 1. **Waiting for speech.** Level above [speechLevel] for at least
///    [speechFor]. Until this happens silence is not counted at all: a person
///    who taps the mic and takes a moment to start must not be cut off.
/// 2. **Speech heard, counting silence.** Every sample at or below
///    [speechLevel] accumulates. Any sample above it resets the count, so a
///    pause in the middle of a sentence does not end the turn.
/// 3. **Done.** [feed] returns true exactly once, when the accumulated silence
///    reaches [silenceFor]. The caller stops listening.
///
/// ## What it deliberately does not do
///
/// It does not transcribe, does not guess words, does not score confidence and
/// does not touch the recogniser. It is arithmetic on a number the app already
/// has, so it is testable without a microphone and cannot fail a session on its
/// own: every caller treats `true` as "stop now", never as "the words were X".
class SilenceDetector {
  SilenceDetector({
    this.speechLevel = 0.10,
    this.speechFor = const Duration(milliseconds: 250),
    this.silenceFor = const Duration(milliseconds: 1600),
    this.maxTurn = const Duration(seconds: 30),
  });

  /// Level at or below which the room is considered quiet. `VoiceService`
  /// normalises Android's roughly -2..10 dB into 0..1, and a quiet room sits
  /// near 0.03 while normal speech crosses 0.2, so 0.10 separates them with
  /// room on both sides.
  final double speechLevel;

  /// How long the level must stay above [speechLevel] before this counts as
  /// speech rather than as a door closing.
  final Duration speechFor;

  /// How long a pause has to last, after speech, before the turn is over.
  final Duration silenceFor;

  /// Hard ceiling for one turn, so a stuck level stream cannot hold the
  /// microphone open forever.
  final Duration maxTurn;

  bool _speechHeard = false;
  Duration _aboveFor = Duration.zero;
  Duration _quietFor = Duration.zero;
  Duration _elapsed = Duration.zero;
  bool _fired = false;

  /// True once enough speech has been heard to make a silence meaningful.
  bool get speechHeard => _speechHeard;

  /// True when [feed] has already answered `true`; further samples are ignored
  /// so a caller that keeps receiving levels cannot stop twice.
  bool get finished => _fired;

  /// 0..1 progress towards the stop, for a UI ring. Zero until speech is heard,
  /// because there is nothing to be patient about yet.
  double get progress {
    if (!_speechHeard || silenceFor.inMilliseconds <= 0) return 0;
    return (_quietFor.inMilliseconds / silenceFor.inMilliseconds)
        .clamp(0.0, 1.0);
  }

  /// Feeds one level sample and the time it arrived.
  ///
  /// [at] is the sample's timestamp; the delta from the previous sample is what
  /// accumulates, so the answer does not depend on how often the recogniser
  /// chooses to report. A clock that goes backwards (or a first sample) is
  /// treated as zero elapsed rather than as a huge jump.
  ///
  /// Returns true on the single sample that ends the turn.
  bool feed(double level, DateTime at) {
    if (_fired) return false;
    if (_lastAt != null) {
      final delta = at.difference(_lastAt!);
      if (!delta.isNegative) {
        _elapsed += delta;
        if (_speechHeard) {
          if (level > speechLevel) {
            _quietFor = Duration.zero;
          } else {
            _quietFor += delta;
          }
        } else if (level > speechLevel) {
          _aboveFor += delta;
          if (_aboveFor >= speechFor) _speechHeard = true;
        } else {
          _aboveFor = Duration.zero;
        }
      }
    }
    _lastAt = at;

    if (_speechHeard && _quietFor >= silenceFor) {
      _fired = true;
      return true;
    }
    if (_elapsed >= maxTurn) {
      _fired = true;
      return true;
    }
    return false;
  }

  DateTime? _lastAt;

  /// How long to show a countdown for, in seconds, given the samples seen so
  /// far. Used by the composer hint so the person can see the microphone is
  /// about to close instead of it closing without warning.
  int get secondsUntilStop {
    if (!_speechHeard) return 0;
    final left = silenceFor - _quietFor;
    if (left.isNegative) return 0;
    return math.max(1, (left.inMilliseconds / 1000).ceil());
  }

  /// Back to the waiting state, for a second turn on the same screen.
  void reset() {
    _speechHeard = false;
    _aboveFor = Duration.zero;
    _quietFor = Duration.zero;
    _elapsed = Duration.zero;
    _fired = false;
    _lastAt = null;
  }
}
