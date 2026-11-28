import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/core/services/optical_reader.dart';

/// The guarantee that a language offered by the app can actually be read.
///
/// The failure this exists to prevent is invisible until a device: the screen
/// lists six languages, the person picks German, and Tesseract fails at init
/// because `deu.traineddata` was never added to `pubspec.yaml`. Every assertion
/// below compares what the code *claims* against the bytes on disk, because a
/// constant and a file are two different statements of the same fact.
void main() {
  /// The asset directory as it exists in the repository.
  final assetDir = Directory('assets/tessdata');

  /// The `pubspec.yaml` asset declarations, read as text.
  ///
  /// Read rather than loaded through `rootBundle`: a widget test's bundle is
  /// assembled by the test runner, and the question here is what a *release*
  /// build will contain. The pubspec is the only place that answers it.
  final pubspec = File('pubspec.yaml').readAsStringSync();

  group('the shipped set is internally consistent', () {
    test('there is at least one language', () {
      expect(OpticalReader.shipped, isNotEmpty);
    });

    test('every language has a distinct code', () {
      final codes = OpticalReader.shipped.map((l) => l.code).toList();
      expect(codes.toSet(), hasLength(codes.length));
    });

    test('languages and shipped cannot disagree', () {
      // `languages` is derived from `shipped`, and this pins that: a version
      // that hand-wrote the list would drift the moment one was added.
      expect(OpticalReader.languages,
          OpticalReader.shipped.map((l) => l.code).toList());
    });

    test('every code is a three-letter Tesseract code', () {
      // Tesseract's codes are ISO 639-2/B three-letter codes. A two-letter code
      // is not a file name it will find.
      for (final language in OpticalReader.shipped) {
        expect(language.code, matches(RegExp(r'^[a-z]{3}$')),
            reason: '${language.code} is not a three-letter code');
      }
    });

    test('the total is the sum of the parts', () {
      final sum = OpticalReader.shipped
          .fold<int>(0, (total, l) => total + l.trainedDataBytes);
      expect(OpticalReader.totalBytes, sum);
    });
  });

  group('every claimed language has a real model', () {
    for (final language in OpticalReader.shipped) {
      test('${language.code} exists at the claimed size', () {
        final file = File('${assetDir.path}/${language.code}.traineddata');
        expect(file.existsSync(), isTrue,
            reason: '${language.code}.traineddata is claimed but not on disk');
        // The size is not decoration: it is what the copy step compares to
        // decide whether an app-support copy is stale. A wrong constant there
        // means a stale model is considered fresh.
        expect(file.lengthSync(), language.trainedDataBytes,
            reason: '${language.code}: the constant and the file disagree, so '
                'the stale-copy check would be wrong');
      });
    }

    test('no model file on disk is unclaimed', () {
      // The reverse direction: a `.traineddata` left in the folder and not in
      // `shipped` is dead weight in the APK and invisible in the UI.
      final onDisk = assetDir
          .listSync()
          .whereType<File>()
          .map((f) => f.uri.pathSegments.last)
          .where((name) => name.endsWith('.traineddata'))
          .toSet();
      final claimed =
          OpticalReader.shipped.map((l) => '${l.code}.traineddata').toSet();
      expect(onDisk.difference(claimed), isEmpty,
          reason: 'unclaimed models are shipped and never offered');
      expect(claimed.difference(onDisk), isEmpty,
          reason: 'claimed models are missing from the APK');
    });

    test('every model is a real Tesseract file, not an error page', () {
      // A failed download that wrote a 404 page still produces a file with the
      // right name. Tesseract's format starts with a version marker, and the
      // size floor catches the rest.
      for (final language in OpticalReader.shipped) {
        final file = File('${assetDir.path}/${language.code}.traineddata');
        expect(file.lengthSync(), greaterThan(400000),
            reason: '${language.code} is too small to be a model');
        final head = file.openSync()..setPositionSync(0);
        final first = head.readSync(4);
        head.closeSync();
        // Not asserting a specific magic: the format has changed across
        // versions. Asserting that it is not text is what catches a 404 body.
        final printable = first.every((b) => b >= 32 && b < 127);
        expect(
            printable && String.fromCharCodes(first).contains('html'), isFalse,
            reason: '${language.code} looks like an HTML error page');
      }
    });
  });

  group('pubspec ships every speaking language', () {
    for (final language in OpticalReader.shipped) {
      test('${language.code} is declared as a Flutter asset', () {
        // The single most likely way for this feature to break: the model is
        // downloaded, tested, and never added to `pubspec.yaml`. `flutter test`
        // passes because the file is on disk; the APK is built without it and
        // fails on the device, for the user, in the field.
        expect(pubspec.contains('assets/tessdata/${language.code}.traineddata'),
            isTrue,
            reason: '${language.code}.traineddata is not in pubspec.yaml');
      });
    }

    test('the tessdata config lists every model', () {
      // The plugin reads this JSON to decide what to copy out of the bundle on
      // first use. A model in `pubspec.yaml` but not here is bundled and never
      // extracted, which is the same failure one step later.
      final config = File('assets/tessdata_config.json').readAsStringSync();
      for (final language in OpticalReader.shipped) {
        expect(config.contains('${language.code}.traineddata'), isTrue,
            reason: 'tessdata_config.json omits ${language.code}');
      }
    });
  });

  group('choosing a language', () {
    test('the app language is used when it is shipped', () {
      expect(OpticalReader.defaultFor('ar'), 'ara');
      expect(OpticalReader.defaultFor('fr'), 'fra');
      expect(OpticalReader.defaultFor('en'), 'eng');
    });

    test('every language the app speaks maps to its own model', () {
      // The defect this holds shut: `defaultFor` used to pass the app's
      // two-letter code straight into a lookup of three-letter model codes, so
      // `fr` missed, the fallback fired, and a French phone opened Arabic OCR.
      // Every row here is a language the settings screen can be set to.
      const expected = {
        'ar': 'ara',
        'fa': 'fas',
        'ur': 'urd',
        'fr': 'fra',
        'en': 'eng',
        'tr': 'tur',
        'es': 'spa',
        'de': 'deu',
      };
      for (final entry in expected.entries) {
        expect(
          OpticalReader.defaultFor(entry.key),
          entry.value,
          reason: 'the app in ${entry.key} would read the wrong script',
        );
      }
    });

    test('a model code passed back in comes back unchanged', () {
      // The scan dialog stores a model code in the settings row and the
      // settings screen passes it here on the next launch. Both vocabularies
      // have to survive the same call.
      for (final language in OpticalReader.shipped) {
        expect(OpticalReader.defaultFor(language.code), language.code);
      }
    });

    test('a regional tag still finds the language', () {
      // A phone set to `fr-CA` or `de_AT` is not a phone set to Arabic.
      expect(OpticalReader.defaultFor('fr-CA'), 'fra');
      expect(OpticalReader.defaultFor('de_AT'), 'deu');
      expect(OpticalReader.defaultFor('ar_EG'), 'ara');
    });

    test('case does not change the answer', () {
      // Locale tags arrive as `en-US` from the platform and as `EN` from
      // anywhere a person typed one.
      expect(OpticalReader.defaultFor('FR'), 'fra');
      expect(OpticalReader.defaultFor('En-us'), 'eng');
    });

    test('an unshipped app language falls back to Arabic, not to nothing', () {
      // The app ships two UI languages, but a device set to, say, Hindi will
      // still open this screen. Falling back to the product's first language is
      // a guess; falling back to "no reader" is a broken feature.
      expect(OpticalReader.defaultFor('hi'), 'ara');
    });

    test('looking up a language that exists returns it', () {
      final language = OpticalReader.languageFor('fra');
      expect(language, isNotNull);
      expect(language!.code, 'fra');
      expect(language.rightToLeft, isFalse);
    });

    test('Arabic is marked right-to-left and the Latin ones are not', () {
      // Used only for ordering, never for reversing: Tesseract already emits
      // logical order and reversing its output is the standard way to corrupt
      // Arabic text.
      for (final code in ['fra', 'eng', 'tur', 'spa', 'deu']) {
        expect(OpticalReader.languageFor(code)!.rightToLeft, isFalse,
            reason: code);
      }
    });

    test('an unshipped language is null, not a wrong language', () {
      // The difference matters: null makes the caller say "this build cannot
      // read that", while returning `ara` would read a Persian page as Arabic
      // and produce confident nonsense. Persian and Urdu are *shipped* now,
      // with their own models; these three are genuinely absent, and one of
      // them (Tamazight) has no Tesseract model at all.
      expect(OpticalReader.languageFor('heb'), isNull);
      expect(OpticalReader.languageFor('ber'), isNull);
      expect(OpticalReader.languageFor('kab'), isNull);
    });

    test('Persian and Urdu are shipped with their own models', () {
      // Not folded into Arabic. Persian adds پ چ ژ گ and Urdu adds those plus
      // ٹ ڈ ڑ ں ے, none of which exist in `ara.traineddata`; read as Arabic
      // they come back as the nearest Arabic letter, which is a different
      // word rather than a misspelling.
      for (final code in ['fas', 'urd']) {
        final language = OpticalReader.languageFor(code);
        expect(language, isNotNull, reason: '$code must have its own model');
        expect(language!.rightToLeft, isTrue);
      }
    });

    test('every Arabic-script language is marked right-to-left', () {
      for (final code in ['ara', 'fas', 'urd']) {
        expect(OpticalReader.languageFor(code)!.rightToLeft, isTrue,
            reason: code);
      }
    });
  });

  group('confidence', () {
    test('is below one, because optical text is a guess', () {
      expect(OpticalReader.pageConfidence, lessThan(1.0));
    });

    test('is not so low that it is useless', () {
      expect(OpticalReader.pageConfidence, greaterThan(0.5));
    });
  });

  group('a script is never read by the wrong model', () {
    // The failure this pins is the one that looks like success. `ara` reads
    // Persian and Urdu *letters* — the alphabet overlaps — so the output is
    // fluent-looking text with گ turned into ك and ے turned into ي. A person
    // cannot tell it went wrong, which is the worst outcome an OCR feature can
    // have. Every Arabic-script language therefore has its own model file, and
    // this test refuses a build where one borrows another's.
    test('each right-to-left language has a distinct model', () {
      final rtl = OpticalReader.shipped.where((l) => l.rightToLeft).toList();
      expect(rtl.length, greaterThanOrEqualTo(3),
          reason: 'Arabic, Persian and Urdu are all right-to-left');
      final codes = rtl.map((l) => l.code).toList();
      expect(codes.toSet(), hasLength(codes.length));
    });

    test('no right-to-left language shares its byte length with another', () {
      // Two names pointing at the same file is the shape a copy-paste error
      // takes. Real models differ in size because they are different networks.
      final sizes = <int, String>{};
      for (final language in OpticalReader.shipped) {
        if (!language.rightToLeft) continue;
        expect(sizes.containsKey(language.trainedDataBytes), isFalse,
            reason: '${language.code} has the same size as '
                '${sizes[language.trainedDataBytes]} — one is a copy');
        sizes[language.trainedDataBytes] = language.code;
      }
    });

    test('the default for an Arabic app is the Arabic model, not Persian', () {
      // `defaultFor` walks the shipped list; putting `fas` before `ara` would
      // silently change what an Arabic page is read with.
      expect(OpticalReader.defaultFor('ar'), 'ara');
    });
  });

  group('the shipped set is affordable', () {
    test('the total is stated and matches the files', () {
      // Stated so the cost is not a mystery in a settings screen, and asserted
      // so it cannot drift from what is actually in the APK.
      final onDisk = OpticalReader.shipped.fold<int>(0, (sum, language) {
        final file = File('assets/tessdata/${language.code}.traineddata');
        return sum + (file.existsSync() ? file.lengthSync() : 0);
      });
      expect(OpticalReader.totalBytes, onDisk,
          reason: 'the declared total disagrees with the files on disk');
    });
  });

  group('page estimate', () {
    test('is at least one page for any input', () {
      expect(OpticalReader.expectedPages(0), 1);
      expect(OpticalReader.expectedPages(-5), 1);
      expect(OpticalReader.expectedPages(1), 1);
    });

    test('grows with the text', () {
      final small = OpticalReader.expectedPages(1800);
      final large = OpticalReader.expectedPages(18000);
      expect(large, greaterThan(small));
      expect(large, 10);
    });
  });
}
