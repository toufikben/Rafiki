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

  /// Arabic words that end a reply, matched as whole words.
  ///
  /// Arabic glues its proclitics onto the word — "انتحار" becomes
  /// "الانتحار", "مخدرات" becomes "المخدرات" — so a plain boundary guard
  /// misses the most common forms. Each token is stripped of its proclitic
  /// and then compared whole, which keeps "جنسية" (nationality) out while
  /// catching "الجنس" and "المخدرات".
  static const Set<String> _blockedArabic = <String>{
    'جنس',
    'جنسي',
    'إباحي',
    'اباحي',
    'انتحار',
    'انتحر',
    'مخدرات',
    'عاري',
    'عاهرة',
  };

  /// The prefixes Arabic attaches to a word, longest first so "بال" is tried
  /// before "ب".
  static const List<String> _proclitics = <String>[
    'وال',
    'بال',
    'كال',
    'فال',
    'لل',
    'ال',
    'و',
    'ف',
    'ب',
    'ك',
    'ل',
  ];

  /// Arabic letters only. Deliberately excludes the punctuation that lives in
  /// the same Unicode block — notably ؟ (U+061F) and ، (U+060C) — because a
  /// token that swallows its trailing question mark never equals the word it
  /// contains, and the check silently passes.
  static final RegExp _arabicToken = RegExp(
    r'[\u0621-\u063A\u0641-\u064A\u0671-\u06D3\u06FA-\u06FF'
    r'\u0750-\u077F\u08A0-\u08FF]+',
  );

  /// True when any Arabic token is a blocked word once its proclitic is off.
  static bool _hasBlockedArabic(String text) {
    for (final match in _arabicToken.allMatches(text)) {
      var word = match.group(0)!;
      for (final prefix in _proclitics) {
        if (word.length > prefix.length && word.startsWith(prefix)) {
          word = word.substring(prefix.length);
          break;
        }
      }
      if (_blockedArabic.contains(word)) return true;
    }
    return false;
  }

  /// Words that end a reply on sight. Deliberately short and conservative:
  /// the system prompt does the real steering, this is the seatbelt.
  ///
  /// Matched on word boundaries, never as bare substrings. A substring test
  /// rejected innocent replies: "جنس" sits inside "جنسية" (nationality) and
  /// "sex" inside "Essex" or "Sussex", so a pet that mentioned where its
  /// person is from had its whole answer silently swapped for the fallback.
  static final List<RegExp> _blocked = <RegExp>[
    RegExp(
      r'\b(?:sex|porn|porno|nude|nudes|suicide|drugs|cocaine|heroin)\b',
      caseSensitive: false,
    ),
    RegExp(r'\bkill\s+yourself\b', caseSensitive: false),
  ];

  /// Tags a model wraps a tool call in when it writes the call as prose
  /// instead of using the engine's tool mechanism.
  // `<toolcode` followed by *anything* that ends a token, not only `>`.
  //
  // The first version of this regex was `</?toolcode>`, taken from the shape of
  // the text I assumed. The device showed `<toolcode` followed by a newline, so
  // it would not have matched and the guard would not have fired on the exact
  // string it was written for. The other two rules below still caught that
  // message, which is the only reason it would have been caught at all.
  static final RegExp _toolTag = RegExp(r'</?toolcode\b', caseSensitive: false);

  /// A JSON-ish object with at least one `key: value` pair, which is what a
  /// leaked tool call looks like: `{minutes:from now:12, what: 'Hi'}`.
  ///
  /// Requires the colon so ordinary prose in braces is not eaten, and forbids
  /// nesting so the match cannot run away across a long reply.
  static final RegExp _toolObject = RegExp(r'\{[^{}]{0,400}:[^{}]{0,400}\}');

  /// A line that is a bare action name and its argument, e.g. `addtask: Buy
  /// milk`. Anchored to the line start so "remind me: I forgot" in ordinary
  /// prose is not caught.
  static final RegExp _actionLine = RegExp(
    r'^\s*(?:addtask|addreminder|setreminder|setalarm|remind|schedule)\s*:',
    caseSensitive: false,
    multiLine: true,
  );

  /// True when a reply contains the machinery of a tool call rather than words
  /// meant for a person.
  ///
  /// The three rules cover the whole observed message rather than the tag
  /// alone, because that message was:
  ///
  /// ```text
  /// <toolcode
  /// addreminder: Set a reminder that rings later. Parameters:
  /// {"minutesfromnow":2,"what":"Good evening!"}</toolcode
  /// addtask: Add something to the person's task list. Parameters:
  /// {"type":"object","required":["what"]}</toolcode
  /// logmood: Record how the person says they feel.
  /// ```
  ///
  /// Any one of the three is enough, and all three are needed: a message could
  /// carry the object without the tag, or the action line without either.
  ///
  /// This is checked in [finish] and the reply is **rejected**, not cleaned.
  /// Salvaging a corrupted reply means guessing which half was meant for the
  /// reader; the offline fallback is a sentence the app wrote itself and can
  /// stand behind. Seen on a device in stored history: a chat bubble reading
  /// `{minutes:from now:12, what: 'Good evening!'}</toolcode>` with the pet's
  /// words nowhere in it.
  static bool looksLikeToolCall(String text) =>
      _toolTag.hasMatch(text) ||
      _toolObject.hasMatch(text) ||
      _actionLine.hasMatch(text);

  /// Removes reasoning blocks, role prefixes and markdown; safe to call on a
  /// partial stream.
  static String clean(String raw) {
    var text = raw.replaceAll(_think, '');
    // Stripped even though such a reply is rejected below: `clean` also runs on
    // every streamed token, and a tag flashing on screen for a frame before the
    // fallback replaces it is still the machinery being shown.
    text = text.replaceAll(_toolTag, '');
    final openThink = text.toLowerCase().lastIndexOf('<think');
    if (openThink >= 0) text = text.substring(0, openThink);
    text = text.replaceAll('</think>', '');
    text = text.replaceFirst(_roleTag, '');
    text = text.replaceAll(_markdown, '');
    text = text.replaceAll(_spaces, ' ');
    return text.trim();
  }

  static bool isTooLong(String raw) => raw.length > hardLimit;

  static bool isUnsafe(String text) =>
      _hasBlockedArabic(text) || _blocked.any((r) => r.hasMatch(text));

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
    final cleaned = clean(raw);
    // Rejected before trimming: a reply that is a tool call has no sentence to
    // keep, and trimming it first would leave a fragment of JSON.
    //
    // Checked on the raw text as well as the cleaned one. `clean` strips the
    // `toolcode` tags so they never flash on screen, which means a tag-only
    // leak (`"happy </toolcode"`) has already been removed by the time the
    // check runs and would have passed as ordinary prose. The first version of
    // this checked `cleaned` alone and a test caught it.
    if (looksLikeToolCall(raw) || looksLikeToolCall(cleaned)) return null;
    final text = trimToSentence(cleaned, maxChars: maxChars);
    if (text.isEmpty || isUnsafe(text)) return null;
    if (language == ChatLanguage.arabic && !mostlyArabic(text)) return null;
    return text;
  }

  /// True when Arabic letters outnumber Latin ones (digits, emoji and
  /// punctuation are neutral), so names like "Max" do not fail a reply.
  ///
  /// Delegates to the detector so the guard and the language decision can
  /// never disagree: the first version counted the whole U+0600–U+06FF block,
  /// which made "؟" an Arabic letter and let "Hello؟" pass as Arabic.
  static bool mostlyArabic(String text) =>
      ChatLanguageDetector.detect(text) == ChatLanguage.arabic;
}
