import 'package:flutter/foundation.dart';
import 'package:isar/isar.dart';
import 'package:path_provider/path_provider.dart';
import '../core/models/app_settings.dart';
import '../core/models/document.dart';
import '../core/models/pet_state.dart';

class Database {
  static Isar? _isar;
  static Future<void>? _opening;

  static Isar get isar {
    final instance = _isar;
    if (instance == null) {
      throw StateError('Database not initialized. Call Database.init() first.');
    }
    return instance;
  }

  static bool get isReady => _isar != null;

  /// Opens the store once. Concurrent callers share the same opening future,
  /// so two isolates' worth of startup code cannot open the file twice.
  static Future<void> init({String? directory, String name = 'rafiq_db'}) {
    if (_isar != null) return Future.value();
    return _opening ??= _open(directory, name).whenComplete(() {
      _opening = null;
    });
  }

  static Future<void> _open(String? directory, String name) async {
    final path = directory ?? (await getApplicationDocumentsDirectory()).path;
    _isar = Isar.getInstance(name) ??
        await Isar.open(
          // A new collection is safe to add: Isar creates its table beside the
          // existing ones without touching them. Changing a property inside an
          // existing collection is not, which is why `AppSettings` documents the
          // offset rule and `Document` keeps its own history flat.
          [PetStateSchema, AppSettingsSchema, DocumentSchema],
          directory: path,
          name: name,
        );
  }

  static Future<Isar> _ready() async {
    if (_isar == null) await init();
    return isar;
  }

  static Future<PetState?> getPet() async {
    final db = await _ready();
    return db.petStates.where().findFirst();
  }

  static Future<void> savePet(PetState pet) async {
    final db = await _ready();
    await db.writeTxn(() async {
      await db.petStates.put(pet);
    });
  }

  static Future<void> deleteAll() async {
    final db = await _ready();
    await db.writeTxn(() async {
      // Every collection, not only the pet. The settings row holds the person's
      // language, kids-mode PIN and sensory choices; the document table holds
      // text extracted from files they imported. A wipe that leaves either is
      // not a wipe, and both were left behind by an earlier version of this
      // method that cleared `petStates` alone.
      await db.petStates.clear();
      await db.appSettings.clear();
      await db.documents.clear();
    });
  }

  /// Returns the singleton settings row, or defaults when none was saved.
  static Future<AppSettings> getSettings() async {
    final db = await _ready();
    final settings = await db.appSettings.get(0);
    return settings ?? AppSettings();
  }

  static Future<void> saveSettings(AppSettings settings) async {
    final db = await _ready();
    settings.id = 0;
    await db.writeTxn(() async {
      await db.appSettings.put(settings);
    });
    settingsRevision.value++;
  }

  /// Bumped on every [saveSettings].
  ///
  /// The settings row is one document, and screens keep their own copies of
  /// the fields they draw. Without a signal, a switch flipped on the settings
  /// screen only reaches the home screen on the next launch — which is exactly
  /// the "it does not work until I restart" complaint. Cheap to publish, and
  /// much smaller than handing every screen the whole row to watch.
  static final ValueNotifier<int> settingsRevision = ValueNotifier<int>(0);

  /// Closes the store so integration tests can reopen it from a clean path.
  /// Production callers normally keep the singleton open for the app lifetime.
  static Future<void> close({bool deleteFromDisk = false}) async {
    final instance = _isar;
    _isar = null;
    if (instance != null) {
      await instance.close(deleteFromDisk: deleteFromDisk);
    }
  }
}
