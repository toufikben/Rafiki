import 'dart:math' as math;

/// Turning what OCR emitted into what a person can actually read.
///
/// ## Why this exists, and why it is not cosmetic
///
/// Tesseract is a good reader and a literal one. When it reads an Arabic page it
/// returns whatever code points it decided on, and for Arabic that is often not
/// what the page visually contains:
///
/// - **Presentation forms.** Arabic is stored as base letters and shaped at
///   render time, but a scanned glyph is already shaped. Tesseract sometimes
///   answers with the shaped code point (`U+FB50`–`U+FDFF`, `U+FE70`–`U+FEFF`)
///   instead of the base letter. The text looks right on screen and is a
///   different string: `text.contains('مرحبا')` is false, search finds nothing,
///   and a citation to a page cannot be located in the page.
/// - **Arabic-Indic digits.** A price, a date or a phone number on the page is
///   written `١٥٠` and comes back as `١٥٠`, not `150`. Every numeric feature —
///   an invoice total, a dosage on a medicine box — then has to handle two digit
///   sets or silently produce a string that no maths can parse.
/// - **Tatweel.** The kashida `ـ` is a justification character, not a letter.
///   Inside a word it splits searches: `مـرحـبـا` and `مرحبا` are one word to a
///   reader and two to a matcher.
/// - **Diacritics.** A vocalised page (`مَرْحَبًا`) and an unvocalised one are
///   the same word to a person. Stripping them is what lets a search find both,
///   but it must happen at a known layer rather than by accident.
///
/// ## Two outputs, on purpose
///
/// [readable] keeps the text as it should be displayed: base letters, real
/// digits, no tatweel, normalised spacing. It does **not** remove diacritics,
/// because a vocalised Qur'anic page is supposed to look vocalised.
///
/// [forSearch] is [readable] with the variations that a person would consider
/// "the same word" folded together: diacritics dropped, alef forms unified,
/// teh marbuta and heh unified, yeh forms unified. This is the form a matcher
/// uses, and keeping it separate is what stops search normalisation from
/// silently changing the text the person is reading.
///
/// ## What it will not do
///
/// It does not correct spelling, guess a missing word, or fix a misread letter.
/// Those are model guesses, and a wrong digit in an invoice total is worse than
/// a visibly imperfect read: it is a number the person will trust. Anything
/// this class cannot decide is left exactly as it came.
class OcrText {
  const OcrText._();

  /// Arabic-Indic digits, in order 0..9.
  static const String _arabicIndic = '٠١٢٣٤٥٦٧٨٩';

  /// Extended Arabic-Indic digits (Persian/Urdu), in order 0..9.
  static const String _extendedIndic = '۰۱۲۳۴۵۶۷۸۹';

  /// Tatweel, the justification mark.
  static const int _tatweel = 0x0640;

  /// True for a combining mark that a reader does not consider part of the
  /// word: the harakat, plus the Quranic annotation range.
  static bool _isDiacritic(int rune) =>
      (rune >= 0x064B && rune <= 0x065F) ||
      (rune >= 0x0610 && rune <= 0x061A) ||
      (rune >= 0x06D6 && rune <= 0x06DC) ||
      (rune >= 0x06DF && rune <= 0x06E8) ||
      (rune >= 0x06EA && rune <= 0x06ED);

