import '../diary/diary_store.dart';

/// What the pet dreamt about, and the one line it says when you open the app.
///
/// ## The idea
///
/// The pet already knows what happened yesterday: `DiaryStore` has counted
/// every meal, every walk, every joke, the water, the steps, the mood, and the
/// one good thing the person wrote. Today that knowledge is used to write a
/// diary page **at night**, after the day is over, and the person has to go
/// looking for it.
///
/// A dream is the same knowledge used the other way round. It is written
/// **before** the person opens the app, out of yesterday's real events, and it
/// is waiting for them: "I dreamt we were walking and your paws were sore, so
/// I carried the ball for you." That is not a notification and not a
/// statistic. It is the animal telling you it was thinking about you while you
/// slept, and it is the cheapest emotional payoff the app can produce: no
/// model file, no download, no network.
///
/// ## Why it is built as two halves
///
/// [DreamEngine.dreamt] decides *what* to dream about, from the day's facts,
/// with no model. [DreamEngine.tell] turns that into one line, either with the
/// model or from a template. Splitting them means the choice of subject is
/// testable and deterministic, and only the wording is at the model's mercy.
/// When there is no model installed, a dream still happens - it is just
/// written by the template, because a pet that only dreams on a good phone is
/// a pet with a class system.
enum DreamSubject {
  /// A day with walks or steps: the two of them went somewhere.
  walking,

  /// A day of play and tricks: the pet chased something.
  playing,

  /// A day of food: the pet dreamt of the kitchen.
  eating,

  /// The person was sad: the pet dreamt of staying close.
  comforting,

  /// The person was happy: the pet dreamt of the cause.
  celebrating,

  /// The person wrote one good thing: the pet dreamt about it.
  treasure,

  /// Chats, jokes, cuddles: the pet dreamt of the person's voice.
  company,

  /// Nothing much happened. A quiet dream is still a dream.
  quiet,
}

/// One night's dream.
class Dream {
  const Dream({
    required this.subject,
    required this.day,
    required this.english,
    this.detail,
    this.mood,
  });

  final DreamSubject subject;

  /// The day the dream is about, as `DiaryStore.dayKey` writes it.
  final String day;

  /// The language the dream is told in.
  final bool english;

  /// The concrete thing from that day the dream is built on: a gratitude
  /// line, a mood, a step count. Null when the dream has no such detail.
  final String? detail;

  /// The user's mood that day, 0..4, when it was logged.
  final int? mood;

  /// The line the pet actually says.
  String get line => _template;

  String get _template => switch ((subject, english)) {
        (DreamSubject.walking, true) =>
          'I dreamt we walked so far that my paws forgot the way home, '
              'and you carried me the last bit.',
        (DreamSubject.walking, false) =>
          'حلمت أننا مشينا كثيراً حتى نسيت أقدامي طريق البيت، '
              'فحملتني في آخر الطريق.',
        (DreamSubject.playing, true) =>
          'I dreamt the ball went over the moon and I jumped after it, '
              'and you caught my tail just in time.',
        (DreamSubject.playing, false) =>
          'حلمت أن الكرة طارت فوق القمر فقفزت وراءها، '
              'وأمسكت ذيلي في اللحظة الأخيرة.',
        (DreamSubject.eating, true) =>
          'I dreamt the kitchen smelled of your cooking and I was allowed '
              'to taste everything twice.',
        (DreamSubject.eating, false) =>
          'حلمت أن المطبخ يفوح برائحة طبخك، وسمح لي أن أتذوق كل شيء مرتين.',
        (DreamSubject.comforting, true) =>
          'I dreamt you were quiet and I lay beside you, and the whole room '
              'got warmer. I hope today is kinder.',
        (DreamSubject.comforting, false) =>
          'حلمت أنك كنت صامتاً فاستلقيت بجانبك، فصار الغرفة كلها أدفأ. '
              'أرجو أن يكون اليوم ألطف.',
        (DreamSubject.celebrating, true) =>
          'I dreamt your good news turned into confetti and I ran through it '
              'barking like a puppy.',
        (DreamSubject.celebrating, false) =>
          'حلمت أن خبرك الجميل صار قصاصات ملوّنة، فركضت بينها كجرو صغير.',
        (DreamSubject.treasure, true) =>
          'I dreamt I buried your good thing like a bone, so it would keep '
              'growing while you slept.',
        (DreamSubject.treasure, false) =>
          'حلمت أنني دفنت شيئك الجميل مثل عظمة، حتى يكبر وأنت نائم.',
        (DreamSubject.company, true) =>
          'I dreamt I heard your voice from far away and came running, '
              'and you were waiting for me.',
        (DreamSubject.company, false) =>
          'حلمت أنني سمعت صوتك من بعيد فركضت نحوك، وكنت تنتظرني.',
        (DreamSubject.quiet, true) =>
          'I dreamt of nothing at all, the way you dream beside someone you '
              'trust. It was a good night.',
        (DreamSubject.quiet, false) =>
          'لم أحلم بشيء، كالنوم بجانب من تثق به. كانت ليلة جيدة.',
      };

  Map<String, dynamic> toJson() => {
        's': subject.name,
        'd': day,
        'e': english,
        if (detail != null) 'x': detail,
        if (mood != null) 'm': mood,
      };

  static Dream? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final day = raw['d'];
    final subjectName = raw['s'];
    if (day is! String || subjectName is! String) return null;
    final subject = DreamSubject.values
        .where((s) => s.name == subjectName)
        .firstOrNull;
    if (subject == null) return null;
    return Dream(
      subject: subject,
      day: day,
      english: raw['e'] == true,
      detail: raw['x'] is String ? raw['x'] as String : null,
      mood: (raw['m'] as num?)?.toInt(),
    );
  }
}

