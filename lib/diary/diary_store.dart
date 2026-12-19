import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../core/utils/atomic_write.dart';

String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// What happened on one day, counted as it happens.
class DayLog {
  DayLog(this.day, [Map<String, int>? counts])
      : counts = counts ?? <String, int>{};
  final String day;

  /// feed, drink, play, pet, clean, sleep, walk, trick, joke, chat, task,
  /// gratitude, breathe…
  final Map<String, int> counts;

  int operator [](String key) => counts[key] ?? 0;
  int get total => counts.values.fold(0, (a, b) => a + b);

  Map<String, dynamic> toJson() => {'d': day, 'c': counts};

  static DayLog? fromJson(Object? raw) {
    if (raw is! Map || raw['d'] is! String) return null;
    final c = raw['c'];
    return DayLog(raw['d'] as String, {
      if (c is Map)
        for (final e in c.entries)
          if (e.value is num) '${e.key}': (e.value as num).toInt(),
    });
  }
}

/// One page of the pet's diary.
class DiaryPage {
  const DiaryPage({required this.day, required this.text, this.mood});
  final String day;
  final String text;

  /// The user's mood that day (0..4), for the emoji on the page.
  final int? mood;

  Map<String, dynamic> toJson() =>
      {'d': day, 't': text, if (mood != null) 'm': mood};

  static DiaryPage? fromJson(Object? raw) {
    if (raw is! Map || raw['d'] is! String || raw['t'] is! String) return null;
    return DiaryPage(
      day: raw['d'] as String,
      text: raw['t'] as String,
      mood: (raw['m'] as num?)?.toInt(),
    );
  }
}

/// The diary and the daily counters it is written from. Local JSON file,
/// wiped with "Delete all data".
class DiaryStore extends ChangeNotifier {
  DiaryStore({this.fileProvider, DateTime Function()? clock})
      : _clock = clock ?? DateTime.now;

  final Future<File> Function()? fileProvider;
  final DateTime Function() _clock;

  final List<DayLog> _logs = <DayLog>[];
  final List<DiaryPage> _pages = <DiaryPage>[];

  /// One dream per night, keyed by day, stored as the raw map the dream engine
  /// wrote. Kept as `Map` rather than a typed model so this file does not have
  /// to import the AI layer: the diary stores what it is handed and the dream
  /// engine decides what a dream is.
  final Map<String, Map<String, dynamic>> _dreams =
      <String, Map<String, dynamic>>{};

  Future<void>? _loading;
  Future<void> _saving = Future.value();

  List<DiaryPage> get pages => List.unmodifiable(_pages.reversed);

  DayLog logFor(DateTime day) {
    final key = dayKey(day);
    return _logs.where((l) => l.day == key).firstOrNull ?? DayLog(key);
  }

  DiaryPage? pageFor(DateTime day) {
    final key = dayKey(day);
    return _pages.where((p) => p.day == key).firstOrNull;
  }

  Future<File> _file() async {
    if (fileProvider != null) return fileProvider!();
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/rafiq_diary.json');
  }

  Future<void> load() => _loading ??= _load();

  Future<void> _load() async {
    try {
      final file = await _file();
      if (await file.exists()) {
        final j = jsonDecode(await file.readAsString());
        if (j is Map) {
          _logs.addAll((j['logs'] as List? ?? const [])
              .map(DayLog.fromJson)
              .whereType<DayLog>());
          _pages.addAll((j['pages'] as List? ?? const [])
              .map(DiaryPage.fromJson)
              .whereType<DiaryPage>());
          final dreams = j['dreams'];
          if (dreams is List) {
            for (final raw in dreams) {
              if (raw is! Map) continue;
              final day = raw['d'];
              if (day is! String) continue;
              _dreams[day] = {
                for (final e in raw.entries) '${e.key}': e.value,
              };
            }
          }
        }
      }
    } catch (error) {
      debugPrint('Diary load failed: $error');
    }
    notifyListeners();
  }

  Future<void> _save() {
    notifyListeners();
    return _saving = _saving.then((_) async {
      try {
        final file = await _file();
        await writeAtomically(
          file,
          jsonEncode({
            'v': 1,
            'logs': _logs.map((l) => l.toJson()).toList(),
            'pages': _pages.map((p) => p.toJson()).toList(),
            'dreams': _dreams.values.toList(),
          }),
        );
      } catch (error) {
        debugPrint('Diary save failed: $error');
      }
    });
  }