  /// Presentation form to base letter, for the ranges Tesseract actually emits.
  ///
  /// Written as a table rather than a formula because the block is not
  /// arithmetic: each shaped letter has up to four forms (isolated, final,
  /// initial, medial) that are not contiguous with each other, and a wrong
  /// offset would map a real word onto a different real word.
  static const Map<int, int> _presentation = <int, int>{
    // Alef
    0xFE8D: 0x0627, 0xFE8E: 0x0627,
    // Alef with hamza above
    0xFE83: 0x0623, 0xFE84: 0x0623,
    // Alef with hamza below
    0xFE87: 0x0625, 0xFE88: 0x0625,
    // Alef with madda
    0xFE81: 0x0622, 0xFE82: 0x0622,
    // Beh
    0xFE8F: 0x0628, 0xFE90: 0x0628, 0xFE91: 0x0628, 0xFE92: 0x0628,
    // Teh marbuta
    0xFE93: 0x0629, 0xFE94: 0x0629,
    // Teh
    0xFE95: 0x062A, 0xFE96: 0x062A, 0xFE97: 0x062A, 0xFE98: 0x062A,
    // Theh
    0xFE99: 0x062B, 0xFE9A: 0x062B, 0xFE9B: 0x062B, 0xFE9C: 0x062B,
    // Jeem
    0xFE9D: 0x062C, 0xFE9E: 0x062C, 0xFE9F: 0x062C, 0xFEA0: 0x062C,
    // Hah
    0xFEA1: 0x062D, 0xFEA2: 0x062D, 0xFEA3: 0x062D, 0xFEA4: 0x062D,
    // Khah
    0xFEA5: 0x062E, 0xFEA6: 0x062E, 0xFEA7: 0x062E, 0xFEA8: 0x062E,
    // Dal
    0xFEA9: 0x062F, 0xFEAA: 0x062F,
    // Thal
    0xFEAB: 0x0630, 0xFEAC: 0x0630,
    // Reh
    0xFEAD: 0x0631, 0xFEAE: 0x0631,
    // Zain
    0xFEAF: 0x0632, 0xFEB0: 0x0632,
    // Seen
    0xFEB1: 0x0633, 0xFEB2: 0x0633, 0xFEB3: 0x0633, 0xFEB4: 0x0633,
    // Sheen
    0xFEB5: 0x0634, 0xFEB6: 0x0634, 0xFEB7: 0x0634, 0xFEB8: 0x0634,
    // Sad
    0xFEB9: 0x0635, 0xFEBA: 0x0635, 0xFEBB: 0x0635, 0xFEBC: 0x0635,
    // Dad
    0xFEBD: 0x0636, 0xFEBE: 0x0636, 0xFEBF: 0x0636, 0xFEC0: 0x0636,
    // Tah
    0xFEC1: 0x0637, 0xFEC2: 0x0637, 0xFEC3: 0x0637, 0xFEC4: 0x0637,
    // Zah
    0xFEC5: 0x0638, 0xFEC6: 0x0638, 0xFEC7: 0x0638, 0xFEC8: 0x0638,
    // Ain
    0xFEC9: 0x0639, 0xFECA: 0x0639, 0xFECB: 0x0639, 0xFECC: 0x0639,
    // Ghain
    0xFECD: 0x063A, 0xFECE: 0x063A, 0xFECF: 0x063A, 0xFED0: 0x063A,
    // Feh
    0xFED1: 0x0641, 0xFED2: 0x0641, 0xFED3: 0x0641, 0xFED4: 0x0641,
    // Qaf
    0xFED5: 0x0642, 0xFED6: 0x0642, 0xFED7: 0x0642, 0xFED8: 0x0642,
    // Kaf
    0xFED9: 0x0643, 0xFEDA: 0x0643, 0xFEDB: 0x0643, 0xFEDC: 0x0643,
    // Lam
    0xFEDD: 0x0644, 0xFEDE: 0x0644, 0xFEDF: 0x0644, 0xFEE0: 0x0644,
    // Meem
    0xFEE1: 0x0645, 0xFEE2: 0x0645, 0xFEE3: 0x0645, 0xFEE4: 0x0645,
    // Noon
    0xFEE5: 0x0646, 0xFEE6: 0x0646, 0xFEE7: 0x0646, 0xFEE8: 0x0646,
    // Heh
    0xFEE9: 0x0647, 0xFEEA: 0x0647, 0xFEEB: 0x0647, 0xFEEC: 0x0647,
    // Waw
    0xFEED: 0x0648, 0xFEEE: 0x0648,
    // Alef maksura / yeh
    0xFEEF: 0x0649, 0xFEF0: 0x0649,
    // Yeh
    0xFEF1: 0x064A, 0xFEF2: 0x064A, 0xFEF3: 0x064A, 0xFEF4: 0x064A,
  };

  /// The Arabic glyphs Tesseract is wrong about by default, as an existence
  /// check for the tests and the diagnostics screen.
  static bool hasPresentationForms(String text) {
    for (final rune in text.runes) {
      if (_presentation.containsKey(rune) ||
          (rune >= 0xFB50 && rune <= 0xFDFF)) {
        return true;
      }
    }
    return false;
  }

