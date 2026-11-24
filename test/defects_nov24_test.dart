import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/ai/chat_fallback_policy.dart';
import 'package:rafiq/ai/chat_language.dart';
import 'package:rafiq/core/models/behavior_type.dart';
import 'package:rafiq/core/models/pet_state.dart';
import 'package:rafiq/engine/behavior_engine.dart';
import 'package:rafiq/render/dog/dog_brain.dart';
import 'package:rafiq/render/dog/dog_rig.dart';

/// Four defects reported from the device on 2026-11-24, each with the test that
/// fails if the defect comes back.
///
/// The rule these are written to: a test that only asserts a number passes over
/// dead code. Each one below reaches the *behaviour* that was wrong — the reply
/// a person would actually have read, the target the animal actually walks to,
/// the head actually drawn.
void main() {
  PetState cat() => PetState()
    ..name = 'gatto'
    ..species = 'cat'
    ..birthDate = DateTime.now();

  group('the pet answers about the message, not about its letters', () {
    test('"this is great" is not a question about food', () {
      // 'eat' is inside "great". The old substring match answered a compliment
      // with "I am full and happy!" because it saw the letters e-a-t.
      final reply = ChatFallbackPolicy.respond(
        pet: cat(),
        text: 'this is great',
      );
      expect(reply.toLowerCase(), isNot(contains('full')));
    });

    test('"snap out of it" is not a request for a nap', () {
      final reply = ChatFallbackPolicy.respond(
        pet: cat(),
        text: 'snap out of it',
      );
      expect(reply.toLowerCase(), isNot(contains('nap')));
    });

    test('"within a thin margin" is not a greeting', () {
      // 'hi ' used to sit inside "this " and "thin ".
      final reply = ChatFallbackPolicy.respond(
        pet: cat(),
        text: 'within a thin margin',
      );
      expect(reply.toLowerCase(), isNot(contains('hello')));
    });

    test('but a real greeting still greets', () {
      final reply = ChatFallbackPolicy.respond(pet: cat(), text: 'hi');
      expect(reply.toLowerCase(), contains('hello'));
    });

    test('and a real question about food still answers about food', () {
      final reply = ChatFallbackPolicy.respond(
        pet: cat(),
        text: 'are you hungry?',
      );
      expect(reply.toLowerCase(), anyOf(contains('full'), contains('hungry')));
    });

    test('a real sleep request still reads as sleep', () {
      final reply = ChatFallbackPolicy.respond(
        pet: cat(),
        text: 'time to sleep',
      );
      expect(reply.toLowerCase(), anyOf(contains('nap'), contains('sleep')));
    });
  });

  group('the animal goes to its toy when it decides to play', () {
    PetState walker() => PetState()
      ..name = 'p'
      ..species = 'cat'
      ..birthDate = DateTime.now()
      ..posX = 100
      ..posY = 300;

    test('playing targets the toy, not a random patch of floor', () {
      final engine = BehaviorEngine(random: _FixedRandom());
      const toy = Offset(40, 90);
      // One forced playing tick: `force` is how the app asks for play, and the
      // target it returns is where `movePet` will walk the animal.
      engine.force(BehaviorType.playing, const Duration(seconds: 5));
      final decision = engine.tick(
        walker(),
        const Duration(milliseconds: 16),
        Offset.zero,
        toyAt: toy,
      );

      expect(decision.targetX, toy.dx);
      expect(decision.targetY, toy.dy);
    });

    test('a rolling ball is followed, not cached', () {
      final engine = BehaviorEngine(random: _FixedRandom());
      engine.force(BehaviorType.playing, const Duration(seconds: 5));
      engine.tick(
        walker(),
        const Duration(milliseconds: 16),
        Offset.zero,
        toyAt: const Offset(10, 20),
      );
      final second = engine.tick(
        walker(),
        const Duration(milliseconds: 16),
        Offset.zero,
        toyAt: const Offset(200, 400),
      );
      expect(second.targetX, 200);
      expect(second.targetY, 400);
    });

    test('nothing else is dragged to the toy', () {
      final engine = BehaviorEngine(random: _FixedRandom());
      final pet = walker()..posX = 175;
      engine.force(BehaviorType.walking, const Duration(seconds: 5));
      final decision = engine.tick(
        pet,
        const Duration(milliseconds: 16),
        Offset.zero,
        toyAt: const Offset(40, 90),
      );
      expect(decision.targetX, isNot(40));
    });
  });

  group('a young animal is not just a big head', () {
    test('the newborn head is a real puppy ratio, not 1.59x', () {
      final baby = SpeciesProportions.of(PetKind.dog).at(0);
      final adult = SpeciesProportions.of(PetKind.dog).at(1);
      // Real puppies run about 1.25x the adult head per unit of body. The old
      // curve compounded to 1.42 on top of the base scale.
      expect(baby.headScale / adult.headScale, lessThan(1.35));
    });

    test('a newborn head still reads as oversized', () {
      final baby = SpeciesProportions.of(PetKind.dog).at(0);
      final adult = SpeciesProportions.of(PetKind.dog).at(1);
      expect(baby.headScale, greaterThan(adult.headScale));
      expect(baby.headScale / adult.headScale, greaterThan(1.15));
    });

    test('the head is carried clear of the ground at every age', () {
      // The head's centre sits at `shoulderH + headH` above the ground, and the
      // skull is a circle of radius 25 * headScale. When the second exceeds the
      // first the head is drawn through the floor. This is measured on the real
      // table rather than on numbers copied into the test, so a change to any of
      // the three curves is caught here.
      for (final kind in PetKind.values) {
        final base = PostureTargets.tableFor(kind)[DogPosture.stand]!;
        final adult = SpeciesProportions.of(kind);
        for (var i = 0; i <= 10; i++) {
          final g = i / 10;
          final p = adult.at(g);
          final grown = g >= 0.999
              ? base
              : base.juvenileWithHead(
                  legs: p.frontUpper / adult.frontUpper,
                  torso: p.bodyScale,
                  headScale: p.headScale,
                  adultHeadScale: adult.headScale,
                );
          final radius = DogProportions.headBaseRadius * p.headScale;
          final centreAboveGround = grown.shoulderH + grown.headH;
          expect(
            centreAboveGround - radius,
            greaterThan(0),
            reason: '$kind at growth $g: chin is '
                '${(centreAboveGround - radius).toStringAsFixed(1)} below the '
                'floor',
          );
        }
      }
    });
  });

  group('the language of the reply follows the language spoken', () {
    test('Arabic is detected however the app is displayed', () {
      expect(ChatLanguageDetector.detect('تعال'), ChatLanguage.arabic);
      expect(ChatLanguageDetector.detect('come here'), ChatLanguage.english);
    });

    test('a mixed sentence is decided by which script dominates', () {
      // Latin here is 4 letters ("okay") against 11 Arabic, so Arabic wins.
      // The tie case is deliberately not asserted: `detect` returns `unknown`
      // for an even split, and `languageFor` then falls back to the user's
      // setting, which is the intended behaviour rather than a coin toss.
      expect(
        ChatLanguageDetector.detect('okay صباح الخير يا صديقي'),
        ChatLanguage.arabic,
      );
    });

    test('a command in a script the app is not displayed in still detects', () {
      // The app was in English when "تعال" was said; the reply must be Arabic.
      // The detector is what `_spokenLocalizations` keys off, so this is the
      // decision that used to be made from the wrong source.
      expect(
        ChatLanguageDetector.detect('تعال يا gatto'),
        ChatLanguage.arabic,
      );
    });

    test('the app no longer asks the display locale which language to answer',
        () {
      // A source-text test because the wrong version compiled and looked right:
      // it read `Localizations.localeOf(context)`, which is the menus' language.
      // Two sites did this — the joke in `_onHeard` and the reply builder — and
      // only the second was obvious from reading the screen.
      final source =
          File('lib/features/home/home_screen.dart').readAsStringSync();
      // Scoped to the reply handlers only. `_trainByVoice` legitimately reads
      // the locale: that is which language the *recogniser* listens in, and it
      // should follow the menus rather than a transcript it has not heard yet.
      final start = source.indexOf('Future<void> _onHeard(');
      final end = source.indexOf('// --- Tricks by voice');
      expect(start, greaterThan(-1));
      expect(end, greaterThan(start));
      final voiceHandlers = source.substring(start, end);
      expect(
        voiceHandlers.contains('localeOf(context)'),
        isFalse,
        reason: 'the reply language must come from the transcript, not the UI',
      );
      expect(voiceHandlers.contains('_spokenLocalizations'), isTrue);
    });
  });
}

/// A deterministic Random for the engine: every roll is 0.5, so the behaviour
/// chosen is stable and the test cannot flake on a random draw.
class _FixedRandom implements Random {
  @override
  bool nextBool() => true;
  @override
  double nextDouble() => 0.5;
  @override
  int nextInt(int max) => max ~/ 2;
}
