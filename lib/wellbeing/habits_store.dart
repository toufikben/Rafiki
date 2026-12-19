import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../core/utils/atomic_write.dart';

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

/// One good thing the user wrote down: a "bone" the pet buries.
class GratitudeEntry {
  const GratitudeEntry(this.day, this.text);
  final DateTime day;
  final String text;

  Map<String, dynamic> toJson() => {'d': day.toIso8601String(), 't': text};

  static GratitudeEntry? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final d = DateTime.tryParse('${raw['d']}');
    final t = raw['t'];
    if (d == null || t is! String || t.trim().isEmpty) return null;
    return GratitudeEntry(d, t);
  }
}

String _dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Reads a list of ISO strings, dropping anything unreadable.
///
/// A single corrupt entry must not take the whole history with it: a parent
/// looking at a weekly summary is better served by the days that survived than
/// by an empty screen and an error.
List<DateTime> _dates(Object? raw) {
  if (raw is! List) return const <DateTime>[];
  final out = <DateTime>[];
  for (final item in raw) {
    final parsed = item is String ? DateTime.tryParse(item) : null;
    if (parsed != null) out.add(parsed);
  }
  return out;
}

/// The habits the user shares with the pet: water, mood, focus, bedtime and
/// the optional Ramadan reminders. One small local JSON file, wiped with
/// "Delete all data".
class HabitsStore extends ChangeNotifier {
  HabitsStore({this.fileProvider, DateTime Function()? clock})
      : _clock = clock ?? DateTime.now;

  final Future<File> Function()? fileProvider;
  final DateTime Function() _clock;

  static const int waterGoal = 8;

  /// Steps that make one walk with the pet, and the most walks per day.
  static const int stepsPerWalk = 1000;
  static const int maxWalksPerDay = 10;

  String _stepsDay = '';
  int _stepsToday = 0;
  int? _lastCounter;
  int _walksCredited = 0;

  String _treatDay = '';

  /// Premium includes one free golden treat a day.
  bool get treatUsedToday => _treatDay == _dayKey(_clock());

  Future<void> markTreat() async {
    await load();
    _treatDay = _dayKey(_clock());
    await _save();
  }

  /// The user turned on walks from the step counter.
  bool stepsEnabled = false;

  String _waterDay = '';
  int _waterCount = 0;
  final List<MoodEntry> _moods = <MoodEntry>[];
  final List<GratitudeEntry> _gratitude = <GratitudeEntry>[];
  int focusSessions = 0;
  int breathingSessions = 0;

  /// When each calm session happened, newest last.
  ///
  /// `AT-15`. The counters above answer "how many ever", which is not a
  /// question a parent brings to a clinician. "Which tool, and on which day" is
  /// — and it cannot be recovered from a count.
  final List<DateTime> _focusDays = <DateTime>[];
  final List<DateTime> _breathingDays = <DateTime>[];

  List<DateTime> get focusDays => List.unmodifiable(_focusDays);
  List<DateTime> get breathingDays => List.unmodifiable(_breathingDays);

  /// Minutes after midnight, or null when off.
  int? bedtimeMinutes;

  /// The pet's daily wake-up alarm, minutes after midnight, or null.
  int? alarmMinutes;
  int? suhoorMinutes;
  int? iftarMinutes;

  bool _loaded = false;
  Future<void>? _loading;

  bool get isLoaded => _loaded;

  int get waterToday => _waterDay == _dayKey(_clock()) ? _waterCount : 0;

  List<MoodEntry> get moods => List.unmodifiable(_moods);

  List<GratitudeEntry> get gratitude => List.unmodifiable(_gratitude);

  /// How many good things were written today.
  int get gratitudeToday {
    final key = _dayKey(_clock());
    return _gratitude.where((g) => _dayKey(g.day) == key).length;
  }

  /// Buries a good thing; keeps the last 365.
  Future<void> addGratitude(String text) async {
    await load();
    final t = text.trim();
    if (t.isEmpty) return;
    _gratitude.add(GratitudeEntry(_clock(), t));
    if (_gratitude.length > 365) {
      _gratitude.removeRange(0, _gratitude.length - 365);
    }
    await _save();
  }

  /// A past good thing to dig up, preferring ones not from today.
  GratitudeEntry? digUp(int seed) {
    if (_gratitude.isEmpty) return null;
    final today = _dayKey(_clock());
    final older = _gratitude.where((g) => _dayKey(g.day) != today).toList();
    final pool = older.isEmpty ? _gratitude : older;
    return pool[seed.abs() % pool.length];
  }

  Future<void> completeBreathing() async {
    await load();
    breathingSessions++;
    // `AT-15`: the counter answers "how many ever", and the weekly summary
    // needs "when". A separate list rather than a replacement, so a file
    // written by the previous build still loads and its count is not lost.
    _breathingDays.add(_clock());
    if (_breathingDays.length > 400) {
      _breathingDays.removeRange(0, _breathingDays.length - 400);
    }
    await _save();
  }

  int get stepsToday => _stepsDay == _dayKey(_clock()) ? _stepsToday : 0;

  int get walksToday => _stepsDay == _dayKey(_clock()) ? _walksCredited : 0;

