import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../../core/utils/atomic_write.dart';

/// One photo the child chose to show the pet, with the word the child chose
/// for it.
///
/// The pet never looks at the pixels. There is no vision model in the app, and
/// claiming to understand a photo would be a lie to a child who reads literally.
/// The caption is the child's own word, so the pet responds to what the child
/// said, not to what a model guessed.
class ShowTellEntry {
  const ShowTellEntry({
    required this.path,
    required this.caption,
    required this.at,
  });

  final String path;
  final String caption;
  final DateTime at;

  Map<String, dynamic> toJson() => {
        'p': path,
        'c': caption,
        'at': at.millisecondsSinceEpoch,
      };

  static ShowTellEntry? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final path = raw['p'];
    final caption = raw['c'];
    final at = raw['at'];
    if (path is! String || caption is! String || at is! int) return null;
    return ShowTellEntry(
      path: path,
      caption: caption,
      at: DateTime.fromMillisecondsSinceEpoch(at),
    );
  }
}

/// A small append-only JSON file of photos, next to the chat memory and the
/// letters. Same choice, same wipe path: no new Isar collection for something
/// a child creates a few times a week.
class ShowTellStore {
  ShowTellStore({this.fileProvider, Iterable<ShowTellEntry>? seed})
      : _entries = List<ShowTellEntry>.of(seed ?? const <ShowTellEntry>[]);

  factory ShowTellStore.inMemory(Iterable<ShowTellEntry> seed) =>
      ShowTellStore(seed: seed, fileProvider: _noFile);

  static Future<File> _noFile() =>
      throw UnsupportedError('in-memory ShowTellStore has no file');

  final Future<File> Function()? fileProvider;

  bool get _inMemory => fileProvider == _noFile;

  final List<ShowTellEntry> _entries;

  List<ShowTellEntry> get entries => List.unmodifiable(_entries);

  Future<File> _file() async {
    final provided = fileProvider;
    if (provided != null) return provided();
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/show_tell.json');
  }

  Future<void> load() async {
    if (_inMemory) return;
    try {
      final file = await _file();
      if (!await file.exists()) return;
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is! List) return;
      _entries
        ..clear()
        ..addAll(
            decoded.map(ShowTellEntry.fromJson).whereType<ShowTellEntry>());
    } catch (_) {
      // A broken file must not keep the app from starting.
      _entries.clear();
    }
  }

  Future<void> save() async {
    if (_inMemory) return;
    final file = await _file();
    await writeAtomically(
        file, jsonEncode(_entries.map((e) => e.toJson()).toList()));
  }

  Future<void> add(ShowTellEntry entry) async {
    _entries.add(entry);
    await save();
  }

  Future<void> clear() async {
    _entries.clear();
    await save();
  }
}
