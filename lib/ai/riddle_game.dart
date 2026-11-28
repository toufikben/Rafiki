import 'dart:math';

import 'joke_book.dart';

class Riddle {
  const Riddle(this.question, this.answers, this.hint);
  final String question;

  /// Accepted answers (any one counts), normalised before comparing.
  final List<String> answers;
  final String hint;
}

/// What the pet says back in the riddle game.
class RiddleTurn {
  const RiddleTurn(this.reply, {this.solved = false, this.finished = false});
  final String reply;
  final bool solved;

  /// The round is over (solved or revealed).
  final bool finished;
}

/// A riddle game that works with or without a model: the pet asks, gives a
/// hint after a wrong guess, reveals after the second, and keeps score.
class RiddleGame {
  RiddleGame({Random? random}) : _random = random ?? Random();

  final Random _random;
  Riddle? _current;
  bool _arabic = false;
  int _wrong = 0;
  int score = 0;
  final Set<int> _asked = <int>{};

  bool get active => _current != null;

  /// The riddle being played, if any.
  Riddle? get current => _current;

  static bool asksForRiddle(String text) {
    final lower = text.toLowerCase();
    return RegExp(r'\b(riddle|puzzle|quiz me)\b').hasMatch(lower) ||
        RegExp('(لغز|ألغاز|الغاز|حزورة|فزورة|حزر)').hasMatch(text);
  }

  static bool givesUp(String text) {
    final lower = text.toLowerCase();
    return RegExp(r"\b(i give up|tell me|don'?t know|no idea|answer)\b")
            .hasMatch(lower) ||
        RegExp('(استسلم|أستسلم|لا أعرف|لا اعرف|ما نعرفش|ما اعرف|قل لي|قولي|الجواب|الإجابة)')
            .hasMatch(text);
  }

  /// Starts a new round and returns the question.
  String start({required bool arabic}) {
    _arabic = arabic;
    final bank = arabic ? riddlesArabic : riddlesEnglish;
    if (_asked.length >= bank.length) _asked.clear();
    int index;
    do {
      index = _random.nextInt(bank.length);
    } while (_asked.contains(index));
    _asked.add(index);
    _current = bank[index];
    _wrong = 0;
    return arabic
        ? 'لغز! 🧩 ${_current!.question}'
        : 'Riddle time! 🧩 ${_current!.question}';
  }

  static bool _matches(String guess, String answer) {
    final g = ' ${JokeBook.normalize(guess)} ';
    final a = JokeBook.normalize(answer);
    if (a.isEmpty) return false;
    // "it's a towel", "الجواب هو المنشفة": the answer anywhere in the guess.
    return g.contains(' $a ') ||
        g.contains(' ال$a ') ||
        (a.startsWith('ال') && g.contains(' ${a.substring(2)} '));
  }

  /// Checks a guess and answers it.
  RiddleTurn guess(String text) {
    final riddle = _current;
    if (riddle == null) return const RiddleTurn('', finished: true);
    final right = riddle.answers.first;
    if (riddle.answers.any((a) => _matches(text, a))) {
      score++;
      _current = null;
      return RiddleTurn(
        _arabic
            ? 'صحيح! إنه "$right" 🎉 نقاطك: $score. تريد لغزاً آخر؟'
            : 'Correct! It\'s "$right" 🎉 Your score: $score. Another one?',
        solved: true,
        finished: true,
      );
    }
    if (givesUp(text) || _wrong >= 1) {
      _current = null;
      return RiddleTurn(
        _arabic
            ? 'الجواب: "$right" 😄 تريد لغزاً آخر؟'
            : 'The answer is "$right" 😄 Want another?',
        finished: true,
      );
    }
    _wrong++;
    return RiddleTurn(_arabic
        ? 'لا، حاول مرة أخرى! تلميح: ${riddle.hint}'
        : 'Not quite! Hint: ${riddle.hint}');
  }

  void stop() => _current = null;
}

