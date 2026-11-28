import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/ai/chat_fallback_policy.dart';
import 'package:rafiq/core/models/pet_state.dart';

/// `AT-14`: in kids mode the animal says what it means.
///
/// Two different failures are covered here, and they need different fixes:
///
/// - **Shouting** is a character problem, so it is fixed by a pass over the
///   output (`ChatFallbackPolicy.literal`). Every branch benefits without
///   anyone editing twelve strings and forgetting the thirteenth.
/// - **Punning** is a content problem, and no character filter can fix it. A
///   pun depends on one word carrying two meanings; a literal child hears only
///   one and the sentence becomes unintelligible rather than merely unfunny. So
///   kids mode gets a different *list*, not a cleaned-up copy of the adult one.
void main() {
  PetState pet() => PetState()
    ..name = 'Rafiq'
    ..gender = 'm'
    ..energy = 0.8
    ..happiness = 0.8
    ..hunger = 0.8
    ..hydration = 0.8
    ..stress = 0.1;

  group('the literal pass removes shouting and nothing else', () {
    test('an exclamation mark becomes a full stop', () {
      expect(ChatFallbackPolicy.literal('I am happy!'), 'I am happy.');
      expect(ChatFallbackPolicy.literal('أنا سعيد!'), 'أنا سعيد.');
    });

    test('several at once collapse to one stop, not one each', () {
      expect(ChatFallbackPolicy.literal('Wow!!! Really!!'), 'Wow. Really.');
    });

    test('a shout inside a question stays a question', () {
      // `؟!` is a question shouted. Removing the `!` first would leave `؟.`,
      // which is not a sentence in either language.
      expect(
          ChatFallbackPolicy.literal('هل تريد أن تلعب؟!'), 'هل تريد أن تلعب؟');
      expect(ChatFallbackPolicy.literal('Do you want to play?!'),
          'Do you want to play?');
    });

    test('the ellipsis survives, because a pause is literal', () {
      // `…` is a pause the animal actually makes. Removing it would flatten
      // every thoughtful line into a flat one.
      expect(ChatFallbackPolicy.literal('I was thinking…'), 'I was thinking…');
    });

    test('emoji survive, because a picture is the most literal word', () {
      expect(ChatFallbackPolicy.literal('My tail is wagging 🐾'),
          'My tail is wagging 🐾');
      expect(ChatFallbackPolicy.literal('وجبة من فضلك 🦴'), 'وجبة من فضلك 🦴');
    });

    test('no space is left in front of the punctuation', () {
      // The replacement can create ` !` -> ` .`, which reads as a typo.
      expect(ChatFallbackPolicy.literal('I am fine !'), 'I am fine.');
      expect(ChatFallbackPolicy.literal('أنا بخير !'), 'أنا بخير.');
    });

    test('a sentence with nothing to fix is returned unchanged', () {
      const plain = 'My tail wags when you come home.';
      expect(ChatFallbackPolicy.literal(plain), plain);
    });
  });

  group('kids mode never shouts', () {
    test('no reply to any common question contains an exclamation mark', () {
      // Written over the whole surface rather than one branch: a new branch
      // added later has to pass the same gate.
      const questions = [
        'tell me a joke',
        'hello',
        'I love you',
        'are you hungry',
        'are you thirsty',
        'are you sleepy',
        'I am sad',
        'I am scared',
        'I am angry',
        'I am tired',
        'I am happy',
        'what are you doing',
        'قل لي نكتة',
        'مرحبا',
        'أحبك',
        'أنا حزين',
        'أنا خائف',
        'ماذا تفعل',
      ];
      for (final question in questions) {
        final reply = ChatFallbackPolicy.respond(
          pet: pet(),
          text: question,
          stable: true,
        );
        expect(
          reply.contains('!'),
          isFalse,
          reason: 'kids mode shouted at "$question": $reply',
        );
        expect(reply.contains('؟!'), isFalse, reason: reply);
      }
    });

    test('the adult path keeps its exclamation marks', () {
      // The pass is for a child who cannot read tone. An adult who says
      // "I love you" and gets a flat full stop has been made poorer for no
      // reason, and the two audiences were never the same audience.
      final reply = ChatFallbackPolicy.respond(pet: pet(), text: 'I love you');
      expect(reply.contains('!'), isTrue,
          reason: 'the literal pass leaked into the adult path');
    });
  });

  group('kids mode gets jokes a literal child can hear', () {
    test('the kids jokes contain no pun', () {
      // The three puns are named explicitly: a regression that put them back
      // would otherwise pass a vague "looks fine" check.
      const puns = [
        'hot dog',
        'labracadabrador',
        'nine lives',
        'هوت دوغ',
        'أحلام الأسماك',
        'ومعدتي',
      ];
      for (var i = 0; i < 6; i++) {
        final reply = ChatFallbackPolicy.respond(
          pet: pet(),
          text: 'tell me a joke $i',
          stable: true,
        );
        for (final pun in puns) {
          expect(
            reply.contains(pun),
            isFalse,
            reason: 'kids mode served a pun ("$pun"): $reply',
          );
        }
      }
    });

    test('the Arabic kids jokes contain no pun either', () {
      for (var i = 0; i < 6; i++) {
        final reply = ChatFallbackPolicy.respond(
          pet: pet(),
          text: 'قل لي نكتة $i',
          stable: true,
        );
        expect(reply.contains('هوت دوغ'), isFalse, reason: reply);
        expect(reply.contains('ومعدتي'), isFalse, reason: reply);
      }
    });

    test('a kids joke is still a joke — a full sentence, not a shrug', () {
      // The opposite failure: removing the puns by serving nothing, or by
      // serving "..." would pass the checks above and help no one.
      final reply = ChatFallbackPolicy.respond(
        pet: pet(),
        text: 'tell me a joke',
        stable: true,
      );
      expect(reply.length, greaterThan(20));
      expect(reply.trim().endsWith('.'), isTrue,
          reason: 'the joke is not a finished sentence: $reply');
    });

    test('the adult path still gets the puns', () {
      final replies = <String>{};
      for (var i = 0; i < 30; i++) {
        replies.add(ChatFallbackPolicy.respond(
          pet: pet(),
          text: 'tell me a joke',
        ));
      }
      expect(
        replies
            .any((r) => r.contains('labracadabrador') || r.contains('hot dog')),
        isTrue,
        reason: 'the puns were removed from the adult path too',
      );
    });
  });

  group('the flag reaches the engine from kids mode', () {
    test('the fallback is called with stable on the kids path', () {
      // `AT-14` rides on the same flag as `AT-10`. If kids mode stopped setting
      // it, both features would silently turn off together.
      final service = File('lib/ai/local_chat_service.dart').readAsStringSync();
      expect(service.contains('stable: true'), isTrue);
    });

    test('literal is applied inside respond, not left to callers', () {
      // A rule enforced at four call sites is a rule that will be broken at the
      // fifth.
      final policy =
          File('lib/ai/chat_fallback_policy.dart').readAsStringSync();
      expect(policy.contains('return stable ? literal(raw) : raw;'), isTrue);
    });
  });
}
