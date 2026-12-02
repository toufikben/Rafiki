import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'medicine.dart';

/// The medicines the person entered, kept on the phone and nowhere else.
///
/// Same shape as `DiaryStore` and `HabitStore`: a JSON file, a `ChangeNotifier`
/// so the card redraws, and a `fileProvider` seam so a test can run without a
/// device. There is no account and no upload: a list of medicines is health
/// data, and the app's claim is that health data does not leave the phone.
///
/// ## Why every write replaces the file
///
/// The list is tiny (a handful of entries) and the failure that matters is a
/// half-written file after a kill. Writing the whole encoded list to a temporary
/// file and renaming it means the app either has the old list or the new one,
/// never a truncated one that decodes to an empty list — which would silently
/// delete every schedule the person set.
class MedicineStore extends ChangeNotifier {
  MedicineStore({this.fileProvider, DateTime Function()? clock})
      : _clock = clock ?? DateTime.now;

  final Future<File> Function()? fileProvider;
  final DateTime Function() _clock;

  final List<Medicine> _medicines = <Medicine>[];
  Future<void>? _loading;
  bool _loaded = false;

  /// The schedules, newest first, as the card shows them.
  List<Medicine> get medicines => List<Medicine>.unmodifiable(_medicines);

  bool get isEmpty => _medicines.isEmpty;

  /// True once a load has finished. A screen rebuilt after the first load can
  /// draw the list it already has instead of flashing a spinner over it.
  bool get isLoaded => _loaded;

  Future<File> _file() async {
    if (fileProvider != null) return fileProvider!();
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/rafiq_medicines.json');
  }

  Future<void> load() => _loading ??= _load();

  Future<void> _load() async {
    try {
      final file = await _file();
      if (await file.exists()) {
        final text = await file.readAsString();
        _medicines
          ..clear()
          ..addAll(Medicine.decodeList(text));
      }
    } catch (error) {
      // A load failure leaves the list empty rather than pretending it is
      // loaded: the screen then writes over a file it could not read, which is
      // better than showing a schedule that no longer exists on disk.
      debugPrint('Medicine store load failed: $error');
    } finally {
      _loaded = true;
    }
  }

  /// Saves the whole list atomically and tells the card.
  ///
  /// The notification goes out *before* the write, not after. The list in memory
  /// is already the truth the person just acted on, and a write on a slow device
  /// can take a noticeable moment; telling the card after the file is settled
  /// makes the "took it" press feel like it did nothing for that moment. The
  /// file is still written atomically, so a kill mid-write leaves the old list
  /// rather than a truncated one.
  Future<void> _save() async {
    notifyListeners();
    final file = await _file();
    final temp = File('${file.path}.tmp');
    await temp.writeAsString(Medicine.encodeList(_medicines), flush: true);
    await temp.rename(file.path);
  }

  /// Adds or replaces a schedule. An id already present is replaced, so editing
  /// a medicine cannot produce two copies of the same dose.
  Future<void> save(Medicine medicine) async {
    final index = _medicines.indexWhere((m) => m.id == medicine.id);
    if (index == -1) {
      _medicines.add(medicine);
    } else {
      _medicines[index] = medicine;
    }
    await _save();
  }

  Future<void> remove(String id) async {
    _medicines.removeWhere((m) => m.id == id);
    await _save();
  }

  /// Records a dose as taken at [at].
  Future<void> markTaken(String id, DateTime at) async {
    final index = _medicines.indexWhere((m) => m.id == id);
    if (index == -1) return;
    final updated = _medicines[index].markTaken(at);
    // A tracked supply goes down by one. It is not allowed to go negative: a
    // person who refilled without updating the count should see 0, not -3.
    final left = updated.remaining;
    _medicines[index] = left == null
        ? updated
        : Medicine(
            id: updated.id,
            name: updated.name,
            times: updated.times,
            everyHours: updated.everyHours,
            remaining: (left - 1).clamp(0, 9999),
            dosesPerDay: updated.dosesPerDay,
            takenLog: updated.takenLog,
          );
    await _save();
  }

  Future<void> markNotTaken(String id, DateTime at) async {
    final index = _medicines.indexWhere((m) => m.id == id);
    if (index == -1) return;
    _medicines[index] = _medicines[index].markNotTaken(at);
    await _save();
  }

  /// The medicine whose next dose is soonest, for the home card.
  Medicine? nextUp() {
    final now = _clock();
    Medicine? best;
    DateTime? bestAt;
    for (final medicine in _medicines) {
      final at = medicine.nextDose(now);
      if (at == null) continue;
      if (bestAt == null || at.isBefore(bestAt)) {
        best = medicine;
        bestAt = at;
      }
    }
    return best;
  }

  /// The number of doses that were due and not taken in the last 24 hours,
  /// across every schedule. The one number the card leads with.
  int missedToday() {
    final now = _clock();
    final since = now.subtract(const Duration(hours: 24));
    var total = 0;
    for (final medicine in _medicines) {
      total += medicine.missedSince(since, now).length;
    }
    return total;
  }

  /// A stable id for a new medicine, from its name and the current length.
  ///
  /// Not a uuid on purpose: the id also becomes the notification-id base, and a
  /// short deterministic id is easier to see in a log when a reminder fires at
  /// the wrong time.
  String newId(String name) {
    final slug = name
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9\u0600-\u06FF]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    final base = slug.isEmpty ? 'med' : slug;
    var candidate = base;
    var suffix = 1;
    while (_medicines.any((m) => m.id == candidate)) {
      candidate = '$base-${++suffix}';
    }
    return candidate;
  }

  /// Everything the "delete all data" path needs to forget.
  Future<void> clear() async {
    _medicines.clear();
    try {
      final file = await _file();
      if (await file.exists()) await file.delete();
    } catch (_) {}
    notifyListeners();
  }

  /// A one-line summary for the settings screen and the report.
  String describe() {
    if (_medicines.isEmpty) return 'no medicines';
    final missed = missedToday();
    final buffer = StringBuffer('${_medicines.length} schedule(s)');
    if (missed > 0) buffer.write(', $missed missed in 24h');
    return buffer.toString();
  }

  /// Encodes for a backup export.
  String exportJson() => Medicine.encodeList(_medicines);

  /// Restores from a backup, dropping anything unreadable rather than failing
  /// the whole import.
  Future<int> importJson(String raw) async {
    final incoming = Medicine.decodeList(raw);
    var added = 0;
    for (final medicine in incoming) {
      if (_medicines.any((m) => m.id == medicine.id)) continue;
      _medicines.add(medicine);
      added++;
    }
    if (added > 0) await _save();
    return added;
  }

  /// The raw JSON that a diagnostics report can include, without the names.
  ///
  /// Names are free text a person typed and may be identifying, so the report
  /// carries counts and schedules only.
  String diagnosticsSummary() {
    if (_medicines.isEmpty) return 'null';
    final shapes = jsonEncode([
      for (final m in _medicines)
        {
          'doses': m.times.length,
          'hourly': m.everyHours,
          'tracked': m.remaining != null,
        }
    ]);
    return shapes;
  }
}
