/// Answers the messages that do not deserve a model.
///
/// ## The problem
///
/// `LocalChatService` sends every message through a 1.2 B model, including
/// "مرحبا". On a mid-range phone that is two to six seconds of generation and a
/// measurable slice of battery for a sentence the app already knows how to
/// write. `ChatFallbackPolicy` can write those lines, but the code only reaches
/// it *after* the model has been asked, or when there is no model at all — so
/// in practice the cheapest messages were the ones paying the most.
///
/// ## What this is not
///
/// It is not a downgrade of the pet. The greeting, the thanks and the goodnight
/// already exist as template lines with the pet's name and gender in them, and
/// they arrive instantly, which reads as *more* alive than a delayed one.
///
/// ## The discipline that makes it safe
///
/// A closed set of whole phrases, matched exactly after normalisation. Not a
/// substring, not a prefix, not "starts with hello" — the moment it matches a
/// substring it starts swallowing "hello, I failed my exam", and the person
/// gets a cheerful wave in answer to the worst day of their week. A message
/// with any content in it goes to the model.
library;

/// The messages that are answered without inference.
enum FastPathKind {
  /// "hi", "good morning", "السلام عليكم".
  greeting,

  /// "thank you", "شكرا".
  thanks,

  /// "bye", "see you", "باي".
  farewell,

  /// "good night", "تصبح على خير".
  goodNight,

  /// "how are you", "كيف حالك".
  howAreYou,
}

/// What the app decided about one message, before any model is touched.
class FastPathVerdict {
  const FastPathVerdict(this.kind);

  final FastPathKind kind;
}

/// Decides whether a message can be answered from templates.
///
/// Pure and model-free on purpose: the whole point is that calling it costs
/// nothing, so it can run on every message without a second thought.
class ChatFastPath {
  ChatFastPath._();

  /// How many messages this session answered without an inference.
  ///
  /// A static counter, because the value of the fast path is a ratio and a
  /// ratio nobody measures quietly becomes a claim. The diagnostics screen
  /// prints it; the tests reset it.
  static int answered = 0;

  /// How many messages were offered to [decide] at all, for the same ratio.
  static int seen = 0;

  /// Above this many words it is not a greeting, whatever it starts with.
  ///
  /// "hi" is one word. "hi I wanted to ask you something about yesterday" is a
  /// conversation, and answering it with a wave would be the bug this whole
  /// file is trying not to introduce.
  static const int maxWords = 4;

  /// Above this many characters it is not a closed phrase either.
  static const int maxChars = 40;

  /// Whole messages only. Each entry is passed through [normalise] when the
  /// class loads, so the tables and the matcher can never disagree.
  ///
  /// This is not decoration. The first version stored `تصبح على خير` and
  /// `إلى اللقاء` literally, while [normalise] folds `ى` to `ي`; those four
  /// phrases were unreachable, and no test noticed until one asserted that
  /// every listed phrase is actually matched.
  static final Set<String> _greetings = _fold(const {
    // English
    'hi', 'hii', 'hey', 'heyy', 'hello', 'helo', 'yo', 'hi there', 'hey there',
    'hello there', 'good morning', 'morning', 'good afternoon',
    'good evening', 'evening',
    // Arabic: MSA, Maghrebi, Egyptian, Levantine, Gulf
    'مرحبا', 'مرحبتين', 'اهلا', 'أهلا', 'اهلا وسهلا', 'أهلا وسهلا',
    'السلام عليكم', 'سلام', 'سلام عليكم', 'صباح الخير', 'صباح النور',
    'مساء الخير', 'مساء النور', 'اهلين', 'أهلين', 'هلا', 'هلا والله',
    'وي', 'واش راك', 'كيفك', 'ازيك', 'إزيك',
  });

  /// Runs every phrase in a table through [normalise].
  ///
  /// Without this, a table entry that normalisation rewrites can never match
  /// itself: `ى` folds to `ي`, diacritics disappear, punctuation is stripped.
  /// Doing it once at load time keeps the tables readable and the matcher
  /// honest.
  static Set<String> _fold(Set<String> phrases) =>
      {for (final p in phrases) normalise(p)};

  static final Set<String> _thanks = _fold(const {
    'thanks',
    'thank you',
    'thank u',
    'thx',
    'ty',
    'many thanks',
    'thanks a lot',
    'thank you so much',
    'appreciate it',
    'شكرا',
    'شكراً',
    'شكرا جزيلا',
    'شكراً جزيلاً',
    'مشكور',
    'مشكورة',
    'بارك الله فيك',
    'يعطيك العافية',
    'تسلم',
    'تسلمي',
    'مرسي',
    'ميرسي',
  });

  static final Set<String> _farewells = _fold(const {
    'bye',
    'byebye',
    'bye bye',
    'see you',
    'see ya',
    'see you later',
    'goodbye',
    'good bye',
    'later',
    'cya',
    'باي',
    'مع السلامة',
    'الى اللقاء',
    'إلى اللقاء',
    'نشوفك',
    'نشوفك بعد',
    'بالتوفيق',
    'في امان الله',
    'في أمان الله',
  });

  static final Set<String> _goodNights = _fold(const {
    'good night',
    'goodnight',
    'night night',
    'gn',
    'sleep well',
    'تصبح على خير',
    'تصبحين على خير',
    'تصبحوا على خير',
    'طابت ليلتك',
    'ليلة سعيدة',
    'ننام',
    'يلا ننام',
  });

