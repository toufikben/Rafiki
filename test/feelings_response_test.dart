// The feelings board is the screen a child uses to say how they are, and the
// response rule is the only thing that changes the animal because of it. That
// rule is not cosmetic: `feeling_response.dart` documents a deliberate decision
// that the pet responds to the child's *state*, never to their *choice*, and
// that saying "okay" gets no response at all. Both halves can be broken by a
// well-meaning edit, and neither breaks a screen.
//
// The vocabulary is checked structurally too. The board is the input to the
// response lookup, and `responseForWord` walks it: a word that is not on any
// family's list is invisible to that lookup and would silently get no response,
// so the test asserts every word is reachable and every family that claims a
// response actually has words to trigger it.

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/features/feelings/feeling_response.dart';
import 'package:rafiq/features/feelings/feeling_vocabulary.dart';
import 'package:rafiq/render/dog/dog_brain.dart';
import 'package:rafiq/render/pet_2d/pet_emotion.dart';

void main() {
  group('the animal answers the state, not the choice', () {
    test('heavy and tired lie down flat', () {
      final heavy = responseFor('heavy')!;
      expect(heavy.posture, DogPosture.lie);
      expect(heavy.emotion, PetEmotion.content);

      final tired = responseFor('tired')!;
      expect(tired.posture, DogPosture.lie);
      expect(tired.emotion, PetEmotion.sleepy,
          reason: 'tired and content are not the same face');
    });

    test('tense sits compact, not flat', () {
      final tense = responseFor('tense')!;
      expect(tense.posture, DogPosture.loaf,
          reason: 'a wound-up child is still watching; fully limp reads as '
              'absent rather than calm');
      expect(tense.emotion, PetEmotion.calm);
    });

    test('hungry gets presence, because a pet cannot answer hunger', () {
      final hungry = responseFor('hungry')!;
      expect(hungry.posture, DogPosture.sit);
      expect(hungry.emotion, PetEmotion.curious);
    });

    test('"okay" and "grateful" get nothing, and null is the answer', () {
      // The documented contract. A pet that lies down when a child says they
      // are fine teaches that "okay" is a problem to be managed.
      expect(responseFor('okay'), isNull);
      expect(responseFor('grateful'), isNull);
      // And an unknown family says nothing rather than guessing.
      expect(responseFor('not-a-family'), isNull);
      expect(responseFor(''), isNull);
    });

    test('the animal never celebrates the answer', () {
      // "No praise, no good job telling me, no score." The strongest signal
      // the pet has is joy, and no feeling may map to it.
      for (final family in FeelingVocabulary.families) {
        final response = responseFor(family.id);
        if (response == null) continue;
        expect(
          response.emotion,
          isNot(PetEmotion.joy),
          reason: '${family.id} praises the child for answering',
        );
      }
    });

    test('a settle is long enough to be company, short enough to leave', () {
      for (final family in FeelingVocabulary.families) {
        final response = responseFor(family.id);
        if (response == null) continue;
        expect(response.seconds, greaterThanOrEqualTo(20),
            reason: '${family.id} settles for less than a breath');
        expect(response.seconds, lessThanOrEqualTo(180),
            reason: '${family.id} turns the animal into furniture');
      }
    });
  });

  group('the board and the lookup agree', () {
    test('every word resolves to its family response', () {
      for (final family in FeelingVocabulary.families) {
        for (final word in family.words) {
          expect(
            responseForWord(word),
            responseFor(family.id),
            reason: '${word.key} does not resolve to ${family.id}',
          );
        }
      }
    });

    test('every word key is unique across the whole board', () {
      // A duplicate key makes one of the two words unreachable by
      // `responseForWord`, which scans family by family and takes the first
      // match.
      final seen = <String>{};
      for (final family in FeelingVocabulary.families) {
        for (final word in family.words) {
          expect(
            seen.add(word.key),
            isTrue,
            reason: '${word.key} appears more than once on the board',
          );
        }
      }
    });

    test('every family that claims a response has words to trigger it', () {
      const responded = {'heavy', 'tired', 'tense', 'hungry'};
      for (final id in responded) {
        final family =
            FeelingVocabulary.families.firstWhere((f) => f.id == id);
        expect(family.words, isNotEmpty,
            reason: '$id has a response but no word reaches it');
      }
    });

    test('every family id is unique', () {
      final ids = FeelingVocabulary.families.map((f) => f.id).toList();
      expect(ids.toSet().length, ids.length);
    });
  });
}
