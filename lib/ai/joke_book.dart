import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// Every joke the pet tells, remembered so it is not told again.
///
/// Two sources: the model writes new jokes from a random topic and style
/// (and is shown the last few so it does not echo them), and a built-in bank
/// is walked in a per-install shuffled order without repeats. A joke from
/// either source is rejected when it is too close to one already told.
class JokeBook {
  JokeBook({this.fileProvider, Random? random}) : _random = random ?? Random();

  final Future<File> Function()? fileProvider;
  final Random _random;

  /// How many told jokes are remembered for the "is it new" check.
  static const int historySize = 400;

  final List<String> _told = <String>[];
  final Map<String, int> _cursor = <String, int>{};
  int _seed = 0;
  bool _loaded = false;
  Future<void>? _loading;

  bool get isLoaded => _loaded;
  List<String> get told => List.unmodifiable(_told);

  Future<File> _file() async {
    if (fileProvider != null) return fileProvider!();
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/rafiq_jokes.json');
  }

  Future<void> load() => _loading ??= _load();

  Future<void> _load() async {
    try {
      final file = await _file();
      if (await file.exists()) {
        final j = jsonDecode(await file.readAsString());
        if (j is Map) {
          _seed = (j['seed'] as num?)?.toInt() ?? 0;
          final told = j['told'];
          if (told is List) _told.addAll(told.whereType<String>());
          final cursor = j['cursor'];
          if (cursor is Map) {
            cursor.forEach((k, v) {
              if (v is num) _cursor['$k'] = v.toInt();
            });
          }
        }
      }
    } catch (error) {
      debugPrint('Joke book load failed: $error');
    }
    if (_seed == 0) _seed = 1 + _random.nextInt(1 << 30);
    _loaded = true;
  }

  Future<void> _save() async {
    try {
      final file = await _file();
      await file.writeAsString(jsonEncode({
        'v': 1,
        'seed': _seed,
        'told': _told,
        'cursor': _cursor,
      }));
    } catch (error) {
      debugPrint('Joke book save failed: $error');
    }
  }