/// Decides what the pet dreamt about, from one day's real facts.
///
/// The ordering is the whole design. It is not arbitrary: a hard day outranks
/// a good one (comfort before celebration), and a good thing the person
/// actually wrote outranks anything they merely did, because their own words
/// are the most meaningful thing in the file.
class DreamEngine {
  DreamEngine._();

  /// The dream for [log], or null when there is no day to dream about.
  ///
  /// [english] is decided by the caller (the app's language), not detected:
  /// a dream is written before the person says anything.
  static Dream? dreamt(
    DayFacts facts,
    DayLog log, {
    required bool english,
  }) {
    // A day with nothing in it is still a night, but it is not worth a mood
    // statement: only the low moods earn a dream of their own.
    final hasAnything = log.total > 0 ||
        (facts.steps ?? 0) > 0 ||
        facts.water > 0 ||
        facts.mood != null ||
        facts.gratitude != null;
    if (!hasAnything) {
      return Dream(
        subject: DreamSubject.quiet,
        day: log.day,
        english: english,
      );
    }

    final mood = facts.mood;
    if (mood != null && mood <= 1) {
      // Sorrow outranks everything: a pet that dreams of the ball on the day
      // its person was sad is not paying attention.
      return Dream(
        subject: DreamSubject.comforting,
        day: log.day,
        english: english,
        mood: mood,
      );
    }
    if (facts.gratitude != null && facts.gratitude!.trim().isNotEmpty) {
      return Dream(
        subject: DreamSubject.treasure,
        day: log.day,
        english: english,
        detail: facts.gratitude!.trim(),
        mood: mood,
      );
    }
    if (mood != null && mood >= 3) {
      return Dream(
        subject: DreamSubject.celebrating,
        day: log.day,
        english: english,
        mood: mood,
      );
    }

    // Among ordinary days, pick the activity with the most of it, so the dream
    // matches the day the person actually had. Ties resolve in this order,
    // which puts the shared activity (a walk) above the indoor ones.
    final walkish = log['walk'] + ((facts.steps ?? 0) >= 2000 ? 1 : 0);
    final playful = log['play'] + log['trick'];
    final fed = log['feed'] + (facts.water >= 6 ? 1 : 0);
    final together = log['chat'] + log['joke'] + log['pet'];

    final candidates = <(int, DreamSubject)>[
      (walkish, DreamSubject.walking),
      (playful, DreamSubject.playing),
      (fed, DreamSubject.eating),
      (together, DreamSubject.company),
    ]..sort((a, b) => b.$1.compareTo(a.$1));

    final best = candidates.first;
    if (best.$1 == 0) {
      return Dream(
        subject: DreamSubject.quiet,
        day: log.day,
        english: english,
        mood: mood,
      );
    }
    return Dream(
      subject: best.$2,
      day: log.day,
      english: english,
      detail: (facts.steps ?? 0) > 0 ? '${facts.steps}' : null,
      mood: mood,
    );
  }

  /// The instruction handed to the model, when there is one.
  ///
  /// Written as a fact sheet plus one refusal, because a small model asked to
  /// "write a dream" writes a poem. It is told whose dream it is, what
  /// happened, and the one thing it must not do.
  static String instructionFor(Dream dream, DayFacts facts, {required String petName}) {
    final what = facts.forModel(english: dream.english);
    if (dream.english) {
      return 'You are $petName, a small pet. During the night you dreamt while '
          'your person slept. Yesterday: ${what.isEmpty ? 'a quiet day' : what}.\n'
          'Write the dream in ONE short sentence, first person, past tense, '
          'as if telling your person when they wake up. '
          'Do not explain, do not add a greeting, do not mention that you are '
          'an AI. Maximum 25 words.';
    }
    return 'أنت $petName، حيوان صغير أليف. خلال الليل حلمت بينما كان صاحبك نائماً. '
        'أمس: ${what.isEmpty ? 'يوم هادئ' : what}.\n'
        'اكتب الحلم في جملة واحدة قصيرة، بصيغة المتكلم، وكأنك تحكيه لصاحبك '
        'حين يستيقظ. لا تشرح ولا تضف تحية ولا تقل إنك ذكاء اصطناعي. '
        'بحد أقصى 25 كلمة.';
  }

  /// Picks the dream to show when there is more than one night remembered.
  ///
  /// Yesterday's dream wins. A dream from three days ago is not a dream any
  /// more, it is a backlog, and showing it would make the pet look broken
  /// rather than thoughtful.
  static Dream? forMorning(
    List<Dream> dreams,
    DateTime now, {
    Duration maximumAge = const Duration(hours: 20),
  }) {
    if (dreams.isEmpty) return null;
    final newest = dreams.reduce(
      (a, b) => a.day.compareTo(b.day) >= 0 ? a : b,
    );
    // `day` is a date key with no time, so compare against today's key.
    final ageDays = _daysBetween(newest.day, dayKey(now));
    // `inDays` truncates: a 20-hour window is `0` whole days, which would
    // reject every dream including last night's. The window is expressed in
    // days, so the conversion has to round up.
    final allowedDays = (maximumAge.inHours / 24).ceil();
    if (ageDays > allowedDays) return null;
    return newest;
  }

  static int _daysBetween(String dayA, String dayB) {
    final a = DateTime.tryParse(dayA);
    final b = DateTime.tryParse(dayB);
    if (a == null || b == null) return 0;
    return b.difference(a).inDays.abs();
  }
}
