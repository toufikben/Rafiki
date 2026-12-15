import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/ai/voice_turn.dart';

/// Builds a frame of 16-bit PCM that looks like voiced speech: a low-frequency
/// wave with harmonics, which is what makes it cross zero at a moderate rate.
List<int> _voiced({int samples = 320, double amplitude = 0.25}) {
  return List<int>.generate(samples, (i) {
    final t = i / 16000.0;
    final wave = math.sin(2 * math.pi * 140 * t) +
        0.5 * math.sin(2 * math.pi * 280 * t) +
        0.25 * math.sin(2 * math.pi * 420 * t);
    return (wave / 1.75 * amplitude * 32767).round();
  });
}

/// A hiss: white noise at a comparable level. High zero-crossing rate, which is
/// the property that must keep it from counting as speech.
List<int> _noise({int samples = 320, double amplitude = 0.25, int seed = 7}) {
  final random = math.Random(seed);
  return List<int>.generate(
    samples,
    (_) => ((random.nextDouble() * 2 - 1) * amplitude * 32767).round(),
  );
}

/// Near-silence: a quiet room.
List<int> _quiet({int samples = 320}) => List<int>.filled(samples, 0);

void main() {
  group('VoiceTurn', () {
    test('a quiet room is not speech', () {
      final turn = VoiceTurn();
      for (var i = 0; i < 50; i++) {
        expect(turn.feed(_quiet()), isFalse);
      }
      expect(turn.isSpeaking, isFalse);
      expect(turn.shouldYield, isFalse);
    });

    test('voiced frames are recognised as speech', () {
      final turn = VoiceTurn();
      // Enough frames to pass both the minimum duration and the hangover.
      for (var i = 0; i < 20; i++) {
        turn.feed(_voiced());
      }
      expect(turn.isSpeaking, isTrue);
      expect(turn.shouldYield, isTrue);
    });

    test('noise at the same loudness is not speech', () {
      // This is the whole reason the score is not a loudness gate: a fan or a
      // hiss has the energy of a voice and must not silence the pet.
      final turn = VoiceTurn();
      for (var i = 0; i < 40; i++) {
        turn.feed(_noise());
      }
      expect(turn.isSpeaking, isFalse);
    });

    test('one loud frame cannot start a turn', () {
      final turn = VoiceTurn();
      turn.feed(_voiced());
      // minSpeechMs is 120 and one frame is 20 ms, so a single frame is not
      // enough. A door slam must not count as the person taking the floor.
      expect(turn.isSpeaking, isFalse);
    });

    test('a short gap between words does not end the turn', () {
      final turn = VoiceTurn();
      for (var i = 0; i < 20; i++) {
        turn.feed(_voiced());
      }
      expect(turn.isSpeaking, isTrue);
      // Two quiet frames = 40 ms, well inside the 600 ms hangover.
      turn.feed(_quiet());
      turn.feed(_quiet());
      expect(turn.isSpeaking, isTrue);
    });

    test('a long silence ends the turn', () {
      final turn = VoiceTurn();
      for (var i = 0; i < 20; i++) {
        turn.feed(_voiced());
      }
      expect(turn.isSpeaking, isTrue);
      // 600 ms hangover at 20 ms per frame is 30 frames.
      for (var i = 0; i < 35; i++) {
        turn.feed(_quiet());
      }
      expect(turn.isSpeaking, isFalse);
    });

    test('reset returns to the idle state', () {
      final turn = VoiceTurn();
      for (var i = 0; i < 20; i++) {
        turn.feed(_voiced());
      }
      expect(turn.isSpeaking, isTrue);
      turn.reset();
      expect(turn.isSpeaking, isFalse);
      expect(turn.level, 0);
    });

    test('a frame too short to judge scores zero', () {
      final turn = VoiceTurn();
      expect(turn.scoreFrame(const <int>[1, 2, 3]), 0);
    });

    test('the score stays inside 0..1', () {
      final turn = VoiceTurn();
      for (final frame in [_voiced(), _noise(), _quiet()]) {
        final score = turn.scoreFrame(frame);
        expect(score, greaterThanOrEqualTo(0.0));
        expect(score, lessThanOrEqualTo(1.0));
      }
    });
  });

  group('nextListeningLanguage', () {
    test('a pinned language is never overridden by a strong guess', () {
      expect(
        nextListeningLanguage(
          pinned: 'ar',
          guess: const SpeechLanguageGuess(tag: 'en', confidence: 0.99),
          fallback: 'ar',
        ),
        'ar',
      );
    });

    test('a decisive guess is followed when nothing is pinned', () {
      expect(
        nextListeningLanguage(
          pinned: null,
          guess: const SpeechLanguageGuess(tag: 'en', confidence: 0.9),
          fallback: 'ar',
        ),
        'en',
      );
    });

    test('a weak guess is ignored', () {
      expect(
        nextListeningLanguage(
          pinned: null,
          guess: const SpeechLanguageGuess(tag: 'en', confidence: 0.51),
          fallback: 'ar',
        ),
        'ar',
      );
    });

    test('no guess at all keeps the fallback', () {
      expect(
        nextListeningLanguage(pinned: null, guess: null, fallback: 'ar'),
        'ar',
      );
    });

    test('an empty pinned value counts as auto', () {
      expect(
        nextListeningLanguage(
          pinned: '',
          guess: const SpeechLanguageGuess(tag: 'en', confidence: 0.9),
          fallback: 'ar',
        ),
        'en',
      );
    });

    test('the decisive threshold is 0.8, not 0.5', () {
      expect(
        const SpeechLanguageGuess(tag: 'en', confidence: 0.79).isDecisive,
        isFalse,
      );
      expect(
        const SpeechLanguageGuess(tag: 'en', confidence: 0.8).isDecisive,
        isTrue,
      );
    });
  });

  group('guessLanguageFromScript', () {
    test('clear English is a decisive en guess', () {
      final guess = guessLanguageFromScript('Noor, jump!');
      expect(guess, isNotNull);
      expect(guess!.tag, 'en');
      expect(guess.isDecisive, isTrue);
    });

    test('clear Arabic is a decisive ar guess', () {
      final guess = guessLanguageFromScript('رفيق اقفز');
      expect(guess, isNotNull);
      expect(guess!.tag, 'ar');
      expect(guess.isDecisive, isTrue);
    });

    test('a short Latin command still counts', () {
      final guess = guessLanguageFromScript('sit');
      expect(guess?.tag, 'en');
    });

    test('too little evidence guesses nothing', () {
      expect(guessLanguageFromScript('ok'), isNull);
      expect(guessLanguageFromScript('؟!'), isNull);
      expect(guessLanguageFromScript(''), isNull);
      expect(guessLanguageFromScript('123'), isNull);
    });

    test('mixed scripts below 80% guess nothing', () {
      // 4 Latin letters against 4 Arabic letters: no clear winner.
      expect(guessLanguageFromScript('jump اجلس'), isNull);
    });

    test('a dominant script at exactly 80% is decisive', () {
      // 8 Latin + 2 Arabic letters = 0.8 share.
      final guess = guessLanguageFromScript('abcdefgh جل');
      expect(guess?.tag, 'en');
      expect(guess, isNotNull);
      expect(guess!.confidence, closeTo(0.8, 0.001));
      expect(guess.isDecisive, isTrue);
    });

    test('the guess feeds the policy: auto switches, pinned does not', () {
      final guess = guessLanguageFromScript('Noor, jump!');
      expect(
        nextListeningLanguage(pinned: null, guess: guess, fallback: 'ar'),
        'en',
      );
      expect(
        nextListeningLanguage(pinned: 'ar', guess: guess, fallback: 'en'),
        'ar',
      );
    });
  });

  group('speechChunks', () {
    test('a short reply is one chunk, whitespace normalised', () {
      expect(speechChunks('  Hello   there.  '), <String>['Hello there.']);
    });

    test('empty input yields no chunks', () {
      expect(speechChunks(''), isEmpty);
      expect(speechChunks('   '), isEmpty);
    });

    test('sentences pack up to the limit, then break', () {
      final chunks = speechChunks(
        'One two three. Four five six. Seven eight nine ten eleven.',
        maxChars: 20,
      );
      expect(chunks, <String>[
        'One two three.',
        'Four five six.',
        'Seven eight nine ten',
        'eleven.',
      ]);
    });

    test('an over-long sentence is packed by words', () {
      final chunks =
          speechChunks('alpha beta gamma delta epsilon zeta', maxChars: 12);
      expect(chunks, everyElement(predicate<String>((s) => s.length <= 12)));
      expect(chunks.join(' '), 'alpha beta gamma delta epsilon zeta');
    });

    test('Arabic sentence punctuation also breaks chunks', () {
      final chunks = speechChunks(
        'أهلاً بك يا صديقي! كيف حالك اليوم؟ أنا بخير شكراً.',
        maxChars: 20,
      );
      expect(chunks.length, greaterThan(1));
      expect(chunks.first, contains('أهلاً'));
    });
  });

  group('completedSentences', () {
    test('only punctuated sentences count; the tail stays pending', () {
      final done = completedSentences('Hello there. How are you');
      expect(done.length, 1);
      expect(done.single.sentence, 'Hello there.');
      expect(done.single.endIndex, 12);
    });

    test('a sentence at the very end of the buffer counts', () {
      final done = completedSentences('Hello there.');
      expect(done.single.sentence, 'Hello there.');
      expect(done.single.endIndex, 12);
    });

    test('resuming from an offset yields only what is new', () {
      final first = completedSentences('One. Two three');
      final next = completedSentences(
        'One. Two three. Four',
        from: first.single.endIndex,
      );
      expect(next.single.sentence, 'Two three.');
    });

    test('a decimal point is not a sentence ending', () {
      final done = completedSentences('Pi is about 3.14 today. Nice');
      expect(done.map((d) => d.sentence), <String>['Pi is about 3.14 today.']);
    });

    test('an ellipsis fires once, at its last dot', () {
      final done = completedSentences('Well... I think so. Maybe');
      expect(done.map((d) => d.sentence), <String>['Well...', 'I think so.']);
    });

    test('Arabic question marks end sentences', () {
      final done = completedSentences('كيف حالك؟ أنا بخير');
      expect(done.single.sentence, 'كيف حالك؟');
    });

    test('empty and punctuation-free text yield nothing', () {
      expect(completedSentences(''), isEmpty);
      expect(completedSentences('still talking'), isEmpty);
    });

    test('a long clause speaks before its sentence ends', () {
      // The whole point: first audio must not wait for the full stop when
      // the opening clause is already long enough to synthesise alone.
      final done = completedSentences(
        'The capital of Japan is Tokyo, and it is a huge city',
      );
      expect(done.single.sentence, 'The capital of Japan is Tokyo,');
    });

    test('a short clause does not fragment speech', () {
      final done = completedSentences('Well, hello there friend. Bye now');
      expect(
          done.map((d) => d.sentence), <String>['Well, hello there friend.']);
    });

    test('a clause just past the minimum speaks before the sentence ends', () {
      // 19 characters before the comma: below the old 20-char floor, above
      // the current 14 — first audio must not wait for the full stop.
      final done = completedSentences('Hello there friend, how are you');
      expect(done.single.sentence, 'Hello there friend,');
    });

    test('Arabic comma closes a long clause', () {
      final done =
          completedSentences('عاصمة اليابان هي طوكيو، وهي مدينة كبيرة');
      expect(done.single.sentence, 'عاصمة اليابان هي طوكيو،');
    });

    test('digit separators are not clause boundaries', () {
      final done = completedSentences(
        'Over 1,000,000 people live in the city. Nice',
      );
      expect(
        done.map((d) => d.sentence),
        <String>['Over 1,000,000 people live in the city.'],
      );
    });
  });
}
