import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/features/kids/emotion_quiz.dart';
import 'package:rafiq/features/kids/emotion_words.dart';
import 'package:rafiq/render/pet_2d/pet_emotion.dart';

/// `AT-12`: one question a day about what the animal's face is saying.
///
/// The skill is discrimination, and the two ways to destroy it are scoring and
/// correcting. Neither is in this file, and the tests say so explicitly rather
/// than leaving it to a comment.
void main() {
  group('one question a day, and only one', () {
    test('a fresh day produces a question', () {
      final q = questionForDay(dayKey: '2026-11-27', alreadyAsked: '');
      expect(q, isNotNull);
      expect(q!.choices, hasLength(3));
      expect(q.choices, contains(q.face));
    });

    test('the same day asked twice produces nothing the second time', () {
      // A question that can be summoned repeatedly is not a daily question, and
      // a child who can farm it learns the app is a slot machine.
      expect(
        questionForDay(dayKey: '2026-11-27', alreadyAsked: '2026-11-27'),
        isNull,
      );
    });

    test('a new day asks again', () {
      expect(
        questionForDay(dayKey: '2026-11-28', alreadyAsked: '2026-11-27'),
        isNotNull,
      );
    });

    test('an empty day key asks nothing', () {
      expect(questionForDay(dayKey: '', alreadyAsked: ''), isNull);
    });
  });

  group('the same day always asks the same question', () {
    test('ten calls on one day agree on the face and the choices', () {
      // Determinism, for the same reason `AT-10` exists: a child who reopens
      // the app in the evening must not be asked a different question about a
      // different face, which would read as the animal changing its mood to
      // spite them.
      final first = questionForDay(dayKey: '2026-11-27', alreadyAsked: '')!;
      for (var i = 0; i < 10; i++) {
        final again = questionForDay(dayKey: '2026-11-27', alreadyAsked: '')!;
        expect(again.face, first.face);
        expect(again.choices, first.choices);
      }
    });

    test('different days do not all ask the same face', () {
      // The opposite failure: a "daily" question that always asks about joy is
      // not practice, it is the same question with a new date.
      final faces = <PetEmotion>{};
      for (var d = 1; d <= 28; d++) {
        final key = '2026-11-${d.toString().padLeft(2, '0')}';
        faces.add(questionForDay(dayKey: key, alreadyAsked: '')!.face);
      }
      expect(faces.length, greaterThanOrEqualTo(4),
          reason: 'a month of days produced only ${faces.length} distinct '
              'faces, so the question is barely varying');
    });
  });

  group('the choices are honest', () {
    test('no word is offered twice', () {
      // A child who sees the same word in two buttons cannot answer the
      // question as asked, and would reasonably conclude the app is broken.
      for (var d = 1; d <= 60; d++) {
        final key = '2026-12-${(d % 28 + 1).toString().padLeft(2, '0')}';
        final q = questionForDay(dayKey: key, alreadyAsked: '')!;
        expect(q.choices.toSet(), hasLength(3),
            reason: 'duplicate choice on $key: ${q.choices}');
      }
    });

    test('the answer is not always in the same position', () {
      // Position learning would pass every other test here while teaching the
      // child nothing about faces.
      final positions = <int>{};
      for (var d = 1; d <= 28; d++) {
        final key = '2026-10-${d.toString().padLeft(2, '0')}';
        final q = questionForDay(dayKey: key, alreadyAsked: '')!;
        positions.add(q.choices.indexOf(q.face));
      }
      expect(positions.length, greaterThanOrEqualTo(2),
          reason: 'the correct answer sat in the same slot every day');
    });

    test('the distractors are never the face itself', () {
      for (var d = 1; d <= 28; d++) {
        final key = '2026-09-${d.toString().padLeft(2, '0')}';
        final q = questionForDay(dayKey: key, alreadyAsked: '')!;
        expect(q.choices.where((c) => c == q.face), hasLength(1));
      }
    });
  });

  group('only emotions whose faces are far apart', () {
    test('the quiz does not ask about near-pairs', () {
      // `annoyed`/`anger` and `content`/`calm` draw almost the same face.
      // Asking a child to tell them apart is asking them to fail at a
      // distinction the drawing itself barely makes.
      expect(quizEmotions, isNot(contains(PetEmotion.annoyed)));
      expect(quizEmotions, isNot(contains(PetEmotion.content)));
    });

    test('every quiz emotion has a word in both languages', () {
      // A face with no word cannot be a question: the child would be asked to
      // name something the app refuses to name.
      for (final emotion in quizEmotions) {
        expect(EmotionWords.forEmotion(emotion, arabic: false), isNotNull,
            reason: '$emotion has no English word');
        expect(EmotionWords.forEmotion(emotion, arabic: true), isNotNull,
            reason: '$emotion has no Arabic word');
      }
    });

    test('six emotions, not twelve', () {
      // `AUTISM.md` §8: fewer is the right answer if testing shows confusion.
      // Six is the deliberate starting point, and this test is what stops
      // someone "helpfully" widening it back to twelve.
      expect(quizEmotions, hasLength(6));
    });
  });

  group('the question can be answered in the child\'s language', () {
    test('a question whose words all exist is answerable', () {
      final q = questionForDay(dayKey: '2026-11-27', alreadyAsked: '')!;
      expect(
        isAnswerable(q,
            word: (e) => EmotionWords.forEmotion(e, arabic: false)),
        isTrue,
      );
      expect(
        isAnswerable(q, word: (e) => EmotionWords.forEmotion(e, arabic: true)),
        isTrue,
      );
    });

    test('a question with a missing word is not shown', () {
      // An option that renders as an empty button is worse than no question.
      final q = questionForDay(dayKey: '2026-11-27', alreadyAsked: '')!;
      expect(isAnswerable(q, word: (_) => null), isFalse);
    });
  });

  group('nothing here scores or corrects', () {
    final raw = File('lib/features/kids/emotion_quiz.dart').readAsStringSync();

    /// The file with comment lines removed.
    ///
    /// The scan has to read the *code*. The doc comment on this very file
    /// explains why a streak and a star are refused, so a naive `contains` on
    /// the whole file reports the explanation as the offence — a test that
    /// fails on its own documentation teaches everyone to delete the
    /// documentation.
    final code = raw
        .split('\n')
        .where((line) {
          final trimmed = line.trimLeft();
          return !trimmed.startsWith('//');
        })
        .join('\n');

    test('the code carries no score, streak or star', () {
      for (final banned in [
        'score',
        'streak',
        'star',
        'points',
        'correctCount',
      ]) {
        expect(
          code.toLowerCase().contains(banned),
          isFalse,
          reason: 'emotion_quiz.dart uses "$banned" outside a comment',
        );
      }
    });

    test('the file still explains why it refuses them', () {
      // The other half of the same rule: the scan above would also pass if
      // someone deleted the explanation, so the explanation is asserted too.
      expect(raw.contains('Scoring it'), isTrue);
      expect(raw.contains('Correcting it'), isTrue);
    });

    test('isCorrect exists but no widget path is required to use it', () {
      // The method is present so a caller *could* know, and its doc says it
      // must not be shown. A future screen that branches on it would be the
      // correction this design refuses.
      final screen = File('lib/features/kids/emotion_quiz_screen.dart');
      if (!screen.existsSync()) return;
      final body = screen.readAsStringSync();
      expect(body.contains('isCorrect'), isFalse,
          reason: 'the quiz screen branches on whether the child was right');
    });
  });

  group('the day key is the day the child is having', () {
    test('a date formats as yyyy-mm-dd with padding', () {
      expect(dayKeyFor(DateTime(2026, 1, 5)), '2026-01-05');
      expect(dayKeyFor(DateTime(2026, 11, 27)), '2026-11-27');
    });

    test('late evening and early morning are different days', () {
      // Local time, so a question asked at 23:00 is not re-asked at 00:01
      // because the app stored UTC.
      expect(dayKeyFor(DateTime(2026, 11, 27, 23, 59)),
          isNot(dayKeyFor(DateTime(2026, 11, 28, 0, 1))));
    });
  });
}
