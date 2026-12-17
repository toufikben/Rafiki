/// Text normalisation applied to Arabic before it reaches a speech engine.
///
/// ## Why this exists
///
/// Piper's Arabic voice (`ar_JO-kareem-medium`) is phonemized by espeak-ng,
/// and espeak-ng's Arabic frontend is the weakest part of the chain. Three
/// classes of character in real Arabic text make it produce the wrong sound
/// rather than merely an accented one:
///
/// - **Tatweel** (`ـ`, U+0640), which Arabic typesetting uses to stretch a
///   word visually. It carries no phoneme; espeak-ng treats it as a letter and
///   inserts an artefact where the stretching was.
/// - **Invisible joiners** (ZWNJ U+200C, ZWJ U+200D, BOM U+FEFF) picked up from
///   copied web text. They split a word into two tokens for the phonemizer, so
///   "مَـن" reads as two syllables with a gap.
/// - **Arabic-Indic digits** (`, ٠١٢٣٤٥٦٧٨٩` and the extended Persian
///   forms). espeak-ng's Arabic frontend does not map them to number words, so
///   "٢٠٢٦" is either skipped or read digit by digit in English. Converting to
///   ASCII digits lets the number rules run.
///
/// ## What it deliberately does not do
///
/// It does not strip harakat (the short-vowel marks). Those are the one thing
/// in the text that *improves* pronunciation: without them espeak-ng guesses
/// the vowels, and the guesses are where most of the mispronunciation comes
/// from. Removing them would make the output worse while looking like a fix.
///
/// It does not rewrite letters either — `أ`, `إ`, `آ`, `ٱ` and bare `ا` are
/// different words and folding them changes meaning, not sound.
class ArabicSpeechText {
  ArabicSpeechText._();

  /// Characters that are invisible or purely typographic and must never reach
  /// the phonemizer.
  static final RegExp _drop = RegExp(
    // Tatweel.
    '\u0640'
    // Zero-width non-joiner, zero-width joiner, word joiner, BOM.
    '|[\u200B-\u200D\u2060\uFEFF]'
    // Arabic letter mark / right-to-left mark: bidi controls, no sound.
    '|[\u061C\u200E\u200F]'
    // Soft hyphen.
    '|\u00AD',
  );

  /// Maps an Arabic-Indic or extended Arabic-Indic digit to its ASCII form.
  static int? _digit(int rune) {
    if (rune >= 0x0660 && rune <= 0x0669) return 0x30 + (rune - 0x0660);
    if (rune >= 0x06F0 && rune <= 0x06F9) return 0x30 + (rune - 0x06F0);
    return null;
  }

  /// True when [text] contains no Arabic letters, so normalising it is wasted
  /// work and the Latin path should be left untouched.
  static bool hasArabic(String text) {
    for (final rune in text.runes) {
      if ((rune >= 0x0621 && rune <= 0x063A) ||
          (rune >= 0x0641 && rune <= 0x064A) ||
          (rune >= 0x0671 && rune <= 0x06D3)) {
        return true;
      }
    }
    return false;
  }

  /// [text] with the typographic noise removed and numerals made speakable.
  ///
  /// Idempotent, and safe on a partially streamed chunk: every rule is a
  /// character substitution, never a lookup that needs the whole sentence.
  static String normalise(String text) {
    if (text.isEmpty) return text;
    var out = text.replaceAll(_drop, '');
    if (!hasArabic(out)) return out;
    final buffer = StringBuffer();
    for (final rune in out.runes) {
      final digit = _digit(rune);
      buffer.writeCharCode(digit ?? rune);
    }
    // Collapse the runs of spaces the drops can leave behind, and tidy the
    // space Arabic habitually puts before its own punctuation ("كيف حالك ؟").
    var s = buffer.toString().replaceAll(RegExp(r'[ \t]{2,}'), ' ');
    s = s.replaceAllMapped(
      RegExp(r'\s+([،؛؟.!])'),
      (m) => m.group(1)!,
    );
    return s.trim();
  }

  /// The speed multiplier applied on top of the user's rate for Arabic.
  ///
  /// Piper's Arabic model speaks noticeably slower than its English one for
  /// the same `speed` value, because Arabic words carry more phonemes per
  /// word and the model was trained on slower read-aloud material. 1.12 is the
  /// smallest bump that made the two voices feel like the same speaker on the
  /// test phone; it is a constant rather than a setting because the setting
  /// people already have is the rate slider, and this is the offset between
  /// the two models behind it.
  static const double speedFactor = 1.12;
}