  static final Set<String> _howAreYou = _fold(const {
    'how are you',
    'how r u',
    'how are u',
    'how you doing',
    'how are you doing',
    'hows it going',
    'how do you feel',
    'are you ok',
    'are you okay',
    'you ok',
    'you okay',
    'كيف حالك',
    'كيف حالكم',
    'كيف الحال',
    'شلونك',
    'شو اخبارك',
    'أخبارك',
    'اخبارك',
    'كيفك يا',
    'عامل ايه',
    'انت عامل ايه',
    'كيف تشعر',
    'هل انت بخير',
    'انت بخير',
  });

  /// Words that mean the message is *about* something, whatever else it says.
  ///
  /// A greeting that also carries one of these is a request wearing a greeting,
  /// and the model must see it. Cheap insurance: the closed-set match below
  /// already rejects almost all of them, this catches the ones that would slip
  /// through a too-permissive normalisation.
  static final List<String> _contentMarkers = _foldList(const [
    'because',
    'why',
    'what',
    'when',
    'where',
    'how much',
    'remember',
    'remind',
    'help',
    'sorry',
    'but',
    'problem',
    'لان',
    'لأن',
    'لماذا',
    'ليش',
    'علاش',
    'وش',
    'ايش',
    'إيش',
    'ساعدني',
    'تذكر',
    'ذكرني',
    'لكن',
    'مشكل',
    'مشكلة',
    'اسف',
    'آسف',
  ]);

  static List<String> _foldList(List<String> phrases) =>
      [for (final p in phrases) normalise(p)];

  /// Lowercases, drops punctuation and emoji, and collapses whitespace.
  ///
  /// Arabic diacritics are stripped too, because "شُكراً" and "شكرا" are the
  /// same word to a person and two different strings to a computer.
  static String normalise(String input) {
    var s = input.trim().toLowerCase();
    // Arabic diacritics (harakat) and tatweel.
    s = s.replaceAll(RegExp(r'[\u064B-\u0652\u0670\u0640]'), '');
    // Alef variants fold to bare alef, ya/alef-maqsura fold, ta-marbuta stays.
    s = s.replaceAll('أ', 'ا').replaceAll('إ', 'ا').replaceAll('آ', 'ا');
    s = s.replaceAll('ى', 'ي');
    // Apostrophes are removed rather than spaced: in English they sit *inside*
    // a word, so turning them into a space splits "how's" into "how s" and no
    // contraction can ever match its own table entry. Every other mark below
    // is a separator between words, which is why it becomes a space.
    s = s.replaceAll(RegExp(r"""['`\u2019\u2018]"""), '');
    // Punctuation and symbols anywhere. Written as a character class with the
    // quote escaped for a raw string, and anything left over is caught by the
    // non-letter sweep below, so this list does not have to be exhaustive.
    s = s.replaceAll(
        RegExp(r'''[!?.,;:،؛…\-_()\[\]"~*+/\\|<>@#$%^&={}]'''), ' ');
    // Any remaining non-letter, non-space run (emoji, digits) is a separator.
    s = s.replaceAll(RegExp(r'[^\p{L}\s\u0600-\u06FF]', unicode: true), ' ');
    s = s.replaceAll(RegExp(r'\s+'), ' ').trim();
    return s;
  }

  /// The verdict for [text], or null when it must go to the model.
  static FastPathVerdict? decide(String text) {
    seen++;
    if (text.trim().isEmpty) return null;
    if (text.length > maxChars) return null;
    final s = normalise(text);
    if (s.isEmpty) return null;
    final words = s.split(' ');
    if (words.length > maxWords) return null;
    // A digit means a time, an amount or a count: content.
    if (RegExp(r'\d').hasMatch(text)) return null;
    for (final marker in _contentMarkers) {
      if (s.contains(marker)) return null;
    }
    if (_goodNights.contains(s)) {
      return const FastPathVerdict(FastPathKind.goodNight);
    }
    if (_greetings.contains(s)) {
      return const FastPathVerdict(FastPathKind.greeting);
    }
    if (_thanks.contains(s)) return const FastPathVerdict(FastPathKind.thanks);
    if (_farewells.contains(s)) {
      return const FastPathVerdict(FastPathKind.farewell);
    }
    if (_howAreYou.contains(s)) {
      return const FastPathVerdict(FastPathKind.howAreYou);
    }
    return null;
  }

  /// Every phrase the fast path claims, for the "it never grows silently" test
  /// and for the diagnostics screen.
  static Set<String> get allPhrases => {
        ..._greetings,
        ..._thanks,
        ..._farewells,
        ..._goodNights,
        ..._howAreYou,
      };

  /// The line to say for [kind], in the person's language.
  ///
  /// Greetings and "how are you" are left to `ChatFallbackPolicy`, which
  /// already reads the pet's real state (a stressed pet does not say it is
  /// happy). This only supplies the two the policy has no line for.
  static String? lineFor(
    FastPathKind kind, {
    required bool english,
    String? userName,
  }) {
    final who = userName;
    switch (kind) {
      case FastPathKind.thanks:
        return english ? 'Any time! 🐾' : 'في أي وقت! أنا هنا دائماً. 🐾';
      case FastPathKind.farewell:
        return english
            ? 'Bye${who != null ? ' $who' : ''}! I will be right here. 🐾'
            : 'مع السلامة${who != null ? ' يا $who' : ''}! سأكون هنا. 🐾';
      case FastPathKind.goodNight:
        return english
            ? 'Good night${who != null ? ', $who' : ''}… sleep well, I will watch over you. 🌙'
            : 'تصبح على خير${who != null ? ' يا $who' : ''}… نم جيداً، سأحرس نومك. 🌙';
      case FastPathKind.greeting:
      case FastPathKind.howAreYou:
        // Answered by ChatFallbackPolicy, which knows the pet's state.
        return null;
    }
  }
}
