import '../ai/joke_book.dart';
import 'trick_book.dart';

/// Something the user can ask the dog out loud.
enum VoiceIntent {
  trick,
  love,
  come,
  dance,
  sleep,
  joke,
  play,
  praise,
  hello,
  eat,
  drink,
  bath,
  wake,
  stop
}

class VoiceCommand {
  const VoiceCommand(this.intent, {this.trick});
  final VoiceIntent intent;
  final Trick? trick;
}

/// What a spoken sentence means to the dog: was it called by its name, and
/// what was it asked to do.
class HeardSentence {
  const HeardSentence({required this.calledByName, this.command});
  final bool calledByName;
  final VoiceCommand? command;
}

/// Understands "Rafiq, jump!", "رفيق تدحرج", "رفيق أحبك"…
///
/// The name is matched by sound, not spelling: a dog named "Rafiq" in Latin
/// letters still hears "رفيق" from an Arabic speech recogniser, because both
/// reduce to the same consonant skeleton (r-f-q).
class VoiceCommands {
  VoiceCommands._();

  static const Map<String, String> _arabicToLatin = {
    'ا': '',
    'أ': '',
    'إ': '',
    'آ': '',
    'ء': '',
    'ئ': '',
    'ؤ': '',
    'ى': '',
    'و': '',
    'ي': '',
    'ة': '',
    'ه': 'h',
    'ح': 'h',
    'خ': 'k',
    'ب': 'b',
    'ت': 't',
    'ث': 't',
    'ج': 'j',
    'د': 'd',
    'ذ': 'd',
    'ر': 'r',
    'ز': 'z',
    'س': 's',
    'ش': 's',
    'ص': 's',
    'ض': 'd',
    'ط': 't',
    'ظ': 'z',
    'ع': '',
    'غ': 'g',
    'ف': 'f',
    'ق': 'q',
    'ك': 'k',
    'ل': 'l',
    'م': 'm',
    'ن': 'n',
    'پ': 'b',
    'چ': 'j',
    'ڤ': 'f',
    'گ': 'g',
  };

  /// A rough sound skeleton: consonants only, similar sounds merged, so
  /// spelling and script differences disappear.
  static String soundKey(String word) {
    var s = word.toLowerCase();
    final b = StringBuffer();
    for (final ch in s.split('')) {
      final mapped = _arabicToLatin[ch];
      if (mapped != null) {
        b.write(mapped);
      } else if (RegExp('[a-z]').hasMatch(ch)) {
        b.write(ch);
      }
    }
    s = b
        .toString()
        .replaceAll('ph', 'f')
        .replaceAll('ck', 'k')
        .replaceAll('kh', 'k')
        .replaceAll('sh', 's')
        .replaceAll('th', 't')
        .replaceAll('gh', 'g')
        .replaceAll('dh', 'd')
        .replaceAll('c', 'k')
        .replaceAll('x', 'ks')
        .replaceAll(RegExp('[aeiouyw]'), '')
        .replaceAll('q', 'k')
        .replaceAll('v', 'f')
        .replaceAll('p', 'b');
    // Doubled letters count once.
    return s.replaceAllMapped(RegExp(r'(.)\1+'), (m) => m.group(1)!);
  }

  /// Whether [sentence] contains [name] (by sound), word by word.
  ///
  /// Recognisers often mishear a pet's name by one sound ("Rafiq" comes
  /// back as "Rafi", "Refik", "رفيج"), so for names of three or more
  /// consonants one sound may differ, as long as the first one matches.
  static bool mentions(String sentence, String name) {
    final target = soundKey(name);
    if (target.isEmpty) return false;
    final words = JokeBook.normalize(sentence).split(' ');
    bool close(String w) {
      final k = soundKey(w);
      if (k == target) return true;
      return target.length >= 3 &&
          k.isNotEmpty &&
          k[0] == target[0] &&
          _distance(k, target) <= 1;
    }

    for (var i = 0; i < words.length; i++) {
      // "يا رفيق", "ورفيق": strip a stuck-on "و" or "يا".
      for (final w in [
        words[i],
        words[i].replaceFirst(RegExp('^(و|يا)'), '')
      ]) {
        if (close(w)) return true;
      }
      // A two-word name ("Abu Rafiq") spoken as two words.
      if (i + 1 < words.length &&
          soundKey('${words[i]}${words[i + 1]}') == target) {
        return true;
      }
    }
    return false;
  }

  /// Levenshtein distance between two short strings.
  static int _distance(String a, String b) {
    var prev = List<int>.generate(b.length + 1, (i) => i);
    for (var i = 1; i <= a.length; i++) {
      final cur = List<int>.filled(b.length + 1, 0)..[0] = i;
      for (var j = 1; j <= b.length; j++) {
        final cost = a[i - 1] == b[j - 1] ? 0 : 1;
        cur[j] = [prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + cost]
            .reduce((x, y) => x < y ? x : y);
      }
      prev = cur;
    }
    return prev[b.length];
  }

