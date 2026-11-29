import 'dart:math' as math;

/// How a person sounded, read from the microphone level alone.
///
/// ## Why the level and not the words
///
/// `N-06` asks for a confidant that hears *how* something was said without
/// keeping what was said. That constraint is the whole feature, not a
/// limitation to work around: a child who says "I'm fine" in a flat, slow voice
/// is telling the app something the transcript cannot carry, and an app that
/// stores the sentence to find out would be keeping the very thing the design
/// promises not to keep.
///
/// The recogniser already reports a level several times a second for the
/// microphone animation. Those numbers are enough to answer three questions:
/// how loud, how varied, and how fast the loudness changes. Nothing here sees,
/// stores or reconstructs a word.
///
/// ## What the three answers mean
///
/// - [VoiceTone.steady] — ordinary speech. The default, and the answer when
///   there is not enough evidence for anything else.
/// - [VoiceTone.agitated] — loud, fast, wide swings. Could be excitement as
///   easily as anger; the app never decides which, and never says so.
/// - [VoiceTone.subdued] — quiet, slow, long gaps. Tired, sad, or just a quiet
///   room with a soft speaker.
///
/// ## What it deliberately does not do
///
/// It does not name an emotion, does not score the person, does not store the
/// result, and does not appear in any text the person reads. Its only effect is
/// on the pet: a subdued voice gets a slower, gentler answer. Telling someone
/// "you sound angry" when they are merely enthusiastic is the kind of wrong
/// that makes an app feel like it is judging, and there is no way to be right
/// often enough to risk it.
enum VoiceTone {
  steady,
  agitated,
  subdued;

  /// How fast the pet should speak back, as a multiplier of its normal rate.
  ///
  /// Slower for a subdued voice, because matching a quiet speaker with a bright
  /// quick reply is the mismatch that reads as "not listening".
  double get replyRateFactor => switch (this) {
        VoiceTone.agitated => 1.0,
        VoiceTone.subdued => 0.85,
        VoiceTone.steady => 1.0,
      };

  /// True when the pet should answer calmly rather than match the energy.
  ///
  /// An agitated voice is *not* matched: mirroring loudness back at someone who
  /// is already loud escalates, and this app is used by children.
  bool get wantsCalmReply => this == VoiceTone.agitated;
}

/// Collects level samples during one listening turn and classifies the tone.
///
/// The caller feeds every `onSoundLevelChange` value with its timestamp and
/// asks for a verdict when the turn ends. Feeding is cheap and allocation-free
/// apart from the fixed-size history.
class VoiceToneAnalyser {
  VoiceToneAnalyser({
    this.historyLimit = 400,
    this.minSamples = 12,
    this.minDuration = const Duration(milliseconds: 600),
  });

  /// How many samples are kept. At roughly 10 samples a second this is forty
  /// seconds, longer than any single turn the app allows.
  final int historyLimit;

  /// Fewer samples than this is not evidence: a tap on the microphone that
  /// caught two frames of room noise must not be read as a mood.
  final int minSamples;

  /// Same idea in time: a very short turn is a word or a cough, not a tone.
  final Duration minDuration;

  final List<double> _levels = <double>[];
  final List<Duration> _times = <Duration>[];

  /// Clears the history for a new turn.
  void reset() {
    _levels.clear();
    _times.clear();
  }

  /// Adds one level (0..1) at [at]. The caller passes a monotonic time; the
  /// analyser only uses differences, so the origin does not matter.
  void add(double level, Duration at) {
    _levels.add(level.clamp(0.0, 1.0));
    _times.add(at);
    if (_levels.length > historyLimit) {
      _levels.removeAt(0);
      _times.removeAt(0);
    }
  }

  /// How many samples have been seen, for the caller to decide whether asking
  /// for a verdict is meaningful at all.
  int get sampleCount => _levels.length;

  /// True when there is enough data for [tone] to mean anything.
  bool get hasEnough {
    if (_levels.length < minSamples) return false;
    if (_times.length < 2) return false;
    return _times.last - _times.first >= minDuration;
  }

  /// The verdict. [VoiceTone.steady] whenever there is not enough evidence,
  /// because "I don't know" and "ordinary" lead to the same behaviour and a
  /// wrong guess does not.
  VoiceTone tone() {
    if (!hasEnough) return VoiceTone.steady;

    // Ignore the first fifth of the turn: the recogniser's level ramps up from
    // zero as it opens the microphone, and those samples would read as a very
    // quiet, very slow speaker.
    final skip = math.max(0, _levels.length ~/ 5);
    final levels = _levels.sublist(skip);
    final times = _times.sublist(skip);
    if (levels.length < 6) return VoiceTone.steady;

    final mean = levels.reduce((a, b) => a + b) / levels.length;
    var variance = 0.0;
    for (final level in levels) {
      final d = level - mean;
      variance += d * d;
    }
    variance /= levels.length;
    final spread = math.sqrt(variance);

    final span = times.last - times.first;
    if (span <= Duration.zero) return VoiceTone.steady;
    final seconds = span.inMicroseconds / 1e6;

    // Loudness changes per second, a stand-in for syllable rate: speech swings
    // the level many times a second, a slow tired voice far fewer.
    var swings = 0;
    final threshold = math.max(0.03, spread * 0.6);
    for (var i = 1; i < levels.length; i++) {
      if ((levels[i] - levels[i - 1]).abs() >= threshold) swings++;
    }
    final swingsPerSecond = swings / seconds;

    // Fraction of the turn spent in near-silence, which separates a tired
    // speaker (many long gaps) from a fast one (almost none).
    final quietThreshold = math.max(0.04, mean * 0.4);
    var quiet = 0;
    for (final level in levels) {
      if (level <= quietThreshold) quiet++;
    }
    final quietFraction = quiet / levels.length;

    // Loud and busy. Thresholds are deliberately conservative: the cost of a
    // false "agitated" is a pet that suddenly acts calm at a happy child.
    if (mean >= 0.34 && swingsPerSecond >= 2.2 && quietFraction < 0.30) {
      return VoiceTone.agitated;
    }

    // Quiet, slow, with real gaps.
    if (mean <= 0.16 && (swingsPerSecond <= 1.4 || quietFraction >= 0.45)) {
      return VoiceTone.subdued;
    }

    return VoiceTone.steady;
  }
}