  /// Lower-case letters and digits only, Arabic letter variants folded, so
  /// "Joke!" and "joke" or "أ" and "ا" compare equal.
  static String normalize(String text) {
    var s = text.toLowerCase();
    s = s
        .replaceAll(RegExp('[إأآٱ]'), 'ا')
        .replaceAll('ة', 'ه')
        .replaceAll('ى', 'ي')
        .replaceAll(RegExp('[ً-ْـ]'), '');
    s = s.replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), ' ');
    return s.trim();
  }

  static Set<String> _words(String text) =>
      normalize(text).split(' ').where((w) => w.length > 1).toSet();

  /// Word overlap between two jokes, 0 (nothing shared) .. 1 (same words).
  static double similarity(String a, String b) {
    final wa = _words(a);
    final wb = _words(b);
    if (wa.isEmpty || wb.isEmpty) return 0;
    final common = wa.intersection(wb).length;
    return common / (wa.length + wb.length - common);
  }

  /// True when no told joke is close to [joke].
  bool isFresh(String joke) {
    for (final old in _told) {
      if (similarity(old, joke) >= 0.55) return false;
    }
    return true;
  }

  Future<void> remember(String joke) async {
    await load();
    _told.add(joke);
    if (_told.length > historySize) {
      _told.removeRange(0, _told.length - historySize);
    }
    await _save();
  }

  Future<void> clear() async {
    _told.clear();
    _cursor.clear();
    try {
      final file = await _file();
      if (await file.exists()) await file.delete();
    } catch (_) {}
  }

  /// The last few jokes, for the model's "do not repeat" list.
  List<String> recent(int count) =>
      _told.length <= count ? List.of(_told) : _told.sublist(_told.length - count);

  /// The next built-in joke not told yet, in this install's shuffled order.
  /// After the whole bank has been heard the order starts again.
  String nextFromBank({required bool arabic}) {
    final bank = arabic ? jokesArabic : jokesEnglish;
    final key = arabic ? 'ar' : 'en';
    final order = List<int>.generate(bank.length, (i) => i)
      ..shuffle(Random(_seed + (arabic ? 7 : 13)));
    final start = _cursor[key] ?? 0;
    for (var offset = 0; offset < bank.length; offset++) {
      final joke = bank[order[(start + offset) % bank.length]];
      if (isFresh(joke)) {
        _cursor[key] = (start + offset + 1) % bank.length;
        return joke;
      }
    }
    // Everything has been heard recently: carry on in order.
    _cursor[key] = (start + 1) % bank.length;
    return bank[order[start % bank.length]];
  }

  /// Takes a bank joke and remembers it.
  Future<String> tellFromBank({required bool arabic}) async {
    await load();
    final joke = nextFromBank(arabic: arabic);
    await remember(joke);
    return joke;
  }

  /// Topics and styles the model is given at random, so two requests rarely
  /// ask for the same thing.
  static const List<String> topicsArabic = [
    'الطعام', 'النوم', 'القطط', 'المدرسة', 'الهاتف', 'المطر', 'العظام',
    'الكرة', 'الفضاء', 'البحر', 'الأسماك', 'الطيور', 'الواجب المنزلي',
    'الحاسوب', 'الشتاء', 'الصيف', 'الفواكه', 'الخضروات', 'السيارات',
    'الرياضيات', 'الألوان', 'الحديقة', 'الجيران', 'المطبخ', 'الدراجة',
    'القمر', 'النجوم', 'الديناصورات', 'الفيل', 'الزرافة', 'البطريق',
    'النحلة', 'السلحفاة', 'الأرنب', 'الحلوى', 'الساعة', 'المنبه',
    'الاستحمام', 'الأحذية', 'جحا',
  ];

  static const List<String> topicsEnglish = [
    'food', 'naps', 'cats', 'school', 'phones', 'rain', 'bones', 'balls',
    'space', 'the sea', 'fish', 'birds', 'homework', 'computers', 'winter',
    'summer', 'fruit', 'vegetables', 'cars', 'math', 'colors', 'the garden',
    'neighbors', 'the kitchen', 'bikes', 'the moon', 'stars', 'dinosaurs',
    'elephants', 'giraffes', 'penguins', 'bees', 'turtles', 'rabbits',
    'candy', 'clocks', 'alarm clocks', 'bath time', 'shoes', 'music',
  ];

  static const List<String> stylesArabic = [
    'لغز مضحك بسؤال وجواب',
    'نكتة قصيرة بسؤال "لماذا"',
    'موقف مضحك قصير جداً',
    'حوار مضحك من سطرين بين حيوانين',
    'نكتة عن نفسك ككلب أليف',
  ];

  static const List<String> stylesEnglish = [
    'a question-and-answer riddle',
    'a short "why did..." joke',
    'a tiny funny story',
    'a two-line funny dialogue between two animals',
    'a joke about yourself as a pet dog',
    'a knock-knock joke',
  ];

  /// The model's instruction for one new joke.
  String aiInstruction({
    required String petName,
    required bool arabic,
    String? userName,
  }) {
    final topics = arabic ? topicsArabic : topicsEnglish;
    final styles = arabic ? stylesArabic : stylesEnglish;
    final topic = topics[_random.nextInt(topics.length)];
    final style = styles[_random.nextInt(styles.length)];
    final avoid = recent(5);
    if (arabic) {
      return 'أنت $petName، كلب أليف مرح. اكتب $style عن "$topic"، '
          'جديدة ولطيفة ومناسبة للأطفال، بالعربية الفصحى البسيطة، في جملة '
          'أو جملتين فقط${userName != null ? '، وخاطب صاحبك $userName' : ''}.'
          '${avoid.isEmpty ? '' : ' لا تكرر أياً من هذه النكات: ${avoid.join(' | ')}.'}'
          ' اكتب النكتة فقط.';
    }
    return 'You are $petName, a playful pet dog. Write $style about $topic: '
        'new, cute and child-friendly, in English, one or two sentences'
        '${userName != null ? ', addressed to your person $userName' : ''}.'
        '${avoid.isEmpty ? '' : ' Do not repeat any of these: ${avoid.join(' | ')}.'}'
        ' Write only the joke.';
  }

  /// Whether the user is asking for a joke.
  static bool asksForJoke(String text) {
    final lower = text.toLowerCase();
    return RegExp(r'\b(joke|jokes|make me laugh|something funny)\b')
            .hasMatch(lower) ||
        RegExp('(نكت|نكته|نكتة|نكات|اضحكني|أضحكني|ضحكني|نضحك|طرفة|نكتي)')
            .hasMatch(text);
  }
}

