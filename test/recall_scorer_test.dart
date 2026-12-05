import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/ai/chat_language.dart';
import 'package:rafiq/ai/chat_memory.dart';
import 'package:rafiq/ai/recall_scorer.dart';
import 'package:rafiq/ai/root_scorer.dart';

/// The lexical recall path, which is what runs when the root scorer finds
/// nothing.
///
/// `test/root_scorer_test.dart` proves the Arabic root mechanism and the
/// shipped `RootScorer`. This file pins the other half: the tokenizer, the
/// bounded fuzzy matcher, and the ranking that decides what the pet quotes
/// back. None of it was covered, and all of it is the difference between the
/// pet remembering "my exam was hard" and forgetting it because the question
/// was asked with different words.
void main() {
  /// A memory line the pet can quote back.
  ChatMessage chatLine(String text) => ChatMessage(fromUser: true, text: text);

  group('RecallTokenizer', () {
    test('the article and the conjunction come off', () {
      // normalize folds "ة" to "ه", so the stem keeps the folded spelling.
      expect(RecallTokenizer.tokens('المدرسة'), ['مدرسه']);
      expect(RecallTokenizer.tokens('بالمدرسة'), ['مدرسه']);
      expect(RecallTokenizer.tokens('ومدرسة'), ['مدرسه']);
    });

    test('a one-letter proclitic only comes off when five letters survive', () {
      // "ب" + "بحر" is the preposition, and the word is long enough to spare it.
      expect(RecallTokenizer.tokens('بالبحر'), ['بحر']);
      // "بحر" is three letters: stripping "ب" would leave "حر" and collide
      // with the word for heat. This is the boundary `ArabicRoot` measured.
      expect(RecallTokenizer.tokens('بحر'), ['بحر']);
      // At five survivors the single letter is still a clitic: "و" + "مدرسه".
      expect(RecallTokenizer.tokens('ومدرسه'), ['مدرسه']);
    });

    test('a root letter is never taken for a preposition', () {
      // "كتاب" is a whole word, not "ك" + "تاب". The first version of this
      // tokenizer required only two survivors and reduced it to "تاب",
      // after which the book stopped matching any sentence about it.
      expect(RecallTokenizer.tokens('الكتاب'), ['كتاب']);
      expect(RecallTokenizer.tokens('كتابي'), ['كتابي']);
      // "كتبت" is "I wrote", not "ك" + "بت".
      expect(RecallTokenizer.tokens('كتبت'), ['كتبت']);
    });

    test('a three-letter word keeps every letter', () {
      expect(RecallTokenizer.tokens('بحب'), ['بحب']);
    });

    test('stop words are dropped in both languages', () {
      expect(RecallTokenizer.tokens('the water is on the table'),
          ['water', 'table']);
      expect(RecallTokenizer.tokens('في المدرسة مع كتاب'), ['مدرسه', 'كتاب']);
    });

    test('a duplicated word is counted once', () {
      expect(RecallTokenizer.tokens('water water water'), ['water']);
    });

    test('one-letter words are dropped', () {
      expect(RecallTokenizer.tokens('a b cd go'), ['cd', 'go']);
    });

    test('punctuation and diacritics do not survive', () {
      expect(RecallTokenizer.tokens('water!!!  ☀️'), ['water']);
      expect(RecallTokenizer.tokens('مَدْرَسَة'), ['مدرسه']);
    });

    test('an empty or punctuation-only message has no tokens', () {
      expect(RecallTokenizer.tokens(''), isEmpty);
      expect(RecallTokenizer.tokens('!!! ???'), isEmpty);
    });

    test('order is preserved and the first match wins', () {
      expect(
        RecallTokenizer.tokens('water table soup water'),
        ['water', 'table', 'soup'],
      );
    });
  });

  group('LexicalScorer', () {
    const scorer = LexicalScorer();

    /// A candidate list carrying what it holds, the way `ChatMemory` does.
    List<({String text, bool fromUser})> candidates(List<String> lines) =>
        <({String text, bool fromUser})>[
          for (var i = 0; i < lines.length; i++)
            (text: lines[i], fromUser: i.isEven),
        ];

    test('a message that is contained verbatim scores one', () {
      final hits = scorer.rankSync(
        candidates(['my exam tomorrow is hard']),
        'exam',
      );
      expect(hits, hasLength(1));
      expect(hits.single.score, 1.0);
      expect(hits.single.fromUser, isTrue);
    });

    test('a longer message that contains the question still scores one', () {
      // Normalised by the query, not by the candidate: this is the documented
      // behaviour that lets a three-word question match a long message.
      final hits = scorer.rankSync(
        candidates(['i was up all night because my exam tomorrow is hard']),
        'exam',
      );
      expect(hits.single.score, 1.0);
    });

    test('an exact word outranks a fuzzy one', () {
      final hits = scorer.rankSync(
        candidates([
          'i remembred our walk',
          'i remembered our walk',
        ]),
        'remembered',
      );
      expect(hits, hasLength(2));
      expect(hits.first.text, 'i remembered our walk');
      expect(hits.last.text, 'i remembred our walk');
      expect(hits.first.score, greaterThan(hits.last.score));
      // The fuzzy match is worth 0.72 of an exact one, by design.
      expect(hits.last.score, closeTo(0.72, 0.001));
    });

    test('a misspelt word is still found', () {
      final hits = scorer.rankSync(
        candidates(['the pressure of work']),
        'presure',
      );
      expect(hits, hasLength(1));
      expect(hits.single.score, closeTo(0.72, 0.001));
    });

    test('a word with a different first letter never matches fuzzily', () {
      // One edit apart, but a different word: shipping and whipping. The
      // first-letter guard is the cheapest thing that keeps the fuzzy matcher
      // from inventing memories.
      expect(
        scorer.rankSync(candidates(['shipping on friday']), 'whipping'),
        isEmpty,
      );
    });

    test('a short word never matches fuzzily', () {
      // Four letters is a whole different word: work/word, upset/upsets at
      // that length would be a collision, not a typo.
      expect(
        scorer.rankSync(candidates(['word of the day']), 'work'),
        isEmpty,
      );
      expect(
        scorer.rankSync(candidates(['قلب واحد']), 'كلب'),
        isEmpty,
      );
    });

    test('a length gap the edit budget cannot bridge does not match', () {
      expect(
        scorer.rankSync(candidates(['a category of thing']), 'cat'),
        isEmpty,
      );
    });

    test('an Arabic paraphrase with the same words still ranks', () {
      // Proclitics are stripped, so the article on either side does not matter.
      final hits = scorer.rankSync(
        candidates(['المدرسة بعيدة']),
        'بالمدرسة',
      );
      expect(hits, hasLength(1));
      expect(hits.single.score, 1.0);
    });

    test('a word the question spelled with a clitic still matches', () {
      // Both sides are stripped the same way, so "بالكتاب" and "الكتاب"
      // collapse onto "كتاب" without either being reduced to a root.
      final hits = scorer.rankSync(
        candidates(['الكتاب على الطاولة']),
        'بالكتاب',
      );
      expect(hits, hasLength(1));
      expect(hits.single.score, 1.0);
    });

    test('a line with no overlap is not returned', () {
      expect(
        scorer.rankSync(candidates(['the soup was cold']), 'exam'),
        isEmpty,
      );
    });

    test('the limit is respected, best first', () {
      final hits = scorer.rankSync(
        candidates([
          'exam',
          'exam tomorrow',
          'exam tomorrow is hard and i am not ready',
        ]),
        'exam tomorrow',
        limit: 2,
      );
      expect(hits, hasLength(2));
      expect(hits.first.score, greaterThanOrEqualTo(hits.last.score));
      expect(hits.first.text, 'exam tomorrow');
    });

    test('a partial match is dropped below the floor', () {
      // "exam" is in two of three lines (weight 2.0) and "pressure" in one
      // (2.5): a line holding only half the question scores 0.44, and a line
      // holding the other half 0.56. Both are real matches, and both are
      // below a 0.9 floor -- the floor is what stops the pet quoting a line
      // that answers a different question.
      final list = candidates(['exam', 'exam', 'pressure diary']);
      expect(
          scorer.rankSync(list, 'exam pressure', minimumScore: 0.9), isEmpty);
      final kept = scorer.rankSync(list, 'exam pressure', limit: 3);
      expect(kept, hasLength(3));
      expect(kept.first.text, 'pressure diary');
      expect(kept[1].text, 'exam');
      expect(kept.first.score, closeTo(0.556, 0.001));
      expect(kept[1].score, closeTo(0.444, 0.001));
    });

    test('a query with no usable words returns nothing', () {
      expect(scorer.rankSync(candidates(['water']), 'the and of'), isEmpty);
      expect(scorer.rankSync(candidates(['water']), '!!!'), isEmpty);
    });

    test('no candidates returns nothing', () {
      expect(scorer.rankSync(const [], 'exam'), isEmpty);
    });

    test('a query word that is nowhere scores zero, not a floor value', () {
      // The absent word carries no weight at all, so one matching word out
      // of two is a full score. This is why the floor, not the average, has
      // to decide what is worth quoting.
      final hits = scorer.rankSync(candidates(['exam']), 'exam pressure');
      expect(hits, hasLength(1));
      expect(hits.single.score, 1.0);
    });

    test('the async surface returns the same ranking', () async {
      final async = await scorer.rank(candidates(['my exam']), 'exam');
      final sync = scorer.rankSync(candidates(['my exam']), 'exam');
      expect(async.single.score, sync.single.score);
      expect(async.single.index, sync.single.index);
    });

    test('a lexical scorer is always ready', () {
      expect(scorer.isReady, isTrue);
    });

    test('tied hits keep index order', () {
      final hits = scorer.rankSync(
        candidates(['exam one', 'exam two', 'exam three']),
        'exam',
        limit: 3,
      );
      expect(hits.map((h) => h.index), [0, 1, 2]);
      expect(hits.map((h) => h.score), everyElement(1.0));
    });
  });

  group('recalledNoteLines', () {
    test('an English quote names the person, not a machine', () {
      final lines = recalledNoteLines(
        [chatLine('my exam is tomorrow')],
        english: true,
      );
      expect(lines, hasLength(1));
      expect(lines.single, contains('my exam is tomorrow'));
      expect(lines.single, contains('earlier your person told you'));
    });

    test('the Arabic line uses the Arabic comma separator', () {
      final lines = recalledNoteLines(
        [chatLine('امتحاني غدا'), chatLine('لست جاهزا')],
        english: false,
      );
      expect(lines, hasLength(1));
      expect(lines.single, contains('سبق أن قال لك صاحبك'));
      // The separator is the Arabic comma, not a space and not ASCII ",".
      expect(lines.single, contains('،'));
      expect(lines.single, isNot(contains(',')));
    });

    test('nothing to quote produces no line at all', () {
      expect(recalledNoteLines([], english: true), isEmpty);
      expect(recalledNoteLines([], english: false), isEmpty);
    });
  });

  group('languageOfLine', () {
    test('Arabic and English are told apart by script', () {
      expect(languageOfLine('امتحاني غدا'), ChatLanguage.arabic);
      expect(languageOfLine('my exam is tomorrow'), ChatLanguage.english);
    });

    test('an equal count is honestly unknown, not guessed', () {
      // One Arabic letter and one Latin letter: neither script wins.
      expect(languageOfLine('a ر'), ChatLanguage.unknown);
      // Two against one is a decision, not a guess.
      expect(languageOfLine('ab ر'), ChatLanguage.english);
      expect(languageOfLine('a رب'), ChatLanguage.arabic);
    });
  });

  group('describeScorer', () {
    test('a root scorer says root, and does not claim meaning', () {
      expect(describeScorer(const RootScorer()), contains('root'));
      expect(describeScorer(const RootScorer()), isNot(contains('meaning')));
    });

    test('a lexical scorer says lexical and Arabic-aware', () {
      final text = describeScorer(const LexicalScorer());
      expect(text, contains('lexical'));
      expect(text, contains('Arabic'));
      expect(text, isNot(contains('meaning')));
    });
  });
}
