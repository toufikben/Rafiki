import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/ai/chat_recall.dart';
import 'package:rafiq/ai/hybrid_recall.dart';

/// `I-05`: the pet should find a line the person said in different words when
/// the words share an Arabic root. This is the test that says whether the
/// mechanism works, not whether the code compiles.
void main() {
  group('ArabicRoot', () {
    test('the article and the conjunction come off', () {
      expect(ArabicRoot.stem('المدرسة'), 'مدرس');
      expect(ArabicRoot.stem('بالمدرسة'), 'مدرس');
      expect(ArabicRoot.stem('ومدرسة'), 'مدرس');
    });

    test('a single letter is a clitic only when four letters survive', () {
      // "ك" is a preposition here: بال + مدرسة. The stem keeps the noun.
      expect(ArabicRoot.stem('كالمدرسة'), 'مدرس');
      // "ك" is a root letter here. Stripping it would turn "I wrote" into
      // "تبت", which matches nothing - measured, this was the first bug.
      expect(ArabicRoot.stem('كتبت'), 'كتب');
    });

    test('the possessive and plural suffixes come off', () {
      expect(ArabicRoot.stem('كتابي'), 'كتاب');
      expect(ArabicRoot.stem('كتبهم'), 'كتب');
    });

    test('the letters written two ways are unified', () {
      expect(ArabicRoot.normalize('أحمد'), 'احمد');
      expect(ArabicRoot.normalize('إبراهيم'), 'ابراهيم');
      expect(ArabicRoot.normalize('مدرسة'), 'مدرسه');
      expect(ArabicRoot.normalize('على'), 'علي');
    });

    test('diacritics do not change the root', () {
      expect(ArabicRoot.of('كِتَاب'), ArabicRoot.of('كتاب'));
    });

    test('a root is three consonants, weak letters dropped', () {
      expect(ArabicRoot.of('الكتابة'), 'كتب');
      expect(ArabicRoot.of('كتبت'), 'كتب');
      expect(ArabicRoot.of('الدراسة'), 'درس');
      expect(ArabicRoot.of('درست'), 'درس');
    });

    test('a Latin word has no Arabic root', () {
      expect(ArabicRoot.of('trick'), '');
      expect(ArabicRoot.of('brick'), '');
    });

    test('a word that does not reduce to three consonants has no root', () {
      // Two consonants is not a root, and guessing one would match too much.
      expect(ArabicRoot.of('من'), '');
      expect(ArabicRoot.of('في'), '');
    });
  });

  group('RootScorer', () {
    const scorer = RootScorer();

    test('finds a line that shares the root but no whole word', () {
      // The exact failure people report: "I wrote about this" does not match
      // "writing is hard" by word, only by root.
      const corpus = <({String text, bool fromUser})>[
        (text: 'الكتابة صعبة جدا', fromUser: true),
        (text: 'الجو بارد اليوم', fromUser: true),
      ];
      final hits = scorer.rankSync(corpus, 'كتبت رسالة');
      expect(hits, isNotEmpty);
      expect(hits.first.text, contains('الكتابة'));
    });

    test('finds the same noun with and without the article', () {
      const corpus = <({String text, bool fromUser})>[
        (text: 'ذهبت الى المدرسة صباحا', fromUser: true),
        (text: 'احب كرة القدم', fromUser: true),
      ];
      final hits = scorer.rankSync(corpus, 'مدرسة قريبة من هنا');
      expect(hits, isNotEmpty);
      expect(hits.first.text, contains('المدرسة'));
    });

    test('an exact word still outranks a shared root', () {
      const corpus = <({String text, bool fromUser})>[
        (text: 'الدراسة متعبة', fromUser: true), // same root only
        (text: 'درست امس كثيرا', fromUser: true), // the word itself
      ];
      final hits = scorer.rankSync(corpus, 'درست');
      expect(hits, hasLength(2));
      expect(hits.first.text, contains('درست'));
      expect(hits.first.score, greaterThan(hits.last.score));
    });

    test('two unrelated Arabic words do not match', () {
      const corpus = <({String text, bool fromUser})>[
        (text: 'الجو بارد اليوم', fromUser: true),
      ];
      expect(scorer.rankSync(corpus, 'احب كرة القدم'), isEmpty);
    });

    test('an English near miss is still rejected', () {
      // The trigram version scored this 0.447 and shipped a false match.
      // Morphology has no opinion about Latin letters, which is the point.
      const corpus = <({String text, bool fromUser})>[
        (text: 'the brick wall', fromUser: true),
      ];
      expect(scorer.rankSync(corpus, 'trick'), isEmpty);
    });

    test('a synonym with a different root is not found, and that is honest',
        () {
      // Morphology is not meaning. This test exists so nobody "fixes" the
      // scorer by loosening it until unrelated words match: the pair below
      // needs an embedding model, and I-05 says so.
      const corpus = <({String text, bool fromUser})>[
        (text: 'انا مكتئب اليوم', fromUser: true),
      ];
      expect(scorer.rankSync(corpus, 'انا حزين'), isEmpty);
    });

    test('the score stays inside 0..1', () {
      const corpus = <({String text, bool fromUser})>[
        (text: 'الكتابة صعبة', fromUser: true),
        (text: 'كتبت رسالة طويلة امس', fromUser: true),
      ];
      for (final hit in scorer.rankSync(corpus, 'كتبت')) {
        expect(hit.score, greaterThanOrEqualTo(0.0));
        expect(hit.score, lessThanOrEqualTo(1.0));
      }
    });
  });

  group('bestScorer', () {
    test('picks the root scorer when no embedding model is installed', () {
      expect(bestScorer(), isA<RootScorer>());
      expect(bestScorer().isReady, isTrue);
    });

    test('names what actually ran', () {
      expect(describeScorer(bestScorer()), contains('root'));
    });

    test('the word scorer is never named as meaning', () {
      // The removed `EmbeddingScorer` reported "ranked by meaning" while
      // returning the lexical answer. Nothing the word scorer produces may
      // claim to be meaning-based, because that is the sentence a person
      // reads when deciding whether their download worked.
      expect(describeScorer(bestScorer()), isNot(contains('meaning')));
    });
  });

  group('describeRecall', () {
    test('says meaning is unavailable when no memory is in scope', () {
      final text = describeRecall();
      expect(text, contains('root'));
      expect(text, contains('unavailable'));
    });
  });

  group('recall end to end', () {
    test('ChatRecall finds a root paraphrase through the whole pipeline', () {
      // The point of the wiring: ChatRecall.rank is what ai_service calls, so
      // the mechanism has to be reachable from there and not only from the
      // scorer's own tests.
      const corpus = <({String text, bool fromUser})>[
        (text: 'الكتابة صعبة جدا هذه الايام', fromUser: true),
      ];
      final hits = ChatRecall.rank(corpus, 'كتبت رسالة');
      expect(hits, isNotEmpty);
    });
  });
}

