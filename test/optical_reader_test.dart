import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/core/models/extracted_document.dart';
import 'package:rafiq/core/services/optical_reader.dart';

/// The optical path cannot be exercised in a unit test — it needs the native
/// Tesseract engine — so what is tested here is everything around the call:
/// the labels that make its output safe to show, the language set that the APK
/// can actually satisfy, and the reachability of the wiring.
///
/// The call itself is covered by integration_test on a real device. A test that
/// mocked the engine would prove only that the mock was called.
void main() {
  group('the labels', () {
    test('an optical page is never verbatim and never certain', () {
      // The whole safety story of this feature in one assertion: a guess must
      // be marked as a guess, everywhere it surfaces.
      expect(OpticalReader.pageConfidence, lessThan(1.0),
          reason: 'no OCR result is certain, and claiming so would make the '
              'app look more trustworthy than it is on exactly the inputs '
              'where it is least reliable');
      expect(OpticalReader.pageConfidence, greaterThan(0.5),
          reason: 'a clean scan is usually right; a low number would teach '
              'people to ignore the warning');
    });

    test('an optical document reports the optical kind', () {
      final page = const ExtractedPage(
        number: 1,
        text: 'text',
        kind: ExtractionKind.optical,
        confidence: OpticalReader.pageConfidence,
      );
      expect(page.isVerbatim, isFalse);
      expect(
        const ExtractedDocument(pages: [], kind: ExtractionKind.optical).kind,
        ExtractionKind.optical,
      );
    });
  });

  group('the language set', () {
    test('is exactly what the APK ships', () {
      // A language in this list without a traineddata file in assets fails at
      // init on the device. The two lists have to agree, so both are read.
      final config =
          File('assets/tessdata_config.json').readAsStringSync();
      for (final language in OpticalReader.languages) {
        expect(config, contains('$language.traineddata'),
            reason: '$language is offered but has no traineddata, so choosing '
                'it would fail after the camera has already opened');
      }
    });

    test('does not offer a language the model cannot read', () {
      // The specific mistake this prevents: adding a language because a
      // package "supports OCR" without checking that its model was trained on
      // that script.
      expect(OpticalReader.languages, isNot(contains('ara_legacy')));
      expect(OpticalReader.languages, contains('ara'),
          reason: 'Arabic is the whole reason this feature exists');
    });

    test('the traineddata files are actually present and non-trivial', () {
      for (final language in OpticalReader.languages) {
        final file = File('assets/tessdata/$language.traineddata');
        expect(file.existsSync(), isTrue,
            reason: '$language.traineddata is missing from assets');
        // A failed download leaves a small HTML error page behind, which the
        // engine rejects at init with a message that names neither the file
        // nor the download.
        expect(file.lengthSync(), greaterThan(200 * 1024),
            reason: '$language.traineddata is too small to be a model');
      }
    });
  });

  group('the page estimate', () {
    test('is at least one page for any input', () {
      expect(OpticalReader.expectedPages(0), 1);
      expect(OpticalReader.expectedPages(1), 1);
    });

    test('grows with the text', () {
      expect(OpticalReader.expectedPages(1800), 1);
      expect(OpticalReader.expectedPages(1801), 2);
      expect(OpticalReader.expectedPages(18000), 10);
    });
  });

  group('failure is named, not swallowed', () {
    test('a missing file is reported before the engine is asked', () async {
      final result = await const OpticalReader().read(
        File('C:/does/not/exist.jpg'),
        tessDataPath: 'x',
      );
      expect(result.ok, isFalse);
      expect(result.problem, 'missing');
    });

    test('an empty language list is refused, not silently defaulted', () async {
      // Silently falling back to English would return English guesses for an
      // Arabic page, which is worse than an error because it looks like data.
      final dir = await Directory.systemTemp.createTemp('rafiq_ocr_');
      final file = File('${dir.path}/a.png')..writeAsBytesSync([1, 2, 3]);
      final result = await const OpticalReader().read(
        file,
        tessDataPath: dir.path,
        languages: const [],
      );
      expect(result.problem, 'noLanguage');
      await dir.delete(recursive: true);
    });
  });

  group('reachability', () {
    test('the text-layer path never invokes optical extraction', () {
      // The expensive path must be entered by the caller's decision, never by
      // the reader falling through to it. This is the difference between "we
      // can OCR" and "we OCR every file".
      final source =
          File('lib/core/services/document_extractor.dart').readAsStringSync();
      expect(source, isNot(contains('OpticalReader')),
          reason: 'the extractor must report `scanned` and stop; running OCR '
              'inside it would make every scanned file cost seconds without '
              'the person asking');
      expect(source, contains("'scanned'"),
          reason: 'the scan case has to be reported, or the caller cannot '
              'offer the optical path at all');
    });

    test('the optical reader is reachable from the app', () {
      // A service nothing imports is dead code, and dead code that looks
      // finished is how a plan reports progress it does not have.
      final results = Directory('lib')
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'))
          .where((f) => f.readAsStringSync().contains('optical_reader.dart'))
          .toList();
      expect(results, isNotEmpty,
          reason: 'nothing imports optical_reader.dart, so no screen can '
              'offer the scan path');
    });
  });
}
