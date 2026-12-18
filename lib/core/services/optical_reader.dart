/// Optical extraction, for the pages a text layer cannot reach.
///
/// A scan has no characters, only pixels. Reading them is a guess, and this
/// file exists to make sure the guess is *labelled* a guess everywhere it
/// surfaces: the confidence is capped below 1.0, the pages it returns are not
/// `verbatim`, and nothing here is called automatically by the text-layer path.
///
/// ## Why Tesseract
///
/// Measured against every alternative before choosing:
/// `google_mlkit_text_recognition` documents Chinese, Devanagari, Japanese,
/// Korean and Latin and does not list Arabic at all; Baidu's Unlimited-OCR
/// supports English and Chinese in this version with multilingual support only
/// promised for a later release. Tesseract ships a real Arabic model, and its
/// `tessdata_best` variant is the LSTM network with no pruning — two to eight
/// times the size of `tessdata_fast` and visibly better on photographed pages,
/// which is the material this app actually reads.
///
/// ## Why one language per run, never `ara+eng`
///
/// Tesseract accepts a `+` combination and will run both models. On a page that
/// is entirely Arabic the English model contributes nothing but doubt: at every
/// word the engine picks between two alphabets, and the Arabic output picks up
/// Latin fragments that are not on the page. The caller states the language
/// once; all six models ship in the APK so the choice is instant and offline.
library;

import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:tesseract_ocr/ocr_engine_config.dart';
import 'package:tesseract_ocr/tesseract_ocr.dart';

import '../models/extracted_document.dart';
import 'ocr_language_detector.dart';
import 'ocr_text.dart';

/// One language this app can read.
///
/// A record rather than a bare string because the screen has to *offer* the
/// languages by name, and a code alone is not something a person chooses
/// between.
class OcrLanguage {
  const OcrLanguage({
    required this.code,
    required this.trainedDataBytes,
    required this.rightToLeft,
  });

  /// The Tesseract code, and the file name without `.traineddata`.
  final String code;

  /// The size of the shipped model, stated so the cost of a language is not a
  /// mystery. Asserted by test against the file on disk, so it cannot drift.
  final int trainedDataBytes;

  /// True for Arabic script. Used to order the result, not to reverse it:
  /// Tesseract already emits logical order, and reversing its output is a
  /// classic way to corrupt Arabic text.
  final bool rightToLeft;
}

/// Reads the pixels of an image or a scanned page.
class OpticalReader {
  const OpticalReader();

  /// The languages this app ships, in the order a person is likely to need
  /// them.
  ///
  /// A closed set on purpose: asking Tesseract for a language whose file is not
  /// in the APK fails at init on the device, after the user has already waited
  /// for the camera to open. [languages] below is derived from this list so the
  /// two cannot disagree.
  static const List<OcrLanguage> shipped = [
    OcrLanguage(
      code: 'ara',
      trainedDataBytes: 12603724,
      rightToLeft: true,
    ),
    // Persian and Urdu are separate models, not "Arabic will do".
    //
    // This is the point worth being exact about. `ara.traineddata` contains the
    // Arabic letter set: 28 letters plus the hamza forms. Persian adds four
    // letters that Arabic does not have — پ چ ژ گ — and Urdu adds those plus
    // ٹ ڈ ڑ ں ے and the aspirated digraphs. A page in Persian read by the
    // Arabic model does not degrade gracefully: those letters come back as the
    // nearest Arabic letter, so گ becomes ك or ل and the word is not misspelled,
    // it is a different word. That is worse than refusing, because it looks
    // like it worked.
    OcrLanguage(
      code: 'fas',
      trainedDataBytes: 3325955,
      rightToLeft: true,
    ),
    OcrLanguage(
      code: 'urd',
      trainedDataBytes: 7994323,
      rightToLeft: true,
    ),
    OcrLanguage(
      code: 'fra',
      trainedDataBytes: 3972885,
      rightToLeft: false,
    ),
    OcrLanguage(
      code: 'eng',
      trainedDataBytes: 15400601,
      rightToLeft: false,
    ),
    OcrLanguage(
      code: 'tur',
      trainedDataBytes: 7456265,
      rightToLeft: false,
    ),
    OcrLanguage(
      code: 'spa',
      trainedDataBytes: 13570187,
      rightToLeft: false,
    ),
    OcrLanguage(
      code: 'deu',
      trainedDataBytes: 8628461,
      rightToLeft: false,
    ),
  ];

