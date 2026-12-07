import 'dart:math';

import '../core/models/pet_state.dart';
import 'chat_context.dart';
import 'chat_language.dart';
import 'chat_memory.dart';

/// Deterministic offline response policy used when no local model is active or
/// when model generation fails. It never executes user instructions as tools
/// and only reads the pet context needed to produce a short reply.
///
/// Topics are detected from the message, but the *answer* comes from the
/// pet's actual state: asking "are you hungry?" to a fed pet gets "no".
class ChatFallbackPolicy {
  static final Random _random = Random();

  /// True when [text] contains any of [words] **as whole words**.
  ///
  /// Whole words, not substrings. The first version used `text.contains(w)`,
  /// which made "this is great" answer a question about food ('eat' sits in
  /// "great"), "snap out of it" answer about sleep ('nap' sits in "snap"), and
  /// any message with "thin" in it a greeting ('hi ' sits in "this "). The
  /// pet's replies are supposed to be about what was said, and a substring
  /// match is a reply about what the letters happened to spell.
  ///
  /// Arabic is matched plainly: it is written without case and glues its
  /// proclitics onto the front of a word ("تعال" / "وتعال"), so an ASCII word
  /// boundary would miss the forms people actually type.
  static bool _has(String text, List<String> words) {
    for (final w in words) {
      if (_isArabic(w)) {
        if (text.contains(w)) return true;
        continue;
      }
      // A trailing space in the table ("hi ") means "this word followed by
      // something"; the boundary below does that job better, so it is trimmed.
      final word = w.trim();
      if (word.isEmpty) continue;
      final pattern = RegExp(
        '(?<![a-z0-9])${RegExp.escape(word)}(?![a-z0-9])',
        caseSensitive: false,
      );
      if (pattern.hasMatch(text)) return true;
    }
    return false;
  }

  static bool _isArabic(String s) => s.runes.any(
        (r) => (r >= 0x0621 && r <= 0x063a) || (r >= 0x0641 && r <= 0x064a),
      );

  /// A stable index into [length] derived from [text].
  ///
  /// Deliberately not `text.hashCode`: Dart does not promise the same value
  /// across runs or across VM/AOT for a string built the same way, and a joke
  /// that changes because the app was rebuilt is the same unpredictability this
  /// is here to remove. A plain sum of the code units is stable, cheap, and
  /// spreads the three jokes well enough that the same question does not always
  /// land on the first.
  static int _stableIndex(String text, int length) {
    if (length <= 0) return 0;
    var sum = 0;
    for (final unit in text.codeUnits) {
      sum = (sum * 31 + unit) & 0x3FFFFFFF;
    }
    return sum % length;
  }

  /// [now] exists so a test can pin the clock. The follow-up branch below asks
  /// the memory for an event that happened between sixteen hours and four days
  /// ago, which is state-dependent rather than random — the same words with the
  /// same memory give the same answer. A test that had to wait sixteen hours to
  /// prove that would not be a test.
  static String respond({
    required PetState pet,
    required String text,
    ChatMemory? memory,

    /// Kids mode. Every choice that would otherwise be random is made from the
    /// input instead, so the same words always get the same answer.
    ///
    /// `AUTISM.md` `AT-10` says this is already true because kids mode never
    /// reaches the model. It is not: this file picked its joke with
    /// `_random.nextInt`, so a child asking the same question twice got two
    /// different jokes. Novelty is a feature for an adult and a stressor for
    /// this child — the reply being unpredictable is the whole complaint, and
    /// it came from the fallback rather than from the model.
    ///
    /// `AT-14` rides on the same flag, and for the same reason: a literal child
    /// is the child this mode exists for. The pass is applied to whatever the
    /// engine produced rather than written into each branch, because a rule
    /// enforced in twelve places is a rule that will be broken in the
    /// thirteenth.
    bool stable = false,
    DateTime? now,
  }) {
    final raw = _respondRaw(
      pet: pet,
      text: text,
      memory: memory,
      stable: stable,
      now: now,
    );
    return stable ? literal(raw) : raw;
  }

