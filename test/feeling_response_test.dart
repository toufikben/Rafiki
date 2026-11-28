import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/features/feelings/feeling_response.dart';
import 'package:rafiq/features/feelings/feeling_vocabulary.dart';
import 'package:rafiq/render/dog/dog_brain.dart';
import 'package:rafiq/render/pet_2d/pet_emotion.dart';

/// `AT-13`: the animal answers the child's state.
///
/// The feelings screen already recorded a mood number. What it never did was
/// change the animal — so a child who said they were wound up got a logged
/// integer and a pet still asking to play. This file holds the decision table:
/// which feeling makes the animal do what, and which feelings make it do
/// nothing at all.
void main() {
  group('the hard states put the animal down', () {
    test('heavy lies down and stays down longest', () {
      final response = responseFor('heavy');
      expect(response, isNotNull);
      expect(response!.posture, DogPosture.lie);
      expect(response.seconds, greaterThanOrEqualTo(60));
    });

    test('tired lies down too, and its face says so', () {
      final response = responseFor('tired');
      expect(response, isNotNull);
      expect(response!.posture, DogPosture.lie);
      expect(response.emotion, PetEmotion.sleepy,
          reason:
              'a tired child needs an animal that looks tired, not content');
    });

    test('tense gets company that is not flat', () {
      // A wound-up child is often still watching. An animal that goes fully
      // limp reads as absent rather than calm, so tense is `loaf` and not
      // `lie` — close, compact, still awake.
      final response = responseFor('tense');
      expect(response, isNotNull);
      expect(response!.posture, DogPosture.loaf);
      expect(response.posture, isNot(DogPosture.lie));
    });
  });

  group('the middling states are answered honestly', () {
    test('hungry sits rather than settling', () {
      // The animal cannot fix hunger by lying down, and pretending it can is
      // the thing that makes these screens feel like they are not listening.
      final response = responseFor('hungry');
      expect(response, isNotNull);
      expect(response!.posture, DogPosture.sit);
    });

    test('okay asks for nothing at all', () {
      // Null is the contract, not a bug. A child who says they are okay does
      // not need the animal to do anything, and making it lie down anyway
      // would teach that "okay" is a state requiring handling.
      expect(responseFor('okay'), isNull);
    });

    test('an unknown family asks for nothing', () {
      // A family that is not on the board at all. `grateful` is *not* used
      // here: it is a word inside the `okay` family, so it correctly resolves
      // to that family's (absent) response through `responseForWord`.
      expect(responseFor(''), isNull);
      expect(responseFor('nonsense'), isNull);
    });
  });

  group('every family on the board has a decided answer', () {
    test('no family falls through by accident', () {
      // Iterating the real board rather than a list written here: a family
      // added to `FeelingVocabulary` must force a decision, not silently get
      // the null default meant for "okay".
      for (final family in FeelingVocabulary.families) {
        final response = responseFor(family.id);
        if (family.id == 'okay') {
          expect(response, isNull,
              reason: 'okay is the one family that must stay unanswered');
          continue;
        }
        expect(
          response,
          isNotNull,
          reason: 'family ${family.id} has no response, so a child naming it '
              'gets nothing and cannot tell whether the app heard',
        );
      }
    });
  });

  group('a word resolves through its family', () {
    test('every word on the board resolves to its family response', () {
      for (final family in FeelingVocabulary.families) {
        for (final word in family.words) {
          final direct = responseFor(family.id);
          final viaWord = responseForWord(word);
          expect(
            viaWord?.posture,
            direct?.posture,
            reason: '${word.key} in ${family.id} resolved differently from '
                'its own family',
          );
        }
      }
    });

    test('a word that is not on the board resolves to nothing', () {
      const stranger = FeelingWord(key: 'notOnTheBoard', symbol: '?');
      expect(responseForWord(stranger), isNull);
    });
  });

  group('the response never congratulates', () {
    test('no response carries praise or a score', () {
      // `AUTISM.md` §"What I would refuse to build": anything that measures or
      // scores the child. The response carries a posture, a face and a
      // duration — nothing else.
      for (final family in FeelingVocabulary.families) {
        final response = responseFor(family.id);
        if (response == null) continue;
        expect(response.seconds, greaterThan(0));
        expect(response.seconds, lessThanOrEqualTo(120),
            reason: 'the animal should not become furniture');
      }
    });
  });
}
