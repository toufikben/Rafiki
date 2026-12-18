import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/core/models/extracted_document.dart';
import 'package:rafiq/core/services/optical_reader.dart';

/// Reading a scanned PDF means two steps that must both be honest: the native
/// renderer produces page pictures, and Tesseract reads each one. The tests
/// below replace both platform calls, so the logic under test is the part this
/// app owns — page numbering, the reading limit, cleanup, and the language
/// suggestion.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const pdfChannel = MethodChannel('rafiq/pdf');
  const ocrChannel = MethodChannel('tesseract_ocr');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late Directory dir;
  late File pdf;
  late List<File> pageFiles;
  late Map<String, String> texts;
  late int totalPages;
  late List<MethodCall> rasterCalls;
  String? pdfErrorCode;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('pdf_ocr_');
    pdf = File('${dir.path}${Platform.pathSeparator}scan.pdf');
    await pdf.writeAsBytes(const [0]);
    pageFiles = <File>[];
    texts = <String, String>{};
    totalPages = 0;
    rasterCalls = <MethodCall>[];
    pdfErrorCode = null;

    messenger.setMockMethodCallHandler(pdfChannel, (call) async {
      rasterCalls.add(call);
      if (pdfErrorCode != null) {
        throw PlatformException(code: pdfErrorCode!);
      }
      return <String, Object>{
        'pages': pageFiles.map((file) => file.path).toList(),
        'total': totalPages,
        'truncated': totalPages > pageFiles.length,
      };
    });
    messenger.setMockMethodCallHandler(ocrChannel, (call) async {
      if (call.method != 'extractText') return null;
      final args = Map<Object?, Object?>.from(call.arguments as Map);
      return texts[args['imagePath'] as String] ?? '';
    });
  });

  tearDown(() async {
    messenger.setMockMethodCallHandler(pdfChannel, null);
    messenger.setMockMethodCallHandler(ocrChannel, null);
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  Future<File> page(String name) async {
    final file = File('${dir.path}${Platform.pathSeparator}$name.jpg');
    await file.writeAsBytes(const [1, 2, 3]);
    pageFiles.add(file);
    return file;
  }

  test('reads every rendered page and keeps the original page numbers',
      () async {
    final first = await page('p1');
    final blank = await page('p2');
    final third = await page('p3');
    totalPages = 3;
    texts[first.path] = 'The first page says this.\n\n2\n';
    texts[blank.path] = '   ';
    texts[third.path] = 'The third page says that.';

    final result = await const OpticalReader()
        .readPdf(pdf, tessDataPath: dir.path, language: 'eng');

    expect(result.ok, isTrue);
    final document = result.document!;
    expect(document.kind, ExtractionKind.optical);
    // Page 2 was blank, so it is not in the reading; page 3 keeps its printed
    // number, because a citation must name the page the person can turn to.
    expect(document.pages.map((p) => p.number), [1, 3]);
    expect(
      document.pages.map((p) => p.text),
      ['The first page says this.', 'The third page says that.'],
    );
    expect(document.confidence, lessThan(1.0));
    expect(result.skippedPages, 0);
  });

  test('a long scan states how many pages were left unread', () async {
    final only = await page('p1');
    totalPages = 12;
    texts[only.path] = 'Page one.';

    final result = await const OpticalReader().readPdf(
      pdf,
      tessDataPath: dir.path,
      language: 'eng',
      maxPages: 1,
    );

    expect(result.ok, isTrue);
    expect(result.skippedPages, 11);
    final args =
        Map<Object?, Object?>.from(rasterCalls.single.arguments as Map);
    expect(args['path'], pdf.path);
    expect(args['maxPages'], 1);
  });

  test('temporary page pictures are deleted after reading', () async {
    final picture = await page('p1');
    totalPages = 1;
    texts[picture.path] = 'Something readable.';

    await const OpticalReader()
        .readPdf(pdf, tessDataPath: dir.path, language: 'eng');

    expect(picture.existsSync(), isFalse);
  });

  test('a scan with no letters anywhere reports no text and cleans up',
      () async {
    final picture = await page('p1');
    totalPages = 1;
    texts[picture.path] = '   ';

    final result = await const OpticalReader()
        .readPdf(pdf, tessDataPath: dir.path, language: 'eng');

    expect(result.ok, isFalse);
    expect(result.problem, 'noText');
    expect(picture.existsSync(), isFalse);
  });

  test('an unshipped language is refused before anything is rendered',
      () async {
    final result = await const OpticalReader()
        .readPdf(pdf, tessDataPath: dir.path, language: 'heb');

    expect(result.problem, 'noLanguage');
    expect(rasterCalls, isEmpty);
  });

  test('a renderer failure is unreadable, not an empty document', () async {
    pdfErrorCode = 'IO';

    final result = await const OpticalReader()
        .readPdf(pdf, tessDataPath: dir.path, language: 'eng');

    expect(result.ok, isFalse);
    expect(result.problem, 'unreadable');
  });

  test('a locked file is named as a password problem', () async {
    pdfErrorCode = 'PASSWORD';

    final result = await const OpticalReader()
        .readPdf(pdf, tessDataPath: dir.path, language: 'eng');

    expect(result.problem, 'password');
  });

  test('a page whose letters belong to another script suggests a reread',
      () async {
    final picture = await page('p1');
    totalPages = 1;
    texts[picture.path] = 'پچژگ پچژگ پچژگ پچژگ';

    final result = await const OpticalReader()
        .readPdf(pdf, tessDataPath: dir.path, language: 'ara');

    expect(result.ok, isTrue);
    expect(result.document!.languageHint?.code, 'fas');
  });

  test('a single picture still reads as one optical page', () async {
    final picture = await page('photo');
    texts[picture.path] = 'A photographed page.';

    final result = await const OpticalReader()
        .read(picture, tessDataPath: dir.path, language: 'eng');

    expect(result.ok, isTrue);
    expect(result.document!.pages.single.number, 1);
    expect(result.document!.pages.single.kind, ExtractionKind.optical);
    expect(result.document!.pages.single.confidence, lessThan(1.0));
  });
}
