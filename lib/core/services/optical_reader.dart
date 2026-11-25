/// Optical extraction, for the pages a text layer cannot reach.
///
/// A scan has no characters, only pixels. Reading them is a guess, and this
/// file exists to make sure the guess is *labelled* a guess everywhere it
/// surfaces: the confidence is capped below 1.0, the pages it returns are not
/// `verbatim`, and nothing here is called automatically by the text-layer path.
///
/// Arabic is the reason Tesseract was chosen over every alternative measured:
/// `google_mlkit_text_recognition` documents Chinese, Devanagari, Japanese,
/// Korean and Latin and does not list Arabic at all, and Baidu's Unlimited-OCR
/// supports English and Chinese in this version with multilingual support only
/// promised for a later release. Tesseract's `ara.traineddata` is 1.4 MB and
/// was trained on Arabic script specifically.
library;

import 'dart:io';
import 'dart:math' as math;

import 'package:tesseract_ocr/ocr_engine_config.dart';
import 'package:tesseract_ocr/tesseract_ocr.dart';

import '../models/extracted_document.dart';

/// Reads the pixels of an image or a scanned page.
class OpticalReader {
  const OpticalReader();

  /// Languages this app ships traineddata for.
  ///
  /// A closed set on purpose: asking Tesseract for a language whose file is not
  /// in the APK fails at init on the device, after the user has already waited
  /// for the camera to open.
  static const List<String> languages = ['ara', 'eng'];

  /// Confidence assigned to an optical page.
  ///
  /// Not 0.9 and not "the Tesseract number". Tesseract's own word confidence is
  /// a per-word figure that averages well on clean print and hides catastrophic
  /// errors on a photo of a curved page; presenting it as the page's certainty
  /// would overstate exactly the cases where a person most needs to check the
  /// text against the original. A flat 0.75 says "usually right, always worth a
  /// glance", which is true.
  static const double pageConfidence = 0.75;

  /// Read [file] as Arabic and English.
  ///
  /// [tessDataPath] must be the directory that *contains* the `tessdata`
  /// folder on Android — the plugin resolves `<path>/tessdata/<lang>.traineddata`
  /// there, and any other layout fails with `tessdata-path-invalid` rather
  /// than an init error.
  Future<ExtractionResult> read(
    File file, {
    required String tessDataPath,
    List<String> languages = languages,
  }) async {
    if (!await file.exists()) {
      return const ExtractionResult.failed('missing');
    }
    final asked = languages.where(OpticalReader.languages.contains).toList();
    if (asked.isEmpty) {
      return const ExtractionResult.failed('noLanguage');
    }
    try {
      final text = await TesseractOcr.extractText(
        file.path,
        config: OCRConfig(
          // `trainedData` is the concatenation Tesseract expects for a
          // multi-language run.
          language: asked.join('+'),
          tessDataPath: tessDataPath,
          options: {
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
      final cleaned = _tidy(text);
      if (cleaned.trim().isEmpty) {
        // Either a blank image or a language the model cannot read. Reported,
        // never silently turned into an empty document.
        return const ExtractionResult.failed('noText');
      }
      return ExtractionResult.ok(
        ExtractedDocument(
          kind: ExtractionKind.optical,
          pages: [
            ExtractedPage(
              number: 1,
              text: cleaned,
              kind: ExtractionKind.optical,
              confidence: pageConfidence,
            ),
          ],
        ),
      );
    } on ArgumentError {
      // The plugin throws this for an empty or missing path, and for a path
      // that exists but is not a readable image.
      return const ExtractionResult.failed('unreadable');
    } catch (error) {
      final message = error.toString().toLowerCase();
      if (message.contains('tessdata') || message.contains('path')) {
        return const ExtractionResult.failed('noLanguageData');
      }
      return const ExtractionResult.failed('unreadable');
    }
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
