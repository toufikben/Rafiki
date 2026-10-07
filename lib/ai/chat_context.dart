import 'chat_memory.dart';
import 'joke_book.dart';

/// How the user seems to feel, read from their words (never stored).
enum UserMood { neutral, happy, sad, angry, tired, anxious }

/// What the pet knows about the user's day, so it can talk about it like a
/// friend who was there: the water, the steps, the tasks, the next reminder.
class ChatContext {
  const ChatContext({
    required this.now,
    this.waterToday = 0,
    this.waterGoal = 8,
    this.stepsToday,
    this.openTasks = const <String>[],
    this.nextReminder,
    this.nextReminderAt,
    this.moodToday,
  });

  final DateTime now;
  final int waterToday;
  final int waterGoal;
  final int? stepsToday;
  final List<String> openTasks;
  final String? nextReminder;
  final DateTime? nextReminderAt;

  /// 0 (low) .. 4 (great), as logged in My day.
  final int? moodToday;

  String _partOfDay(bool english) {
    final h = now.hour;
    if (h < 5) return english ? 'late at night' : 'في آخر الليل';
    if (h < 12) return english ? 'morning' : 'الصباح';
    if (h < 17) return english ? 'afternoon' : 'بعد الظهر';
    if (h < 21) return english ? 'evening' : 'المساء';
    return english ? 'night' : 'الليل';
  }

  String _hhmm(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  /// One compact line for the model. Only facts, no instructions.
  String describe({required bool english}) {
    final parts = <String>[];
    parts.add(english ? 'it is ${_partOfDay(true)}' : 'الوقت ${_partOfDay(false)}');
    parts.add(english
        ? 'your person drank $waterToday of $waterGoal glasses of water today'
        : 'شرب صاحبك $waterToday من $waterGoal أكواب ماء اليوم');
    if (stepsToday != null) {
      parts.add(english
          ? 'walked $stepsToday steps today'
          : 'مشى $stepsToday خطوة اليوم');
    }
    if (openTasks.isNotEmpty) {
      final list = openTasks.take(3).join(english ? ', ' : '، ');
      parts.add(english ? 'tasks left today: $list' : 'مهام اليوم المتبقية: $list');
    }
    if (nextReminder != null && nextReminderAt != null) {
      parts.add(english
          ? 'next reminder at ${_hhmm(nextReminderAt!)}: $nextReminder'
          : 'التذكير القادم الساعة ${_hhmm(nextReminderAt!)}: $nextReminder');
    }
    if (moodToday != null) {
      const en = ['very low', 'low', 'okay', 'good', 'great'];
      const ar = ['سيئ جداً', 'منخفض', 'عادي', 'جيد', 'ممتاز'];
      parts.add(english
          ? 'their mood today: ${en[moodToday!.clamp(0, 4)]}'
          : 'مزاجه اليوم: ${ar[moodToday!.clamp(0, 4)]}');
    }
    return parts.join(english ? '; ' : '؛ ');
  }

  static final Map<UserMood, RegExp> _moodWords = {
    UserMood.sad: RegExp(
        r"\b(sad|upset|crying|cried|lonely|miss (him|her|them)|heartbroken|down today)\b|حزين|حزينة|زعلان|زعلانة|مقلق|نبكي|أبكي|ابكي|وحيد|وحيدة|مكتئب|مقهور|متضايق",
        caseSensitive: false),
    UserMood.angry: RegExp(
        r"\b(angry|mad at|furious|annoyed|hate this)\b|غاضب|غاضبة|معصب|معصبة|متنرفز|زعفان|قلقت منه|نرفزني",
        caseSensitive: false),
    UserMood.tired: RegExp(
        r"\b(tired|exhausted|sleepy|no energy|worn out)\b|تعبان|تعبانة|متعب|متعبة|عيان|نعسان|نعسانة|مرهق|مرهقة|منهك",
        caseSensitive: false),
    UserMood.anxious: RegExp(
        r"\b(anxious|nervous|worried|stressed|scared|afraid)\b|قلقان|قلقانة|قلق|متوتر|متوترة|خايف|خائف|خايفة|مضغوط|ستريس",
        caseSensitive: false),
    UserMood.happy: RegExp(
        r"\b(happy|great day|excited|awesome|so good|yay|passed|i won)\b|سعيد|سعيدة|فرحان|فرحانة|مبسوط|مبسوطة|نجحت|ربحت|رائع|يا سلام|الحمد لله نجحت",
        caseSensitive: false),
  };

  /// A light reading of how the message sounds. Negative feelings win over
  /// happy words ("I passed but I'm exhausted" reads as tired).
  static UserMood moodOf(String text) {
    for (final mood in const [
      UserMood.sad,
      UserMood.anxious,
      UserMood.angry,
      UserMood.tired,
      UserMood.happy,
    ]) {
      if (_moodWords[mood]!.hasMatch(text)) return mood;
    }
    return UserMood.neutral;
  }

  /// A hint for the model about the user's feeling, or null.
  static String? moodHint(UserMood mood, {required bool english}) =>
      switch (mood) {
        UserMood.sad => english
            ? 'your person sounds sad: be gentle and comforting, no jokes'
            : 'صاحبك يبدو حزيناً: كن لطيفاً ومواسياً، بلا مزاح',
        UserMood.anxious => english
            ? 'your person sounds worried: be calm and reassuring'
            : 'صاحبك يبدو قلقاً: كن هادئاً ومطمئناً',
        UserMood.angry => english
            ? 'your person sounds upset: listen, do not argue'
            : 'صاحبك يبدو منزعجاً: استمع ولا تجادل',
        UserMood.tired => english
            ? 'your person sounds tired: be soft, suggest rest'
            : 'صاحبك يبدو متعباً: كن رقيقاً واقترح الراحة',
        UserMood.happy => english
            ? 'your person sounds happy: celebrate with them'
            : 'صاحبك يبدو سعيداً: احتفل معه',
        UserMood.neutral => null,
      };
}

/// The pet speaks first when the user opens the chat after a while: a
/// greeting for the time of day, then the one thing a friend would bring up.
class ChatGreeter {
  ChatGreeter._();

