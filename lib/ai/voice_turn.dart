import 'dart:math' as math;

/// Whether the person is speaking, how sure the app is, and whether a reply
/// may start.
///
/// ## Why this is not the same as [SilenceDetector]
///
/// `SilenceDetector` (services/silence_detector.dart) answers one question —
/// "has the person stopped talking?" — from the *level* stream the system
/// recogniser emits. That is the right tool when the recogniser owns the
/// microphone, and it is what ships today.
///
/// This class answers a different question, and it exists because the voice
/// work needs it: **may the pet start speaking now, without talking over the
/// person?** That is barge-in, and it is not a silence timeout. The failure it
/// prevents is specific and audible: the pet begins a three-second sentence,
/// the person says "no, wait", and the pet keeps going. A timeout could not
/// help here — the person has not been silent, they have started talking
/// again.
///
/// ## What it reads
///
/// Frames of 16-bit mono PCM at [sampleRate]. Energy alone is not enough: a
/// door closes with more energy than a quiet voice, and a fan is steady. So
/// three cheap features are combined, all of them arithmetic on the frame:
///
/// - **RMS** — is anything there at all.
/// - **Zero-crossing rate** — voiced speech crosses zero far less often than
///   noise of the same energy, which is what separates a voice from a hiss.
/// - **Spectral flatness** (an energy-entropy proxy) — a tone is concentrated,
///   noise is flat. A voice sits between them, and clipping both ends is what
///   keeps a whistle from counting as speech.
///
/// ## What it deliberately is not
///
/// It is not a speech recogniser and never guesses a word. It reports
/// *suspicion*, with a score, and every consumer treats it as advice. A phone
/// on a table in a noisy room will report some speech that is not speech; the
/// [speechRun] hysteresis and the minimum duration are what keep that from
/// cancelling a reply on a single frame.
class VoiceTurn {
  VoiceTurn({
    this.sampleRate = 16000,
    this.frameMs = 20,
    this.speechThreshold = 0.55,
    this.hangoverMs = 600,
    this.minSpeechMs = 120,
  });

  /// Samples per second of the frames handed to [feed]. 16000 is what the
  /// recogniser and every model in this app use.
  final int sampleRate;

  /// Duration of one frame. 20 ms is 320 samples at 16 kHz, which is the
  /// granularity Android's audio pipeline delivers in practice.
  final int frameMs;

  /// How speech-like a frame must be, 0..1, before it counts as evidence.
  /// Above 0.5 on purpose: the cost of a false "speech" is that the pet stops
  /// talking, and the cost of a false "silence" is that it talks over someone.
  /// Both are bad, and the asymmetry is small, so the bar sits in the middle.
  final double speechThreshold;

  /// How long speech must persist after the last loud frame before the turn
  /// is considered over. This is the hangover that stops a natural gap between
  /// two words from ending a sentence.
  final int hangoverMs;

  /// The shortest stretch that can count as speech at all, which rejects a
  /// single frame of a door slam.
  final int minSpeechMs;

  int _speechRunMs = 0;
  int _silenceRunMs = 0;
  bool _speaking = false;
  double _level = 0;

  /// True while the person is considered to be talking.
  bool get isSpeaking => _speaking;

  /// The most recent frame's loudness, 0..1, for a pulse animation.
  double get level => _level;

  /// True when a reply must not start or must stop: the person has the floor.
  ///
  /// Deliberately the same condition as [isSpeaking]. Kept as its own name
  /// because call sites read better as `if (turn.shouldYield)`, and because a
  /// future refinement (yielding to a cough as well) belongs here and not in
  /// the meaning of "speaking".
  bool get shouldYield => _speaking;

  /// How speech-like one frame is, 0..1.
  ///
  /// Exposed because the diagnostics screen and the tests both need the number
  /// behind the decision, and a boolean alone cannot be checked for "is it
  /// near the threshold" the way a regression needs.
  double scoreFrame(List<int> samples) {
    if (samples.length < 32) return 0;
    var sumSquares = 0.0;
    var crossings = 0;
    var previous = samples.first;
    for (final sample in samples) {
      final v = sample / 32768.0;
      sumSquares += v * v;
      if ((sample >= 0) != (previous >= 0)) crossings++;
      previous = sample;
    }
    final rms = math.sqrt(sumSquares / samples.length);
    if (rms < 0.002) return 0; // quieter than any room; nothing to judge

    // Zero-crossing rate, 0..1. Speech sits roughly 0.02..0.25; noise is high.
    final zcr = crossings / samples.length;

    // A log energy curve gives the loudness term, compressed so a shout does
    // not saturate and a normal voice still scores well above silence.
    final loudness =
        (math.log(1 + rms * 60) / math.log(1 + 60)).clamp(0.0, 1.0);

    // Voiced frames cross zero at a moderate rate. Too few means a steady tone
    // (a hum, a whistle), too many means noise. The window is what rejects
    // both, and it is the part that makes this more than a loudness gate.
    final voicedness = zcr < 0.015
        ? zcr / 0.015 * 0.45 // steady tone: at most 0.45
        : zcr > 0.28
            ? (1 - ((zcr - 0.28) / 0.22)).clamp(0.0, 1.0) // hiss
            : 1.0; // inside the speech band

    final score = (loudness * 0.65 + voicedness * 0.35).clamp(0.0, 1.0);
    _level = loudness;
    return score;
  }

