import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/ai/chat_language.dart';
import 'package:rafiq/features/documents/document_speech.dart';

void main() {
  group('documentSpeakLang', () {
    test('reads the text, not the interface', () {
      // An Arabic interface showing an English contract: the voice must be
      // English, or the letters are read with Arabic phonetics.
      expect(documentSpeakLang('The rent is due on the first.', uiArabic: true),
          'en');
      expect(
          documentSpeakLang('الإيجار مستحق أول الشهر.', uiArabic: false), 'ar');
    });

    test('falls back to the interface for text with no letters', () {
      expect(documentSpeakLang('— 12 —', uiArabic: true), 'ar');
      expect(documentSpeakLang('— 12 —', uiArabic: false), 'en');
    });

    test('a long English page is not decided by one Arabic word', () {
      final text = '${'The parties agree as follows. ' * 40}'
          'Signed in القاهرة.';
      expect(documentSpeakLang(text, uiArabic: true), 'en');
    });
  });

  group('speechChunks', () {
    test('short text is one chunk', () {
      expect(speechChunks('One sentence.'), ['One sentence.']);
    });

    test('empty and whitespace become no chunks at all', () {
      expect(speechChunks(''), isEmpty);
      expect(speechChunks('   \n\n '), isEmpty);
    });

    test('splits at a sentence end rather than mid-word', () {
      final text = '${'a' * 40}.${'b' * 40}.${'c' * 40}.';
      final chunks = speechChunks(text, maxChars: 50);
      expect(chunks.length, greaterThan(1));
      for (final chunk in chunks) {
        expect(chunk.endsWith('.'), isTrue, reason: chunk);
      }
    });

    test('never exceeds the limit it was given', () {
      final text = 'word ' * 500;
      for (final chunk in speechChunks(text, maxChars: 120)) {
        expect(chunk.length, lessThanOrEqualTo(120));
      }
    });

    test('a page with no punctuation is still spoken', () {
      // Real Arabic pages without any full stop are common. Refusing them would
      // be a silent failure; a hard cut at the limit is ugly but audible.
      final text = 'ك' * 2000;
      final chunks = speechChunks(text, maxChars: 300);
      expect(chunks.join(), text);
      expect(chunks.length, greaterThan(1));
    });

    test('chunks put the text back together', () {
      final text = 'First line.\nSecond line! Third one? Then a long tail '
          'that runs past the limit without any punctuation at all '
          '${'x' * 400}';
      expect(speechChunks(text, maxChars: 60).join(' ').replaceAll(' ', ''),
          text.replaceAll(' ', ''));
    });

    test('Arabic question mark is a boundary', () {
      final text = '${'س' * 30}؟${'ص' * 30}؟';
      final chunks = speechChunks(text, maxChars: 40);
      expect(chunks.length, greaterThan(1));
      for (final chunk in chunks) {
        expect(chunk.endsWith('؟'), isTrue, reason: chunk);
      }
    });
  });

  test('ChatLanguageDetector stays script-based', () {
    expect(ChatLanguageDetector.detect('مرحبا'), ChatLanguage.arabic);
    expect(ChatLanguageDetector.detect('hello'), ChatLanguage.english);
    expect(ChatLanguageDetector.detect('123'), ChatLanguage.unknown);
  });
}
