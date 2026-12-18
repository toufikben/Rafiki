import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/core/models/extracted_document.dart';
import 'package:rafiq/core/services/document_extractor.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';

/// Extraction is tested against real PDF bytes, not a mock.
///
/// The whole point of the text layer is that it is exact, and a mock would
/// agree with whatever the code did. These tests generate a PDF with a known
/// string, read it back, and check the string survives — and that a page with
/// no text layer is reported as a scan rather than as an empty document.
void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('rafiq_extract_');
  });

  tearDown(() async {
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  /// A PDF whose pages say exactly the strings given.
  Future<File> pdfWith(List<String> pageTexts) async {
    final document = PdfDocument();
    for (final text in pageTexts) {
      final page = document.pages.add();
      page.graphics.drawString(
        text,
        PdfStandardFont(PdfFontFamily.helvetica, 12),
        bounds: const Rect.fromLTWH(20, 20, 500, 60),
      );
    }
    final bytes = await document.save();
    document.dispose();
    final file = File('${dir.path}/made.pdf');
    await file.writeAsBytes(bytes);
    return file;
  }

  /// A PDF whose pages carry no text layer at all: a "scan".
  Future<File> blankPdf() async {
    final document = PdfDocument();
    for (var i = 0; i < 2; i++) {
      document.pages.add();
    }
    final bytes = await document.save();
    document.dispose();
    final file = File('${dir.path}/scan.pdf');
    await file.writeAsBytes(bytes);
    return file;
  }

  group('the text layer', () {
    test('is read back exactly, and marked verbatim', () async {
      final file = await pdfWith(['The quick brown fox jumps.']);
      final result = await const DocumentExtractor().extract(file);

      expect(result.ok, isTrue, reason: result.problem);
      final document = result.document!;
      expect(document.readable, hasLength(1));
      final page = document.readable.single;
      expect(page.text, contains('quick brown fox'));
      expect(page.isVerbatim, isTrue,
          reason: 'characters that were in the file are not a guess');
      expect(page.confidence, 1.0,
          reason: 'an exact read is certain, and saying 0.9 would be a lie '
              'that makes every downstream answer look less trustworthy than '
              'it is');
    });

    test('keeps one page per page, numbered from one', () async {
      final file = await pdfWith(['First page.', 'Second page.', 'Third.']);
      final document =
          (await const DocumentExtractor().extract(file)).document!;

      expect(document.pages, hasLength(3));
      expect(document.pages.map((p) => p.number), [1, 2, 3]);
      expect(document.pages[1].text, contains('Second page'));
    });

    test('cites the page it came from in the joined text', () async {
      final file = await pdfWith(['Alpha.', 'Beta.']);
      final document =
          (await const DocumentExtractor().extract(file)).document!;

      // The marker is what lets a later answer name a page; without it the
      // answer is uncitable.
      expect(document.text, contains('page 1'));
      expect(document.text, contains('page 2'));
      expect(document.text.indexOf('Alpha'),
          lessThan(document.text.indexOf('Beta')));
    });
  });

  group('a scan', () {
    test('is reported as needing optical extraction, not as empty', () async {
      final file = await blankPdf();
      final result = await const DocumentExtractor().extract(file);

      expect(result.ok, isFalse);
      expect(result.problem, 'scanned',
          reason: 'a person who scans a page needs to be told the app can read '
              'it another way; "empty" would send them looking for a bug in '
              'their file');
    });
  });

  group('failure has a reason', () {
    test('a missing file', () async {
      final result =
          await const DocumentExtractor().extract(File('${dir.path}/no.pdf'));
      expect(result.problem, 'missing');
    });

    test('a zero-byte file', () async {
      final file = File('${dir.path}/zero.pdf')..writeAsBytesSync([]);
      final result = await const DocumentExtractor().extract(file);
      expect(result.problem, 'empty');
    });

    test('an oversized file is refused before it is parsed', () async {
      final file = File('${dir.path}/big.pdf');
      await file.writeAsBytes(List.filled(2000, 65));
      final result =
          await const DocumentExtractor().extract(file, maxBytes: 1000);
      expect(result.problem, 'tooLarge');
    });

    test('an unsupported extension', () async {
      final file = File('${dir.path}/photo.jpg')
        ..writeAsBytesSync(List.filled(100, 1));
      final result = await const DocumentExtractor().extract(file);
      expect(result.problem, 'unsupported');
    });

    test('a corrupt PDF', () async {
      final file = File('${dir.path}/bad.pdf')
        ..writeAsBytesSync(List.filled(500, 7));
      final result = await const DocumentExtractor().extract(file);
      expect(result.problem, isNotNull);
      expect(result.ok, isFalse);
    });
  });

  group('plain text', () {
    test('is read without a PDF parser', () async {
      final file = File('${dir.path}/notes.txt')
        ..writeAsStringSync('line one\nline two');
      final result = await const DocumentExtractor().extract(file);

      expect(result.ok, isTrue);
      expect(result.document!.readable.single.text, contains('line two'));
      expect(result.document!.readable.single.isVerbatim, isTrue);
    });

    test('a searched .csv imports instead of arriving empty', () async {
      // The folder search offers csv/json/html and the rest, so the reader has
      // to accept the same set: a hit shown in the list that imports as "no
      // text" is the search promising something the app cannot do.
      final file = File('${dir.path}/water.csv')
        ..writeAsStringSync('month,amount\nMarch,42.50\n');
      final result = await const DocumentExtractor().extract(file);

      expect(result.ok, isTrue, reason: result.problem);
      expect(result.document!.readable.single.text, contains('42.50'));
    });

    test('Arabic survives the decode', () async {
      // Byte-per-character decoding turns this into mojibake, which looks like
      // a corrupt file rather than a bug in the reader.
      const greeting = 'فاتورة الماء لشهر مارس';
      final file = File('${dir.path}/ar.txt')
        ..writeAsBytesSync(utf8.encode(greeting));
      final result = await const DocumentExtractor().extract(file);

      expect(result.ok, isTrue);
      expect(result.document!.readable.single.text, contains('فاتورة'));
    });

    test('a byte that is not valid UTF-8 does not fail the file', () async {
      final file = File('${dir.path}/mixed.txt')
        ..writeAsBytesSync(<int>[0x68, 0x69, 0xFF, 0x0A]);
      final result = await const DocumentExtractor().extract(file);

      expect(result.ok, isTrue,
          reason: 'one bad byte is not a reason to refuse a readable file');
    });
  });

  group('a page', () {
    ExtractedPage page(String text, {ExtractionKind? kind, double conf = 1}) =>
        ExtractedPage(
          number: 1,
          text: text,
          kind: kind ?? ExtractionKind.embeddedText,
          confidence: conf,
        );

    test('knows whether it has anything to say', () {
      expect(page('   \n  ').hasText, isFalse);
      expect(page('word').hasText, isTrue);
    });

    test('a preview flatterns layout newlines and cuts on a word', () {
      final preview =
          page('one two three\nfour five six seven eight nine').preview(20);
      expect(preview, isNot(contains('\n')));
      expect(preview.endsWith('…'), isTrue);
      // Cut on a space, so it does not end mid-word.
      expect(preview.replaceAll('…', '').trim().split(' ').last, isNotEmpty);
    });

    test('a short text is not truncated', () {
      expect(page('short.').preview(500), 'short.');
    });
  });

  group('the document', () {
    test('averages confidence over pages that carry text only', () {
      // Two good pages and two blank ones: a blank scan page must not drag the
      // confidence of a clean document down.
      final document = const ExtractedDocument(
        kind: ExtractionKind.embeddedText,
        pages: [
          ExtractedPage(
              number: 1,
              text: 'a',
              kind: ExtractionKind.embeddedText,
              confidence: 1),
          ExtractedPage(
              number: 2,
              text: '',
              kind: ExtractionKind.embeddedText,
              confidence: 0),
          ExtractedPage(
              number: 3,
              text: 'b',
              kind: ExtractionKind.embeddedText,
              confidence: 1),
        ],
      );
      expect(document.confidence, 1.0);
      expect(document.readable, hasLength(2));
    });

    test('an empty document is certain, not uncertain', () {
      // Reporting 0 for "nothing to be wrong about" would make an empty file
      // look like a failed read.
      const document =
          ExtractedDocument(pages: [], kind: ExtractionKind.embeddedText);
      expect(document.confidence, 1.0);
      expect(document.readable, isEmpty);
      expect(document.text, isEmpty);
    });

    test('optical text is never verbatim', () {
      final optical = const ExtractedPage(
        number: 1,
        text: 'guess',
        kind: ExtractionKind.optical,
        confidence: 0.7,
      );
      expect(optical.isVerbatim, isFalse);
    });

    test('a numbered short first line counts as a section', () {
      final document = const ExtractedDocument(
        kind: ExtractionKind.embeddedText,
        pages: [
          ExtractedPage(
              number: 1,
              text: '1. Introduction\nThis chapter covers a great many things '
                  'over several lines of body text that run long enough to be '
                  'clearly prose rather than a title.',
              kind: ExtractionKind.embeddedText,
              confidence: 1),
        ],
      );
      expect(document.sections, hasLength(1));
    });

    test('a page that opens with a full sentence is not a section', () {
      final document = const ExtractedDocument(
        kind: ExtractionKind.embeddedText,
        pages: [
          ExtractedPage(
              number: 1,
              text: 'This sentence ends with a full stop and is clearly prose.',
              kind: ExtractionKind.embeddedText,
              confidence: 1),
        ],
      );
      expect(document.sections, isEmpty);
    });
  });
}