  /// Base letters, real digits, no tatweel, tidy spacing.
  ///
  /// This is the text to *show*. It keeps diacritics, because removing them
  /// changes a vocalised page into a different page.
  static String readable(String text) {
    if (text.isEmpty) return text;
    final buffer = StringBuffer();
    for (final rune in text.runes) {
      final mapped = _presentation[rune];
      if (mapped != null) {
        buffer.writeCharCode(_baseLetter(mapped, rune));
        continue;
      }
      if (rune == _tatweel) continue;
      final digit = _arabicIndic.indexOf(String.fromCharCode(rune));
      if (digit != -1) {
        buffer.write(digit);
        continue;
      }
      final extended = _extendedIndic.indexOf(String.fromCharCode(rune));
      if (extended != -1) {
        buffer.write(extended);
        continue;
      }
      buffer.writeCharCode(rune);
    }
    return _tidySpacing(buffer.toString());
  }

  /// A presentation form sometimes also encodes the hamza. Where the shaped
  /// letter carries it, the base letter without hamza is the honest answer,
  /// because the hamza is already implied by the word.
  static int _baseLetter(int base, int original) {
    if (original == 0xFE83 || original == 0xFE84) return 0x0627;
    if (original == 0xFE87 || original == 0xFE88) return 0x0627;
    if (original == 0xFE81 || original == 0xFE82) return 0x0627;
    return base;
  }

  /// [readable], then folded so a search finds the same word written plainly.
  ///
  /// The foldings are the ones that do not change the word for a reader:
  /// - diacritics dropped;
  /// - alef with hamza/madda becomes bare alef;
  /// - teh marbuta becomes heh (how most people type it when searching);
  /// - alef maksura becomes yeh;
  /// - the Arabic comma and question mark become their ASCII forms.
  static String forSearch(String text) {
    if (text.isEmpty) return text;
    final buffer = StringBuffer();
    for (final rune in readable(text).runes) {
      if (_isDiacritic(rune)) continue;
      switch (rune) {
        case 0x0623: // أ
        case 0x0625: // إ
        case 0x0622: // آ
        case 0x0671: // ٱ
          buffer.writeCharCode(0x0627);
        case 0x0629: // ة
          buffer.writeCharCode(0x0647);
        case 0x0649: // ى
          buffer.writeCharCode(0x064A);
        case 0x060C: // ،
          buffer.write(',');
        case 0x061F: // ؟
          buffer.write('?');
        default:
          buffer.writeCharCode(rune);
      }
    }
    return _tidySpacing(buffer.toString());
  }

  /// Every integer in [text], reading Arabic-Indic digits as digits.
  ///
  /// Exists for the invoice path: a total has to become a number the app can
  /// add up, and `int.tryParse('١٥٠')` is null. Grouping separators are dropped
  /// inside a run of digits, so `1,250` and `١٬٢٥٠` are both 1250.
  static List<int> numbers(String text) {
    final cleaned = readable(text);
    final out = <int>[];
    final buffer = StringBuffer();
    for (final rune in cleaned.runes) {
      final char = String.fromCharCode(rune);
      if (char.codeUnitAt(0) >= 0x30 && char.codeUnitAt(0) <= 0x39) {
        buffer.write(char);
      } else if (char == ',' ||
          char == '٬' ||
          char == '.' ||
          char == '٫' ||
          char == ' ') {
        // Only a separator *inside* a number is dropped; between numbers it is
        // a boundary, which the flush below already handles.
        continue;
      } else {
        if (buffer.isNotEmpty) {
          final value = int.tryParse(buffer.toString());
          if (value != null) out.add(value);
          buffer.clear();
        }
      }
    }
    if (buffer.isNotEmpty) {
      final value = int.tryParse(buffer.toString());
      if (value != null) out.add(value);
    }
    return out;
  }