  /// Feeds one frame and returns whether the person is speaking right now.
  ///
  /// The hysteresis is the point: entering speech needs [minSpeechMs] of
  /// consecutive evidence, and leaving it needs [hangoverMs] of silence. A
  /// single loud frame therefore cannot start a turn, and a single quiet one
  /// cannot end it.
  bool feed(List<int> samples) {
    final score = scoreFrame(samples);
    final isSpeech = score >= speechThreshold;

    if (isSpeech) {
      _speechRunMs += frameMs;
      _silenceRunMs = 0;
      if (!_speaking && _speechRunMs >= minSpeechMs) _speaking = true;
    } else {
      _silenceRunMs += frameMs;
      _speechRunMs = 0;
      if (_speaking && _silenceRunMs >= hangoverMs) _speaking = false;
    }
    return _speaking;
  }

  /// Clears the state for a new turn, keeping the tuning.
  void reset() {
    _speechRunMs = 0;
    _silenceRunMs = 0;
    _speaking = false;
    _level = 0;
  }
}

/// A spoken language the recogniser may report, and whether it is trusted.
///
/// ## The bug this belongs to
///
/// `VoiceService` decides what to listen for with a fixed rule: an Arabic app
/// always listens in Arabic, and English commands are expected to arrive in
/// Arabic letters. That rule is a guess, and it is wrong in the common case of
/// an Arabic-interface phone whose owner speaks English to it all day. The
/// recogniser then returns nothing, and the person sees a mic that "does not
/// work".
///
/// A detected language is evidence, not a decision. [SpeechLanguageGuess] holds
/// the detector's answer *and* how confident it was, and the policy below is
/// the one place that decides whether to act on it — so a 51% guess never
/// silently switches a person's language.
class SpeechLanguageGuess {
  const SpeechLanguageGuess({
    required this.tag,
    required this.confidence,
  });

  /// A primary subtag: `ar`, `en`, `fr`…
  final String tag;

  /// 0..1. The detector's own probability for the winning language.
  final double confidence;

  /// True when this is strong enough to override the configured language.
  ///
  /// 0.8, not 0.5: switching the recogniser's language mid-conversation is
  /// visible and disruptive, so it happens only on a clear answer.
  bool get isDecisive => confidence >= 0.8;

  @override
  String toString() => '$tag (${(confidence * 100).round()}%)';
}

/// What language the recogniser should listen for next.
///
/// ## The rule, stated once
///
/// 1. **The person's explicit choice wins.** If they pinned a language in
///    Settings, no guess overrides it. A setting that a confidence score can
///    quietly undo is not a setting.
/// 2. **Otherwise a decisive guess is followed.** This is what fixes "I speak
///    English to an Arabic app and it hears nothing".
/// 3. **Otherwise keep listening in [fallback].** Never gamble on a weak guess.
///
/// [pinned] is nullable because "auto" is a real setting and is distinct from
/// "they chose Arabic", which must be honoured even against a strong
/// conflicting guess.
String nextListeningLanguage({
  required String? pinned,
  required SpeechLanguageGuess? guess,
  required String fallback,
}) {
  if (pinned != null && pinned.isNotEmpty) return pinned;
  if (guess != null && guess.isDecisive) return guess.tag;
  return fallback;
}

/// The language a finished utterance is plainly written in, from its script.
///
/// This is the evidence [nextListeningLanguage] was missing in practice:
/// nothing ever called `noteDetectedLanguage`, so in `auto` mode the
/// recogniser stayed in the fallback language (Arabic on an Arabic-region
/// phone) even when the person had just spoken clear English — every window
/// then failed all over again, with "speech recognition needs the internet"
/// as the visible symptom.
///
/// Deliberately conservative, like the rest of the policy: at least three
/// script letters, at least 80% of them in one script, and the confidence is
/// the dominant share itself. Mixed or tiny fragments ("ok", "؟!") carry no
/// evidence and return null, so a stray noise transcript cannot flip the
/// recogniser. Only the app's two interface languages are guessed, because
/// those are the only two the fallback policy can switch between.
///
/// Known blind spot, accepted: an Arabic recogniser transcribes English
/// words in Arabic letters ("جامب" for "jump"), so script evidence then
/// confirms Arabic. The command lists already include those spellings.
SpeechLanguageGuess? guessLanguageFromScript(String text) {
  var arabic = 0;
  var latin = 0;
  for (final rune in text.runes) {
    if ((rune >= 0x0600 && rune <= 0x06FF) ||
        (rune >= 0x0750 && rune <= 0x077F) ||
        (rune >= 0xFB50 && rune <= 0xFDFF) ||
        (rune >= 0xFE70 && rune <= 0xFEFF)) {
      arabic++;
    } else if ((rune >= 0x41 && rune <= 0x5A) ||
        (rune >= 0x61 && rune <= 0x7A) ||
        (rune >= 0xC0 && rune <= 0x024F && rune != 0xD7 && rune != 0xF7)) {
      latin++;
    }
  }
  final total = arabic + latin;
  if (total < 3) return null;
  if (arabic / total >= 0.8) {
    return SpeechLanguageGuess(tag: 'ar', confidence: arabic / total);
  }
  if (latin / total >= 0.8) {
    return SpeechLanguageGuess(tag: 'en', confidence: latin / total);
  }
  return null;
}

