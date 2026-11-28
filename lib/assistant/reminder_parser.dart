/// What the user asked the pet to do for them, understood offline.
sealed class AssistantCommand {
  const AssistantCommand();
}

/// "Remind me in 10 minutes to stretch", "ذكرني الساعة 5 مساءً بالدواء".
class ReminderCommand extends AssistantCommand {
  const ReminderCommand(this.at, this.what);
  final DateTime at;
  final String what;
}

/// "Add task buy bread", "أضف مهمة شراء الخبز".
class TaskCommand extends AssistantCommand {
  const TaskCommand(this.what);
  final String what;
}

/// Understands reminder and task requests in English and Arabic (Modern
/// Standard and common dialects) without the model, so it works on every
/// phone and the time is never hallucinated.
class AssistantParser {
  AssistantParser._();

  static const Map<String, int> _numberWords = {
    'a': 1,
    'an': 1,
    'one': 1,
    'two': 2,
    'three': 3,
    'four': 4,
    'five': 5,
    'six': 6,
    'seven': 7,
    'eight': 8,
    'nine': 9,
    'ten': 10,
    'fifteen': 15,
    'twenty': 20,
    'thirty': 30,
    'forty': 40,
    'forty-five': 45,
    'sixty': 60,
    'واحد': 1,
    'واحدة': 1,
    'اثنين': 2,
    'إثنين': 2,
    'زوج': 2,
    'ثلاث': 3,
    'ثلاثة': 3,
    'ثلاثه': 3,
    'اربع': 4,
    'أربع': 4,
    'اربعة': 4,
    'أربعة': 4,
    'خمس': 5,
    'خمسة': 5,
    'خمسه': 5,
    'ست': 6,
    'ستة': 6,
    'سبع': 7,
    'سبعة': 7,
    'ثمان': 8,
    'ثماني': 8,
    'ثمانية': 8,
    'تسع': 9,
    'تسعة': 9,
    'عشر': 10,
    'عشرة': 10,
    'عشره': 10,
    'ربع': 15,
    'عشرين': 20,
    'ثلاثين': 30,
    'اربعين': 40,
    'أربعين': 40,
    'ستين': 60,
  };

  static String _digits(String s) {
    const eastern = '٠١٢٣٤٥٦٧٨٩';
    const persian = '۰۱۲۳۴۵۶۷۸۹';
    final b = StringBuffer();
    for (final ch in s.split('')) {
      final e = eastern.indexOf(ch);
      final p = persian.indexOf(ch);
      b.write(e >= 0
          ? '$e'
          : p >= 0
              ? '$p'
              : ch);
    }
    return b.toString();
  }

  static int? _number(String token) =>
      int.tryParse(token) ?? _numberWords[token.toLowerCase()];

  static final RegExp _remindEn =
      RegExp(r'^\s*(please\s+)?(remind|ping)\s+me\b', caseSensitive: false);
  static final RegExp _remindAr = RegExp(
      r'^\s*(من فضلك\s+|لو سمحت\s+)?(ذكرني|ذكّرني|فكرني|فكّرني|نبهني|نبّهني|ذكرنى)');

  static final RegExp _taskEn = RegExp(
      r'^\s*(please\s+)?add\s+(a\s+)?(task|to-?do)\s*:?\s+(.+)$',
      caseSensitive: false);
  static final RegExp _taskEn2 = RegExp(
      r'^\s*(please\s+)?add\s+(.+?)\s+to\s+my\s+(list|tasks|to-?do list)\s*$',
      caseSensitive: false);
  static final RegExp _taskAr =
      RegExp(r'^\s*(أضف|اضف|ضيف|زيد|سجل|سجّل)\s+(مهمة|مهمه|مهام)\s*:?\s+(.+)$');

