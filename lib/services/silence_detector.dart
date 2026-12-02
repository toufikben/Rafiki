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

  /// The level at which a *quiet* room is assumed to sit, when nothing has been
  /// heard yet. `VoiceService` normalises Android's roughly -2..10 dB into 0..1,
  /// and a quiet room sits near 0.03 while normal speech crosses 0.2.
  ///
  /// This is a floor on the threshold, not the threshold: see [threshold].
  final double speechLevel;

  /// How long the level must stay above [threshold] before this counts as
  /// speech rather than as a door closing.
  final Duration speechFor;

  /// How long a pause has to last, after speech, before the turn is over.
  final Duration silenceFor;

  /// Hard ceiling for one turn, so a stuck level stream cannot hold the
  /// microphone open forever.
  final Duration maxTurn;

  /// The room's own loudness, learned when the room turns out not to be quiet.
  ///
  /// ## Why a fixed threshold was the wrong instrument
  ///
  /// The original version compared every sample against [speechLevel] alone. In a
  /// quiet room that works. In a room with a fan, a television, a car outside or
  /// a busy shop, the ambient level sits *above* 0.10 permanently, and the
  /// consequences run in both directions at once: the room is counted as speech
  /// the instant the turn opens, so [speechHeard] goes true without anybody
  /// speaking, and then no sample is ever quiet again, so the silence timer never
  /// accumulates. The turn does not end early or late — it runs to [maxTurn] with
  /// the microphone open for thirty seconds, which is the exact symptom that made
  /// people stop using the talk screen in a noisy place.
  ///
  /// ## Why it is learned from a *lack of dips*, not from the first sample
  ///
  /// Seeding the floor from the first sample is unsound: if the person starts
  /// speaking immediately, the first sample *is* speech, the floor becomes speech
  /// level, and the detector then hears nothing at all for the rest of the turn.
  /// That was tried and the tests caught it.
  ///
  /// The reliable signature of a noisy room is not loudness but *continuity*.
  /// Speech dips between syllables and between words; a fan does not. So the
  /// floor is raised only when the level has stayed above the gate for
  /// [_noDipWindow] without a single sample below it. That cannot happen during
  /// ordinary speech, and it always happens in a noisy room.
  double _floor = 0;

  /// How long the level must stay continuously above the gate, with no dip at
  /// all, before the gate is judged to be too low.
  ///
  /// Two seconds: long enough that no word, and no gap between two words, stays
  /// above the gate throughout; short enough that a person in a noisy room is not
  /// left waiting at the thirty-second ceiling.
  static const Duration _noDipWindow = Duration(seconds: 2);

  /// True once any sample has been below the gate since speech was heard. A
  /// single dip means the gate is discriminating and needs no correction.
  bool _hadQuiet = false;

  /// [_elapsed] at the moment [speechHeard] became true, so the no-dip window is
  /// measured from speech rather than from the start of the turn.
  Duration? _speechAt;

  /// The level above which a sample counts as speech right now.
  ///
  /// Reported so the diagnostics screen and the tests can see the number that
  /// was actually used rather than the one that was configured.
  double get threshold => math.max(speechLevel, _floor * 1.4 + 0.03);

  /// The learned room level, 0..1.
  double get noiseFloor => _floor;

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

  /// Raises the floor to the level that has been continuous for too long.
  ///
  /// [speechHeard] deliberately stays true, and the silence count restarts. The
  /// room is now *below* the raised gate, which means every subsequent sample is
  /// silence as far as this turn is concerned: the person either speaks over it,
  /// which clears the count, or they do not, and the turn ends after [silenceFor]
  /// instead of sitting at [maxTurn] with the microphone open.
  ///
  /// Re-arming from scratch here was tried and the test caught it: with the gate
  /// above the room and speech detection disarmed, nothing could ever satisfy it,
  /// so the turn still ran to the ceiling. The correction is to accept that the
  /// samples heard so far were the room, not to go back to waiting.
  void _raiseFloorTo(double level) {
    _floor = level.clamp(0.0, 0.5);
    _quietFor = Duration.zero;
    // Re-armed so a room that is louder still is corrected again, rather than
    // raising once and settling on a gate the room already beats.
    _speechAt = _elapsed;
    _hadQuiet = false;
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
    final gate = threshold;
    if (_lastAt != null) {
      final delta = at.difference(_lastAt!);
      if (!delta.isNegative) {
        _elapsed += delta;
        if (_speechHeard) {
          if (level > gate) {
            _quietFor = Duration.zero;
          } else {
            _quietFor += delta;
            _hadQuiet = true;
          }
        } else if (level > gate) {
          _aboveFor += delta;
          if (_aboveFor >= speechFor) {
            _speechHeard = true;
            _speechAt = _elapsed;
          }
        } else {
          _aboveFor = Duration.zero;
        }
      }
    }
    _lastAt = at;

    // A gate that has been beaten continuously, with not one dip, is not
    // discriminating between a voice and the room: it is below the room. Raising
    // the floor is the correction, and it re-arms the speech test because those
    // samples were never speech.
    if (_speechHeard && !_hadQuiet && _speechAt != null) {
      if (_elapsed - _speechAt! >= _noDipWindow) {
        _raiseFloorTo(level);
      }
    }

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
  ///
  /// The learned floor is kept: it is a fact about the room, not about the turn,
  /// and the second thing a person says happens in the same room as the first.
  /// Resetting it would make every turn relearn a noisy room from scratch.
  void reset() {
    _speechHeard = false;
    _aboveFor = Duration.zero;
    _quietFor = Duration.zero;
    _elapsed = Duration.zero;
    _fired = false;
    _lastAt = null;
    _speechAt = null;
    _hadQuiet = false;
  }
}
