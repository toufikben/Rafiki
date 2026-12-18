import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/features/documents/document_reading.dart';

/// Page selection, chunking, and — the part that matters — citation checking.
///
/// A document tool's worst failure is a confident answer that cites a page the
/// model never read. These tests are about that one failure.
void main() {
  ReadingPage page(int number, String text) =>
      ReadingPage(number: number, text: text);

  group('selecting pages', () {
    test('a page containing the question is chosen', () {
      final selection = selectPages(
        [
          page(1, 'The cat sat on the mat.'),
          page(2, 'The salary is 4200 dinars per month.'),
          page(3, 'Signed on the ninth.'),
        ],
        'what is the salary',
      );

      expect(selection.found, isTrue);
      expect(selection.pages.single.page.number, 2);
      expect(selection.considered, 3);
    });

    test('pages come back in document order, not score order', () {
      // A model given page 30 before page 4 describes the document backwards,
      // and a summary of it reads as though it happened that way.
      final selection = selectPages(
        [
          page(4, 'salary salary salary'),
          page(30, 'salary'),
        ],
        'salary',
      );

      expect(selection.pages.map((p) => p.page.number), [4, 30]);
    });

    test('no matching page reports how many were searched', () {
      final selection = selectPages(
        [page(1, 'apples'), page(2, 'oranges')],
        'helicopter maintenance schedule',
      );

      expect(selection.found, isFalse);
      expect(selection.considered, 2,
          reason: 'so the screen can say it looked at two pages');
    });

    test('a question with no meaningful words selects nothing', () {
      final selection = selectPages([page(1, 'text')], 'the and of');
      expect(selection.found, isFalse);
    });

    test('empty pages are not counted as considered', () {
      final selection = selectPages(
        [page(1, '   '), page(2, '\n'), page(3, 'salary')],
        'salary',
      );
      expect(selection.considered, 1);
      expect(selection.pages.single.page.number, 3);
    });

    test('Arabic proclitics do not stop a match', () {
      // The exact case `RecallTokenizer` was written for: the question says
      // "الراتب" and the page says "راتب", and they are the same word.
      final selection = selectPages(
        [page(1, 'الراتب الشهري أربعة آلاف')],
        'راتب',
      );
      expect(selection.found, isTrue);
    });

    test('the character budget drops pages and says how many', () {
      final selection = selectPages(
        [
          page(1, 'salary ${'x' * 400}'),
          page(2, 'salary ${'y' * 400}'),
          page(3, 'salary ${'z' * 400}'),
        ],
        'salary',
        maxChars: 500,
      );

      expect(selection.pages, hasLength(1));
      expect(selection.droppedForBudget, 2,
          reason: 'the screen needs to warn that the answer may be partial');
    });

    test('a single page over budget is still sent alone', () {
      // Otherwise a long page is never readable at all, and the tool silently
      // fails on exactly the documents it is most useful for.
      final selection = selectPages(
        [page(1, 'salary ${'x' * 5000}')],
        'salary',
        maxChars: 100,
      );
      expect(selection.pages, hasLength(1));
    });

    test('the page limit caps how many are sent', () {
      final selection = selectPages(
        List.generate(10, (i) => page(i + 1, 'salary')),
        'salary',
        maxPages: 3,
      );
      expect(selection.pages, hasLength(3));
      expect(selection.droppedForBudget, 7);
    });

    test('selection is stable across runs', () {
      final pages = [page(1, 'salary'), page(2, 'salary')];
      final first = selectPages(pages, 'salary');
      final second = selectPages(pages, 'salary');
      expect(
        first.pages.map((p) => p.page.number),
        second.pages.map((p) => p.page.number),
      );
    });
  });

  group('chunking', () {
    test('short pages go in one chunk', () {
      final chunks = chunkPages([page(1, 'a'), page(2, 'b')], maxChars: 1000);
      expect(chunks, hasLength(1));
      expect(chunks.single.firstPage, 1);
      expect(chunks.single.lastPage, 2);
    });

    test('a chunk carries a page marker before each page', () {
      final chunks = chunkPages([page(5, 'alpha'), page(6, 'beta')]);
      expect(chunks.single.text, contains('--- page 5 ---'));
      expect(chunks.single.text, contains('--- page 6 ---'));
    });

    test('long content splits and every chunk knows its pages', () {
      final chunks = chunkPages(
        List.generate(10, (i) => page(i + 1, 'x' * 500)),
        maxChars: 1200,
      );
      expect(chunks.length, greaterThan(1));
      expect(chunks.first.firstPage, 1);
      expect(chunks.last.lastPage, 10);
      // Every page appears in exactly one chunk.
      final seen = <int>[];
      for (final chunk in chunks) {
        seen.addAll(chunk.pages.map((p) => p.number));
      }
      expect(seen, List.generate(10, (i) => i + 1));
    });

    test('empty pages are skipped rather than producing an empty chunk', () {
      final chunks = chunkPages([page(1, 'text'), page(2, '  ')]);
      expect(chunks.single.pages, hasLength(1));
    });

    test('no pages at all makes no chunks', () {
      expect(chunkPages(const []), isEmpty);
    });
  });

  group('citation checking', () {
    test('a real citation is found', () {
      expect(citedPages('The salary is 4200 (page 2).', [1, 2, 3]), [2]);
    });

    test('a citation to a page the model never saw is dropped', () {
      // The whole point. The model was given pages 1-3 and cited 47.
      expect(
          citedPages(
              'As stated on page 47, the term is five years.', [1, 2, 3]),
          isEmpty);
    });

    test('Arabic citations are found', () {
      expect(citedPages('الراتب أربعة آلاف (صفحة 2).', [1, 2]), [2]);
    });

    test('an Arabic citation with a proclitic is still found', () {
      // "بالصفحة" is ب + ال + صفحة. Arabic attaches those, so a pattern
      // anchored on a word boundary would miss the most common phrasing.
      expect(citedPages('كما ورد بالصفحة 2 من العقد.', [1, 2]), [2]);
    });

    test('multiple citations are de-duplicated and sorted', () {
      expect(
        citedPages('See page 3, page 1, and again page 3.', [1, 2, 3]),
        [1, 3],
      );
    });

    test('a number that is not a citation is not read as one', () {
      // "4200" is a salary, not a page. Only the marked forms count.
      expect(citedPages('The salary is 4200 dinars.', [1, 2, 4200]), isEmpty);
    });

    test('hasRealCitation is false for uncited prose', () {
      expect(hasRealCitation('I could not find the salary.', [1, 2]), isFalse);
      expect(hasRealCitation('The salary is 4200 (page 2).', [1, 2]), isTrue);
    });

    test('an empty answer has no citations', () {
      expect(citedPages('', [1, 2]), isEmpty);
    });

    test('a parenthesised page number is recognised', () {
      expect(citedPages('The term is five years (2).', [1, 2]), [2]);
    });

    test('Arabic-Indic and Persian digits count as citations', () {
      expect(citedPages('الراتب أربعة آلاف (صفحة ٢).', [1, 2]), [2]);
      expect(citedPages('The term is five years (٢).', [1, 2]), [2]);
      expect(citedPages('صفحة ۲', [1, 2]), [2]);
      expect(citedPages('page ٣', [1, 2, 3]), [3]);
    });
  });

  group('instructions', () {
    test('the answer instruction names every allowed page', () {
      final text =
          documentAnswerInstruction(arabic: false, pageNumbers: [1, 4, 9]);
      expect(text, contains('1, 4, 9'));
      expect(text, contains('only these pages'));
    });

    test('the Arabic instruction is in Arabic', () {
      final text = documentAnswerInstruction(arabic: true, pageNumbers: [2]);
      expect(text, contains('صفحة'));
      expect(text, contains('2'));
    });

    test('the instruction tells the model to admit a miss', () {
      // Without this the model invents a sentence rather than saying it did
      // not find one, which is the failure a document tool cannot recover from.
      expect(
        documentAnswerInstruction(arabic: false, pageNumbers: [1]),
        contains('did not find'),
      );
    });

    test('the translate instruction protects the page markers', () {
      final text = documentTranslateInstruction(
        arabic: false,
        firstPage: 3,
        lastPage: 5,
      );
      expect(text, contains('--- page N ---'));
      expect(text, contains('3-5'));
    });

    test('a single-page summary says one page, not a range', () {
      final text = documentSummaryInstruction(
        arabic: false,
        firstPage: 4,
        lastPage: 4,
      );
      expect(text, contains('Pages: 4.'));
      expect(text, isNot(contains('4-4')));
    });
  });
}
