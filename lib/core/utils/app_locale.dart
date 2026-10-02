import 'dart:ui' show Locale;

/// Persisted values of `AppSettings.languageMode`.
const String kLanguageSystem = 'system';
const String kLanguageArabic = 'ar';
const String kLanguageEnglish = 'en';

/// Order offered by the language row in Settings.
const List<String> kLanguageModes = [
  kLanguageSystem,
  kLanguageArabic,
  kLanguageEnglish,
];

/// [MaterialApp.locale] for a stored mode; null means "follow the platform",
/// so an unexpected stored value degrades to device behaviour instead of
/// pinning a language the user never picked.
Locale? resolveAppLocale(String mode) => switch (mode) {
      kLanguageArabic => const Locale('ar'),
      kLanguageEnglish => const Locale('en'),
      _ => null,
    };
