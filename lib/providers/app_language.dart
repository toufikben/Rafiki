import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/utils/app_locale.dart';
import '../data/database.dart';

/// The displayed language, as a stored `AppSettings.languageMode` value.
///
/// A [StateNotifier] because a change must both persist and repaint the root
/// [MaterialApp]; the notifier seeds itself from the database so the stored
/// language is applied as soon as the first frame can be built.
class AppLanguageNotifier extends StateNotifier<String> {
  AppLanguageNotifier() : super(kLanguageSystem) {
    loaded = _load();
  }

  /// Completes once the persisted mode has been read; exposed so tests can
  /// await a deterministic startup instead of racing the database.
  late final Future<void> loaded;

  Future<void> _load() async {
    try {
      final settings = await Database.getSettings();
      state = settings.languageMode;
    } catch (error) {
      // The device language is a safer default than a wrong forced locale.
      debugPrint('Language setting load failed: $error');
    }
  }

  Future<void> setMode(String mode) async {
    state = mode;
    try {
      final settings = await Database.getSettings();
      settings.languageMode = mode;
      await Database.saveSettings(settings);
    } catch (error) {
      debugPrint('Language setting save failed: $error');
    }
  }
}

final appLanguageModeProvider =
    StateNotifierProvider<AppLanguageNotifier, String>(
  (ref) => AppLanguageNotifier(),
);
