import 'dart:convert';

import 'chat_language.dart';

/// Which rule refused a reply.
///
/// Every one of these is a different bug with a different fix, and the log used
/// to collapse them all into "unusable": a reply in the wrong language means
/// the model or the detector is wrong, an echo means the model cannot follow
/// instructions, and an empty reply means generation died. One line in the
/// diagnostics report now says which.
enum ReplyRejection {
  /// Nothing was produced, or nothing survived cleaning.
  empty,

  /// The model wrote its tool call as prose instead of calling the tool.
  toolCall,

  /// A blocked word, in a language this guard checks.
  unsafe,

  /// The reply opens by re-typing the question.
  echo,

  /// Arabic was asked for and the reply is not mostly Arabic.
  wrongLanguage,

  /// The model answered in its own voice instead of the pet's: "as an AI
  /// language model, I don't have personal preferences", and its Arabic
  /// equivalents.
  ///
  /// This is not a safety refusal — nothing in the question was objectionable.
  /// It is a 230M brain falling back to the assistant template it was trained
  /// on, and it is what the owner saw as "repetitive generic answers". The
  /// fix belongs in the prompt and the sampler; the guard's job is to stop the
  /// line reaching a child and to make the failure visible in the log.
  refusal,

  /// The reply says the same sentence two or three times.
  ///
  /// Separate from [refusal] because the causes differ: a refusal is the wrong
  /// persona, a loop is the sampler. Seeing the two counts apart is what tells
  /// whether to change the instruction or the repetition penalty.
  repetitive,
}

/// The outcome of [ReplyGuard.inspect]: the text to show, or the reason it was
/// refused.
///
/// Both fields are final and exactly one is set, which is what makes
/// `verdict.text ?? fallback` correct by construction rather than by convention.
class ReplyVerdict {
  const ReplyVerdict.accepted(String this.text) : rejection = null;

  const ReplyVerdict.rejected(ReplyRejection this.rejection) : text = null;

  /// The reply to show, or null when it was refused.
  final String? text;

  /// Why it was refused, or null when it was accepted.
  final ReplyRejection? rejection;

