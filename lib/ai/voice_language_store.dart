import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../core/utils/atomic_write.dart';
import 'voice_language.dart';

/// Which language the pet speaks, kept separate from which language the menus
/// are in.
///
/// ## Why this is not a field on `AppSettings`
///
/// `AppSettings` is an Isar collection. Adding a field renumbers every column
/// offset and needs a migration, for a preference that is one short string and
/// is meaningless without the voice files anyway. A one-line text file next to
/// them is cheaper to reason about and easy to wipe with the rest of the data.
///
/// ## Why the two are allowed to differ
///
/// They usually will not: an Arabic interface means an Arabic pet. But a parent
/// reading the menus in English may still want the pet to speak Arabic, and a
/// person learning a language wants to *hear* it while reading menus they
/// already understand. Forcing the two together would take that choice away for
/// no benefit, so the default is [automatic] and the two only diverge when
/// somebody asks them to.
class VoiceLanguageStore {
  VoiceLanguageStore({Future<Directory> Function()? directory})
      : _directory = directory ?? getApplicationDocumentsDirectory;

  final Future<Directory> Function() _directory;

  /// The value that means "follow the app's language".
  static const String automatic = 'auto';

  static const String _fileName = 'voice_language.txt';

  /// In-memory store for tests and for the widget layer, which must not touch
  /// the real documents directory under `flutter test`.
  factory VoiceLanguageStore.inMemory([String initial = automatic]) =>
      _MemoryVoiceLanguageStore(initial);

  /// The stored preference, or [automatic] when nothing was chosen.
  ///
  /// A stored value outside the model's 31 languages is treated as [automatic]
  /// rather than trusted: a stale file must not silently mute the pet, and the
  /// only way a tag gets here is a build that offered it.
  Future<String> read() async {
    try {
      final dir = await _directory();
      final file = File('${dir.path}${Platform.pathSeparator}$_fileName');
      if (!file.existsSync()) return automatic;
      final value = file.readAsStringSync().trim();
      if (value.isEmpty || value == automatic) return automatic;
      return SpokenLanguage.naturalSupports(value)
          ? SpokenLanguage.primary(value)
          : automatic;
    } catch (_) {
      return automatic;
    }
  }

  /// Stores [value]. [automatic] removes the file instead of writing "auto", so
  /// an absent file and "follow the app" cannot drift apart.
  Future<void> write(String value) async {
    final dir = await _directory();
    final file = File('${dir.path}${Platform.pathSeparator}$_fileName');
    if (value == automatic) {
      if (file.existsSync()) {
        try {
          file.deleteSync();
        } catch (_) {}
      }
      return;
    }
    if (!dir.existsSync()) await dir.create(recursive: true);
    await writeAtomically(file, SpokenLanguage.primary(value));
  }

  /// Resolves what the pet should actually speak for a line, given the app's
  /// current language.
  ///
  /// A stored preference wins; otherwise the app language is used. This is the
  /// one place the two settings are combined, so no caller has to decide.
  Future<String> resolve({required bool appIsArabic}) async {
    final stored = await read();
    if (stored != automatic) return stored;
    return SpokenLanguage.forArabicFlag(appIsArabic);
  }
}

/// Test double: no disk, same contract.
class _MemoryVoiceLanguageStore extends VoiceLanguageStore {
  _MemoryVoiceLanguageStore(this._value)
      : super(directory: () async => throw UnimplementedError());

  String _value;

  @override
  Future<String> read() async => _value;

  @override
  Future<void> write(String value) async => _value = value;

  @override
  Future<String> resolve({required bool appIsArabic}) async {
    if (_value != VoiceLanguageStore.automatic) return _value;
    return SpokenLanguage.forArabicFlag(appIsArabic);
  }
}

/// The languages offered by the picker, each with its own name so a person can
/// find theirs without knowing its English name.
///
/// Ordered by the app's own two languages first, then alphabetically by code.
/// The native names are deliberately not translated: a French speaker looking
/// for French looks for "Français", not for the Arabic word for French.
@immutable
class SpokenLanguageOption {
  const SpokenLanguageOption(this.code, this.nativeName, this.englishName);

  final String code;
  final String nativeName;
  final String englishName;

  /// True when the downloaded Supertonic-3 voice speaks this language. False
  /// only for a language added to the interface ahead of the model, and used by
  /// the picker to mark a row that will be read by the phone voice instead.
  bool get supportedByNaturalVoice => SpokenLanguage.naturalSupports(code);

  String label(bool arabic) => arabic ? nativeName : englishName;
}

const List<SpokenLanguageOption> kSpokenLanguageOptions =
    <SpokenLanguageOption>[
  SpokenLanguageOption('ar', 'العربية', 'Arabic'),
  SpokenLanguageOption('en', 'English', 'English'),
  SpokenLanguageOption('bg', 'Български', 'Bulgarian'),
  SpokenLanguageOption('cs', 'Čeština', 'Czech'),
  SpokenLanguageOption('da', 'Dansk', 'Danish'),
  SpokenLanguageOption('de', 'Deutsch', 'German'),
  SpokenLanguageOption('el', 'Ελληνικά', 'Greek'),
  SpokenLanguageOption('es', 'Español', 'Spanish'),
  SpokenLanguageOption('et', 'Eesti', 'Estonian'),
  SpokenLanguageOption('fi', 'Suomi', 'Finnish'),
  SpokenLanguageOption('fr', 'Français', 'French'),
  SpokenLanguageOption('hi', 'हिन्दी', 'Hindi'),
  SpokenLanguageOption('hr', 'Hrvatski', 'Croatian'),
  SpokenLanguageOption('hu', 'Magyar', 'Hungarian'),
  SpokenLanguageOption('id', 'Bahasa Indonesia', 'Indonesian'),
  SpokenLanguageOption('it', 'Italiano', 'Italian'),
  SpokenLanguageOption('ja', '日本語', 'Japanese'),
  SpokenLanguageOption('ko', '한국어', 'Korean'),
  SpokenLanguageOption('lt', 'Lietuvių', 'Lithuanian'),
  SpokenLanguageOption('lv', 'Latviešu', 'Latvian'),
  SpokenLanguageOption('nl', 'Nederlands', 'Dutch'),
  SpokenLanguageOption('pl', 'Polski', 'Polish'),
  SpokenLanguageOption('pt', 'Português', 'Portuguese'),
  SpokenLanguageOption('ro', 'Română', 'Romanian'),
  SpokenLanguageOption('ru', 'Русский', 'Russian'),
  SpokenLanguageOption('sk', 'Slovenčina', 'Slovak'),
  SpokenLanguageOption('sl', 'Slovenščina', 'Slovenian'),
  SpokenLanguageOption('sv', 'Svenska', 'Swedish'),
  SpokenLanguageOption('tr', 'Türkçe', 'Turkish'),
  SpokenLanguageOption('uk', 'Українська', 'Ukrainian'),
  SpokenLanguageOption('vi', 'Tiếng Việt', 'Vietnamese'),
];