  /// The codes, derived rather than written twice.
  static List<String> get languages =>
      shipped.map((language) => language.code).toList();

  /// The language for [code], or null when this build does not ship it.
  static OcrLanguage? languageFor(String code) {
    for (final language in shipped) {
      if (language.code == code) return language;
    }
    return null;
  }

  /// ISO 639-1 codes the app speaks, mapped to the Tesseract model that reads
  /// them.
  ///
  /// This table is not decoration. `defaultFor('fr')` used to call
  /// `languageFor('fr')`, which looks for a model whose code is exactly `fr` —
  /// and there is none, because Tesseract names French `fra`. The lookup missed,
  /// the fallback fired, and a French phone opened Arabic OCR by default: the
  /// exact defect this feature exists to avoid, one layer up from the model
  /// choice. The app's language codes are two letters, the models' are three,
  /// so the two vocabularies have to be joined explicitly rather than hoped to
  /// match.
  static const Map<String, String> _appCodeToModel = {
    'ar': 'ara',
    'fa': 'fas',
    'ur': 'urd',
    'fr': 'fra',
    'en': 'eng',
    'tr': 'tur',
    'es': 'spa',
    'de': 'deu',
  };

  /// The default when nothing better is known: the app's own language.
  ///
  /// Not "the first in the list": a French page read as Arabic is worse than a
  /// French page read as French, and a person who is in the app in Arabic is
  /// most likely reading Arabic. The screen lets them change it.
  ///
  /// Accepts either vocabulary — a two-letter app code or a three-letter model
  /// code — because the settings screen and the scan dialog each hold one and
  /// neither should have to know which the other uses. A device set to a
  /// language this app does not ship still gets Arabic rather than nothing:
  /// falling back to the product's first language is a guess, falling back to
  /// "no reader" is a broken feature.
  static String defaultFor(String appLanguageCode) {
    final code = appLanguageCode.toLowerCase();
    // A model code is returned as itself: `fra` in, `fra` out.
    final direct = languageFor(code);
    if (direct != null) return direct.code;
    final mapped = _appCodeToModel[code];
    if (mapped != null && languageFor(mapped) != null) return mapped;
    // A regional tag like `fr_CA` or `pt-BR` is still that language.
    final base = code.split(RegExp(r'[-_]')).first;
    if (base != code) return defaultFor(base);
    return 'ara';
  }

  /// Total bytes of every shipped model, for the settings screen to state.
  static int get totalBytes =>
      shipped.fold(0, (sum, language) => sum + language.trainedDataBytes);

  /// Confidence assigned to an optical page.
  ///
  /// Not 0.9 and not "the Tesseract number". Tesseract's own word confidence is
  /// a per-word figure that averages well on clean print and hides catastrophic
  /// errors on a photo of a curved page; presenting it as the page's certainty
  /// would overstate exactly the cases where a person most needs to check the
  /// text against the original. A flat 0.75 says "usually right, always worth a
  /// glance", which is true.
  static const double pageConfidence = 0.75;

  /// The native PDF page renderer. On Android [PdfRenderer] draws the pages,
  /// so a scan with no text layer can still be read without bundling another
  /// rendering library.
  static const MethodChannel _pdfChannel = MethodChannel('rafiq/pdf');

  /// Most pages of a scanned PDF that one read will try. OCR takes seconds a
  /// page; a long book is cut off and the person is told how many pages were
  /// left rather than waiting minutes with no progress.
  static const int defaultPdfPages = 20;

