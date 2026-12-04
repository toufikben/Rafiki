import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/core/services/ocr_language_detector.dart';

/// The detector exists for one failure: a Persian page read by the Arabic model
/// comes back as different words rather than as garbage, so nobody notices. The
/// tests are mostly about it *not* firing on the cases where the chosen language
/// is already right.
void main() {
  const detector = OcrLanguageDetector();

  setUp(OcrLanguageStats.reset);

  group('Persian', () {
    test('Persian-exclusive letters identify the script', () {
      // The four letters Arabic does not have.
      final guess = detector.guess('کتاب پدر چای ژاله گم شد');
      expect(guess!.code, 'fas');
      expect(guess.confidence, greaterThan(0.6));
    });

    test('a single exclusive letter is a weaker but real signal', () {
      final guess = detector.guess('کتاب گ');
      expect(guess!.code, 'fas');
      expect(guess.confidence, 0.6);
      // Still confident enough to be worth mentioning.
      expect(guess.isConfident, isTrue);
    });

    test('the evidence names the letters that decided it', () {
      final guess = detector.guess('پ چ ژ گ');
      expect(guess!.evidence, contains('پ'));
    });
  });

  group('Urdu', () {
    test('Urdu-exclusive letters take precedence over Persian', () {
      // Urdu contains Persian's exclusive set, so a page with both is Urdu.
      final guess = detector.guess('ٹھنڈا پانی ڈالو');
      expect(guess!.code, 'urd');
    });

    test('a retroflex letter alone is Urdu', () {
      final guess = detector.guess('ٹ ڈ ڑ');
      expect(guess!.code, 'urd');
    });
  });

  group('Arabic', () {
    test('Arabic with no exclusive letters is Arabic', () {
      final guess = detector.guess('هذا نص عربي طويل بما فيه الكفاية للحكم');
      expect(guess!.code, 'ara');
    });

    test('a short Arabic string is not guessed at all', () {
      // Ten letters is the floor; below it the count is noise.
      expect(detector.guess('نص'), isNull);
    });

    test('Arabic text carrying a Persian letter is reported as Persian', () {
      // The exact failure, from the other direction: the page is Persian, the
      // person left the default on Arabic. The Arabic model maps پ to ب, so the
      // reading looks plausible. The surviving exclusive letters are the only
      // evidence that the model was wrong, and this is what catches them.
      final guess = detector.guess('کتاب من پدر است و خوب ژاله');
      expect(guess!.code, 'fas');
      expect(detector.suggestsReread(guess, 'ara'), isTrue);
    });

    test('a page with no exclusive letter does not contradict the choice', () {
      // Arabic that really is Arabic must not be second-guessed.
      final guess = detector.guess('هذا نص عربي طويل بما فيه الكفاية للحكم');
      expect(detector.suggestsReread(guess, 'ara'), isFalse);
    });
  });

  group('Latin', () {
    test('a Latin page is English at low confidence only', () {
      // French from German from Spanish cannot be told apart without reading
      // words, and a coin toss presented as a finding is worse than none.
      final guess = detector.guess('this is a long enough latin sentence here');
      expect(guess!.code, 'eng');
      expect(guess.confidence, lessThan(0.6));
    });

    test('a weak Latin guess never suggests a re-read', () {
      final guess =
          detector.guess('bonjour le monde voici une phrase assez longue');
      expect(detector.suggestsReread(guess, 'fra'), isFalse);
    });
  });

  group('suggesting a re-read', () {
    test('a confident different script does suggest one', () {
      final guess = detector.guess('کتاب پدر چای ژاله گم شد');
      expect(detector.suggestsReread(guess, 'ara'), isTrue);
    });

    test('the same language never suggests one', () {
      final guess = detector.guess('کتاب پدر چای ژاله گم شد');
      expect(detector.suggestsReread(guess, 'fas'), isFalse);
    });

    test('no guess never suggests one', () {
      expect(detector.suggestsReread(null, 'ara'), isFalse);
    });
  });

  group('degenerate input', () {
    test('empty text is null, not a guess', () {
      expect(detector.guess(''), isNull);
      expect(detector.guess('   '), isNull);
    });

    test('digits only is null', () {
      expect(detector.guess('1234567890123456789012345'), isNull);
    });
  });

  group('the counters the diagnostics report shows', () {
    test('nothing read says so, rather than printing zeroes', () {
      // Zeroes read like a broken feature; "no pages read" reads like a fact.
      expect(OcrLanguageStats.describe(), 'no pages read this session');
    });

    test('a read with no guess counts the read only', () {
      OcrLanguageStats.record(guess: null, chosen: 'ara');
      expect(OcrLanguageStats.reads, 1);
      expect(OcrLanguageStats.guesses, 0);
      expect(OcrLanguageStats.disagreements, 0);
    });

    test('a disagreement is counted as one', () {
      OcrLanguageStats.record(
        guess: detector.guess('کتاب پدر چای ژاله گم شد'),
        chosen: 'ara',
      );
      expect(OcrLanguageStats.disagreements, 1);
      expect(OcrLanguageStats.describe(), contains('suggested a different'));
    });

    test('agreement is not counted as a disagreement', () {
      OcrLanguageStats.record(
        guess: detector.guess('کتاب پدر چای ژاله گم شد'),
        chosen: 'fas',
      );
      expect(OcrLanguageStats.disagreements, 0);
      expect(OcrLanguageStats.guesses, 1);
    });
  });
}