  /// The command in [text], or null for ordinary conversation.
  static AssistantCommand? parse(String text, DateTime now) {
    final t = _digits(text.trim());
    final task = _taskEn.firstMatch(t);
    if (task != null) return _taskOf(task.group(4)!);
    final task2 = _taskEn2.firstMatch(t);
    if (task2 != null) return _taskOf(task2.group(2)!);
    final taskAr = _taskAr.firstMatch(t);
    if (taskAr != null) return _taskOf(taskAr.group(3)!);

    final en = _remindEn.firstMatch(t);
    if (en != null) return _reminder(t.substring(en.end), now, arabic: false);
    final ar = _remindAr.firstMatch(t);
    if (ar != null) return _reminder(t.substring(ar.end), now, arabic: true);
    return null;
  }

  static TaskCommand? _taskOf(String raw) {
    final what = _clean(raw);
    return what.isEmpty ? null : TaskCommand(what);
  }

  static final RegExp _inEn = RegExp(
      r'\b(in|after)\s+(\d+|a|an|one|two|three|four|five|six|seven|eight|nine|ten|fifteen|twenty|thirty|forty-five|forty|sixty)\s*(minutes?|mins?|m|hours?|hrs?|h)\b',
      caseSensitive: false);
  static final RegExp _halfHourEn = RegExp(
      r'\bin\s+(half\s+an\s+hour|a\s+half\s+hour)\b',
      caseSensitive: false);
  static final RegExp _atEn = RegExp(
      r'\bat\s+(\d{1,2})(?::(\d{2}))?\s*(am|pm|a\.m\.|p\.m\.)?',
      caseSensitive: false);
  static final RegExp _tomorrowEn =
      RegExp(r'\btomorrow\b', caseSensitive: false);
  static final RegExp _tonightEn = RegExp(r'\btonight\b', caseSensitive: false);

  static final RegExp _inAr = RegExp(
      r'(بعد|خلال|في)\s+(\d+|[؀-ۿ]+(?=\s))?\s*(?<![؀-ۿ])(دقيقة|دقيقه|دقائق|دقايق|دقيقتين|دقايق|دقيقة|ساعة|ساعه|ساعات|ساعتين|سوايع)');
  static final RegExp _halfAr = RegExp(r'(بعد|خلال)\s+(نص|نصف)\s+(ساعة|ساعه)');
  static final RegExp _atAr = RegExp(
      r'(الساعة|الساعه|على الساعة|ع الساعة|في الساعة|على)\s+(\d{1,2})(?::(\d{2}))?\s*(و\s*(نص|نصف|ربع))?\s*(?:(صباحاً|صباحا|الصبح|الصباح|ص|مساءً|مساء|المساء|العشية|العشيه|بالليل|الليل|ليلاً|ليلا|م|الظهر|العصر)(?![؀-ۿ]))?');
  static final RegExp _tomorrowAr =
      RegExp(r'(?<![؀-ۿ])(غداً|غدا|بكرة|بكره|بكرا|غدوة|غدوه)(?![؀-ۿ])');