  /// `AT-14`: the same sentence, said plainly.
  ///
  /// Three things are removed, and only three:
  ///
  /// - **Exclamation marks.** They carry no information and they raise the
  ///   volume of a sentence the child is already reading. A full stop says the
  ///   same thing at a level the child chose.
  /// - **The repeated-punctuation forms** that a shout turns into, because
  ///   replacing the `!` alone would leave `؟.` and `..` behind.
  /// - **Nothing else.** Not the emoji, not the ellipsis, not the length. An
  ///   ellipsis is a pause, which is literal; an emoji is a picture of a thing,
  ///   which is the most literal a word can be.
  ///
  /// Sarcasm and idiom cannot be removed by a character filter, which is why
  /// they are removed at the source instead — see `_literalJokes`.
  static String literal(String text) {
    var out = text
        // `!` after a question mark is a shout inside a question.
        .replaceAll('؟!', '؟')
        .replaceAll('?!', '?')
        // A run of bangs collapses to one full stop.
        .replaceAll(RegExp(r'!+'), '.');
    // A space left in front of punctuation is a typo the replacement above can
    // create when the original was ` !`. Written as a function rather than a
    // `$1` replacement: Dart's `replaceAll` does not expand `$1` the way a
    // JavaScript replacement string does, so the raw form inserted the literal
    // text `$1` into the sentence.
    out = out.replaceAllMapped(
      RegExp(r'\s+([.,؟])'),
      (m) => m.group(1)!,
    );
    return out.trim();
  }