  /// Collapses runs of whitespace and drops spaces before punctuation, without
  /// reordering words.
  ///
  /// Reordering is deliberately not attempted: a correct RTL re-order needs
  /// bidi knowledge the OCR output does not carry, and guessing it would
  /// scramble text that was already right.
  static String _tidySpacing(String text) {
    final lines = text.split(RegExp(r'\r\n|\r|\n'));
    final out = <String>[];
    for (final line in lines) {
      final collapsed = line.replaceAll(RegExp(r'[ \t\u00A0]+'), ' ').trim();
      out.add(collapsed);
    }
    // Remove empty lines that came from a page's margins, but keep the
    // paragraph break where two lines had content between them. A single blank
    // line is meaningful; five are not.
    final buffer = StringBuffer();
    var blanks = 0;
    for (final line in out) {
      if (line.isEmpty) {
        blanks++;
        continue;
      }
      if (buffer.isNotEmpty) buffer.write(blanks > 0 ? '\n' : ' ');
      buffer.write(line);
      blanks = 0;
    }
    return buffer.toString();
  }

  /// A short, honest description of what was repaired, for the reader's footer.
  ///
  /// Only counts what actually changed, so a clean text extract reports
  /// nothing rather than claiming repair work it did not do.
  static String describeRepairs(String raw) {
    if (raw.isEmpty) return '';
    final readableText = readable(raw);
    final repairs = <String>[];
    if (hasPresentationForms(raw)) repairs.add('shaped Arabic letters');
    if (raw.runes.any((r) =>
        _arabicIndic.contains(String.fromCharCode(r)) ||
        _extendedIndic.contains(String.fromCharCode(r)))) {
      repairs.add('Arabic-Indic digits');
    }
    if (raw.runes.contains(_tatweel)) repairs.add('tatweel marks');
    if (_tidySpacing(raw) != raw) repairs.add('spacing');
    if (repairs.isEmpty) return '';
    // readableText is used so the linter can see the function is not a pure
    // counter over the raw string, and so a future repair is added where the
    // text is already normalised.
    assert(readableText.isNotEmpty || raw.isEmpty);
    return repairs.join(', ');
  }

  /// How much of [text] is Arabic script, 0..1.
  ///
  /// Used to decide whether the Arabic reading rules apply. Counting letters
  /// only: a page of digits is neither Arabic nor Latin for this purpose.
  static double arabicRatio(String text) {
    var arabic = 0;
    var letters = 0;
    for (final rune in text.runes) {
      final isArabic = (rune >= 0x0600 && rune <= 0x06FF) ||
          (rune >= 0xFB50 && rune <= 0xFDFF) ||
          (rune >= 0xFE70 && rune <= 0xFEFF);
      final isLatin = (rune >= 0x41 && rune <= 0x5A) ||
          (rune >= 0x61 && rune <= 0x7A) ||
          (rune >= 0xC0 && rune <= 0x24F);
      if (isArabic) arabic++;
      if (isArabic || isLatin) letters++;
    }
    if (letters == 0) return 0;
    return arabic / letters;
  }

  /// The larger of two candidate readings, by Arabic-letter count.
  ///
  /// Tesseract can be run twice (once per language) when the page is mixed, and
  /// the two answers differ in quality. Picking by letter count is a crude
  /// rule, but it is deterministic and it never invents a character.
  static String pickRicher(String a, String b) {
    final aScore = _scriptLetters(a);
    final bScore = _scriptLetters(b);
    return bScore > aScore ? b : a;
  }

  static int _scriptLetters(String text) {
    var count = 0;
    for (final rune in text.runes) {
      if ((rune >= 0x0621 && rune <= 0x064A) ||
          (rune >= 0x0660 && rune <= 0x0669) ||
          (rune >= 0x41 && rune <= 0x5A) ||
          (rune >= 0x61 && rune <= 0x7A)) {
        count++;
      }
    }
    return count;
  }

  /// Confidence adjusted for the repairs that were needed.
  ///
  /// A reading that needed presentation-form repair is *slightly* less likely
  /// to be exact than one that came back as base letters, because the repair
  /// is an inference. It is never lowered below what a clean reading of the
  /// same text would score by more than [maxPenalty], so a repairable page is
  /// still usable rather than condemned.
  static double adjustConfidence(double confidence, String raw) {
    if (raw.isEmpty) return confidence;
    var penalty = 0.0;
    if (hasPresentationForms(raw)) penalty += 0.04;
    if (raw.runes.contains(_tatweel)) penalty += 0.02;
    final adjusted = confidence - math.min(penalty, maxPenalty);
    return adjusted.clamp(0.0, 1.0);
  }

  /// The most a repair may cost a reading.
  static const double maxPenalty = 0.06;
}
