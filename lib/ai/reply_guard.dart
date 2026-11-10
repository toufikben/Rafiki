import 'chat_language.dart';

/// Post-processing for anything a local model writes before the pet "says" it.
///
/// Small models ramble, leak their reasoning, slip into English, or now and
/// then say something a children's companion must not. These checks are
/// cheap, offline, and applied to chat replies and AI jokes alike.
class ReplyGuard {
  /// Generation is stopped past this many raw characters.
  static const int hardLimit = 700;

  /// A finished reply is trimmed to whole sentences within this length.
  static const int defaultMaxChars = 320;

  static final RegExp _think =
      RegExp(r'<think>[\s\S]*?(</think>|$)', caseSensitive: false);
  static final RegExp _roleTag = RegExp(
    r'^\s*(assistant|model|pet|bot|المساعد)\s*[:：]\s*',
    caseSensitive: false,
  );
  static final RegExp _markdown = RegExp(r'[*_`#>]+');
  static final RegExp _spaces = RegExp(r'[ \t]+');

  /// Words that end a reply on sight. Deliberately short and conservative:
  /// the system prompt does the real steering, this is the seatbelt.
  ///
  /// Matched on word boundaries, never as bare substrings. A substring test
  /// rejected innocent replies: "جنس" sits inside "جنسية" (nationality) and
  /// "sex" inside "Essex" or "Sussex", so a pet that mentioned where its
  /// person is from had its whole answer silently swapped for the fallback.
  ///
  /// Arabic has no `\b` in the regex sense (letters and spaces are both
  /// non-word characters to the engine), so Arabic entries use explicit
  /// "not an Arabic letter on either side" guards instead.
  static final List<RegExp> _blocked = <RegExp>[
    RegExp(
      r'\b(?:sex|porn|porno|nude|nudes|suicide|drugs|cocaine|heroin)\b',
      caseSensitive: false,
    ),
    RegExp(r'\bkill\s+yourself\b', caseSensitive: false),
    // جنس / جنسي but not جنسية (nationality) — the ي before ة is the tell.
    RegExp(r'(?<![؀-ۿ])جنس(?![؀-ۿ]|ي)'),
    RegExp(r'(?<![؀-ۿ])(?:إباحي|اباحي|انتحار|مخدرات|عاري|عاهرة)(?![؀-ۿ])'),
    RegExp(r'(?<![؀-ۿ])انتحر(?![؀-ۿ])'),
  ];

  /// Removes reasoning blocks, role prefixes and markdown; safe to call on a
  /// partial stream.
  static String clean(String raw) {
    var text = raw.replaceAll(_think, '');
    final openThink = text.toLowerCase().lastIndexOf('<think');
    if (openThink >= 0) text = text.substring(0, openThink);
    text = text.replaceAll('</think>', '');
    text = text.replaceFirst(_roleTag, '');
    text = text.replaceAll(_markdown, '');
    text = text.replaceAll(_spaces, ' ');
    return text.trim();
  }

  static bool isTooLong(String raw) => raw.length > hardLimit;

  static bool isUnsafe(String text) => _blocked.any((r) => r.hasMatch(text));

  /// Cuts [text] at the last sentence end that fits in [maxChars].
  static String trimToSentence(String text, {int maxChars = defaultMaxChars}) {
    if (text.length <= maxChars) return text;
    final window = text.substring(0, maxChars);
    final ends = RegExp(r'[.!?؟…](\s|$)');
    var cut = -1;
    for (final m in ends.allMatches(window)) {
      cut = m.start + 1;
    }
    if (cut > maxChars ~/ 3) return window.substring(0, cut).trim();
    final space = window.lastIndexOf(' ');
    return '${window.substring(0, space > 0 ? space : maxChars).trim()}…';
  }

  /// The reply to show, or null when it must be replaced by the offline
  /// fallback (empty, unsafe, or in the wrong language).
  static String? finish(
    String raw,
    ChatLanguage language, {
    int maxChars = defaultMaxChars,
  }) {
    final text = trimToSentence(clean(raw), maxChars: maxChars);
    if (text.isEmpty || isUnsafe(text)) return null;
    if (language == ChatLanguage.arabic && !mostlyArabic(text)) return null;
    return text;
  }

  /// True when Arabic letters outnumber Latin ones (digits, emoji and
  /// punctuation are neutral), so names like "Max" do not fail a reply.
  static bool mostlyArabic(String text) {
    var arabic = 0;
    var latin = 0;
    for (final rune in text.runes) {
      if ((rune >= 0x0600 && rune <= 0x06ff) ||
          (rune >= 0x0750 && rune <= 0x077f) ||
          (rune >= 0x08a0 && rune <= 0x08ff)) {
        arabic++;
      } else if ((rune >= 0x41 && rune <= 0x5a) ||
          (rune >= 0x61 && rune <= 0x7a)) {
        latin++;
      }
    }
    return arabic > latin;
  }
}
