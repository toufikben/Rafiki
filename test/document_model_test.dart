import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/core/models/document.dart';

/// The stored shape of an imported document.
///
/// The encode/decode round trip is the part worth testing: a document is kept
/// as one string with form feeds between pages, and a bug in that encoding
/// loses a page silently rather than failing, which is the worst kind.
void main() {
  group('title', () {
    test('falls back to the file name', () {
      final document = Document()..title = 'book';
      expect(document.displayTitle, 'book');
    });

    test('a rename wins', () {
      final document = Document()
        ..title = 'book'
        ..customTitle = 'My chapter';
      expect(document.displayTitle, 'My chapter');
    });

    test('is never empty, whatever is stored', () {
      // A list row with no label is a bug the person cannot work around.
      final document = Document();
      expect(document.title, isEmpty);
      expect(document.displayTitle, 'document');
    });

    test('whitespace does not count as a name', () {
      final document = Document()
        ..title = '   '
        ..customTitle = '  ';
      expect(document.displayTitle, 'document');
    });
  });

  group('provenance', () {
    test('optical text is a guess, embedded text is not', () {
      expect((Document()..kind = 'optical').isGuess, isTrue);
      expect((Document()..kind = 'embeddedText').isGuess, isFalse);
      expect((Document()..kind = 'suppliedSidecar').isGuess, isFalse);
    });

    test('an unknown kind is treated as exact, not as a guess', () {
      // The safe direction: an unrecognised value came from a stored row this
      // build does not understand, and crying "guess" on every old document
      // would train people to ignore the warning.
      expect((Document()..kind = 'fromTheFuture').isGuess, isFalse);
    });
  });

  group('page encoding', () {
    test('decodes pages back with their numbers', () {
      final document = Document()
        ..pagesText = '1\nFirst page text\u000C2\nSecond page text';

      final pages = document.pages;
      expect(pages, hasLength(2));
      expect(pages[0].number, 1);
      expect(pages[0].text, 'First page text');
      expect(pages[1].number, 2);
      expect(pages[1].text, 'Second page text');
    });

    test('keeps newlines inside a page', () {
      // Page lines are real content; only the form feed separates pages.
      final document = Document()
        ..pagesText = '1\nline one\nline two\u000C2\nnext';

      expect(document.pages.first.text, 'line one\nline two');
    });

    test('an empty document has no pages, and does not throw', () {
      expect(Document().pages, isEmpty);
    });

    test('a blank chunk is skipped rather than becoming page one', () {
      final document = Document()..pagesText = '\u000C1\nreal\u000C';
      expect(document.pages, hasLength(1));
      expect(document.pages.single.text, 'real');
    });

    test('a chunk with no newline still yields a page', () {
      final document = Document()..pagesText = 'just text';
      expect(document.pages.single.number, 1);
      expect(document.pages.single.text, 'just text');
    });
  });
}