  /// Feeds a reading of the phone's step counter (steps since boot) and
  /// returns how many new walks with the pet were earned. The first reading
  /// of a day only sets the baseline; a reboot (the counter going backwards)
  /// keeps the steps already counted today.
  Future<int> recordStepCounter(int counter) async {
    await load();
    final key = _dayKey(_clock());
    if (_stepsDay != key) {
      _stepsDay = key;
      _stepsToday = 0;
      _walksCredited = 0;
      _lastCounter = counter;
      await _save();
      return 0;
    }
    final last = _lastCounter;
    final delta =
        last == null ? 0 : (counter >= last ? counter - last : counter);
    _lastCounter = counter;
    _stepsToday += delta;
    final earned =
        (_stepsToday ~/ stepsPerWalk).clamp(0, maxWalksPerDay) - _walksCredited;
    if (earned > 0) _walksCredited += earned;
    await _save();
    return earned > 0 ? earned : 0;
  }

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
          _focusDays
            ..clear()
            ..addAll(_dates(j['focusDays']));
          _breathingDays
            ..clear()
            ..addAll(_dates(j['breathingDays']));
          bedtimeMinutes = (j['bedtime'] as num?)?.toInt();
          alarmMinutes = (j['alarm'] as num?)?.toInt();
          suhoorMinutes = (j['suhoor'] as num?)?.toInt();
          iftarMinutes = (j['iftar'] as num?)?.toInt();
          _stepsDay = '${j['stepsDay'] ?? ''}';
          _stepsToday = (j['stepsToday'] as num?)?.toInt() ?? 0;
          _lastCounter = (j['stepsCounter'] as num?)?.toInt();
          _walksCredited = (j['walks'] as num?)?.toInt() ?? 0;
          stepsEnabled = j['stepsEnabled'] == true;
          _treatDay = '${j['treatDay'] ?? ''}';
          breathingSessions = (j['breathing'] as num?)?.toInt() ?? 0;
          _gratitude
            ..clear()
            ..addAll((j['gratitude'] as List? ?? const [])
                .map(GratitudeEntry.fromJson)
                .whereType<GratitudeEntry>());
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
      await writeAtomically(
        file,
        jsonEncode({
          'version': 1,
          'waterDay': _waterDay,
          'waterCount': _waterCount,
          'focus': focusSessions,
          'bedtime': bedtimeMinutes,
          'alarm': alarmMinutes,
          'suhoor': suhoorMinutes,
          'iftar': iftarMinutes,
          'stepsDay': _stepsDay,
          'stepsToday': _stepsToday,
          'stepsCounter': _lastCounter,
          'walks': _walksCredited,
          'stepsEnabled': stepsEnabled,
          'treatDay': _treatDay,
          'moods': _moods.map((m) => m.toJson()).toList(),
          'gratitude': _gratitude.map((g) => g.toJson()).toList(),
          'breathing': breathingSessions,
          'focusDays': _focusDays.map((d) => d.toIso8601String()).toList(),
          'breathingDays':
              _breathingDays.map((d) => d.toIso8601String()).toList(),
        }),
      );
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
    // Same as `completeBreathing`: the count for history, the date for the
    // week.
    _focusDays.add(_clock());
    if (_focusDays.length > 400) {
      _focusDays.removeRange(0, _focusDays.length - 400);
    }
    await _save();
  }

  Future<void> setStepsEnabled(bool value) async {
    await load();
    stepsEnabled = value;
    await _save();
  }

  Future<void> setAlarm(int? minutes) async {
    await load();
    alarmMinutes = minutes;
    await _save();
  }

  /// Sets the bedtime reminder, or clears it with a null.
  ///
  /// `load()` first, like every other setter. Without it the store writes the
  /// *whole* object from whatever is in memory, and `habitsProvider` starts the
  /// load without awaiting it, so setting the bedtime on a cold start could
  /// write empty defaults over a file that already held the alarm, the water
  /// count and the diary of feelings. The tests in
  /// `test/habits_settings_test.dart` pin that this cannot happen.
  Future<void> setBedtime(int? minutes) async {
    await load();
    bedtimeMinutes = minutes;
    await _save();
  }

  /// Sets the Ramadan reminders. Both are written together, so a caller
  /// changing one passes the other's current value to keep it.
  Future<void> setRamadanTimes({int? suhoor, int? iftar}) async {
    await load();
    suhoorMinutes = suhoor;
    iftarMinutes = iftar;
    await _save();
  }

  Future<void> clear() async {
    _waterDay = '';
    _waterCount = 0;
    _moods.clear();
    _gratitude.clear();
    breathingSessions = 0;
    focusSessions = 0;
    // The date lists drive the weekly summary. Clearing only the counters left
    // the days in memory, so "delete all data" emptied the numbers on screen
    // while the summary still claimed the person had been breathing and
    // focusing all week. The file is deleted below, so this is the only copy.
    _focusDays.clear();
    _breathingDays.clear();
    bedtimeMinutes = null;
    alarmMinutes = null;
    suhoorMinutes = null;
    iftarMinutes = null;
    _stepsDay = '';
    _stepsToday = 0;
    _lastCounter = null;
    _walksCredited = 0;
    stepsEnabled = false;
    _treatDay = '';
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
