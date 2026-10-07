import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../core/models/pet_state.dart';

/// What the floating companion needs to know, handed over by the main app.
class PetSnapshotData {
  const PetSnapshotData({
    required this.pet,
    required this.languageMode,
    this.screen,
  });

  final PetState pet;
  final String languageMode;

  /// The phone's screen in logical pixels. The overlay's own view is only as
  /// big as its little window, so it cannot measure the screen itself.
  final ui.Size? screen;
}

/// A small JSON file the main app rewrites whenever it saves the pet, read by
/// the floating companion's isolate.
///
/// The overlay used to open the Isar database from its own engine; on some
/// phones that open never completed and the window stayed empty. A plain file
/// written atomically is enough for a pet that only needs its name and mood.
class PetSnapshot {
  PetSnapshot._();

  static const String fileName = 'rafiq_overlay.json';

  /// Overridable in tests.
  static Future<Directory> Function() directory =
      getApplicationDocumentsDirectory;

  static Future<File> _file() async =>
      File('${(await directory()).path}/$fileName');

  static Map<String, dynamic> encode(PetState pet,
      {required String languageMode, ui.Size? screen}) {
    return {
      'v': 1,
      'name': pet.name,
      'species': pet.species,
      'gender': pet.gender,
      'hunger': pet.hunger,
      'energy': pet.energy,
      'happiness': pet.happiness,
      'cleanliness': pet.cleanliness,
      'affection': pet.affection,
      'hydration': pet.hydration,
      'stress': pet.stress,
      'mood': pet.mood,
      'asleep': pet.asleep,
      'stage': pet.evolutionStage,
      'xp': pet.experiencePoints,
      'birth': pet.birthDate.toIso8601String(),
      'lastInteraction': pet.lastInteraction.toIso8601String(),
      'lang': languageMode,
      'seed': pet.lookSeed,
      'look': pet.lookJson,
      'outfit': pet.outfitJson,
      if (screen != null) 'sw': screen.width,
      if (screen != null) 'sh': screen.height,
    };
  }

  static PetSnapshotData? decode(Object? raw) {
    if (raw is! Map) return null;
    final name = raw['name'];
    final species = raw['species'];
    if (name is! String || species is! String) return null;
    double d(String key, double fallback) =>
        (raw[key] as num?)?.toDouble() ?? fallback;
    DateTime t(String key) =>
        DateTime.tryParse('${raw[key]}') ?? DateTime.now();
    final pet = PetState()
      ..name = name
      ..species = species
      ..gender = raw['gender'] == 'f' ? 'f' : 'm'
      ..hunger = d('hunger', 0.8)
      ..energy = d('energy', 1)
      ..happiness = d('happiness', 0.7)
      ..cleanliness = d('cleanliness', 1)
      ..affection = d('affection', 0.5)
      ..hydration = d('hydration', 0.85)
      ..stress = d('stress', 0.15)
      ..mood = '${raw['mood'] ?? 'neutral'}'
      ..asleep = raw['asleep'] == true
      ..evolutionStage = (raw['stage'] as num?)?.toInt() ?? 0
      ..experiencePoints = (raw['xp'] as num?)?.toInt() ?? 0
      ..birthDate = t('birth')
      ..lastInteraction = t('lastInteraction')
      ..lastFed = t('lastInteraction')
      ..lastPlayed = t('lastInteraction')
      ..lastUpdated = DateTime.now()
      ..lookSeed = (raw['seed'] as num?)?.toInt() ?? 0
      ..lookJson = '${raw['look'] ?? ''}'
      ..outfitJson = '${raw['outfit'] ?? ''}';
    final sw = (raw['sw'] as num?)?.toDouble();
    final sh = (raw['sh'] as num?)?.toDouble();
    return PetSnapshotData(
      pet: pet,
      languageMode: '${raw['lang'] ?? 'system'}',
      screen: sw != null && sh != null && sw > 0 && sh > 0
          ? ui.Size(sw, sh)
          : null,
    );
  }

  /// The screen as the main app sees it, in logical pixels.
  static ui.Size? currentScreen() {
    final views = ui.PlatformDispatcher.instance.views;
    if (views.isEmpty) return null;
    final view = views.first;
    if (view.physicalSize.isEmpty) return null;
    return view.physicalSize / view.devicePixelRatio;
  }

  static Future<void> _writing = Future.value();
  static int _sequence = 0;

  /// Writes are queued: two saves in the same moment used to race on one
  /// temp file and the second rename failed.
  static Future<void> write(PetState pet, {required String languageMode}) {
    final json = jsonEncode(encode(
      pet,
      languageMode: languageMode,
      screen: currentScreen(),
    ));
    return _writing = _writing.then((_) => _writeNow(json));
  }

  static Future<void> _writeNow(String json) async {
    try {
      final file = await _file();
      final tmp = File('${file.path}.${_sequence++}.tmp');
      await tmp.writeAsString(json);
      await tmp.rename(file.path);
    } catch (error) {
      debugPrint('Pet snapshot write failed: $error');
    }
  }

  static Future<PetSnapshotData?> read() async {
    try {
      final file = await _file();
      if (!await file.exists()) return null;
      return decode(jsonDecode(await file.readAsString()));
    } catch (error) {
      debugPrint('Pet snapshot read failed: $error');
      return null;
    }
  }

  static Future<void> delete() async {
    try {
      final file = await _file();
      if (await file.exists()) await file.delete();
    } catch (_) {}
  }
}
