/// Turning a file into text, honestly.
///
/// The order is deliberate and matters more than anything else here:
///
/// 1. **A text layer, if the file has one.** A PDF that was made from a word
///    processor carries its characters; reading them is exact and costs
///    nothing. Most PDFs people have are this kind.
/// 2. **Optical extraction, only when the layer is empty.** A scan is a
///    photograph of a page. The result is a best guess and is labelled as one.
///
/// Doing it the other way round — OCR everything — would degrade every file
/// that did not need it, and would make `verbatim` meaningless because nothing
/// would be.
library;

import 'dart:convert';
import 'dart:io';

import 'package:syncfusion_flutter_pdf/pdf.dart';

import '../models/extracted_document.dart';

/// Reads a file into pages.
///
/// Kept free of Flutter widgets so it can be tested against real bytes, and
/// free of any model call so the expensive path is never entered by accident:
/// [extract] reads the text layer, and a scan is reported as having no layer
/// rather than silently invoking OCR.
class DocumentExtractor {
  const DocumentExtractor();

  /// Extract [file], or explain why not.
  ///
  /// [maxBytes] guards against a 2 GB file on a phone with a gigabyte free: a
  /// document bigger than this is refused before it is parsed, because the
  /// parser would read the whole thing into memory and the app would be killed
  /// by the OS rather than showing an error.
  Future<ExtractionResult> extract(
    File file, {
    int maxBytes = 80 * 1024 * 1024,
  }) async {
    if (!await file.exists()) {
      return const ExtractionResult.failed('missing');
    }
    final size = await file.length();
    if (size == 0) {
      return const ExtractionResult.failed('empty');
    }
    if (size > maxBytes) {
      return const ExtractionResult.failed('tooLarge');
    }

    final name = file.path.toLowerCase();
    if (!name.endsWith('.pdf')) {
      // A plain text file needs no parser at all, and reading it as bytes and
      // decoding is more reliable than routing it through a PDF library.
      //
      // The list matches what the folder search is willing to hand over
      // (`FileArchive.readable`): a file the search shows but the extractor
      // refuses would import as "no text" for every hit but PDF and `.txt`,
      // which is most of what people actually search for.
      if (_textExtensions.any(name.endsWith)) {
        return _fromPlainText(file);
      }
      return const ExtractionResult.failed('unsupported');
    }
    return _fromPdf(file);
  }

  /// Text formats read straight from their bytes.
  ///
  /// Markup is included on purpose: an `.html` invoice or an `.xml` export is
  /// characters a person can read, and its tags are noise the reader shows
  /// rather than a reason to refuse the file. No stripping here — the stored
  /// text is what the file said, and anything that trimmed it would have to be
  /// justified page by page.
  static const _textExtensions = <String>[
    '.txt',
    '.md',
    '.csv',
    '.json',
    '.log',
    '.rtf',
    '.html',
    '.htm',
    '.xml',
    '.srt',
    '.vtt',
  ];

  Future<ExtractionResult> _fromPlainText(File file) async {
    try {
      final bytes = await file.readAsBytes();
      // UTF-8, not one character per byte: `String.fromCharCodes` turns every
      // byte above 0x7F into its own Latin-1 character, which mangles Arabic
      // into mojibake and would make the reader's copy look broken.
      // `allowMalformed` rather than a throw: a text file with one bad byte is
      // still worth reading, and refusing it would be pedantic.
      final text = utf8.decode(bytes, allowMalformed: true);
      final page = ExtractedPage(
        number: 1,
        text: text,
        kind: ExtractionKind.embeddedText,
        confidence: 1,
      );
      return ExtractionResult.ok(
        ExtractedDocument(pages: [page], kind: ExtractionKind.embeddedText),
      );
    } catch (_) {
      return const ExtractionResult.failed('unreadable');
    }
  }

  Future<ExtractionResult> _fromPdf(File file) async {
    PdfDocument? pdf;
    try {
      final bytes = await file.readAsBytes();
      pdf = PdfDocument(inputBytes: bytes);
      final extractor = PdfTextExtractor(pdf);

      final pages = <ExtractedPage>[];
      for (var i = 0; i < pdf.pages.count; i++) {
        String text;
        try {
          text = extractor.extractText(startPageIndex: i, endPageIndex: i);
        } catch (_) {
          // One damaged page must not lose the other ninety-nine. It is
          // recorded as blank, and the document's confidence reflects it
          // because a blank page lowers the mean over readable pages only
          // when it still has text — which it does not, so a lost page shows
          // up as a missing page number in the reader rather than as a lie.
          text = '';
        }
        pages.add(
          ExtractedPage(
            number: i + 1,
            text: text,
            // Characters from the file itself, so certainty, not a guess.
            kind: ExtractionKind.embeddedText,
            confidence: text.trim().isEmpty ? 0 : 1,
          ),
        );
      }

      final document = ExtractedDocument(
        pages: pages,
        kind: ExtractionKind.embeddedText,
      );

      if (document.readable.isEmpty) {
        // Every page had zero characters: this is a scan. Saying "no text"
        // here rather than silently running OCR keeps the caller in charge of
        // the expensive path and of labelling its output as a guess.
        return const ExtractionResult.failed('scanned');
      }
      return ExtractionResult.ok(document);
    } on FormatException {
      // The library signals a corrupt stream this way rather than with a
      // named exception; see compressed_stream_reader.dart.
      return const ExtractionResult.failed('damaged');
    } catch (error) {
      // The common cause by far is a password, and the library reports it by
      // message rather than by type, so the text is all there is to go on.
      final message = error.toString().toLowerCase();
      if (message.contains('password') || message.contains('encrypt')) {
        return const ExtractionResult.failed('password');
      }
      return const ExtractionResult.failed('damaged');
    } finally {
      // The document holds a native buffer; not disposing it leaks the whole
      // file on every extraction until the app is killed.
      pdf?.dispose();
    }
  }
}
