import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/ai/chat_fallback_policy.dart';
import 'package:rafiq/core/models/pet_state.dart';

/// `AT-10`: in kids mode the same input gives the same reply.
///
/// `AUTISM.md` lists this as already true, on the grounds that kids mode sets
/// `useModel: false` and therefore never reaches the model. That is half the
/// story: the *fallback* was not deterministic either. It chose its joke with
/// `_random.nextInt`, so a child who asked the same thing twice got two
/// different jokes — unpredictability introduced by the very path that exists
/// to be predictable.
///
/// This file holds both halves: stable mode is stable, and normal mode is still
/// allowed to vary. A fix that made every reply fixed for everyone would have
/// taken something from adults to give it to children.
void main() {
  PetState pet({String name = 'رفيق'}) => PetState()
    ..name = name
    ..hunger = 0.8
    ..energy = 0.8
    ..happiness = 0.8;

  group('stable mode repeats itself exactly', () {
    test('the same joke question gets the same joke', () {
      // Thirty calls, not two: with three jokes a random pick repeats by chance
      // about a third of the time, so a single comparison would pass against
      // the broken code. Thirty identical answers cannot come from
      // `nextInt(3)`.
      final answers = <String>{};
      for (var i = 0; i < 30; i++) {
        answers.add(
          ChatFallbackPolicy.respond(
            pet: pet(),
            text: 'tell me a joke',
            stable: true,
          ),
        );
      }
      expect(answers, hasLength(1),
          reason: 'stable mode gave ${answers.length} different replies to the '
              'same question');
    });

    test('the same Arabic joke question gets the same joke', () {
      final answers = <String>{};
      for (var i = 0; i < 30; i++) {
        answers.add(
          ChatFallbackPolicy.respond(
            pet: pet(),
            text: 'قل لي نكتة',
            stable: true,
          ),
        );
      }
      expect(answers, hasLength(1));
    });

    test('a different question still gets a different answer', () {
      // Stability is not "one reply for everything": a child who says hello
      // must not be told a joke. If this failed, the feature would be a single
      // canned line, which is its own kind of broken.
      final joke = ChatFallbackPolicy.respond(
        pet: pet(),
        text: 'tell me a joke',
        stable: true,
      );
      final greeting = ChatFallbackPolicy.respond(
        pet: pet(),
        text: 'hello',
        stable: true,
      );
      expect(joke, isNot(greeting));
    });

    test('every question kind is stable, not just the joke', () {
      // The joke was the one with a random pick, but the test is written over
      // the whole surface so a future random choice cannot be added to one of
      // these branches unnoticed.
      const questions = [
        'tell me a joke',
        'hello',
        'I love you',
        'are you hungry',
        'I had an exam today',
        'my name is Sami',
        'I like football',
        'tell me something',
      ];
      for (final question in questions) {
        final first = ChatFallbackPolicy.respond(
          pet: pet(),
          text: question,
          stable: true,
        );
        for (var i = 0; i < 10; i++) {
          expect(
            ChatFallbackPolicy.respond(
              pet: pet(),
              text: question,
              stable: true,
            ),
            first,
            reason: '"$question" changed its answer between calls',
          );
        }
      }
    });
  });

  group('normal mode is still allowed to vary', () {
    test('a joke may differ between calls', () {
      // Not an assertion that it *must* differ on any one run — that would be
      // flaky against a fair coin. Thirty calls with three jokes: the chance of
      // all thirty landing on the same one is 3 * (1/3)^30, which is not a risk
      // worth guarding against.
      final answers = <String>{};
      for (var i = 0; i < 30; i++) {
        answers.add(
          ChatFallbackPolicy.respond(pet: pet(), text: 'tell me a joke'),
        );
      }
      expect(answers.length, greaterThan(1),
          reason: 'normal mode lost its variety when stable mode was added');
    });
  });

  group('the clock is injectable so the follow-up branch is testable', () {
    test('no memory means no follow-up, whatever the time', () {
      final reply = ChatFallbackPolicy.respond(
        pet: pet(),
        text: 'tell me something',
        stable: true,
        now: DateTime(2026, 1, 1),
      );
      expect(reply, isNotEmpty);
    });

    test('the same clock gives the same reply', () {
      // The follow-up branch asks the memory for an event between sixteen hours
      // and four days old. That is state-dependent, not random, and pinning the
      // clock is what makes it provable rather than a wait.
      final when = DateTime(2026, 1, 1, 12);
      final first = ChatFallbackPolicy.respond(
        pet: pet(),
        text: 'tell me something',
        stable: true,
        now: when,
      );
      final second = ChatFallbackPolicy.respond(
        pet: pet(),
        text: 'tell me something',
        stable: true,
        now: when,
      );
      expect(first, second);
    });
  });
}