  static final Map<VoiceIntent, RegExp> _intents = {
    VoiceIntent.love: RegExp(
        r"\b(i love you|love you|i like you)\b|أحبك|احبك|نحبك|بحبك|نبغيك|أموت عليك|حبيبي",
        caseSensitive: false),
    VoiceIntent.come: RegExp(
        r'\b(come|come here|here boy|here girl)\b|تعال|تعالي|تعالى|أجي|اجي|آجي|ارواح|أرواح|هنا|كم هير',
        caseSensitive: false),
    VoiceIntent.dance: RegExp(r'\b(dance|dancing)\b|ارقص|أرقص|ارقصي|رقص|اشطح',
        caseSensitive: false),
    VoiceIntent.sleep: RegExp(
        r'\b(sleep|go to sleep|bed ?time)\b|نام|نم |نامي|ارقد للنوم|وقت النوم',
        caseSensitive: false),
    VoiceIntent.joke: RegExp(
        r'\b(joke|make me laugh)\b|نكت|اضحكني|أضحكني|ضحكني',
        caseSensitive: false),
    VoiceIntent.play: RegExp(
        r"\b(play|let'?s play|ball)\b|العب|نلعب|لنلعب|الكرة|كورة",
        caseSensitive: false),
    VoiceIntent.hello: RegExp(
        r'\b(hello|hi|hey|good morning)\b|مرحبا|اهلا|أهلا|السلام|صباح الخير|سلام',
        caseSensitive: false),
  };

  /// Everyday care, matched word by word (so "قف" never fires inside
  /// "اقفز"). Arabic in several dialects, English, and English as an Arabic
  /// recogniser writes it.
  static const Map<VoiceIntent, List<String>> _careWords = {
    VoiceIntent.eat: [
      'eat', 'food', 'hungry', 'dinner', 'breakfast', 'كل', 'كول', 'تاكل',
      'تأكل', 'ناكل', 'جوعان',
      'جائع', 'جيعان', 'الاكل', 'الأكل', 'اكل', 'طعام', 'غداء', 'عشاء', 'فطور',
      // English as an Arabic recogniser writes it.
      'ايت', 'إيت', 'فود', 'هنقري', 'هانجري',
    ],
    VoiceIntent.drink: [
      'drink',
      'water',
      'thirsty',
      'اشرب',
      'شرب',
      'تشرب',
      'عطشان',
      'ماء',
      'الماء',
      'درينك',
      'ترينك',
      'درنك',
      'ووتر',
      'واتر',
    ],
    VoiceIntent.bath: [
      'bath',
      'wash',
      'shower',
      'clean',
      'حمام',
      'الحمام',
      'استحم',
      'دوش',
      'نظف',
      'تنظف',
      'اغسل',
      'غسيل',
      'كلين',
      'باث',
      'شاور',
      'واش',
    ],
    VoiceIntent.wake: [
      'wake',
      'wake up',
      'get up',
      'استيقظ',
      'اصحى',
      'اصحا',
      'انهض',
      'ناض',
      'نوض',
      'فيق',
      'قوم',
      'ويك اب',
      'ويك',
      'قيت اب',
    ],
    VoiceIntent.stop: [
      'stop',
      'stay',
      'wait',
      'freeze',
      'quiet',
      'توقف',
      'قف',
      'اوقف',
      'أوقف',
      'اسكت',
      'هدوء',
      'بركا',
      'يكفي',
      'خلاص',
      'انتظر',
      'استنى',
      'ابق',
      'ابقى',
      'ستوب',
      'ستاي',
      'ويت',
    ],
    VoiceIntent.sleep: [
      'good night',
      'تصبح على خير',
      'نوم',
      'روح تنام',
      'سليب',
      'قود نايت',
      'جود نايت'
    ],
    VoiceIntent.dance: ['دانس', 'شطح'],
    VoiceIntent.love: [
      'bisou',
      'بوسه',
      'بوسة',
      'عانقني',
      'حضن',
      'نبغيك',
      'لاف يو',
      'اي لاف يو'
    ],
    VoiceIntent.come: ['كم هير', 'كام', 'كمون', 'كم اون'],
    VoiceIntent.play: ['بلاي', 'بول', 'فتش'],
    VoiceIntent.hello: ['هلو', 'هالو', 'هاي'],
    VoiceIntent.joke: ['جوك', 'تل مي اجوك'],
  };

  static VoiceIntent? _care(String sentence) {
    final text = ' ${JokeBook.normalize(sentence)} ';
    VoiceIntent? best;
    var bestLen = 0;
    for (final e in _careWords.entries) {
      for (final w in e.value) {
        final n = JokeBook.normalize(w);
        if (n.isNotEmpty && text.contains(' $n ') && n.length > bestLen) {
          best = e.key;
          bestLen = n.length;
        }
      }
    }
    return best;
  }

  /// Reads a sentence heard while listening for the dog's [name].
  static HeardSentence understand(String sentence, String name) {
    final called = mentions(sentence, name);
    if (TrickBook.isPraise(sentence)) {
      return HeardSentence(
          calledByName: called,
          command: const VoiceCommand(VoiceIntent.praise));
    }
    final trick = TrickBook.parse(sentence);
    if (trick != null) {
      return HeardSentence(
        calledByName: called,
        command: VoiceCommand(VoiceIntent.trick, trick: trick),
      );
    }
    final care = _care(sentence);
    if (care != null) {
      return HeardSentence(calledByName: called, command: VoiceCommand(care));
    }
    for (final e in _intents.entries) {
      if (e.value.hasMatch(sentence)) {
        return HeardSentence(
            calledByName: called, command: VoiceCommand(e.key));
      }
    }
    return HeardSentence(calledByName: called);
  }
}
