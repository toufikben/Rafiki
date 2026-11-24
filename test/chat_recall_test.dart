import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/ai/chat_recall.dart';

/// Recall is what makes "the pet remembers you" true rather than decorative.
/// These tests pin the two cases the old Jaccard scorer got wrong: Arabic
/// particles that make identical stems look different, and short precise
/// questions that scored near zero against long on-topic messages.
void main() {
  group('tokens', () {
    test('strips the Arabic definite article', () {
      expect(ChatRecall.tokens('الشغل'), contains('شغل'));
      expect(ChatRecall.tokens('شغل'), contains('شغل'));
    });

    test('strips the common proclitics', () {
      for (final word in ['بالشغل', 'والشغل', 'كالشغل', 'للشغل']) {
        expect(
          ChatRecall.tokens(word),
          contains('شغل'),
          reason: 'failed for $word',
        );
      }
    });

    test('normalises the alef forms', () {
      // أ إ آ ٱ all fold to ا, so the same word spelled differently matches.
      expect(ChatRecall.tokens('أحب'), ChatRecall.tokens('احب'));
    });

    test('normalises ta marbuta and alef maqsura', () {
      expect(ChatRecall.tokens('مدرسة'), ChatRecall.tokens('مدرسه'));
      expect(ChatRecall.tokens('على'), ChatRecall.tokens('علي'));
    });

    test('drops stop words in both languages', () {
      final t = ChatRecall.tokens('I am in the house');
      expect(t, isNot(contains('the')));
      expect(t, isNot(contains('in')));
      expect(t, contains('house'));

      final ar = ChatRecall.tokens('أنا في البيت');
      expect(ar, isNot(contains('في')));
      expect(ar, contains('بيت'));
    });

    test('drops single characters', () {
      expect(ChatRecall.tokens('a b c'), isEmpty);
    });

    test('an empty string yields no tokens', () {
      expect(ChatRecall.tokens(''), isEmpty);
      expect(ChatRecall.tokens('   '), isEmpty);
    });
  });

  group('rank', () {
    const corpus = <({String text, bool fromUser})>[
      (text: 'اسمي محمد', fromUser: true),
      (text: 'أنا متضايق من الشغل', fromUser: true),
      (text: 'مديري ضغط عليّ في العمل', fromUser: true),
      (text: 'أحب كرة القدم', fromUser: true),
      (text: 'عندي امتحان غدا', fromUser: true),
    ];

    test('finds the line about work when the query uses the same word', () {
      final hits = ChatRecall.rank(corpus, 'الشغل متعبني');
      expect(hits, isNotEmpty);
      expect(hits.first.text, contains('الشغل'));
    });

    test('finds a line that uses a different word for the same thing', () {
      // "العمل" and "الشغل" are synonyms; the proclitic strip is what lets
      // the shared stem match.
      final hits = ChatRecall.rank(corpus, 'العمل صعب');
      expect(hits, isNotEmpty);
      expect(hits.first.text, contains('العمل'));
    });

    test('finds the football line', () {
      final hits = ChatRecall.rank(corpus, 'كرة القدم');
      expect(hits.first.text, contains('كرة'));
    });

    test('finds the exam line through the article', () {
      final hits = ChatRecall.rank(corpus, 'الامتحان');
      expect(hits.first.text, contains('امتحان'));
    });

    test('returns nothing for an unrelated query', () {
      expect(ChatRecall.rank(corpus, 'شيء لا علاقة'), isEmpty);
    });

    test('returns nothing for an empty query', () {
      expect(ChatRecall.rank(corpus, ''), isEmpty);
    });

    test('returns nothing for an empty corpus', () {
      expect(
        ChatRecall.rank(const <({String text, bool fromUser})>[], 'شغل'),
        isEmpty,
      );
    });

    test('respects the limit', () {
      final many = List.generate(
        10,
        (i) => (text: 'الشغل صعب جدا رقم $i', fromUser: true),
      );
      expect(ChatRecall.rank(many, 'الشغل', limit: 3), hasLength(3));
    });

    test('orders by score, best first', () {
      final hits = ChatRecall.rank(corpus, 'الشغل العمل', limit: 5);
      for (var i = 1; i < hits.length; i++) {
        expect(hits[i - 1].score, greaterThanOrEqualTo(hits[i].score));
      }
    });

    test('every score is inside 0..1', () {
      final hits = ChatRecall.rank(corpus, 'الشغل العمل كرة امتحان', limit: 5);
      for (final h in hits) {
        expect(h.score, greaterThanOrEqualTo(0.0));
        expect(h.score, lessThanOrEqualTo(1.0));
      }
    });

    test('a short query against a long on-topic message still scores', () {
      // The old union-normalised scorer gave this near zero.
      const long = <({String text, bool fromUser})>[
        (
          text: 'اليوم ذهبت إلى العمل مبكرا واجتمعت مع المدير '
              'وناقشنا المشروع ثم عدت إلى البيت متعبا جدا',
          fromUser: true,
        ),
      ];
      final hits = ChatRecall.rank(long, 'العمل');
      expect(hits, isNotEmpty);
      expect(hits.first.score, greaterThan(0.5));
    });

    test('keeps the original index so the caller can sort chronologically',
        () {
      final hits = ChatRecall.rank(corpus, 'كرة');
      expect(hits.first.index, 3);
    });

    test('carries the fromUser flag through', () {
      const mixed = <({String text, bool fromUser})>[
        (text: 'الشغل صعب', fromUser: false),
      ];
      expect(ChatRecall.rank(mixed, 'الشغل').first.fromUser, isFalse);
    });
  });

  group('best', () {
    test('returns the single strongest hit', () {
      const corpus = <({String text, bool fromUser})>[
        (text: 'أحب كرة القدم', fromUser: true),
        (text: 'كرة القدم ممتعة', fromUser: true),
      ];
      final hit = ChatRecall.best(corpus, 'كرة القدم');
      expect(hit, isNotNull);
      expect(hit!.score, greaterThan(0.0));
    });

    test('returns null when nothing is relevant', () {
      const corpus = <({String text, bool fromUser})>[
        (text: 'أحب كرة القدم', fromUser: true),
      ];
      expect(ChatRecall.best(corpus, 'موضوع آخر تماما'), isNull);
    });
  });

  group('English still works', () {
    test('finds an English line', () {
      const corpus = <({String text, bool fromUser})>[
        (text: 'I have an exam tomorrow', fromUser: true),
        (text: 'I love football', fromUser: true),
      ];
      final hits = ChatRecall.rank(corpus, 'exam');
      expect(hits.first.text, contains('exam'));
    });

    test('does not match across languages', () {
      const corpus = <({String text, bool fromUser})>[
        (text: 'I love football', fromUser: true),
      ];
      expect(ChatRecall.rank(corpus, 'كرة'), isEmpty);
    });
  });

  /// Recall compares strings, so every spelling of the same word looked like a
  /// different word: a slip, a missing letter, a recogniser's phonetic guess.
  /// The pet then "forgot" a thing the person had said twice. These tests pin
  /// the fuzzy allowance *and* its three limits, because a fuzzy matcher that
  /// is too generous is worse than none — it answers with an unrelated memory.
  group('near-miss spellings', () {
    test('finds a line through a one-letter slip', () {
      const corpus = <({String text, bool fromUser})>[
        (text: 'I have an exam tomorow morning', fromUser: true),
      ];
      // "tomorrow" against "tomorow": one deletion, seven letters.
      final hits = ChatRecall.rank(corpus, 'tomorrow');
      expect(hits, isNotEmpty);
      expect(hits.first.text, contains('tomorow'));
    });

    test('finds an Arabic line through a missing letter', () {
      const corpus = <({String text, bool fromUser})>[
        (text: 'عندي امتحان غدا', fromUser: true),
      ];
      // "امتحن" against "امتحان": one insertion, five letters.
      final hits = ChatRecall.rank(corpus, 'امتحن');
      expect(hits, isNotEmpty);
      expect(hits.first.text, contains('امتحان'));
    });

    test('a short word never matches fuzzily', () {
      // "عمل" and "أمل" differ by one letter and mean different things. At
      // three letters one edit is a whole different word, so no allowance.
      const corpus = <({String text, bool fromUser})>[
        (text: 'عندي أمل كبير', fromUser: true),
      ];
      expect(ChatRecall.rank(corpus, 'عمل'), isEmpty);
    });

    test('a different first letter never matches, however close', () {
      // "trick" and "brick" differ by one edit and share the whole tail. The
      // first-letter guard is what keeps that from becoming "the same word".
      const corpus = <({String text, bool fromUser})>[
        (text: 'the brick wall', fromUser: true),
      ];
      expect(ChatRecall.rank(corpus, 'trick'), isEmpty);
      // The control: the word that is actually there still matches.
      expect(ChatRecall.rank(corpus, 'brick'), isNotEmpty);
    });

    test('an exact match outranks a near miss', () {
      const corpus = <({String text, bool fromUser})>[
        (text: 'I saw a tomorow sign', fromUser: true),
        (text: 'I have an exam tomorrow morning', fromUser: true),
      ];
      final hits = ChatRecall.rank(corpus, 'tomorrow');
      expect(hits, hasLength(2));
      expect(hits.first.text, contains('tomorrow'));
      expect(hits.last.text, contains('tomorow'));
      expect(hits.first.score, greaterThan(hits.last.score));
    });

    test('a near miss still clears the relevance floor', () {
      // It has to be worth quoting: above the 0.18 default minimum.
      const corpus = <({String text, bool fromUser})>[
        (text: 'I have an exam tomorow morning', fromUser: true),
      ];
      final hits = ChatRecall.rank(corpus, 'tomorrow');
      expect(hits.first.score, greaterThan(0.18));
    });
  });
}