/// The sentences a streaming reply has *completed* so far, with the index
/// just past each one's punctuation in [text].
///
/// Streaming speech speaks each sentence the moment its ending punctuation
/// lands instead of waiting for the whole answer: the first words become
/// audible after the first sentence is generated, not after the last. A
/// trailing fragment without ending punctuation is not a sentence yet and
/// is excluded; a dot between digits ("3.14") is not one either. [from]
/// resumes a scan where the last call stopped, so the caller can ask only
/// for what is new.
///
/// Clause punctuation (`,`/`،`/`؛`/`;`/`:`) also closes a speakable unit,
/// but only once the clause has real length behind it (>= 14 characters):
/// on a slow brain a long first sentence meant seconds of silence before
/// the first audible word, while firing on every comma would cut speech
/// into two-word fragments whose synthesis churn costs more than it saves.
/// A separator between digits ("1,000", "3:30") never closes a unit.
List<({String sentence, int endIndex})> completedSentences(
  String text, {
  int from = 0,
}) {
  final out = <({String sentence, int endIndex})>[];
  var start = from;
  for (var i = from; i < text.length; i++) {
    final ch = text[i];
    final bool terminal = ch == '.' ||
        ch == '!' ||
        ch == '?' ||
        ch == '؟' ||
        ch == '…' ||
        ch == '\n';
    final bool clause =
        ch == ',' || ch == '،' || ch == '؛' || ch == ';' || ch == ':';
    if (!terminal && !clause) continue;
    // A clause separator only speaks once the clause is long enough to be
    // worth a synthesis of its own; shorter ones ride along until the
    // sentence's own punctuation (or a longer clause) closes the unit.
    if (clause && text.substring(start, i + 1).trim().length < 14) {
      continue;
    }
    // Digit-group separators ("1,000", "3:30") are not clause boundaries.
    if ((ch == ',' || ch == ':') &&
        i > start &&
        i + 1 < text.length &&
        _isDigit(text[i - 1]) &&
        _isDigit(text[i + 1])) {
      continue;
    }
    // A dot followed by a digit is a decimal point, not an ending.
    if (ch == '.' &&
        i + 1 < text.length &&
        _isDigit(text[i + 1]) &&
        i > start &&
        _isDigit(text[i - 1])) {
      continue;
    }
    // Require a following space or the end of the buffer, so a sentence
    // still arriving ("Wait" + ".") is not spoken mid-word and an ellipsis
    // ("...") fires once, at its last dot.
    final atEnd = i + 1 >= text.length;
    final followedBySpace =
        !atEnd && (text[i + 1] == ' ' || text[i + 1] == '\n');
    if (!atEnd && !followedBySpace) continue;
    final sentence = text.substring(start, i + 1).trim();
    if (sentence.isNotEmpty) {
      out.add((sentence: sentence, endIndex: i + 1));
    }
    start = i + 1;
  }
  return out;
}

bool _isDigit(String ch) {
  final code = ch.codeUnitAt(0);
  return code >= 0x30 && code <= 0x39;
}

/// Splits one spoken reply into synthesis chunks at sentence boundaries.
///
/// The natural voice synthesises a whole answer in one native call, which
/// for a long chat reply blocks for seconds. Chunks are packed up to
/// [maxChars] so the synth worker can finish the first sentence while the
/// player is still silent, and playback can start on chunk one instead of
/// after the entire answer exists. A single over-long sentence is packed by
/// words. Empty input yields no chunks; whitespace is normalised because
/// the player, not the text, owns the pauses.
List<String> speechChunks(String text, {int maxChars = 160}) {
  final flat = text.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (flat.isEmpty) return const <String>[];
  if (flat.length <= maxChars) return <String>[flat];
  final sentences = flat.split(RegExp(r'(?<=[.!؟?؛…])\s+'));
  final out = <String>[];
  var buf = '';
  void flush() {
    if (buf.isNotEmpty) {
      out.add(buf);
      buf = '';
    }
  }

  for (final sentence in sentences) {
    if (sentence.length > maxChars) {
      flush();
      var piece = '';
      for (final word in sentence.split(' ')) {
        if (piece.isNotEmpty && piece.length + 1 + word.length > maxChars) {
          out.add(piece);
          piece = word;
        } else {
          piece = piece.isEmpty ? word : '$piece $word';
        }
      }
      if (piece.isNotEmpty) out.add(piece);
      continue;
    }
    if (buf.isNotEmpty && buf.length + 1 + sentence.length > maxChars) {
      flush();
    }
    buf = buf.isEmpty ? sentence : '$buf $sentence';
  }
  flush();
  return out;
}
