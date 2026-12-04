/// Which of the shipped OCR languages a page is written in, guessed from the
/// letters the reading actually contains.
///
/// ## Why this exists
///
/// The app ships eight Tesseract models and reads every page with the one the
/// person picked, defaulting to the app's own language. That default is right
/// most of the time and wrong in the one case that matters: a Persian page read
/// by the Arabic model does not degrade gracefully. Persian has four letters
/// Arabic does not, and the Arabic model maps each to the nearest Arabic letter,
/// so the word is not misspelled — it is a different word that looks like it
/// worked.
///
/// The eight models are already in the APK, so the fix costs no download: read
/// the page, look at which script's exclusive letters appear, and say so before
/// the reading is presented as Arabic.
///
/// ## What it does not do
///
/// It does not read the page again and does not replace the person's choice. It
/// is a hint with a confidence, produced from the text that came back, and the
/// screen offers it as a suggestion. Guessing the language *instead* of asking
/// is what the old code was criticised for; this is the opposite — it notices
/// when the answer looks wrong.
///
/// ## Why the letters, not a model
///
/// The discriminating signal is exact and small: Persian and Urdu have letters
/// Arabic simply does not (پ چ ژ گ, and Urdu's ٹ ڈ ڑ ں ھ ے ۓ). One of those
/// letters on the page is proof of the script, not a statistical hint, and no
/// model is needed to see it. A model would also be wrong more often, because
/// religious and legal Arabic pages contain Persian loanwords.
class OcrLanguageGuess {
  const OcrLanguageGuess({
    required this.code,
    required this.confidence,
    required this.evidence,
  });

  /// One of `OpticalReader.shipped`'s codes.
  final String code;

  /// 0..1. High only when the evidence is a script-exclusive letter.
  final double confidence;

  /// Which letters decided it, for the diagnostics report and for the test that
  /// pins the behaviour.
  final String evidence;

  bool get isConfident => confidence >= 0.6;
}

/// Guesses the script of a page from its letters.
class OcrLanguageDetector {
  const OcrLanguageDetector();

  /// Letters that exist in Persian and in Arabic, so their presence says nothing.
  ///
  /// The test is deliberately about *exclusive* letters only. A shared letter
  /// counts for every script that has it, which is every script here, and a
  /// detector that counts shared letters calls everything Arabic.
  static const Map<String, String> _exclusive = {
    // Persian: peh, tcheh, jeh, gaf. Arabic has none of them. Urdu has all four
    // plus its own retroflex set, so a page with only these four is Persian.
    'fas': 'پچژگ',
    // Urdu adds retroflex and aspirated letters on top of Persian's.
    'urd': 'ٹڈڑںھۓے',
  };

  /// Letters that are strong evidence of Arabic when no Persian or Urdu
  /// exclusive letter is present.
  static const String _arabicOnly = 'ية';

  /// Letters that are Latin, which rules out all three Arabic-script models.
  static const String _latin = 'abcdefghijklmnopqrstuvwxyz';

  OcrLanguageGuess? guess(String text) {
    if (text.trim().isEmpty) return null;

    var persian = 0;
    var urdu = 0;
    final persianSeen = StringBuffer();
    final urduSeen = StringBuffer();

    for (final rune in text.runes) {
      final char = String.fromCharCode(rune);
      final persianSet = _exclusive['fas']!;
      if (persianSet.contains(char)) {
        persian++;
        if (persianSeen.length < 8) persianSeen.write(char);
      }
      final urduSet = _exclusive['urd']!;
      if (urduSet.contains(char)) {
        urdu++;
        if (urduSeen.length < 8) urduSeen.write(char);
      }
    }

    // Urdu is tested first because its exclusive set contains Persian's, so a
    // page with both is Urdu. A page with only the four shared-with-Persian
    // letters is Persian.
    if (urdu > 0) {
      return OcrLanguageGuess(
        code: 'urd',
        // More than a stray glyph means the page really is Urdu; a single one
        // could be a misread of a shared letter.
        confidence: urdu >= 2 ? 0.9 : 0.6,
        evidence: urduSeen.toString(),
      );
    }
    if (persian > 0) {
      return OcrLanguageGuess(
        code: 'fas',
        confidence: persian >= 2 ? 0.9 : 0.6,
        evidence: persianSeen.toString(),
      );
    }

    // A page with Arabic letters and none of the exclusive ones is Arabic with
    // real confidence, because the alternative scripts would have left a mark.
    final arabicCount =
        text.runes.where((r) => r >= 0x0600 && r <= 0x06FF).length;
    if (arabicCount >= 10) {
      final hasArabicMarker =
          _arabicOnly.runes.any((r) => text.contains(String.fromCharCode(r)));
      return OcrLanguageGuess(
        code: 'ara',
        confidence: hasArabicMarker ? 0.8 : 0.65,
        evidence:
            hasArabicMarker ? 'teh marbuta / yeh' : '$arabicCount letters',
      );
    }

    // Latin pages: the app cannot tell French from German from Spanish without
    // reading words, and guessing between them would be a coin toss presented as
    // a finding. Reported as unknown rather than as the first Latin model.
    final latinCount = text
        .toLowerCase()
        .runes
        .where((r) => _latin.contains(String.fromCharCode(r)))
        .length;
    if (latinCount >= 20) {
      return const OcrLanguageGuess(
        code: 'eng',
        confidence: 0.4,
        evidence: 'latin letters only',
      );
    }

    return null;
  }

  /// True when [guess] disagrees with [chosen] strongly enough that reading the
  /// page again is worth offering.
  ///
  /// Only a confident guess that names a different script counts. A low
  /// confidence English guess against a French choice is not evidence of
  /// anything, and offering a re-read on it would train a person to ignore the
  /// suggestion.
  bool suggestsReread(OcrLanguageGuess? guess, String chosen) {
    if (guess == null) return false;
    if (!guess.isConfident) return false;
    if (guess.code == chosen) return false;
    return true;
  }
}

/// Counts how often the detector was consulted and how often it disagreed.
///
/// ## Why a counter and not a log
///
/// The detector's value is entirely in whether it ever fires in the field. A
/// feature that guesses a script and is wrong every time is worse than none, and
/// a feature that never fires is dead weight. Neither can be told from a test
/// suite; both can be told from three numbers in the diagnostics report, which is
/// where the person already goes when something reads wrong.
///
/// Counters are process-wide and never persisted, because they describe this run
/// of the app and not a history.
class OcrLanguageStats {
  OcrLanguageStats._();

  static int reads = 0;
  static int guesses = 0;
  static int disagreements = 0;

  /// Called once per page read, with the guess that was produced and the
  /// language that was actually used.
  static void record({OcrLanguageGuess? guess, required String chosen}) {
    reads++;
    if (guess == null) return;
    guesses++;
    if (const OcrLanguageDetector().suggestsReread(guess, chosen)) {
      disagreements++;
    }
  }

  /// One line for the diagnostics report. Deliberately says "no pages read" when
  /// nothing has happened, rather than printing zeroes that look like a failure.
  static String describe() {
    if (reads == 0) return 'no pages read this session';
    return '$reads page(s) read, $guesses script guess(es), '
        '$disagreements suggested a different language';
  }

  /// For tests, which must not depend on what ran before them.
  static void reset() {
    reads = 0;
    guesses = 0;
    disagreements = 0;
  }
}
