import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/ai/voice_language.dart';
import 'package:rafiq/ai/voice_language_store.dart';

/// The pet spoke only Arabic or English, although the downloaded voice speaks
/// 31 languages. These tests pin the table that decides which engine says a
/// line, because the failure mode is silent: the model reads French text with
/// English phonetics instead of refusing.
void main() {
  group('the supported set', () {
    test('is the model\'s 31 languages, no more and no fewer', () {
      expect(SpokenLanguage.naturalVoiceLanguages, hasLength(31));
    });

    test('has no tag that is only a prefix of another', () {
      // `arn` (Mapudungun) starts with `ar`; if the code ever matched by prefix
      // it would send Mapudungun to the Arabic phonetics.
      final codes = SpokenLanguage.naturalVoiceLanguages.toList();
      for (final a in codes) {
        for (final b in codes) {
          if (a == b) continue;
          expect(b.startsWith(a), isFalse,
              reason: '$b starts with $a — prefix matching would misfire');
        }
      }
    });

    test('every offered option is a supported code', () {
      for (final option in kSpokenLanguageOptions) {
        expect(SpokenLanguage.naturalSupports(option.code), isTrue,
            reason: '${option.code} is offered but the model cannot say it');
      }
    });

    test('every supported code is offered', () {
      final offered = kSpokenLanguageOptions.map((o) => o.code).toSet();
      expect(offered, SpokenLanguage.naturalVoiceLanguages);
    });

    test('no language is offered twice', () {
      final codes = kSpokenLanguageOptions.map((o) => o.code).toList();
      expect(codes.toSet(), hasLength(codes.length));
    });
  });

  group('primary subtag', () {
    test('a region is dropped', () {
      expect(SpokenLanguage.primary('en-US'), 'en');
      expect(SpokenLanguage.primary('ar-DZ'), 'ar');
      expect(SpokenLanguage.primary('zh-Hans-CN'), 'zh');
    });

    test('case and separators do not matter', () {
      expect(SpokenLanguage.primary('EN_us'), 'en');
      expect(SpokenLanguage.primary('  Fr  '), 'fr');
    });

    test('an empty tag falls back to English rather than crashing', () {
      expect(SpokenLanguage.primary(''), 'en');
    });
  });

  group('which engine says it', () {
    test('Arabic and English use the downloaded voice', () {
      expect(SpokenLanguage.naturalLang('ar'), 'ar');
      expect(SpokenLanguage.naturalLang('en-GB'), 'en');
    });

    test('French, Japanese and Hindi are in the model', () {
      expect(SpokenLanguage.naturalLang('fr'), 'fr');
      expect(SpokenLanguage.naturalLang('ja'), 'ja');
      expect(SpokenLanguage.naturalLang('hi'), 'hi');
    });

    test('a language the model does not speak returns null', () {
      // Null is the instruction to use the phone voice. Returning 'en' here
      // instead is the original bug: the model would read Persian with English
      // phonetics and sound broken rather than foreign.
      expect(SpokenLanguage.naturalLang('fa'), isNull);
      expect(SpokenLanguage.naturalLang('ur'), isNull);
      expect(SpokenLanguage.naturalLang('he'), isNull);
      expect(SpokenLanguage.naturalLang('th'), isNull);
      expect(SpokenLanguage.naturalLang('zh'), isNull);
    });

    test('Mapudungun is not Arabic', () {
      expect(SpokenLanguage.naturalLang('arn'), isNull);
    });
  });

  group('system locale', () {
    test('a full tag is passed through', () {
      expect(SpokenLanguage.systemLocale('en-GB'), 'en-GB');
      expect(SpokenLanguage.systemLocale('ar-EG'), 'ar-EG');
    });

    test('a bare tag gets the accent the language is usually heard in', () {
      expect(SpokenLanguage.systemLocale('ar'), 'ar-SA');
      expect(SpokenLanguage.systemLocale('en'), 'en-US');
      expect(SpokenLanguage.systemLocale('fr'), 'fr-FR');
      expect(SpokenLanguage.systemLocale('ja'), 'ja-JP');
    });

    test('an unknown bare tag is passed as-is for the phone to decide', () {
      expect(SpokenLanguage.systemLocale('sw'), 'sw');
    });
  });

  group('interface versus voice', () {
    test('the menus are only Arabic and English', () {
      expect(SpokenLanguage.isInterfaceLanguage('ar'), isTrue);
      expect(SpokenLanguage.isInterfaceLanguage('en-US'), isTrue);
      expect(SpokenLanguage.isInterfaceLanguage('fr'), isFalse);
    });

    test('the voice can say more than the menus can show', () {
      // This is the whole point of keeping the two separate.
      expect(SpokenLanguage.naturalSupports('ja'), isTrue);
      expect(SpokenLanguage.isInterfaceLanguage('ja'), isFalse);
    });
  });

  group('the stored preference', () {
    test('an absent choice means follow the app', () async {
      final store = VoiceLanguageStore.inMemory();
      expect(await store.read(), VoiceLanguageStore.automatic);
    });

    test('automatic resolves to the app language', () async {
      final store = VoiceLanguageStore.inMemory();
      expect(await store.resolve(appIsArabic: true), 'ar');
      expect(await store.resolve(appIsArabic: false), 'en');
    });

    test('an explicit choice wins over the app language', () async {
      final store = VoiceLanguageStore.inMemory('fr');
      expect(await store.resolve(appIsArabic: true), 'fr');
    });

    test('a written choice roundtrips', () async {
      final store = VoiceLanguageStore.inMemory();
      await store.write('ja');
      expect(await store.read(), 'ja');
    });
  });

  group('the option labels', () {
    test('each language is named in itself, not only in English', () {
      final french = kSpokenLanguageOptions.firstWhere((o) => o.code == 'fr');
      expect(french.nativeName, 'Français');
      expect(french.englishName, 'French');
    });

    test('the label follows the interface language', () {
      final japanese = kSpokenLanguageOptions.firstWhere((o) => o.code == 'ja');
      expect(japanese.label(true), '日本語');
      expect(japanese.label(false), 'Japanese');
    });
  });
}
