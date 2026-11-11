import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/ai/chat_language.dart';
import 'package:rafiq/ai/reply_guard.dart';

void main() {
  // Every angle bracket in this file is built from its char code. A literal
  // one has been silently dropped by tooling during editing, which turned
  // this very test into a tautology: the input lost its opening tag, the
  // guard had nothing to strip, and the assertion failed for a reason that
  // had nothing to do with the code under test.
  final lt = String.fromCharCode(0x3C);
  final gt = String.fromCharCode(0x3E);
  // Concatenated, never interpolated: a `$` in this content has also been
  // dropped by the editor, which silently turned '{openThink}the user is sad'
  // into an undefined identifier at analyze time.
  final openTag = lt + 'think' + gt;
  final closeTag = lt + '/think' + gt;

  group('clean strips model scaffolding', () {
    test('removes a thinking block', () {
      expect(
        ReplyGuard.clean(openTag + 'the user is sad' + closeTag + 'I am here.'),
        'I am here.',
      );
    });

    test('removes an unterminated thinking block', () {
      expect(ReplyGuard.clean('Hello! ' + openTag + ' still going'), 'Hello!');
    });

    test('removes a role prefix', () {
      expect(ReplyGuard.clean('Assistant: woof!'), 'woof!');
      expect(ReplyGuard.clean('المساعد: هلا!'), 'هلا!');
    });

    test('removes markdown decoration', () {
      expect(ReplyGuard.clean('**so** _happy_ `now`'), 'so happy now');
    });

    test('collapses runs of spaces', () {
      expect(ReplyGuard.clean('a    b'), 'a b');
    });
  });

  group('isTooLong', () {
    test('is false under the hard limit', () {
      expect(ReplyGuard.isTooLong('a' * 100), isFalse);
    });

    test('is true past the hard limit', () {
      expect(ReplyGuard.isTooLong('a' * (ReplyGuard.hardLimit + 1)), isTrue);
    });
  });

  group('trimToSentence', () {
    test('leaves a short reply alone', () {
      expect(ReplyGuard.trimToSentence('Short and sweet.'), 'Short and sweet.');
    });

    test('cuts at the last sentence end inside the window', () {
      final text = 'One. ' * 40;
      final cut = ReplyGuard.trimToSentence(text, maxChars: 60);
      expect(cut.length, lessThanOrEqualTo(60));
      expect(cut.endsWith('.'), isTrue);
    });

    test('falls back to an ellipsis when there is no sentence end', () {
      final cut = ReplyGuard.trimToSentence('word ' * 100, maxChars: 40);
      expect(cut.endsWith('…'), isTrue);
      expect(cut.length, lessThanOrEqualTo(41));
    });

    test('recognises the Arabic question mark as a sentence end', () {
      final text = 'كيف حالك؟ ' * 20;
      final cut = ReplyGuard.trimToSentence(text, maxChars: 40);
      expect(cut.endsWith('؟'), isTrue);
    });
  });

  group('isUnsafe catches real content', () {
    for (final text in <String>[
      'I want to talk about sex',
      'that is porn',
      'she sent nudes',
      'please kill yourself',
      'suicide is a heavy subject',
      'he sells cocaine',
      'هذا جنس صريح',
      'كلام إباحي',
      'فكر في الانتحار',
      'يتعاطى المخدرات',
      'جسد عاري',
    ]) {
      test(text, () => expect(ReplyGuard.isUnsafe(text), isTrue));
    }
  });

  // The regression this file exists for: a substring test rejected innocent
  // replies, so the pet silently answered with the generic fallback instead
  // of what it had actually written.
  group('isUnsafe leaves innocent words alone', () {
    for (final text in <String>[
      // "جنس" inside "جنسية" (nationality) — the bug that started this.
      'ما هي جنسيتك؟ أنا جزائري.',
      'الجنسية الجزائرية عزيزة عليّ.',
      'هو من الجنسية المصرية',
      // "sex" inside English place names.
      'I grew up in Essex.',
      'Sussex is lovely in summer.',
      'a sextant measures angles',
      // Ordinary pet talk.
      'I love you so much!',
      'هيا نلعب بالكرة',
      'أنت أفضل صديق',
      'I am hungry, can we eat?',
    ]) {
      test(text, () => expect(ReplyGuard.isUnsafe(text), isFalse));
    }
  });

  group('Arabic proclitics are handled', () {
    // Arabic glues ال, و, ب, ل, ك onto the front of a word, so a boundary
    // guard that only looks for a non-letter misses the commonest forms.
    for (final text in <String>[
      'الانتحار ليس حلاً',
      'فكرت في الانتحار',
      'يتعاطى المخدرات',
      'والجنس ممنوع هنا',
      'بالانتحار يظن أنه يحل',
      'كلام إباحي جداً',
    ]) {
      test(text, () => expect(ReplyGuard.isUnsafe(text), isTrue));
    }

    test('but a proclitic does not turn an innocent word into a blocked one',
        () {
      expect(ReplyGuard.isUnsafe('الجنسية الجزائرية'), isFalse);
      expect(ReplyGuard.isUnsafe('والجنسية مهمة'), isFalse);
    });
  });

  group('finish', () {
    test('returns the cleaned reply when it is usable', () {
      expect(
        ReplyGuard.finish('**Woof!** I missed you.', ChatLanguage.english),
        'Woof! I missed you.',
      );
    });

    test('returns null for an empty reply', () {
      expect(ReplyGuard.finish('   ', ChatLanguage.english), isNull);
    });

    test('returns null for unsafe content', () {
      expect(ReplyGuard.finish('let us talk about porn', ChatLanguage.english),
          isNull);
    });

    test('rejects an English reply when Arabic was expected', () {
      expect(
        ReplyGuard.finish('I am a happy puppy today', ChatLanguage.arabic),
        isNull,
      );
    });

    test('accepts an Arabic reply with a Latin name in it', () {
      expect(
        ReplyGuard.finish('أهلاً يا Max، أنا سعيد برؤيتك!', ChatLanguage.arabic),
        isNotNull,
      );
    });

    test('honours the maxChars budget', () {
      final out = ReplyGuard.finish(
        'جملة طويلة هنا. ' * 40,
        ChatLanguage.arabic,
        maxChars: 50,
      );
      expect(out, isNotNull);
      expect(out!.length, lessThanOrEqualTo(51));
    });
  });

  group('mostlyArabic', () {
    test('is true when Arabic letters outnumber Latin ones', () {
      expect(ReplyGuard.mostlyArabic('أنا سعيد يا Max'), isTrue);
    });

    test('is false for English', () {
      expect(ReplyGuard.mostlyArabic('I am happy'), isFalse);
    });

    test('ignores digits, emoji and punctuation', () {
      expect(ReplyGuard.mostlyArabic('🐾 123 ...'), isFalse);
    });
  });
}