  /// Counts one thing that happened today.
  Future<void> count(String what, [int by = 1]) async {
    await load();
    final key = dayKey(_clock());
    var log = _logs.where((l) => l.day == key).firstOrNull;
    if (log == null) {
      log = DayLog(key);
      _logs.add(log);
      if (_logs.length > 60) _logs.removeRange(0, _logs.length - 60);
    }
    log.counts[what] = (log.counts[what] ?? 0) + by;
    await _save();
  }

  Future<void> addPage(DiaryPage page) async {
    await load();
    _pages.removeWhere((p) => p.day == page.day);
    _pages.add(page);
    _pages.sort((a, b) => a.day.compareTo(b.day));
    if (_pages.length > 365) _pages.removeRange(0, _pages.length - 365);
    await _save();
  }

  /// The dream recorded for [day], if the pet dreamt that night.
  Map<String, dynamic>? dreamFor(String day) => _dreams[day];

  /// All recorded dreams, oldest day first. The dream engine ranks and parses
  /// them; this store only keeps them.
  List<Map<String, dynamic>> get dreams {
    final days = _dreams.keys.toList()..sort();
    return [for (final d in days) _dreams[d]!];
  }

  /// Records the dream for one night. Replacing the same day is deliberate: a
  /// dream regenerated after a settings change must not stack up as a second
  /// dream of the same night.
  Future<void> recordDream(Map<String, dynamic> dream) async {
    final day = dream['d'];
    if (day is! String) return;
    await load();
    _dreams[day] = dream;
    // Thirty nights is more than any "do you remember when" moment needs, and
    // it bounds the file the same way the log and page lists are bounded.
    if (_dreams.length > 30) {
      final oldest = _dreams.keys.toList()..sort();
      for (final day in oldest.take(_dreams.length - 30)) {
        _dreams.remove(day);
      }
    }
    await _save();
  }

  Future<void> clear() async {
    _logs.clear();
    _pages.clear();
    _dreams.clear();
    notifyListeners();
    try {
      final file = await _file();
      if (await file.exists()) await file.delete();
    } catch (_) {}
  }
}

/// The facts of a day, as the diary is written from them.
class DayFacts {
  const DayFacts({
    required this.petName,
    required this.log,
    this.userName,
    this.water = 0,
    this.steps,
    this.mood,
    this.tasksDone = 0,
    this.gratitude,
    this.female = false,
  });

  final String petName;
  final String? userName;
  final DayLog log;
  final int water;
  final int? steps;
  final int? mood;
  final int tasksDone;

  /// One good thing the user wrote that day, if any.
  final String? gratitude;
  final bool female;

  /// The facts as a compact list for the model.
  String forModel({required bool english}) {
    final p = <String>[];
    void add(String key, String en, String ar) {
      final n = log[key];
      if (n > 0) p.add(english ? '$en: $n' : '$ar: $n');
    }

    add('feed', 'meals', 'وجبات');
    add('play', 'games', 'ألعاب');
    add('pet', 'cuddles', 'دلال');
    add('walk', 'walks', 'نزهات');
    add('trick', 'tricks practised', 'تدريب على الحركات');
    add('joke', 'jokes', 'نكات');
    add('chat', 'chat messages', 'رسائل');
    add('breathe', 'breathing together', 'تنفس معاً');
    if (water > 0) {
      p.add(english ? 'glasses of water: $water' : 'أكواب ماء: $water');
    }
    if (steps != null && steps! > 0) {
      p.add(english ? 'steps: $steps' : 'خطوات: $steps');
    }
    if (tasksDone > 0) {
      p.add(english ? 'tasks done: $tasksDone' : 'مهام أنجزت: $tasksDone');
    }
    if (mood != null) {
      const en = ['very low', 'low', 'okay', 'good', 'great'];
      const ar = ['حزين جداً', 'منخفض', 'عادي', 'جيد', 'ممتاز'];
      p.add(english
          ? 'my person felt ${en[mood!.clamp(0, 4)]}'
          : 'مزاج صاحبي ${ar[mood!.clamp(0, 4)]}');
    }
    if (gratitude != null) {
      p.add(english ? 'good thing: "$gratitude"' : 'شيء جميل: "$gratitude"');
    }
    return p.join(english ? '; ' : '؛ ');
  }