const List<Riddle> riddlesArabic = [
  Riddle('ما الشيء الذي كلما زاد نقص؟', ['العمر'], 'كل سنة يكبر الإنسان…'),
  Riddle('ما الشيء الذي له أسنان ولا يعض؟', ['المشط'], 'نستعمله للشعر'),
  Riddle('ما الشيء الذي يكتب ولا يقرأ؟', ['القلم'], 'تجده في المقلمة'),
  Riddle('ما الشيء الذي له عين ولا يرى؟', ['الإبرة', 'الابرة'],
      'تُستعمل في الخياطة'),
  Riddle('ما الشيء الذي يمشي بلا أرجل ويبكي بلا عيون؟',
      ['السحاب', 'الغيم', 'الغيمة'], 'في السماء ويجلب المطر'),
  Riddle('ما الشيء الذي كلما أخذت منه كبر؟', ['الحفرة'], 'تحفرها في الأرض'),
  Riddle('ما الشيء الذي له رقبة ولا رأس له؟', ['الزجاجة', 'القارورة'],
      'نشرب منها الماء'),
  Riddle('ما الشيء الذي يملأ الغرفة ولا يأخذ مكاناً؟', ['الضوء', 'النور'],
      'تشعله عندما يحل الظلام'),
  Riddle('ما الشيء الذي تراه في الليل ثلاث مرات وفي النهار مرة واحدة؟',
      ['اللام', 'حرف اللام'], 'إنه حرف!'),
  Riddle(
      'ما الشيء الذي يتكلم كل اللغات؟', ['الصدى'], 'تسمعه في الجبال والكهوف'),
  Riddle('ما الشيء الذي يجري ولا يمشي؟', ['الماء', 'النهر'], 'نشربه'),
  Riddle('شيء كلما مسحته ازداد بللاً، ما هو؟', ['المنشفة', 'المنشفه', 'الفوطة'],
      'نستعملها بعد الاستحمام'),
  Riddle(
      'له أوراق وليس شجرة، وله جلد وليس حيواناً، ما هو؟', ['الكتاب'], 'نقرأه'),
  Riddle('ما الشيء الذي يرتفع ولا ينزل أبداً؟', ['العمر', 'السن'],
      'نحتفل به كل سنة'),
  Riddle(
      'بيت بلا أبواب ولا نوافذ، ما هو؟', ['البيضة', 'البيض'], 'تضعه الدجاجة'),
  Riddle('ما الشيء الذي إذا وضعته في الثلاجة لا يبرد؟',
      ['الفلفل', 'الفلفل الحار', 'الشطة'], 'طعمه حار!'),
  Riddle('أخضر في الخارج وأحمر في الداخل وبذوره سوداء، ما هو؟',
      ['البطيخ', 'الدلاع', 'الحبحب'], 'فاكهة الصيف'),
  Riddle('له ذيل وليس حيواناً، ويطير وليس طائراً، ما هو؟',
      ['الطائرة الورقية', 'الطائرة'], 'نطيّره في يوم فيه ريح'),
  Riddle('ما الحيوان الذي ينام وعيناه مفتوحتان؟', ['السمكة', 'السمك'],
      'يعيش في الماء'),
  Riddle('ما الشيء الذي لك ويستعمله الناس أكثر منك؟', ['اسمك', 'الاسم'],
      'ينادونك به'),
  Riddle('يحمل بيته على ظهره أينما ذهب، من هو؟',
      ['السلحفاة', 'الحلزون', 'البزاقة'], 'بطيء جداً'),
  Riddle('ما الشيء الذي يقرصك ولا تراه؟', ['الجوع'], 'تشعر به قبل الأكل'),
];

const List<Riddle> riddlesEnglish = [
  Riddle('What has keys but can\'t open locks?', ['piano', 'keyboard'],
      'It makes music'),
  Riddle(
      'What has hands but can\'t clap?', ['clock', 'watch'], 'It tells time'),
  Riddle('What gets wetter the more it dries?', ['towel'],
      'You use it after a bath'),
  Riddle('What has a neck but no head?', ['bottle'], 'You drink from it'),
  Riddle(
      'What has an eye but cannot see?', ['needle'], 'It is used for sewing'),
  Riddle(
      'What has teeth but can\'t bite?', ['comb'], 'You use it on your hair'),
  Riddle('What goes up but never comes down?', ['age', 'your age'],
      'It grows every birthday'),
  Riddle('What can you catch but not throw?', ['cold', 'a cold'], 'Achoo!'),
  Riddle('What has many leaves but is not a tree?', ['book'], 'You read it'),
  Riddle('What runs but never walks?', ['water', 'river'], 'You drink it'),
  Riddle('What belongs to you, but others use it more?', ['name', 'your name'],
      'People call you by it'),
  Riddle('What fills a room but takes no space?', ['light'],
      'You switch it on at night'),
  Riddle('What has four legs but cannot walk?', ['table', 'chair', 'bed'],
      'You sit or eat at it'),
  Riddle('I\'m tall when young and short when old. What am I?', ['candle'],
      'It has a flame'),
  Riddle('What is full of holes but still holds water?', ['sponge'],
      'You wash dishes with it'),
  Riddle('What kind of room has no doors or windows?', ['mushroom'],
      'It grows in the forest'),
  Riddle('What can travel around the world while staying in a corner?',
      ['stamp', 'a stamp'], 'You put it on a letter'),
  Riddle('What has a tail and flies but is not a bird?', ['kite'],
      'It loves a windy day'),
  Riddle('What has a face and two hands but no arms or legs?', ['clock'],
      'Tick tock'),
  Riddle(
      'What animal sleeps with its eyes open?', ['fish'], 'It lives in water'),
  Riddle('What carries its house on its back?', ['turtle', 'snail', 'tortoise'],
      'Very, very slow'),
  Riddle('What word is spelled wrong in every dictionary?', ['wrong'],
      'Read the question again!'),
];
