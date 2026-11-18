enum ChatLanguage {
  arabic('ar'),
  english('en'),
  unknown('auto');

  const ChatLanguage(this.code);
  final String code;
}

/// Lightweight offline language detector for short pet-chat messages.
/// It intentionally uses script counts instead of locale or network APIs.
class ChatLanguageDetector {
  /// Arabic **letters**, excluding the punctuation that shares the block.
  ///
  /// The first version counted the whole U+0600–U+06FF range, which includes
  /// "؟" (U+061F), "،" (U+060C) and the Arabic-Indic digits. A message that
  /// was nothing but "؟" therefore scored as Arabic, and — worse — a reply
  /// whose only Arabic was a question mark passed `ReplyGuard.mostlyArabic`,
  /// so an English sentence ending in "؟" was accepted as Arabic. The ranges
  /// here are the ones `ReplyGuard` counts, so the detector and the guard
  /// cannot disagree about what "Arabic" means.
  static bool _isArabicLetter(int rune) =>
      (rune >= 0x0621 && rune <= 0x063a) ||
      (rune >= 0x0641 && rune <= 0x064a) ||
      (rune >= 0x0671 && rune <= 0x06d3) ||
      (rune >= 0x06fa && rune <= 0x06ff) ||
      (rune >= 0x0750 && rune <= 0x077f) ||
      (rune >= 0x08a0 && rune <= 0x08ff);

  static ChatLanguage detect(String text) {
    var arabic = 0;
    var latin = 0;
    for (final rune in text.runes) {
      if (_isArabicLetter(rune)) {
        arabic++;
      } else if ((rune >= 0x0041 && rune <= 0x005a) ||
          (rune >= 0x0061 && rune <= 0x007a)) {
        latin++;
      }
    }
    if (arabic == 0 && latin == 0) return ChatLanguage.unknown;
    if (arabic > latin) return ChatLanguage.arabic;
    if (latin > arabic) return ChatLanguage.english;
    return ChatLanguage.unknown;
  }
}
