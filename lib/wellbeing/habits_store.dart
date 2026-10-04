import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// A daily mood entry: 0 (low) .. 4 (great).
class MoodEntry {
  const MoodEntry(this.day, this.mood);
  final DateTime day;
  final int mood;

  Map<String, dynamic> toJson() => {'d': _dayKey(day), 'm': mood};

  static MoodEntry? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final d = DateTime.tryParse('${raw['d']}');
    final m = raw['m'];
    if (d == null || m is! int) return null;
    return MoodEntry(d, m.clamp(0, 4));
  }
}

String _dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// The habits the user shares with the pet: water, mood, focus, bedtime and
/// the optional Ramadan reminders. One small local JSON file, wiped with
/// "Delete all data".
class HabitsStore extends ChangeNotifier {
  HabitsStore({this.fileProvider, DateTime Function()? clock})
      : _clock = clock ?? DateTime.now;

  final Future<File> Function()? fileProvider;
  final DateTime Function() _clock;

  static const int waterGoal = 8;

  String _waterDay = '';
  int _waterCount = 0;
  final List<MoodEntry> _moods = <MoodEntry>[];
  int focusSessions = 0;

  /// Minutes after midnight, or null when off.
  int? bedtimeMinutes;
  int? suhoorMinutes;
  int? iftarMinutes;

  bool _loaded = false;
  Future<void>? _loading;

  bool get isLoaded => _loaded;

  int get waterToday => _waterDay == _dayKey(_clock()) ? _waterCount : 0;

  List<MoodEntry> get moods => List.unmodifiable(_moods);

  int? get moodToday {
    final key = _dayKey(_clock());
    for (final m in _moods.reversed) {
      if (_dayKey(m.day) == key) return m.mood;
    }
    return null;
  }

  /// The last seven days, oldest first, null where no mood was logged.
  List<int?> moodWeek() {
    final today = _clock();
    return List<int?>.generate(7, (i) {
      final day = DateTime(today.year, today.month, today.day)
          .subtract(Duration(days: 6 - i));
      final key = _dayKey(day);
      for (final m in _moods) {
        if (_dayKey(m.day) == key) return m.mood;
      }
      return null;
    });
  }

  Future<File> _file() async {
    if (fileProvider != null) return fileProvider!();
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/rafiq_habits.json');
  }

  Future<void> load() => _loading ??= _load();

  Future<void> _load() async {
    try {
      final file = await _file();
      if (await file.exists()) {
        final j = jsonDecode(await file.readAsString());
        if (j is Map) {
          _waterDay = '${j['waterDay'] ?? ''}';
          _waterCount = (j['waterCount'] as num?)?.toInt() ?? 0;
          focusSessions = (j['focus'] as num?)?.toInt() ?? 0;
          bedtimeMinutes = (j['bedtime'] as num?)?.toInt();
          suhoorMinutes = (j['suhoor'] as num?)?.toInt();
          iftarMinutes = (j['iftar'] as num?)?.toInt();
          _moods
            ..clear()
            ..addAll((j['moods'] as List? ?? const [])
                .map(MoodEntry.fromJson)
                .whereType<MoodEntry>());
        }
      }
    } catch (error) {
      debugPrint('Habits load failed: $error');
    }
    _loaded = true;
    notifyListeners();
  }

  Future<void> _save() async {
    notifyListeners();
    try {
      final file = await _file();
      await file.writeAsString(jsonEncode({
        'version': 1,
        'waterDay': _waterDay,
        'waterCount': _waterCount,
        'focus': focusSessions,
        'bedtime': bedtimeMinutes,
        'suhoor': suhoorMinutes,
        'iftar': iftarMinutes,
        'moods': _moods.map((m) => m.toJson()).toList(),
      }));
    } catch (error) {
      debugPrint('Habits save failed: $error');
    }
  }

  /// Records a glass of water; returns today's count.
  Future<int> drinkWater() async {
    await load();
    final key = _dayKey(_clock());
    if (_waterDay != key) {
      _waterDay = key;
      _waterCount = 0;
    }
    _waterCount++;
    await _save();
    return _waterCount;
  }

  Future<void> logMood(int mood) async {
    await load();
    final now = _clock();
    final key = _dayKey(now);
    _moods.removeWhere((m) => _dayKey(m.day) == key);
    _moods.add(MoodEntry(now, mood.clamp(0, 4)));
    if (_moods.length > 90) _moods.removeRange(0, _moods.length - 90);
    await _save();
  }

  Future<void> completeFocus() async {
    await load();
    focusSessions++;
    await _save();
  }

  Future<void> setBedtime(int? minutes) async {
    bedtimeMinutes = minutes;
    await _save();
  }

  Future<void> setRamadanTimes({int? suhoor, int? iftar}) async {
    suhoorMinutes = suhoor;
    iftarMinutes = iftar;
    await _save();
  }

  Future<void> clear() async {
    _waterDay = '';
    _waterCount = 0;
    _moods.clear();
    focusSessions = 0;
    bedtimeMinutes = null;
    suhoorMinutes = null;
    iftarMinutes = null;
    notifyListeners();
    try {
      final file = await _file();
      if (await file.exists()) await file.delete();
    } catch (_) {}
  }
}

/// Next local occurrence of [minutesAfterMidnight] after [now].
DateTime nextOccurrence(int minutesAfterMidnight, DateTime now) {
  var at = DateTime(now.year, now.month, now.day)
      .add(Duration(minutes: minutesAfterMidnight));
  if (!at.isAfter(now)) at = at.add(const Duration(days: 1));
  return at;
}
