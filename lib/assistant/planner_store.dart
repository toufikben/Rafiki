import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../core/utils/atomic_write.dart';

class PlannerTask {
  PlannerTask(
      {required this.id, required this.text, this.done = false, this.doneAt});
  final int id;
  final String text;
  bool done;
  DateTime? doneAt;

  Map<String, dynamic> toJson() => {
        'id': id,
        't': text,
        'd': done,
        if (doneAt != null) 'at': doneAt!.toIso8601String()
      };

  static PlannerTask? fromJson(Object? raw) {
    if (raw is! Map || raw['id'] is! int || raw['t'] is! String) return null;
    return PlannerTask(
      id: raw['id'] as int,
      text: raw['t'] as String,
      done: raw['d'] == true,
      doneAt: DateTime.tryParse('${raw['at']}'),
    );
  }
}

class PlannerReminder {
  const PlannerReminder(
      {required this.id, required this.at, required this.text});
  final int id;
  final DateTime at;
  final String text;

  /// Notification id; clear of the care (0-19) and daily (30-32) ids.
  int get notificationId => 1000 + id % 100000;

  Map<String, dynamic> toJson() =>
      {'id': id, 'at': at.toIso8601String(), 't': text};

  static PlannerReminder? fromJson(Object? raw) {
    if (raw is! Map || raw['id'] is! int || raw['t'] is! String) return null;
    final at = DateTime.tryParse('${raw['at']}');
    if (at == null) return null;
    return PlannerReminder(
        id: raw['id'] as int, at: at, text: raw['t'] as String);
  }
}

/// The small things the user asked the pet to keep track of: today's tasks
/// and reminders. One local JSON file, wiped with "Delete all data".
class PlannerStore extends ChangeNotifier {
  PlannerStore({this.fileProvider, DateTime Function()? clock})
      : _clock = clock ?? DateTime.now;

  final Future<File> Function()? fileProvider;
  final DateTime Function() _clock;

  final List<PlannerTask> _tasks = <PlannerTask>[];
  final List<PlannerReminder> _reminders = <PlannerReminder>[];
  int _nextId = 1;
  int completedTotal = 0;
  Future<void>? _loading;

  List<PlannerTask> get tasks => List.unmodifiable(_tasks);

  /// Reminders still ahead, soonest first.
  List<PlannerReminder> get upcoming {
    final now = _clock();
    return _reminders.where((r) => r.at.isAfter(now)).toList()
      ..sort((a, b) => a.at.compareTo(b.at));
  }

  int get openTasks => _tasks.where((t) => !t.done).length;

  Future<File> _file() async {
    if (fileProvider != null) return fileProvider!();
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/rafiq_planner.json');
  }

  Future<void> load() => _loading ??= _load();

  Future<void> _load() async {
    try {
      final file = await _file();
      if (await file.exists()) {
        final j = jsonDecode(await file.readAsString());
        if (j is Map) {
          _nextId = (j['next'] as num?)?.toInt() ?? 1;
          completedTotal = (j['completed'] as num?)?.toInt() ?? 0;
          _tasks.addAll((j['tasks'] as List? ?? const [])
              .map(PlannerTask.fromJson)
              .whereType<PlannerTask>());
          _reminders.addAll((j['reminders'] as List? ?? const [])
              .map(PlannerReminder.fromJson)
              .whereType<PlannerReminder>());
        }
      }
    } catch (error) {
      debugPrint('Planner load failed: $error');
    }
    _prune();
    notifyListeners();
  }

  /// Done tasks are kept for a day so the list shows the win, then go;
  /// reminders that already rang go after a day.
  void _prune() {
    final now = _clock();
    _tasks.removeWhere((t) =>
        t.done && t.doneAt != null && now.difference(t.doneAt!).inHours >= 24);
    _reminders.removeWhere((r) => now.difference(r.at).inHours >= 24);
  }

  Future<void> _save() async {
    notifyListeners();
    try {
      final file = await _file();
      await writeAtomically(
        file,
        jsonEncode({
          'v': 1,
          'next': _nextId,
          'completed': completedTotal,
          'tasks': _tasks.map((t) => t.toJson()).toList(),
          'reminders': _reminders.map((r) => r.toJson()).toList(),
        }),
      );
    } catch (error) {
      debugPrint('Planner save failed: $error');
    }
  }

  Future<PlannerTask> addTask(String text) async {
    await load();
    final task = PlannerTask(id: _nextId++, text: text.trim());
    _tasks.add(task);
    await _save();
    return task;
  }

  /// Marks a task done; returns false when it already was.
  Future<bool> completeTask(int id) async {
    await load();
    final task = _tasks.where((t) => t.id == id).firstOrNull;
    if (task == null || task.done) return false;
    task
      ..done = true
      ..doneAt = _clock();
    completedTotal++;
    await _save();
    return true;
  }

  Future<void> removeTask(int id) async {
    await load();
    _tasks.removeWhere((t) => t.id == id);
    await _save();
  }

  Future<PlannerReminder> addReminder(DateTime at, String text) async {
    await load();
    final reminder = PlannerReminder(id: _nextId++, at: at, text: text.trim());
    _reminders.add(reminder);
    await _save();
    return reminder;
  }

  Future<void> removeReminder(int id) async {
    await load();
    _reminders.removeWhere((r) => r.id == id);
    await _save();
  }

  Future<void> clear() async {
    _tasks.clear();
    _reminders.clear();
    _nextId = 1;
    completedTotal = 0;
    notifyListeners();
    try {
      final file = await _file();
      if (await file.exists()) await file.delete();
    } catch (_) {}
  }
}