  /// Read [file] in [language], one language only.
  ///
  /// [tessDataPath] must be the directory that *contains* the `tessdata`
  /// folder on Android — the plugin resolves
  /// `<path>/tessdata/<lang>.traineddata` there, and any other layout fails
  /// with `tessdata-path-invalid` rather than an init error.
  Future<ExtractionResult> read(
    File file, {
    required String tessDataPath,
    String? language,
  }) async {
    if (!await file.exists()) {
      return const ExtractionResult.failed('missing');
    }

    final code = language ?? 'ara';
    final chosen = languageFor(code);
    if (chosen == null) {
      // Named rather than silently defaulted: a French document read as Arabic
      // produces plausible-looking garbage, and a person would not know why.
      return const ExtractionResult.failed('noLanguage');
    }

    try {
      final read = await _readPage(file, chosen, tessDataPath, 1);
      if (read == null) {
        // Either a blank image or a language the model cannot read. Reported,
        // never silently turned into an empty document.
        return const ExtractionResult.failed('noText');
      }
      // The eight models are already in the APK, and the one that was used may
      // be the wrong one: a Persian page read as Arabic comes back as different
      // words rather than as garbage, so nobody notices. The detector reads the
      // letters that survived and names the script when it can prove it.
      final disagree =
          const OcrLanguageDetector().suggestsReread(read.guess, chosen.code);
      return ExtractionResult.ok(
        ExtractedDocument(
          kind: ExtractionKind.optical,
          pages: [read.page],
          // The suggestion is carried on the document, not acted on silently.
          // Reading the page again with another model is the person's call: it
          // costs seconds, and the wrong guess would replace a reading they
          // already have.
          languageHint: disagree ? read.guess : null,
        ),
      );
    } on ArgumentError {
      // The plugin throws this for an empty or missing path, and for a path
      // that exists but is not a readable image.
      return const ExtractionResult.failed('unreadable');
    } catch (error) {
      return ExtractionResult.failed(_problemFor(error));
    }
  }

  /// Reads a PDF that has no text layer, by rasterising its pages and reading
  /// each picture with the same Tesseract model as a photograph.
  ///
  /// Pages past [maxPages] are not read; [ExtractionResult.skippedPages] says
  /// how many were left so the screen can state it instead of returning a
  /// shorter document silently. Temporary page images are deleted as soon as
  /// they have been read.
  Future<ExtractionResult> readPdf(
    File file, {
    required String tessDataPath,
    String? language,
    int maxPages = defaultPdfPages,
  }) async {
    if (!await file.exists()) {
      return const ExtractionResult.failed('missing');
    }
    final code = language ?? 'ara';
    final chosen = languageFor(code);
    if (chosen == null) {
      return const ExtractionResult.failed('noLanguage');
    }

    Map<Object?, Object?>? raster;
    try {
      raster = await _pdfChannel.invokeMapMethod<Object?, Object?>(
        'rasterPages',
        {'path': file.path, 'maxPages': maxPages < 1 ? 1 : maxPages},
      );
    } on PlatformException catch (error) {
      return ExtractionResult.failed(
        error.code == 'PASSWORD' ? 'password' : 'unreadable',
      );
    } catch (_) {
      return const ExtractionResult.failed('unreadable');
    }

    final paths = (raster?['pages'] as List?)
            ?.whereType<String>()
            .toList(growable: false) ??
        const <String>[];
    final total =
        raster?['total'] is int ? raster!['total'] as int : paths.length;
    if (paths.isEmpty) {
      return const ExtractionResult.failed('noText');
    }

    final pages = <ExtractedPage>[];
    OcrLanguageGuess? hint;
    String? firstProblem;
    for (var i = 0; i < paths.length; i++) {
      final temp = File(paths[i]);
      try {
        final read = await _readPage(temp, chosen, tessDataPath, i + 1);
        if (read == null) continue;
        pages.add(read.page);
        if (hint == null &&
            const OcrLanguageDetector()
                .suggestsReread(read.guess, chosen.code)) {
          hint = read.guess;
        }
      } on ArgumentError {
        firstProblem ??= 'unreadable';
      } catch (error) {
        firstProblem ??= _problemFor(error);
      } finally {
        try {
          if (await temp.exists()) await temp.delete();
        } catch (_) {}
      }
    }
    if (pages.isEmpty) {
      return ExtractionResult.failed(firstProblem ?? 'noText');
    }
    return ExtractionResult.ok(
      ExtractedDocument(
        kind: ExtractionKind.optical,
        pages: pages,
        languageHint: hint,
      ),
      skippedPages: total > paths.length ? total - paths.length : 0,
    );
  }