  static ReminderCommand? _reminder(String rest, DateTime now,
      {required bool arabic}) {
    var body = rest;
    DateTime? at;

    if (!arabic) {
      final half = _halfHourEn.firstMatch(body);
      final rel = _inEn.firstMatch(body);
      if (half != null) {
        at = now.add(const Duration(minutes: 30));
        body = body.replaceRange(half.start, half.end, ' ');
      } else if (rel != null) {
        final n = _number(rel.group(2)!) ?? 0;
        final unit = rel.group(3)!.toLowerCase();
        final hours = unit.startsWith('h');
        at = now.add(hours ? Duration(hours: n) : Duration(minutes: n));
        body = body.replaceRange(rel.start, rel.end, ' ');
      } else {
        final clock = _atEn.firstMatch(body);
        final tomorrow = _tomorrowEn.hasMatch(body);
        if (clock != null || tomorrow || _tonightEn.hasMatch(body)) {
          var hour = clock == null
              ? (_tonightEn.hasMatch(body) ? 20 : 9)
              : int.parse(clock.group(1)!);
          final minute =
              clock?.group(2) == null ? 0 : int.parse(clock!.group(2)!);
          final ampm = clock?.group(3)?.toLowerCase().replaceAll('.', '');
          if (ampm == 'pm' && hour < 12) hour += 12;
          if (ampm == 'am' && hour == 12) hour = 0;
          if (ampm == null && clock != null && hour < 8 && !tomorrow) {
            // "at 5" said during the day means 5 pm.
            hour += 12;
          }
          at = _clockTime(now, hour, minute, tomorrow: tomorrow);
          if (clock != null) {
            body = body.replaceRange(clock.start, clock.end, ' ');
          }
          body = body.replaceAll(_tomorrowEn, ' ').replaceAll(_tonightEn, ' ');
        }
      }
      body = body.replaceFirst(
          RegExp(r'^\s*(to|that|about|of)\b', caseSensitive: false), '');
      body = body.replaceFirst(
          RegExp(r'^\s*(to|that|about|of)\b', caseSensitive: false), '');
    } else {
      final half = _halfAr.firstMatch(body);
      final rel = _inAr.firstMatch(body);
      if (half != null) {
        at = now.add(const Duration(minutes: 30));
        body = body.replaceRange(half.start, half.end, ' ');
      } else if (rel != null) {
        final unit = rel.group(3)!;
        final hours = unit.startsWith('ساع') || unit == 'سوايع';
        var n = rel.group(2) == null ? 1 : (_number(rel.group(2)!) ?? 1);
        if (unit == 'دقيقتين' || unit == 'ساعتين') n = 2;
        if (rel.group(2) == 'ربع' && hours) {
          at = now.add(const Duration(minutes: 15));
        } else {
          at = now.add(hours ? Duration(hours: n) : Duration(minutes: n));
        }
        body = body.replaceRange(rel.start, rel.end, ' ');
      } else {
        final clock = _atAr.firstMatch(body);
        final tomorrow = _tomorrowAr.hasMatch(body);
        if (clock != null || tomorrow) {
          var hour = clock == null ? 9 : int.parse(clock.group(2)!);
          var minute =
              clock?.group(3) == null ? 0 : int.parse(clock!.group(3)!);
          final frac = clock?.group(5);
          if (frac == 'نص' || frac == 'نصف') minute = 30;
          if (frac == 'ربع') minute = 15;
          final part = clock?.group(6);
          const evening = {
            'مساء',
            'مساءً',
            'المساء',
            'العشية',
            'العشيه',
            'بالليل',
            'الليل',
            'ليلا',
            'ليلاً',
            'م',
            'العصر',
          };
          if (part != null && evening.contains(part) && hour < 12) hour += 12;
          if (part == 'الظهر' && hour < 6) hour += 12;
          if (part == null && clock != null && hour < 8 && !tomorrow) {
            hour += 12;
          }
          at = _clockTime(now, hour, minute, tomorrow: tomorrow);
          if (clock != null) {
            body = body.replaceRange(clock.start, clock.end, ' ');
          }
          body = body.replaceAll(_tomorrowAr, ' ');
        }
      }
      // Leading connectors: "بـ"، "أن"، "باش"، "على".
      body = body
          .trim()
          .replaceFirst(RegExp(r'^(بأن|بان|أن|ان|باش|بش|على|عن)\s+'), '')
          .replaceFirst(RegExp(r'^ب(?=ال)'), '');
    }

    final what = _clean(body);
    if (at == null || what.isEmpty) return null;
    if (!at.isAfter(now)) return null;
    return ReminderCommand(at, what);
  }

  static DateTime _clockTime(DateTime now, int hour, int minute,
      {required bool tomorrow}) {
    final h = hour.clamp(0, 23);
    final m = minute.clamp(0, 59);
    var at = DateTime(now.year, now.month, now.day, h, m);
    if (tomorrow) {
      at = DateTime(now.year, now.month, now.day + 1, h, m);
    } else if (!at.isAfter(now)) {
      at = at.add(const Duration(days: 1));
    }
    return at;
  }

  static String _clean(String s) => s
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceAll(RegExp(r'^[\s,.:،؛\-]+|[\s,.!?؟،؛\-]+$'), '')
      .trim();
}