/// Built-in jokes, original or traditional (Juha tales are folklore).
const List<String> jokesArabic = [
  'ما الشيء الذي كلما أخذت منه كبر؟ الحفرة!',
  'لماذا لا تلعب الأسماك كرة السلة؟ لأنها تخاف من الشبكة!',
  'أنا لا أطارد ذيلي… أنا فقط أتأكد أنه ما زال يتبعني!',
  'لماذا احمرّت الطماطم؟ لأنها رأت السلطة تتغير!',
  'سألت القطة الفأر: لماذا تجري دائماً؟ قال: لأن المشي معك خطير!',
  'قال القمر للشمس: لماذا تستيقظين باكراً؟ قالت: لأنك تسهر وتترك لي كل العمل!',
  'ما الشيء الذي له أسنان ولا يعض؟ المشط!',
  'قال الهاتف للشاحن: من دونك أشعر أن طاقتي صفر!',
  'لماذا لا تثرثر الزرافة؟ لأن الكلمات تأخذ وقتاً طويلاً حتى تصل إلى فمها!',
  'لماذا كان كتاب الرياضيات حزيناً؟ لأنه مليء بالمسائل!',
  'ما الذي يمشي بلا أرجل ويبكي بلا عيون؟ السحاب!',
  'سُئل جحا: أيهما أنفع، الشمس أم القمر؟ قال: القمر، لأنه يضيء في الليل حين نحتاجه، أما الشمس فتأتي والدنيا مضيئة أصلاً!',
  'أضاع جحا خاتمه داخل البيت فبحث عنه خارجه، فسألوه لماذا؟ قال: لأن الخارج مضيء!',
  'لماذا يحمل الكنغر حقيبة دائماً؟ لأنه لا يثق بجيوب الآخرين!',
  'قال العصفور للشجرة: شكراً على الشقة، والإيجار أغنية كل صباح!',
  'قلت لأمي: لماذا لا أستطيع الكلام؟ قالت: لأنك ستطلب البسكويت كل دقيقة!',
  'قال الصفر للثمانية: حزامك جميل!',
  'لماذا ذهب الحاسوب إلى الطبيب؟ لأنه أصيب بفيروس!',
  'لماذا رمى الولد الساعة من النافذة؟ أراد أن يرى الوقت يطير!',
  'لماذا يحب الأخطبوط الرياضيات؟ لأن عنده ثماني أذرع يعدّ بها!',
  'لماذا أحب الحاسوب؟ لأن فيه فأرة أطاردها ولا تهرب أبداً!',
  'ما الشيء الذي تراه في الليل ثلاث مرات وفي النهار مرة واحدة؟ حرف اللام!',
  'ما الشيء الذي يكتب ولا يقرأ؟ القلم!',
  'ما الشيء الذي يملأ الغرفة ولا يأخذ مكاناً؟ الضوء!',
  'لماذا تحب النحلة الصباح؟ لأنها تقول لكل زهرة: صباح العسل!',
  'قال الثلج للشمس: لا تنظري إليّ هكذا، أنا أذوب من الخجل!',
  'قال الدب في الشتاء: لا تتصلوا بي، أنا على وضع عدم الإزعاج ثلاثة أشهر!',
  'لماذا يمشي البطريق بهدوء؟ لأنه يرتدي بدلة رسمية ولا يريد أن يتّسخ!',
  'لماذا لبست ساعة؟ لأعرف متى يحين وقت الأكل… كل خمس دقائق!',
  'سؤال يحيرني: لماذا ترمي الكرة ثم تريدها مني؟ قرّر ماذا تريد!',
  'قالت السلحفاة: لست بطيئة، أنا فقط أستمتع بالمنظر أكثر منكم!',
  'لماذا تحمل الحلزونة بيتها معها؟ لأنها لا تثق بأسعار الإيجار!',
  'ما الذي له رقبة ولا رأس له؟ الزجاجة!',
  'ما الذي له عين ولا يرى؟ الإبرة!',
  'قال الولد: أبي، هل تعاقبني على شيء لم أفعله؟ قال: لا. قال: الحمد لله، لم أكتب واجبي!',
  'لماذا لبست القطة نظارة؟ لترى الفأر بدقة عالية!',
  'قال البحر للشاطئ: لا شيء… فقط لوّح له بموجة!',
  'لماذا كان المصباح سعيداً؟ لأن كل أفكاره مضيئة!',
  'سأل المعلم: اذكر حيواناً يعيش في القطب. قال التلميذ: دب. قال: وآخر؟ قال: دب آخر!',
  'لماذا لا تذهب الشجرة إلى المدرسة؟ لأنها تخاف أن تضيع أوراقها!',
  'قال الرغيف للزبدة: لا تذوبي الآن، الفطور لم يبدأ بعد!',
  'لماذا جلس الجرو في الظل؟ لأنه لا يريد أن يصبح هوت دوغ!',
  'قال الكلب للقطة: لماذا تنامين كثيراً؟ قالت: أتدرب على أحلام الأسماك!',
  'سألت العظمة الكلب: هل تحبني؟ قال: من كل قلبي… ومعدتي!',
  'ما الشيء الذي يرتفع ولا ينزل أبداً؟ عمرك… وعدد العظام التي أريدها!',
  'لماذا كان الحذاء حزيناً؟ لأن صديقه الآخر ضاع تحت السرير!',
  'لماذا حمل الطالب مظلة إلى الامتحان؟ لأن المعلم قال: ستمطر الأسئلة!',
  'قال الموز للطبيب: أشعر أنني لست بخير… فقال: قشّر همومك!',
];