  /// How long the chat must have been quiet before the pet greets.
  static const Duration quietFor = Duration(hours: 3);

  static String? greeting({
    required ChatMemory memory,
    required bool arabic,
    required DateTime now,
    ChatContext? context,
  }) {
    final messages = memory.messages;
    if (messages.isNotEmpty && now.difference(messages.last.at) < quietFor) {
      return null;
    }
    final user = memory.userName;
    final h = now.hour;
    final String hello;
    if (arabic) {
      final who = user == null ? '' : ' يا $user';
      hello = h < 5
          ? 'ما زلت مستيقظاً$who؟ 🌙'
          : h < 12
              ? 'صباح الخير$who! ☀️'
              : h < 18
                  ? 'أهلاً$who! 🐾'
                  : 'مساء الخير$who! 🌆';
    } else {
      final who = user == null ? '' : ', $user';
      hello = h < 5
          ? 'Still awake$who? 🌙'
          : h < 12
              ? 'Good morning$who! ☀️'
              : h < 18
                  ? 'Hi$who! 🐾'
                  : 'Good evening$who! 🌆';
    }

    final follow = memory.followUpCandidate(now);
    if (follow != null) {
      return arabic
          ? '$hello كيف جرى ${follow.value}؟'
          : '$hello How did ${follow.value} go?';
    }
    final c = context;
    if (c != null && c.openTasks.isNotEmpty && h >= 8 && h < 21) {
      return arabic
          ? '$hello لا تنسَ اليوم: ${c.openTasks.first} ✅'
          : '$hello Don\'t forget today: ${c.openTasks.first} ✅';
    }
    if (c != null && h >= 13 && c.waterToday < 3) {
      return arabic
          ? '$hello هل شربت ماءً كافياً اليوم؟ 💧'
          : '$hello Have you had enough water today? 💧';
    }
    if (messages.isEmpty) {
      return arabic
          ? '$hello أنا هنا لأتحدث معك، أضحكك، أذكّرك بمهامك وأتذكر ما تحكيه لي.'
          : '$hello I\'m here to chat, make you laugh, remind you of things and remember what you tell me.';
    }
    return arabic ? '$hello اشتقت إليك! كيف كان يومك؟' : '$hello I missed you! How was your day?';
  }
}

/// Finds older lines of conversation related to what the user just said, so
/// the pet can say "you told me about that!" even after the session was
/// rebuilt. Plain word overlap: cheap, offline and predictable.
class ChatRecall {
  ChatRecall._();

  static List<ChatMessage> related(
    ChatMemory memory,
    String text, {
    int skipRecent = 8,
    int limit = 2,
  }) {
    final all = memory.messages;
    if (all.length <= skipRecent) return const <ChatMessage>[];
    final older = all.sublist(0, all.length - skipRecent);
    final scored = <(double, ChatMessage)>[];
    for (final m in older) {
      if (!m.fromUser || m.text.length < 8) continue;
      final s = JokeBook.similarity(m.text, text);
      if (s >= 0.2) scored.add((s, m));
    }
    scored.sort((a, b) => b.$1.compareTo(a.$1));
    return scored.take(limit).map((e) => e.$2).toList();
  }
}
