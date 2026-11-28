import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/ai/chat_fast_path.dart';

/// The fast path exists to stop a 1.2 B model generating "hello". Its risk is
/// the opposite of its benefit: answering a message that had content in it with
/// a cheerful wave. Every test below is really about that risk.
void main() {
  group('what it answers without a model', () {
    test('plain greetings, both languages', () {
      for (final text in const [
        'hi',
        'Hi!',
        'hello',
        'hey there',
        'مرحبا',
        'أهلا',
        'السلام عليكم',
        'صباح الخير',
        'هلا',
      ]) {
        expect(ChatFastPath.decide(text)?.kind, FastPathKind.greeting,
            reason: '"$text" is a greeting');
      }
    });

    test('thanks, in the forms people actually type', () {
      for (final text in const [
        'thanks',
        'Thank you!',
        'thx',
        'شكرا',
        'شكراً',
        'مشكور'
      ]) {
        expect(ChatFastPath.decide(text)?.kind, FastPathKind.thanks,
            reason: '"$text" is thanks');
      }
    });

    test('farewells and goodnights are their own kinds', () {
      expect(ChatFastPath.decide('bye')?.kind, FastPathKind.farewell);
      expect(ChatFastPath.decide('مع السلامة')?.kind, FastPathKind.farewell);
      expect(ChatFastPath.decide('good night')?.kind, FastPathKind.goodNight);
      expect(ChatFastPath.decide('تصبح على خير')?.kind, FastPathKind.goodNight);
    });

    test('"how are you" is routed to the policy that knows the pet', () {
      // Not answered from this file's table: a stressed pet must not say it is
      // happy. The kind is returned so the caller asks the policy.
      expect(ChatFastPath.decide('how are you')?.kind, FastPathKind.howAreYou);
      expect(ChatFastPath.decide('كيف حالك')?.kind, FastPathKind.howAreYou);
      expect(
        ChatFastPath.lineFor(
          FastPathKind.howAreYou,
          english: true,
        ),
        isNull,
        reason: 'this file must not invent an answer it cannot know',
      );
    });

    test('diacritics do not defeat the match', () {
      // "شُكراً" and "شكرا" are the same word and must behave the same.
      expect(ChatFastPath.decide('شُكراً')?.kind, FastPathKind.thanks);
      expect(ChatFastPath.decide('مَرْحَبًا')?.kind, FastPathKind.greeting);
    });
  });

  group('what it must never swallow', () {
    test('a greeting with a problem attached goes to the model', () {
      // This is the whole risk of the feature in one line.
      for (final text in const [
        'hi, I failed my exam',
        'hello, I need help',
        'مرحبا، عندي مشكلة',
        'أهلا، أنا تعبان',
        'good morning, remind me at 5',
      ]) {
        expect(ChatFastPath.decide(text), isNull,
            reason: '"$text" carries content and must reach the model');
      }
    });

    test('a long message is never a greeting, whatever it starts with', () {
      expect(
        ChatFastPath.decide('hi I wanted to ask you something about yesterday'),
        isNull,
      );
    });

    test('a message with a number in it is content', () {
      for (final text in const ['hi 5', 'thanks 2', 'bye 10']) {
        expect(ChatFastPath.decide(text), isNull,
            reason: '"$text" has a digit, so it is a time or a count');
      }
    });

    test('a question word makes it a question, even when short', () {
      for (final text in const ['hello why', 'hi what', 'شكرا ليش']) {
        expect(ChatFastPath.decide(text), isNull,
            reason: '"$text" asks something');
      }
    });

    test('ordinary conversation is untouched', () {
      for (final text in const [
        'I am sad today',
        'أنا حزين',
        'tell me a joke',
        'what do you think about love',
        'My sister called after a year',
      ]) {
        expect(ChatFastPath.decide(text), isNull);
      }
    });

    test('empty and whitespace are not messages', () {
      expect(ChatFastPath.decide(''), isNull);
      expect(ChatFastPath.decide('   '), isNull);
    });

    test('emoji alone is not a greeting', () {
      // "🐾" normalises to nothing. Answering it with "hello friend" would be
      // guessing at what the person meant.
      expect(ChatFastPath.decide('🐾'), isNull);
    });
  });

  group('the lines it speaks', () {
    test('every kind either has a line or is delegated', () {
      for (final kind in FastPathKind.values) {
        final line = ChatFastPath.lineFor(
          kind,
          english: true,
        );
        if (kind == FastPathKind.greeting || kind == FastPathKind.howAreYou) {
          expect(line, isNull, reason: '$kind is ChatFallbackPolicy\'s job');
        } else {
          expect(line, isNotNull, reason: '$kind must have a line');
          expect(line!.trim(), isNotEmpty);
        }
      }
    });

    test('the Arabic lines are Arabic and the English ones are not', () {
      for (final kind in const [
        FastPathKind.thanks,
        FastPathKind.farewell,
        FastPathKind.goodNight,
      ]) {
        final ar = ChatFastPath.lineFor(
          kind,
          english: false,
          userName: 'توفيق',
        )!;
        final en = ChatFastPath.lineFor(
          kind,
          english: true,
          userName: 'Toufik',
        )!;
        expect(ar.runes.where((r) => r >= 0x0600 && r <= 0x06FF).length,
            greaterThan(8),
            reason: '$kind Arabic line looks damaged: $ar');
        expect(en.runes.any((r) => r >= 0x0600 && r <= 0x06FF), isFalse,
            reason: '$kind English line contains Arabic: $en');
      }
    });

    test('the person is named when the name is known, and not when it is not',
        () {
      final withName = ChatFastPath.lineFor(
        FastPathKind.goodNight,
        english: true,
        userName: 'Toufik',
      )!;
      final without = ChatFastPath.lineFor(
        FastPathKind.goodNight,
        english: true,
      )!;
      expect(withName, contains('Toufik'));
      expect(without, isNot(contains('null')));
    });
  });

  group('normalisation', () {
    test('punctuation and case are not part of the phrase', () {
      expect(ChatFastPath.normalise('  Hello!!!  '), 'hello');
      expect(ChatFastPath.normalise('Thank you.'), 'thank you');
    });

    test('alef and ya variants fold', () {
      expect(ChatFastPath.normalise('أهلا'), ChatFastPath.normalise('اهلا'));
      expect(ChatFastPath.normalise('إلى'), ChatFastPath.normalise('الى'));
    });

    test('a phrase set is not silently one phrase', () {
      // If someone rewrites the tables by accident, this catches a fast path
      // that has quietly stopped answering anything.
      expect(ChatFastPath.allPhrases.length, greaterThan(40));
    });

    test('every listed phrase actually matches itself', () {
      // This is the test whose absence let four Arabic phrases sit in the
      // tables unreachable: normalisation folds `ى` to `ي` and strips
      // diacritics, so a table entry written literally can never match its own
      // normalised form. Folding the tables fixed it; this keeps it fixed.
      for (final phrase in ChatFastPath.allPhrases) {
        final verdict = ChatFastPath.decide(phrase);
        expect(verdict, isNotNull,
            reason: 'the table lists "$phrase" but decide() never matches it, '
                'so it is dead weight that looks like a feature');
      }
    });
  });
}
