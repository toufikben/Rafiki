/// A page of text, and where it came from.
///
/// The three fields that make this safe to show a person are not optional and
/// have no defaults: `verbatim` says whether the text is exactly what the file
/// said or a model's reading of it, `confidence` says how sure the extraction
/// is, and `sourcePage` says which page it came from. A summariser that drops
/// any of them produces text nobody can check, which is the failure mode the
/// plan's quality rules exist to prevent.
library;

import '../services/ocr_language_detector.dart';

/// How a page's text was obtained.
enum ExtractionKind {
  /// The file carried the characters itself. A PDF with a text layer, a text
  /// file, a Word document. Nothing was guessed.
  embeddedText,

  /// A model read pixels. Correct on clean print, wrong in ways that are hard
  /// to predict on handwriting, low contrast, or a photograph at an angle.
  optical,

  /// A sidecar transcription shipped with the file. Authoritative but rare.
  suppliedSidecar,
}

/// One extracted page.
class ExtractedPage {
  const ExtractedPage({
    required this.number,
    required this.text,
    required this.kind,
    required this.confidence,
  });

  /// 1-based, because that is the number printed on the page.
  final int number;

  /// The text as obtained. Never rewritten, never summarised in place: a
  /// caller that wants a summary asks for one separately and keeps this.
  final String text;

  final ExtractionKind kind;

  /// 0..1. Exactly 1.0 for [ExtractionKind.embeddedText]: characters that were
  /// in the file are not a guess. Optical extraction never claims 1.0, because
  /// no OCR result is certain.
  final double confidence;

  /// True when the text can be quoted as what the document says.
  bool get isVerbatim => kind != ExtractionKind.optical;

  /// True when this page is worth showing at all. A page with no characters is
  /// not a failed extraction — it is a blank page, an image-only page, or a
  /// chapter break, and pretending otherwise wastes a model call.
  bool get hasText => text.trim().isNotEmpty;

  /// The first [count] characters, for a list row. Cuts on a word boundary
  /// where one is close, so a preview does not end mid-word, and collapses
  /// runs of whitespace because a PDF's line breaks are layout, not prose.
  String preview([int count = 120]) {
    final flat = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (flat.length <= count) return flat;
    final cut = flat.substring(0, count);
    final space = cut.lastIndexOf(' ');
    return '${space > count * 0.6 ? cut.substring(0, space) : cut}…';
  }
}

/// What the caller gets back, including the reason when there is no text.
///
/// Lives with the extracted document rather than with either reader, because
/// both the text-layer path and the optical path produce this shape and a
/// caller should not have to know which one ran.
class ExtractionResult {
  const ExtractionResult._({
    this.document,
    this.problem,
    this.skippedPages = 0,
  });

  const ExtractionResult.ok(ExtractedDocument document, {int skippedPages = 0})
      : this._(document: document, skippedPages: skippedPages);

  const ExtractionResult.failed(String problem) : this._(problem: problem);

  final ExtractedDocument? document;

  /// Why there is no document. A person needs to know whether the file is
  /// password-protected, a photograph, or simply empty — those are three
  /// different actions, and a silent empty result gives none of them.
  final String? problem;

  /// Pages past the reading limit that were not read. Non-zero only for a
  /// scanned PDF longer than one read covers; the caller states it so a
  /// partial reading is never presented as the whole file.
  final int skippedPages;

  bool get ok => document != null;
}

/// A whole document after extraction.
class ExtractedDocument {
  const ExtractedDocument({
    required this.pages,
    required this.kind,
    this.languageHint,
  });

  final List<ExtractedPage> pages;
  final ExtractionKind kind;

  /// A script the reading looks like it was written in, when that is not the one
  /// that produced it.
  ///
  /// Null in the ordinary case. Non-null means the letters on the page belong to
  /// a different model than the one used, which happens when a Persian or Urdu
  /// page is read with the Arabic model: the result is not garbage, it is
  /// different words, so nothing would otherwise tell the person to try again.
  /// Carried rather than acted on, because re-reading costs seconds and the
  /// suggestion is a guess.
  final OcrLanguageGuess? languageHint;

  /// Pages that carry characters. What a reader actually scrolls through.
  List<ExtractedPage> get readable =>
      pages.where((page) => page.hasText).toList(growable: false);

  /// The whole text, page by page, with a page marker between them.
  ///
  /// The marker is what lets a later answer cite a page: without it an answer
  /// drawn from the middle of a long text cannot say where it came from, and
  /// an uncitable answer about a document is worse than no answer.
  String get text => readable
      .map((page) => '--- page ${page.number} ---\n${page.text.trim()}')
      .join('\n\n');

  /// Mean confidence over the pages that have text, or 1.0 for an empty
  /// document.
  ///
  /// Not the mean over all pages: a 200-page scan with three blank pages
  /// should not be reported as less certain than the same scan without them.
  double get confidence {
    final read = readable;
    if (read.isEmpty) return 1;
    final total = read.fold<double>(0, (sum, page) => sum + page.confidence);
    return total / read.length;
  }

  /// Pages whose header is a section break, for the contents list.
  ///
  /// A line is treated as a heading when it is short, has no sentence-ending
  /// punctuation, and is not followed by a blank line — the shape of a
  /// chapter title rather than a paragraph. Deliberately crude: a real
  /// heading detector needs typography the text layer has already thrown away,
  /// and a wrong guess here only produces a bad contents list, never a wrong
  /// quote.
  List<ExtractedPage> get sections => pages
      .where((page) => page.hasText && _looksLikeHeading(page.text))
      .toList(growable: false);

  static bool _looksLikeHeading(String text) {
    final firstLine = text.trimLeft().split('\n').first.trim();
    if (firstLine.isEmpty || firstLine.length > 60) return false;
    if (firstLine.endsWith('.') ||
        firstLine.endsWith('،') ||
        firstLine.endsWith(':')) {
      return false;
    }
    // A chapter number or a numeral is a strong signal on its own.
    if (RegExp(r'^\d{1,3}[.)]?\s').hasMatch(firstLine)) return true;
    // Otherwise the first line has to be short relative to the page, which is
    // what separates a title from the opening sentence of a body paragraph.
    return firstLine.length < text.trim().length * 0.25;
  }
}