  /// A diary page written from templates, for phones without a model.
  /// Varied by [random] so two similar days do not read the same.
  String template({required bool english, Random? random}) {
    final r = random ?? Random();
    String pick(List<String> o) => o[r.nextInt(o.length)];
    final who =
        userName ?? (english ? 'my person' : (female ? 'صاحبي' : 'صاحبي'));
    final s = <String>[];
    if (english) {
      s.add(pick([
        'Dear diary,',
        'Dear diary, what a day!',
        'Diary, listen to this:'
      ]));
      if (log['feed'] > 0) {
        s.add(pick([
          '$who fed me ${log['feed'] == 1 ? 'once' : '${log['feed']} times'} and it was delicious.',
          'My tummy is happy: ${log['feed']} meals today!',
        ]));
      }
      if (log['play'] > 0) {
        s.add(pick([
          'We played and I ran like the wind!',
          'Playtime! I almost caught my tail.'
        ]));
      }
      if (log['walk'] > 0 || (steps ?? 0) > 1000) {
        s.add('We walked ${steps ?? 0} steps together. My paws are proud.');
      }
      if (log['trick'] > 0) {
        s.add(pick([
          'I practised my tricks. I am getting so smart!',
          'Training today. Sit, jump… I am a star.'
        ]));
      }
      if (log['joke'] > 0) {
        s.add(pick([
          'I told jokes and $who laughed. Best sound ever.',
          'I am very funny, it is official.'
        ]));
      }
      if (tasksDone > 0) {
        s.add(
            '$who finished $tasksDone ${tasksDone == 1 ? 'task' : 'tasks'}. I helped by looking cute.');
      }
      if (water >= 6) s.add('We drank lots of water. Hydration buddies!');
      if (gratitude != null) s.add('I buried a treasure bone: "$gratitude".');
      if (mood != null && mood! <= 1) {
        s.add(
            '$who seemed a little sad today, so I stayed close. Tomorrow will be better.');
      } else if (mood != null && mood! >= 3) {
        s.add('$who was happy today, so my tail never stopped wagging.');
      }
      if (s.length <= 1) {
        s.add(
            'A quiet day. I napped and waited for $who. I like quiet days too.');
      }
      s.add(pick(['Good night! 🐾', 'See you tomorrow, diary. 💛', 'Zzz… 🌙']));
    } else {
      s.add(pick(
          ['عزيزي الدفتر،', 'عزيزي الدفتر، يا له من يوم!', 'اسمع يا دفتر:']));
      if (log['feed'] > 0) {
        s.add(pick([
          'أطعمني $who ${log['feed'] == 1 ? 'مرة' : '${log['feed']} مرات'} وكان الأكل لذيذاً.',
          'بطني سعيدة: ${log['feed']} وجبات اليوم!',
        ]));
      }
      if (log['play'] > 0) {
        s.add(pick(['لعبنا وركضت مثل الريح!', 'وقت اللعب! كدت أمسك ذيلي.']));
      }
      if (log['walk'] > 0 || (steps ?? 0) > 1000) {
        s.add('مشينا معاً ${steps ?? 0} خطوة. أقدامي فخورة.');
      }
      if (log['trick'] > 0) {
        s.add(pick([
          'تدربت على حركاتي. أصبحت ذكياً جداً!',
          'تدريب اليوم: اجلس، اقفز… أنا نجم.'
        ]));
      }
      if (log['joke'] > 0) {
        s.add(pick([
          'قلت نكاتاً وضحك $who. أجمل صوت في العالم.',
          'أنا مضحك جداً، هذا رسمي.'
        ]));
      }
      if (tasksDone > 0) {
        s.add('أنجز $who $tasksDone من المهام. ساعدته بأن أكون لطيفاً.');
      }
      if (water >= 6) s.add('شربنا ماءً كثيراً. نحن أصدقاء الماء!');
      if (gratitude != null) s.add('دفنت عظمة ثمينة اليوم: "$gratitude".');
      if (mood != null && mood! <= 1) {
        s.add(
            'بدا $who حزيناً قليلاً اليوم، فبقيت قريباً منه. غداً سيكون أجمل.');
      } else if (mood != null && mood! >= 3) {
        s.add('كان $who سعيداً اليوم، فلم يتوقف ذيلي عن الاهتزاز.');
      }
      if (s.length <= 1) {
        s.add('يوم هادئ. غفوت وانتظرت $who. أحب الأيام الهادئة أيضاً.');
      }
      s.add(pick(['تصبح على خير! 🐾', 'إلى الغد يا دفتري. 💛', 'خخخ… 🌙']));
    }
    return s.join(' ');
  }
}
