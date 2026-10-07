import '../ai/joke_book.dart';
import 'trick_book.dart';

/// Something the user can ask the dog out loud.
enum VoiceIntent { trick, love, come, dance, sleep, joke, play, praise, hello }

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
    'ا': '', 'أ': '', 'إ': '', 'آ': '', 'ء': '', 'ئ': '', 'ؤ': '', 'ى': '',
    'و': '', 'ي': '', 'ة': '', 'ه': 'h', 'ح': 'h', 'خ': 'k', 'ب': 'b',
    'ت': 't', 'ث': 't', 'ج': 'j', 'د': 'd', 'ذ': 'd', 'ر': 'r', 'ز': 'z',
    'س': 's', 'ش': 's', 'ص': 's', 'ض': 'd', 'ط': 't', 'ظ': 'z', 'ع': '',
    'غ': 'g', 'ف': 'f', 'ق': 'q', 'ك': 'k', 'ل': 'l', 'م': 'm', 'ن': 'n',
    'پ': 'b', 'چ': 'j', 'ڤ': 'f', 'گ': 'g',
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
    s = b.toString()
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
  static bool mentions(String sentence, String name) {
    final target = soundKey(name);
    if (target.isEmpty) return false;
    final words = JokeBook.normalize(sentence).split(' ');
    for (var i = 0; i < words.length; i++) {
      // "يا رفيق", "ورفيق": strip a stuck-on "و" or "يا".
      for (final w in [words[i], words[i].replaceFirst(RegExp('^(و|يا)'), '')]) {
        if (soundKey(w) == target) return true;
      }
      // A two-word name ("Abu Rafiq") spoken as two words.
      if (i + 1 < words.length && soundKey('${words[i]}${words[i + 1]}') == target) {
        return true;
      }
    }
    return false;
  }

  static final Map<VoiceIntent, RegExp> _intents = {
    VoiceIntent.love: RegExp(
        r"\b(i love you|love you|i like you)\b|أحبك|احبك|نحبك|بحبك|نبغيك|أموت عليك|حبيبي",
        caseSensitive: false),
    VoiceIntent.come: RegExp(r'\b(come|come here|here boy|here girl)\b|تعال|تعالي|أجي|اجي|هنا',
        caseSensitive: false),
    VoiceIntent.dance: RegExp(r'\b(dance|dancing)\b|ارقص|أرقص|ارقصي|رقص|اشطح', caseSensitive: false),
    VoiceIntent.sleep: RegExp(r'\b(sleep|go to sleep|bed ?time)\b|نام|نم |نامي|ارقد للنوم|وقت النوم',
        caseSensitive: false),
    VoiceIntent.joke: RegExp(r'\b(joke|make me laugh)\b|نكت|اضحكني|أضحكني|ضحكني', caseSensitive: false),
    VoiceIntent.play: RegExp(r"\b(play|let'?s play|ball)\b|العب|نلعب|لنلعب|الكرة|كورة", caseSensitive: false),
    VoiceIntent.hello: RegExp(r'\b(hello|hi|hey|good morning)\b|مرحبا|اهلا|أهلا|السلام|صباح الخير|سلام',
        caseSensitive: false),
  };

  /// Reads a sentence heard while listening for the dog's [name].
  static HeardSentence understand(String sentence, String name) {
    final called = mentions(sentence, name);
    if (TrickBook.isPraise(sentence)) {
      return HeardSentence(calledByName: called, command: const VoiceCommand(VoiceIntent.praise));
    }
    final trick = TrickBook.parse(sentence);
    if (trick != null) {
      return HeardSentence(
        calledByName: called,
        command: VoiceCommand(VoiceIntent.trick, trick: trick),
      );
    }
    for (final e in _intents.entries) {
      if (e.value.hasMatch(sentence)) {
        return HeardSentence(calledByName: called, command: VoiceCommand(e.key));
      }
    }
    return HeardSentence(calledByName: called);
  }
}