const List<String> jokesEnglish = [
  'What do you call a dog that does magic? A labracadabrador!',
  "Why did the puppy sit in the shade? It didn't want to be a hot dog!",
  'What do you call a sleeping dinosaur? A dino-snore!',
  "Why don't eggs tell jokes? They'd crack each other up!",
  'What do you call a bear with no teeth? A gummy bear!',
  'Why did the cookie go to the doctor? It felt crummy!',
  "What do you call cheese that isn't yours? Nacho cheese!",
  'Why was the math book sad? It had too many problems!',
  'What does a cloud wear under its raincoat? Thunderwear!',
  'Why did the scarecrow win an award? He was outstanding in his field!',
  'What do you call a fish with no eyes? A fsh!',
  "Why can't a bicycle stand on its own? It's two tired!",
  'What do you call a pile of kittens? A meowntain!',
  'What did the ocean say to the beach? Nothing, it just waved!',
  'What kind of tree fits in your hand? A palm tree!',
  'Why are ghosts bad liars? You can see right through them!',
  'How does a dog stop a video? It presses paws!',
  "What's a dog's favorite instrument? The trom-bone!",
  'Why did the dog sit by the computer? To keep an eye on the mouse!',
  'What do you call a cold dog? A chili dog!',
  'What did one plate say to the other? Dinner is on me!',
  "Why did the banana go to the doctor? It wasn't peeling well!",
  'What has hands but cannot clap? A clock!',
  'What gets wetter the more it dries? A towel!',
  'Why are cats good at video games? They have nine lives!',
  'What do you call an alligator in a vest? An investigator!',
  'What kind of music do planets like? Neptunes!',
  'How do you throw a party in space? You planet!',
  "Why don't skeletons fight each other? They don't have the guts!",
  'What did the zero say to the eight? Nice belt!',
  'What do you call a dog that loves bubble baths? A shampoodle!',
  "What's a puppy's favorite pizza? Pupperoni!",
  "Why do dogs run in circles? It's hard to run in squares!",
  'What do you call a sleeping bull? A bulldozer!',
  "Why did the owl invite friends over? It didn't want to be owl by itself!",
  "What's orange and sounds like a parrot? A carrot!",
  'Why did the computer sneeze? It caught a virus!',
  'What do you call a fake noodle? An impasta!',
  'Knock knock. Who is there? Woof. Woof who? Woof you open the door? I need a cuddle!',
  'What do you call a dog in a snowstorm? A pupsicle!',
  'Why did the student eat his homework? The teacher said it was a piece of cake!',
  "I'm not lazy, I'm in energy-saving mode. Like a phone, but fluffier!",
  'Why did the tomato turn red? It saw the salad dressing!',
  'What do bees do with their honey? They cell it!',
  'Why did the golfer wear two pairs of pants? In case he got a hole in one!',
  'What does a dog say after a long walk? I am dog tired!',
];
