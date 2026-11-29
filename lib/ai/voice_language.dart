/// Which language a line is spoken in, and which engine should say it.
///
/// ## The bug this fixes
///
/// The natural voice took a `bool arabic`, and turned it into `'ar'` or
/// `'en'`. Supertonic-3 — the model the app downloads — speaks **31**
/// languages, and the engine passes the language to the model through
/// `extra['lang']`. Sending `'en'` for a French sentence does not fail: the
/// model happily reads French text with English phonetics, which is worse than
/// not trying, because it sounds broken rather than foreign.
///
/// So the decision has three outcomes, not two:
///
/// 1. **The natural voice can say it.** The language is one of the 31 and the
///    model is installed: use it.
/// 2. **The natural voice cannot say it.** The language is not in the model
///    (Persian, Urdu, Hebrew, Thai…): fall through to the phone's own TTS,
///    which almost certainly has that locale. This is the important case — the
///    old code would have mangled the sentence instead of falling back.
/// 3. **Nothing knows the language.** The system TTS is asked for its closest
///    locale and the phone decides.
///
/// ## Why a table and not a heuristic
///
/// "Starts with `ar`" would map `arn` (Mapudungun) to Arabic. Language tags are
/// not prefixes of each other in any reliable way, so the supported set is a
/// literal list taken from the model's own documentation, and anything not in
/// it is honestly unsupported.
class SpokenLanguage {
  SpokenLanguage._();

  /// The 31 languages Supertonic-3 actually speaks.
  ///
  /// Taken from the sherpa-onnx documentation for the model
  /// (`k2-fsa.github.io/sherpa/onnx/tts/supertonic.html`) and from the
  /// `lang` option's own help text in `sherpa-onnx-offline-tts.cc`. A test
  /// asserts the list has 31 entries and no duplicates, because a typo here
  /// silently degrades a language to the fallback path.
  static const Set<String> naturalVoiceLanguages = <String>{
    'ar',
    'bg',
    'cs',
    'da',
    'de',
    'el',
    'en',
    'es',
    'et',
    'fi',
    'fr',
    'hi',
    'hr',
    'hu',
    'id',
    'it',
    'ja',
    'ko',
    'lt',
    'lv',
    'nl',
    'pl',
    'pt',
    'ro',
    'ru',
    'sk',
    'sl',
    'sv',
    'tr',
    'uk',
    'vi',
  };

  /// Right-to-left languages the model speaks. Used by the UI only: a caption
  /// in these languages must not be laid out left-to-right.
  static const Set<String> rightToLeft = <String>{'ar'};

  /// Normalises a tag to its primary subtag: `en-US` → `en`, `AR` → `ar`,
  /// `zh-Hans-CN` → `zh`.
  ///
  /// Only the primary subtag is used, because that is what both engines key on.
  /// `flutter_tts` accepts the full tag and uses the region to pick an accent,
  /// so the full tag is preserved separately by [systemLocale].
  static String primary(String tag) {
    final trimmed = tag.trim().toLowerCase().replaceAll('_', '-');
    if (trimmed.isEmpty) return 'en';
    final dash = trimmed.indexOf('-');
    return dash == -1 ? trimmed : trimmed.substring(0, dash);
  }

  /// True when the downloaded voice can pronounce [tag].
  static bool naturalSupports(String tag) =>
      naturalVoiceLanguages.contains(primary(tag));

  /// The `lang` value for the natural voice, or null when it cannot say it.
  ///
  /// Null is the signal to the caller to use the system voice. It is not an
  /// error: most of the world's languages are not in a 31-language model.
  static String? naturalLang(String tag) {
    final code = primary(tag);
    return naturalVoiceLanguages.contains(code) ? code : null;
  }

  /// The locale string to hand to the phone's TTS.
  ///
  /// `flutter_tts` wants a BCP-47 tag and picks the closest installed voice.
  /// A bare primary subtag works but loses the accent, so a region is added for
  /// the languages where the accent is audible and well known. Everything else
  /// is passed through as the primary subtag and the phone decides.
  static String systemLocale(String tag) {
    final trimmed = tag.trim().replaceAll('_', '-');
    if (trimmed.contains('-')) return trimmed;
    final code = primary(trimmed);
    return switch (code) {
      'ar' => 'ar-SA',
      'en' => 'en-US',
      'es' => 'es-ES',
      'pt' => 'pt-BR',
      'fr' => 'fr-FR',
      'de' => 'de-DE',
      'it' => 'it-IT',
      'ru' => 'ru-RU',
      'tr' => 'tr-TR',
      'hi' => 'hi-IN',
      'ja' => 'ja-JP',
      'ko' => 'ko-KR',
      'zh' => 'zh-CN',
      _ => code,
    };
  }

  /// The app's two shipped languages, as tags.
  ///
  /// The UI is Arabic and English only. This exists so the voice path has a
  /// single place to grow from when a third language is added, rather than a
  /// `bool arabic` threaded through every call site.
  static String forArabicFlag(bool arabic) => arabic ? 'ar' : 'en';

  /// True when [tag] is a language the app's interface is translated into.
  ///
  /// Distinct from [naturalSupports]: the voice can say Japanese while the
  /// menus cannot, and saying so plainly is better than pretending either way.
  static bool isInterfaceLanguage(String tag) {
    final code = primary(tag);
    return code == 'ar' || code == 'en';
  }
}