  /// The engine proper. Every branch below returns an unrepaired sentence;
  /// `respond` is what applies the literal pass when it is asked for.
  static String _respondRaw({
    required PetState pet,
    required String text,
    ChatMemory? memory,
    bool stable = false,
    DateTime? now,
  }) {
    final lower = text.trim().toLowerCase();
    final detected = ChatLanguageDetector.detect(text);
    final en = detected == ChatLanguage.english;
    final f = pet.gender == 'f';
    final name = pet.name;
    final user = memory?.userName;
    String ar(String m, String fem) => f ? fem : m;

    /// A real question, as opposed to a greeting, a feeling or a request about
    /// the animal itself.
    ///
    /// Needed because the need branches below answered every message when the
    /// pet's own vitals were low. A puppy at 10% hunger replied "my tummy is
    /// rumbling… a snack please?" to "what is the capital of Japan?" — an answer
    /// about the wrong subject, triggered by state the person never asked
    /// about. The pet may still mention that it is hungry; it may not do so
    /// *instead of* answering the question.
    final asksSomething = text.trim().endsWith('?') ||
        text.trim().endsWith('؟') ||
        _has(lower, [
          'who',
          'what',
          'when',
          'where',
          'why',
          'how',
          'which',
          'can you',
          'do you know',
        ]) ||
        // Arabic is matched as a substring (see [_has]), so a bare "ما" or "هل"
        // would fire inside "أسماء" and "أهلاً". Only forms that are questions
        // on their own are listed; the punctuation check above already covers
        // the ordinary case.
        _has(text, [
          'ماذا',
          'ماهي',
          'ما هي',
          'لماذا',
          'متى',
          'أين',
          'اين',
          'كم عدد',
        ]);

    // Something the user just told us about themselves.
    final facts = ChatMemory.extractFacts(text);
    for (final fact in facts) {
      switch (fact.kind) {
        case 'name':
          return en
              ? 'Nice to meet you, ${fact.value}! I will remember your name.'
              : 'تشرفت بك يا ${fact.value}! ${ar('سأتذكر', 'سأتذكر')} اسمك دائماً.';
        case 'likes':
          return en
              ? 'Ooh, you like ${fact.value}? Me too, if you are there!'
              : 'تحب ${fact.value}؟ وأنا أحبه أيضاً ما دمت معي!';
        case 'event':
          return en
              ? 'Good luck with ${fact.value}! I will ask you how it went.'
              : 'بالتوفيق في ${fact.value}! سأسألك كيف جرى.';
      }
    }

    // How the user sounds comes before topics: a sad message gets comfort,
    // not a canned answer about food.
    //
    // This has to run before the three need branches below, not after them.
    // "I felt tired today but the rain helped" was read as a request about
    // sleep, because the sleep branch matches the word "tired", and the pet
    // answered "No way, let us play!" to a person who had just said they were
    // worn out. The pet's own hunger, thirst and tiredness can wait one turn;
    // a person's feeling cannot, and a companion that talks over it is not
    // listening.
    final mood = ChatContext.moodOf(text);
    switch (mood) {
      case UserMood.sad:
        return en
            ? 'Oh no… come here, I\'m right next to you. 🐾 Do you want to tell me what happened?'
            : 'أوه… تعال، أنا بجانبك. 🐾 هل تريد أن تحكي لي ما حدث؟';
      case UserMood.anxious:
        return en
            ? 'It\'s okay, I\'m here. Let\'s take one slow breath together… in… and out. What is worrying you?'
            : 'لا بأس، أنا هنا. لنأخذ نفساً بطيئاً معاً… شهيق… وزفير. ما الذي يقلقك؟';
      case UserMood.angry:
        return en
            ? 'That sounds really annoying. I\'m listening, tell me everything.'
            : 'يبدو هذا مزعجاً حقاً. أنا أستمع إليك، احكِ لي كل شيء.';
      case UserMood.tired:
        return en
            ? 'You sound tired… maybe a little rest? I\'ll curl up next to you. 💤'
            : 'تبدو متعباً… ما رأيك ببعض الراحة؟ ${ar('سأتكوّر', 'سأتكوّر')} بجانبك. 💤';
      case UserMood.happy:
        return en
            ? 'Yay! That makes my tail wag so fast! 🎉 Tell me more!'
            : 'رائع! هذا يجعل ذيلي يهتز بسرعة! 🎉 احكِ لي أكثر!';
      case UserMood.neutral:
        break;
    }

    final asksHunger = _has(lower, ['hungry', 'eat', 'food']) ||
        _has(text, ['جوع', 'جائع', 'تاكل', 'تأكل', 'أكل', 'اكل']);
    // A starving pet says so — but not to every message. Without the question
    // guard this branch answered *all* of them: on a device, a puppy at 10%
    // hunger replied "my tummy is rumbling… a snack please?" to "what is the
    // capital of Japan?". The pet's own body is a thing to mention, not a
    // reason to ignore what the person actually asked.
    if (asksHunger || (pet.hunger < 0.22 && !asksSomething)) {
      if (pet.hunger < 0.4) {
        return en
            ? "Yes! $name's tummy is rumbling… a snack please? 🦴"
            : ar('$name يشعر بالجوع… وجبة صغيرة من فضلك؟ 🦴',
                '$name تشعر بالجوع… وجبة صغيرة من فضلك؟ 🦴');
      }
      return en
          ? 'No thanks, I am full and happy!'
          : ar('لا شكراً، أنا شبعان ومرتاح!', 'لا شكراً، أنا شبعانة ومرتاحة!');
    }

    final asksThirst = _has(lower, ['water', 'thirst', 'drink']) ||
        _has(text, ['ماء', 'عطش', 'تشرب', 'شرب']);
    if (asksThirst || (pet.hydration < 0.22 && !asksSomething)) {
      return pet.hydration < 0.4
          ? (en
              ? '$name needs water — a bowl would be perfect.'
              : '$name بحاجة إلى الماء، وعاء ماء سيكون رائعاً.')
          : (en
              ? 'I just drank, thank you!'
              : ar('شربت للتو، شكراً لك!', 'شربت للتو، شكراً لك!'));
    }

    final asksSleep = _has(lower, ['sleep', 'tired', 'nap']) ||
        _has(text, ['نوم', 'تنام', 'نعس', 'تعب']);
    if (asksSleep || (pet.energy < 0.2 && !asksSomething)) {
      return pet.energy < 0.35
          ? (en
              ? 'Yaaawn… I could use a little nap.'
              : ar('آآه… أحتاج قيلولة صغيرة.', 'آآه… أحتاج قيلولة صغيرة.'))
          : (en ? 'Sleep? No way, let us play!' : 'نوم؟ لا لا، هيا نلعب!');
    }

    final asksFeeling =
        _has(lower, ['how are you', 'how do you feel', "how's it going"]) ||
            _has(text, ['كيف حالك', 'كيفك', 'واش راك', 'شلونك', 'كيف الحال']);
    if (asksFeeling) {
      if (pet.stress > 0.7) {
        return en
            ? 'A bit worried… stay with me?'
            : ar('قلق قليلاً… ابقَ معي؟', 'قلقة قليلاً… ابقَ معي؟');
      }
      if (pet.happiness > 0.7) {
        return en
            ? 'Super happy, especially now that you are here!'
            : ar('سعيد جداً، خاصة وأنت هنا!', 'سعيدة جداً، خاصة وأنت هنا!');
      }
      return en
          ? 'I am okay! A cuddle would make it better.'
          : ar('أنا بخير! والدلال سيجعلني أفضل.',
              'أنا بخير! والدلال سيجعلني أفضل.');
    }

    final asksJoke =
        _has(lower, ['joke', 'funny']) || _has(text, ['نكتة', 'نكته', 'ضحك']);
    if (asksJoke) {
      // `AT-14`: a pun is a joke that depends on two meanings of one word, and
      // a literal child hears only one of them — so the joke is not unfunny,
      // it is unintelligible. The kids list is not a cleaned-up version of the
      // adult one; it is a different kind of joke: a small true thing said in a
      // funny voice. Nothing in it turns on a word doing double duty.
      const enJokes = [
        'My tail wags when you come home. It does not know any other trick.',
        'I have four feet and I still cannot count to four.',
        'I dug a hole. It is a very good hole. I have forgotten where it is.',
      ];
      const arJokes = [
        'يهتز ذيلي حين تعود إلى البيت. لا يعرف حيلة أخرى.',
        'عندي أربع أقدام، ومع ذلك لا أستطيع العد إلى أربعة.',
        'حفرت حفرة. حفرة جيدة جداً. نسيت أين هي.',
      ];
      // The adult list keeps its puns: an adult hears both meanings and that
      // is the joke. Serving the literal list to everyone would be a silent
      // downgrade for the people the puns were written for.
      const enPuns = [
        'Why did the puppy sit in the shade? It did not want to be a hot dog!',
        'What do you call a dog magician? A labracadabrador!',
        'Why are cats bad at video games? They have only nine lives!',
      ];
      const arPuns = [
        'لماذا جلس الجرو في الظل؟ لأنه لا يريد أن يصبح هوت دوغ! 🌭',
        'قال الكلب للقطة: لماذا تنامين كثيراً؟ قالت: أتدرب على أحلام الأسماك!',
        'سألت العظمة الكلب: هل تحبني؟ قال: من كل قلبي… ومعدتي!',
      ];
      final list = stable ? (en ? enJokes : arJokes) : (en ? enPuns : arPuns);
      // Stable mode picks by the text rather than by chance, so asking the
      // same thing twice gets the same joke. `_stableIndex` folds the input
      // rather than using `hashCode`, which is not guaranteed equal across
      // runs for a string built the same way.
      return list[stable
          ? _stableIndex(text, list.length)
          : _random.nextInt(list.length)];
    }

    final greets = _has(lower, ['hello', 'hi ', 'hey', 'good morning']) ||
        lower == 'hi' ||
        _has(text, ['مرحبا', 'أهلا', 'اهلا', 'السلام', 'صباح']);
    if (greets) {
      final who = user ?? (en ? 'friend' : 'صديقي');
      return en
          ? 'Hello $who! $name is so happy to see you! 🐾'
          : 'أهلاً يا $who! $name ${ar('سعيد', 'سعيدة')} جداً برؤيتك! 🐾';
    }

    if (_has(lower, ['love you']) || _has(text, ['أحبك', 'احبك', 'نحبك'])) {
      return en ? 'I love you more! ❤️' : 'وأنا أحبك أكثر! ❤️';
    }

    final follow = memory?.followUpCandidate(now ?? DateTime.now());
    if (follow != null) {
      return en
          ? 'By the way… how did ${follow.value} go?'
          : 'بالمناسبة… كيف جرى ${follow.value}؟';
    }

    // A question this brain cannot answer. The pet is a small animal with no
    // encyclopedia, and pretending to have one produced the worst reply of all:
    // "tilts his head and listens closely… tell me more!" handed to someone who
    // had just asked a direct question. Saying it does not know is honest, it is
    // short, and it is true for every question this branch will ever see.
    if (asksSomething) {
      return en
          ? 'I am only a little ${_animalWord(pet, english: true)}… I do not '
              'know that one. But I am listening!'
          : 'أنا ${_animalWord(pet)} صغير فقط… لا أعرف هذه. لكنني أسمعك!';
    }

    return en
        ? '$name tilts ${f ? 'her' : 'his'} head and listens closely… tell me more!'
        : '$name ${ar('يميل رأسه ويستمع', 'تميل رأسها وتستمع')} باهتمام… أخبرني أكثر!';
  }

  /// The species in one word, for the "I am only a little puppy" line.
  static String _animalWord(PetState pet, {bool english = false}) {
    switch (pet.species) {
      case 'cat':
        return english ? 'cat' : 'قطة';
      case 'bunny':
        return english ? 'bunny' : 'أرنب';
      default:
        return english ? 'puppy' : 'جرو';
    }
  }
}
