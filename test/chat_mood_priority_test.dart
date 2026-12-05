import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/ai/chat_fallback_policy.dart';
import 'package:rafiq/core/models/pet_state.dart';

/// What the person feels outranks what the pet needs.
///
/// The three need branches (hunger, thirst, sleep) each fire on a keyword, and
/// they used to run before the mood switch. So "I felt tired today" matched
/// the sleep keyword "tired" and the pet answered "Sleep? No way, let us play!"
/// to someone who had just said they were worn out. The reply was not wrong
/// about the pet; it was answering a different sentence than the one it was
/// given, which is the one thing a companion cannot do.
///
/// These tests pin the order, not the wording.
void main() {
  PetState pet() => PetState()
    ..name = 'Rafiq'
    ..gender = 'm'
    ..energy = 0.8
    ..happiness = 0.8
    ..hunger = 0.8
    ..hydration = 0.8
    ..stress = 0.1;

  test('a tired person is met with rest, not an invitation to play', () {
    final reply = ChatFallbackPolicy.respond(
      pet: pet(),
      text: 'I felt tired today but the rain helped',
    );
    final lower = reply.toLowerCase();
    expect(lower, isNot(contains('play')), reason: reply);
    expect(lower, isNot(contains('no way')), reason: reply);
    expect(lower, anyOf(contains('rest'), contains('tired')), reason: reply);
  });

  test('the same words in Arabic get the same reading', () {
    final reply = ChatFallbackPolicy.respond(
      pet: pet(),
      text: 'أنا متعب جداً اليوم',
    );
    expect(reply, isNot(contains('نلعب')), reason: reply);
    expect(reply, anyOf(contains('راحة'), contains('متعب')), reason: reply);
  });

  test('a sad person is not offered food because they said they were hungry',
      () {
    // "hungry" and "sad" in one sentence: comfort wins, because the food
    // branch answers about the animal's bowl, not about the person.
    final reply = ChatFallbackPolicy.respond(
      pet: pet(),
      text: 'I am so sad and I have not eaten all day',
    );
    final lower = reply.toLowerCase();
    expect(lower, isNot(contains('full and happy')), reason: reply);
    expect(lower, anyOf(contains('next to you'), contains('tell me')),
        reason: reply);
  });

  test('a plain question about food still gets a food answer', () {
    // No feeling in the sentence, so the need branches keep their turn.
    final reply = ChatFallbackPolicy.respond(
      pet: pet(),
      text: 'are you hungry?',
    );
    expect(reply.toLowerCase(), anyOf(contains('full'), contains('hungry')));
  });

  test('a plain sleep request still reads as sleep', () {
    // "sleep" is not a mood word; only "sleepy" is. A request to go to bed is
    // about the animal, and it still gets the animal's answer.
    final reply = ChatFallbackPolicy.respond(
      pet: pet(),
      text: 'time to sleep',
    );
    expect(reply.toLowerCase(), anyOf(contains('nap'), contains('sleep')));
  });

  test('a starving pet still mentions hunger when nobody is upset', () {
    final hungry = pet()..hunger = 0.1;
    final reply = ChatFallbackPolicy.respond(pet: hungry, text: 'hello');
    expect(reply, contains('Rafiq'));
    expect(reply.toLowerCase(), anyOf(contains('snack'), contains('hungry')));
  });
}
