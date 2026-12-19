import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../ai/chat_memory.dart';
import '../core/utils/atomic_write.dart';

/// One letter the pet wrote on its own, at a 30-day boundary.
class PetLetter {
  const PetLetter({
    required this.id,
    required this.writtenAt,
    required this.opensAt,
    required this.body,
  });

  final String id;

  /// When the letter was written, pinned to a calendar day.
  final DateTime writtenAt;

  /// When it may be opened. Never earlier than 30 days after [writtenAt].
  final DateTime opensAt;

  /// The letter text, fixed at write time. A letter that could be rewritten
  /// later would not be a letter; it would be a label.
  final String body;

  bool isSealed(DateTime now) => now.isBefore(opensAt);

  Map<String, dynamic> toJson() => {
        'id': id,
        'at': writtenAt.millisecondsSinceEpoch,
        'open': opensAt.millisecondsSinceEpoch,
        'body': body,
      };

  static PetLetter? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final body = raw['body'];
    final at = raw['at'];
    final open = raw['open'];
    if (id is! String || body is! String) return null;
    if (at is! int || open is! int) return null;
    return PetLetter(
      id: id,
      writtenAt: DateTime.fromMillisecondsSinceEpoch(at),
      opensAt: DateTime.fromMillisecondsSinceEpoch(open),
      body: body,
    );
  }
}

/// A tiny append-only JSON file of letters, next to the chat memory.
///
/// No Isar collection: a letter is written at most once a month, and a new
/// collection would mean regeneratingIsar code and migrating a database every
/// time the shape changes. A JSON file is the same choice `ChatMemory` made,
/// and it is wiped by the same "Delete all data" path.
class LetterStore {
  LetterStore({this.fileProvider, Iterable<PetLetter>? seed})
      : _letters = List<PetLetter>.of(seed ?? const <PetLetter>[]);

  /// A store with no file at all. Widget tests use this because real `dart:io`
  /// reads never complete under `fake_async`, so `pumpAndSettle` would hang
  /// forever waiting on a file that the test's fake clock cannot advance.
  factory LetterStore.inMemory(Iterable<PetLetter> seed) =>
      LetterStore(seed: seed, fileProvider: _noFile);

  static Future<File> _noFile() =>
      throw UnsupportedError('in-memory LetterStore has no file');

  /// Overridable for tests, same seam as [ChatMemory.fileProvider].
  final Future<File> Function()? fileProvider;

  /// True for the in-memory store: reads and writes are no-ops, so the seeded
  /// letters survive [load] and the widget tree settles.
  bool get _inMemory => fileProvider == _noFile;

  final List<PetLetter> _letters;

  List<PetLetter> get letters => List.unmodifiable(_letters);

  Future<File> _file() async {
    final provided = fileProvider;
    if (provided != null) return provided();
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/pet_letters.json');
  }

  Future<void> load() async {
    if (_inMemory) return;
    try {
      final file = await _file();
      if (!await file.exists()) return;
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is! List) return;
      _letters
        ..clear()
        ..addAll(decoded.map(PetLetter.fromJson).whereType<PetLetter>());
    } catch (_) {
      // A corrupt letter file must not keep the app from starting. The pet
      // forgets the letters; it does not forget how to open.
      _letters.clear();
    }
  }

  Future<void> save() async {
    if (_inMemory) return;
    final file = await _file();
    await writeAtomically(
        file, jsonEncode(_letters.map((l) => l.toJson()).toList()));
  }

  /// Adds a letter unless one already covers the same 30-day window.
  /// Returns true only when something new was written.
  Future<bool> add(PetLetter letter) async {
    if (_letters.any((l) => l.id == letter.id)) return false;
    _letters.add(letter);
    await save();
    return true;
  }

  Future<void> clear() async {
    _letters.clear();
    await save();
  }
}