  bool get accepted => text != null;
}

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

  /// The assistant boilerplate a small model falls back on when it loses the
  /// pet persona.
  ///
  /// Seen verbatim on the owner's phone with the 230M installed: the pet
  /// answered ordinary questions with "As an AI language model, I don't have
  /// personal preferences…" — the same sentence every time, which is what made
  /// the app feel broken rather than merely stupid.
  ///
  /// Each pattern names the *shape* of the refusal, not one exact sentence, so
  /// a rewording is still caught. Requiring two of the markers is not enough on
  /// its own: "I'm sorry, I can't" alone is an honest answer to an unanswerable
  /// question, so the patterns below are ones no pet would ever say about
  /// itself.
  static final List<RegExp> _refusals = <RegExp>[
    // "As an AI (language) model / assistant / chatbot"
    RegExp(
      r'\bas an ai\b|\bas a language model\b|\bas an artificial\b|'
      r"\bi am an ai\b|\bi'm an ai\b|\bi am a language model\b",
      caseSensitive: false,
    ),
    // "I don't have personal preferences / feelings / a body / opinions"
    RegExp(
      r"\bi (?:do not|don't) have (?:personal )?"
      r'(?:preferences|feelings|emotions|opinions|a body|physical form)',
      caseSensitive: false,
    ),
    // "I cannot feel emotions", "I don't experience …"
    RegExp(
      r"\bi (?:cannot|can not|can't) (?:feel|experience)",
      caseSensitive: false,
    ),
    // The Arabic templates, with and without hamza/ya variants.
    RegExp(r'بصفتي (?:نموذج )?ذكاء اصطناعي|بصفتي مساعداً|أنا نموذج لغوي'),
    RegExp(r'لا (?:أملك|املك) (?:تفضيلات|مشاعر|آراء|جسد|جسماً)'),
    RegExp(r'ليس لي (?:تفضيلات|مشاعر|جسد)'),
    RegExp(r'لا أستطيع (?:أن )?(?:أشعر|اشعر)'),
    // Anchored on "أنا" so a real answer to "what is an AI?" — "الذكاء
    // الاصطناعي هو …" — is not mistaken for the model talking about itself.
    RegExp(r'أنا (?:مجرد )?(?:برنامج|نموذج|ذكاء اصطناعي)'),
  ];

  /// True when the reply is the model's assistant template instead of the pet.
  static bool isRefusal(String text) {
    for (final pattern in _refusals) {
      if (pattern.hasMatch(text)) return true;
    }
    return false;
  }

  /// True when the reply repeats one sentence enough times to read as a loop.
  ///
  /// A 230M model that runs out of ideas sometimes emits the same sentence three
  /// times in a row, and the reply is then shorter than the cap so nothing else
  /// stops it. The test compares normalised sentences: case, punctuation and
  /// spacing vary between repeats while the words do not.
  ///
  /// Three repeats, not two. "Paris. Paris is beautiful." is a person writing;
  /// a third identical sentence is a sampler stuck.
  static bool isRepetitive(String text) {
    final seen = <String, int>{};
    for (final raw in text.split(RegExp(r'[.!?؟\n]+'))) {
      final sentence = raw.trim().toLowerCase().replaceAll(_spaces, ' ');
      // Short fragments ("Yes", "حسناً") legitimately repeat in speech.
      if (sentence.length < 24) continue;
      final count = (seen[sentence] ?? 0) + 1;
      if (count >= 3) return true;
      seen[sentence] = count;
    }
    return false;
  }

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

  /// The end index (exclusive) of the first balanced `{...}` object in
  /// [text], or -1 when the object never closes (still streaming) or the
  /// text does not start with one. String-aware: braces inside quotes and
  /// backslash escapes do not change the depth.
  static int _balancedObjectEnd(String text) {
    var depth = 0;
    var inString = false;
    var escaped = false;
    for (var i = 0; i < text.length; i++) {
      final ch = text[i];
      if (escaped) {
        escaped = false;
        continue;
      }
      if (ch == r'\') {
        escaped = true;
        continue;
      }
      if (ch == '"') {
        inString = !inString;
        continue;
      }
      if (inString) continue;
      if (ch == '{') depth++;
      if (ch == '}') {
        depth--;
        if (depth == 0) return i + 1;
        if (depth < 0) return -1;
      }
    }
    return -1;
  }

  /// The human sentence wrapped in a JSON reply envelope, or null.
  ///
  /// Seen on device (2026-12-12, 1.2B): the model wrapped its answer in
  /// the shape of the tool *responses* stored in its own history —
  /// `{"status": "success", "message": "The capital of Egypt is Cairo."}`
  /// followed by more prose. The answer inside is real and was being
  /// streamed raw to the reader, then thrown away by the tool-call
  /// rejection below. Unwrapping recovers the reply the person was
  /// meant to see; an envelope with no sentence field (a leaked call,
  /// not a wrapped answer) returns null and keeps the rejection.
  static String? unwrapEnvelope(String text) {
    final trimmed = text.trimLeft();
    if (!trimmed.startsWith('{')) return null;
    final end = _balancedObjectEnd(trimmed);
    if (end < 0) return null;
    Object? decoded;
    try {
      decoded = jsonDecode(trimmed.substring(0, end));
    } catch (_) {
      return null;
    }
    if (decoded is! Map) return null;
    String? message;
    for (final key in const <String>[
      'message',
      'text',
      'reply',
      'answer',
      'content',
      'response',
    ]) {
      final value = decoded[key];
      if (value is String && value.trim().isNotEmpty) {
        message = value.trim();
        break;
      }
    }
    if (message == null) return null;
    var rest = trimmed.substring(end).trimLeft();
    // The device specimen closed the envelope twice
    // (`...Cairo."}}I'm here...`): a stray brace belongs to the wrapping,
    // not to the sentence after it.
    while (rest.startsWith('}')) {
      rest = rest.substring(1).trimLeft();
    }
    rest = rest.trim();
    return rest.isEmpty ? message : '$message $rest';
  }

  /// Removes reasoning blocks, role prefixes and markdown; safe to call on a
  /// partial stream.
  static String clean(String raw) {
    var text = raw.replaceAll(_think, '');
    // A wrapped reply streams its JSON scaffolding first: suppress it
    // until the envelope closes, then show the unwrapped sentence. The
    // check runs on the running buffer, so a half-arrived envelope reads
    // as an empty partial (the typing bubble covers the gap) instead of
    // flashing `{"status": ...` at the reader for a few tokens.
    final unwrapped = unwrapEnvelope(text);
    if (unwrapped != null) {
      text = unwrapped;
    } else if (text.trimLeft().startsWith('{') &&
        _balancedObjectEnd(text.trimLeft()) < 0) {
      return '';
    }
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
  /// fallback (empty, unsafe, in the wrong language, or an echo of the
  /// question).
  ///
  /// [userText] is the message being answered, when the caller has it. Small
  /// models sometimes answer by repeating the question instead of replying to
  /// it, and a reply that hands the person their own words back is not a
  /// worse answer — it is not an answer. Without this check such a reply can
  /// pass every other rule: seen on a device, a 230M brain answered the Arabic
  /// question "ماهي عاصمة قطر؟" with "Noor!what is the cap يميل رأسه ويستمع
  /// بإهتمام… أخبرني أكثر!" — an English fragment of the *previous* question
  /// plus a canned Arabic line. The Arabic tail outnumbered the echo, so the
  /// language check passed and the echo reached the reader.
  static String? finish(
    String raw,
    ChatLanguage language, {
    int maxChars = defaultMaxChars,
    String? userText,
  }) =>
      inspect(
        raw,
        language,
        maxChars: maxChars,
        userText: userText,
      ).text;

  /// The reply to show, or why it had to be replaced.
  ///
  /// [finish] answers "what do I show"; this answers "what happened", and they
  /// are kept as one implementation so the two can never disagree. A null from
  /// [finish] used to be the only thing a caller could observe, which made a
  /// rejected reply indistinguishable from an empty one: the device log said
  /// `chat: unusable model reply, fallback used` and nothing else, so a phone
  /// answering every question with the offline line could not be diagnosed
  /// without guessing which of five rules had fired.
  static ReplyVerdict inspect(
    String raw,
    ChatLanguage language, {
    int maxChars = defaultMaxChars,
    String? userText,
  }) {
    final cleaned = clean(raw);
    // A wrapped answer — a JSON envelope salvaged by [unwrapEnvelope],
    // where `clean` has already replaced the raw text with the sentence
    // inside — is not a leaked call: the JSON pattern in the raw text
    // must not reject a reply whose human sentence was recovered.
    // The salvaged text itself is still checked below, so machinery after
    // the envelope (a trailing action line) still rejects.
    final salvaged = unwrapEnvelope(raw) != null;
    // Rejected before trimming: a reply that is a tool call has no sentence to
    // keep, and trimming it first would leave a fragment of JSON.
    //
    // Checked on the raw text as well as the cleaned one. `clean` strips the
    // `toolcode` tags so they never flash on screen, which means a tag-only
    // leak (`"happy </toolcode"`) has already been removed by the time the
    // check runs and would have passed as ordinary prose. The first version of
    // this checked `cleaned` alone and a test caught it.
    if (looksLikeToolCall(cleaned) || (!salvaged && looksLikeToolCall(raw))) {
      return const ReplyVerdict.rejected(ReplyRejection.toolCall);
    }
    final text = trimToSentence(cleaned, maxChars: maxChars);
    if (text.isEmpty) {
      return const ReplyVerdict.rejected(ReplyRejection.empty);
    }
    if (isUnsafe(text)) {
      return const ReplyVerdict.rejected(ReplyRejection.unsafe);
    }
    if (userText != null && echoesUser(text, userText)) {
      return const ReplyVerdict.rejected(ReplyRejection.echo);
    }
    if (language == ChatLanguage.arabic && !mostlyArabic(text)) {
      return const ReplyVerdict.rejected(ReplyRejection.wrongLanguage);
    }
    // Checked after language so a wrong-language refusal is reported as the
    // language bug it is, and last of all so the cheap checks stay first.
    if (isRefusal(text)) {
      return const ReplyVerdict.rejected(ReplyRejection.refusal);
    }
    if (isRepetitive(text)) {
      return const ReplyVerdict.rejected(ReplyRejection.repetitive);
    }
    return ReplyVerdict.accepted(text);
  }

  /// True when [reply] opens with a run of [userText]'s own letters.
  ///
  /// Deliberately narrow. It looks at the head of the reply only, and asks for
  /// a run of twelve letters: a real answer may mention a name or a word from
  /// the question, but it does not *start* by re-typing the question. "What is
  /// the capital of France?" answered by "Noor!what is the cap ..." matches;
  /// "The capital of France is Paris." does not.
  ///
  /// Twelve rather than the whole question because a model that echoes usually
  /// stops mid-word ("what is the cap" for a 31-letter question), and the
  /// punctuation, case and spacing of the copy are not reliable.
  static bool echoesUser(String reply, String userText) {
    final user = _lettersOnly(userText);
    if (user.length < 8) return false;
    final replyLetters = _lettersOnly(reply);
    if (replyLetters.isEmpty) return false;
    final head =
        replyLetters.length > 48 ? replyLetters.substring(0, 48) : replyLetters;
    final probe = user.substring(0, user.length < 12 ? user.length : 12);
    return head.contains(probe);
  }

  /// Latin and Arabic letters only, lower-cased, in reading order.
  ///
  /// Written with explicit ranges instead of a Unicode property class: the
  /// guard must behave identically on every Dart runtime, and `\p{L}` support
  /// depends on the regexp engine's Unicode mode.
  static String _lettersOnly(String text) {
    final out = StringBuffer();
    for (final rune in text.runes) {
      final latin =
          (rune >= 0x41 && rune <= 0x5A) || (rune >= 0x61 && rune <= 0x7A);
      final arabic = (rune >= 0x0621 && rune <= 0x063A) ||
          (rune >= 0x0641 && rune <= 0x064A) ||
          (rune >= 0x0671 && rune <= 0x06D3) ||
          (rune >= 0x06FA && rune <= 0x06FF) ||
          (rune >= 0x0750 && rune <= 0x077F) ||
          (rune >= 0x08A0 && rune <= 0x08FF);
      if (!latin && !arabic) continue;
      out.writeCharCode(latin && rune <= 0x5A ? rune + 0x20 : rune);
    }
    return out.toString();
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
