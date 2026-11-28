import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/features/feelings/feeling_vocabulary.dart';

/// The feeling vocabulary and the number it produces for the diary.
///
/// The rule this file defends: the words are allowed to be many, but the
/// diary's number is derived from the family, never invented per word.
void main() {
  group('shape', () {
    test('twenty words across five families', () {
      expect(FeelingVocabulary.families, hasLength(5));
      expect(FeelingVocabulary.allWords, hasLength(20));
    });

    test('every family has four words', () {
      for (final family in FeelingVocabulary.families) {
        expect(family.words, hasLength(4),
            reason: '${family.id} has ${family.words.length}');
      }
    });

    test('every word has a symbol and a key', () {
      for (final word in FeelingVocabulary.allWords) {
        expect(word.key.trim(), isNotEmpty);
        expect(word.symbol.trim(), isNotEmpty,
            reason: '${word.key} has no picture');
      }
    });

    test('no word key appears twice', () {
      // A duplicate is two tiles that look different and store the same value,
      // so the diary's history cannot tell them apart afterwards.
      final keys = FeelingVocabulary.allWords.map((w) => w.key).toList();
      expect(keys.toSet(), hasLength(keys.length));
    });

    test('family ids are unique', () {
      final ids = FeelingVocabulary.families.map((f) => f.id).toList();
      expect(ids.toSet(), hasLength(ids.length));
    });
  });

  group('relations', () {
    test('every word belongs to exactly one family', () {
      for (final word in FeelingVocabulary.allWords) {
        expect(FeelingVocabulary.familyOf(word.key), isNotNull,
            reason: '${word.key} has no family');
      }
    });

    test('an unknown word has no family rather than a wrong one', () {
      expect(FeelingVocabulary.familyOf('feelingInvented'), isNull);
    });

    test('needs are read from the word, not from the family', () {
      // "sad" and "angry" are both intense and need different things.
      expect(FeelingVocabulary.needsFor('feelingSad'),
          contains(FeelingNeed.company));
      expect(FeelingVocabulary.needsFor('feelingAngry'),
          contains(FeelingNeed.move));
    });

    test('a word nobody knows needs nothing', () {
      expect(FeelingVocabulary.needsFor('feelingInvented'), isEmpty);
    });

    test('being all right needs nothing', () {
      // The most important empty list in the file: a person who says "calm"
      // must not be handed a chore.
      for (final key in [
        'feelingCalm',
        'feelingOkay',
        'feelingGrateful',
        'feelingHopeful',
      ]) {
        expect(FeelingVocabulary.needsFor(key), isEmpty, reason: key);
      }
    });

    test('a hard feeling always offers something, or nothing at all', () {
      // Never a wrong suggestion: "sad" is not fixed by a drink of water.
      for (final key in [
        'feelingSad',
        'feelingAnxious',
        'feelingOverwhelmed'
      ]) {
        final needs = FeelingVocabulary.needsFor(key);
        expect(needs, isNotEmpty, reason: key);
        expect(needs, isNot(contains(FeelingNeed.water)), reason: key);
      }
    });
  });

  group('the diary number', () {
    test('a heavy day is the lowest the diary stores', () {
      expect(
        FeelingNote(wordKey: 'feelingSad', at: DateTime(2026, 1, 1)).moodValue,
        0,
      );
    });

    test('an all-right day is the highest', () {
      expect(
        FeelingNote(wordKey: 'feelingCalm', at: DateTime(2026, 1, 1)).moodValue,
        4,
      );
    });

    test('every value is inside the range the diary accepts', () {
      // `MoodEntry.fromJson` clamps to 0..4; a value outside it would be
      // silently rewritten on the next load and the reading lost.
      for (final word in FeelingVocabulary.allWords) {
        final value =
            FeelingNote(wordKey: word.key, at: DateTime(2026)).moodValue;
        expect(value, inInclusiveRange(0, 4), reason: word.key);
      }
    });

    test('the same family always gives the same number', () {
      // The mapping is by family, not by word: "angry" and "grateful" are both
      // intense, and ranking one above the other is not the app's call.
      for (final family in FeelingVocabulary.families) {
        final values = family.words
            .map((w) =>
                FeelingNote(wordKey: w.key, at: DateTime(2026)).moodValue)
            .toSet();
        expect(values, hasLength(1), reason: family.id);
      }
    });

    test('an unknown word lands in the middle, not at the bottom', () {
      // A word from a future build must not be recorded as the worst day.
      expect(
        FeelingNote(wordKey: 'feelingFromTheFuture', at: DateTime(2026))
            .moodValue,
        3,
      );
    });

    test('the families are ordered from heavy to all right', () {
      int valueOf(String id) => FeelingNote(
            wordKey: FeelingVocabulary.families
                .firstWhere((f) => f.id == id)
                .words
                .first
                .key,
            at: DateTime(2026),
          ).moodValue;
      expect(valueOf('heavy'), lessThan(valueOf('tense')));
      expect(valueOf('tense'), lessThanOrEqualTo(valueOf('okay')));
      expect(valueOf('okay'), 4);
    });
  });

  group('the note', () {
    test('keeps what was chosen and when', () {
      final note = FeelingNote(
        wordKey: 'feelingTired',
        at: DateTime(2026, 5, 4, 9, 30),
        needs: const [FeelingNeed.rest],
        note: 'did not sleep',
      );
      expect(note.wordKey, 'feelingTired');
      expect(note.at.hour, 9);
      expect(note.needs.single, FeelingNeed.rest);
      expect(note.note, 'did not sleep');
    });

    test('an empty note is allowed', () {
      // Making someone write a sentence after they said they feel awful is the
      // wrong trade.
      final note = FeelingNote(wordKey: 'feelingNumb', at: DateTime(2026));
      expect(note.note, isEmpty);
      expect(note.needs, isEmpty);
    });
  });
}