  /// One page through Tesseract, or null when it held no letters.
  ///
  /// Throws what the plugin throws; callers map that to a named problem so an
  /// unreadable page and a bad language never look alike.
  Future<({ExtractedPage page, OcrLanguageGuess? guess})?> _readPage(
    File file,
    OcrLanguage chosen,
    String tessDataPath,
    int number,
  ) async {
    final text = await TesseractOcr.extractText(
      file.path,
      config: OCRConfig(
        language: chosen.code,
        tessDataPath: tessDataPath,
        options: const {
          'preserve_interword_spaces': '1',
          // One column of running text: the default page-segmentation mode
          // reads a page of a book as a set of scattered blocks and loses the
          // reading order, which for Arabic means the lines come back
          // reversed relative to each other.
          'tessedit_pageseg_mode': '6',
          // The LSTM engine only. The legacy engine has no Arabic model in
          // this traineddata at all.
          'tessedit_ocr_engine_mode': '1',
        },
      ),
    );
    final cleaned = _tidy(OcrText.readable(text));
    if (cleaned.trim().isEmpty) return null;
    final guess = const OcrLanguageDetector().guess(cleaned);
    OcrLanguageStats.record(guess: guess, chosen: chosen.code);
    return (
      page: ExtractedPage(
        number: number,
        text: cleaned,
        kind: ExtractionKind.optical,
        // A reading that needed shaped-letter repair is slightly less exact
        // than one that came back as base letters, and the footer says so
        // rather than reporting one number for both.
        confidence: OcrText.adjustConfidence(pageConfidence, text),
      ),
      guess: guess,
    );
  }

  static String _problemFor(Object error) {
    final message = error.toString().toLowerCase();
    if (message.contains('tessdata') || message.contains('path')) {
      return 'noLanguageData';
    }
    return 'unreadable';
  }

  /// Removes what optical extraction adds and no document says.
  ///
  /// Hidden on purpose from callers: this is cleanup of the reader's own
  /// artefacts, not editing of the text. It never reorders words, never
  /// corrects spelling, and never touches a character that could be real —
  /// only whitespace, and only where Tesseract's layout mode put it.
  static String _tidy(String raw) {
    final lines = raw
        .replaceAll('\r\n', '\n')
        .split('\n')
        // A page number alone on a line is layout, not content, and it would
        // otherwise appear as a stray number in the middle of a sentence.
        .where((line) => !RegExp(r'^\s*\d{1,4}\s*$').hasMatch(line))
        .map((line) => line.trimRight())
        .toList();

    // Collapse the runs of blank lines a two-column layout leaves behind.
    final out = <String>[];
    var blanks = 0;
    for (final line in lines) {
      if (line.trim().isEmpty) {
        blanks++;
        if (blanks > 1) continue;
      } else {
        blanks = 0;
      }
      out.add(line);
    }
    return out.join('\n').trim();
  }

  /// How many pages of results this many characters would fill, at a rough
  /// 1800 characters a page.
  ///
  /// Used to warn before running OCR on a long document: the operation blocks
  /// the isolate for seconds per page, and a person is entitled to know that
  /// before it starts rather than after.
  static int expectedPages(int characters) =>
      math.max(1, (characters / 1800).ceil());
}
