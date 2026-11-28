import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/ai/joke_book.dart';

void main() {
  late Directory dir;
  setUp(() async => dir = await Directory.systemTemp.createTemp('jokes'));
  tearDown(() async => dir.delete(recursive: true));

  JokeBook book() => JokeBook(
        fileProvider: () async => File('${dir.path}/jokes.json'),
        random: Random(4),
      );

  test('the whole Arabic bank is heard before any joke comes back', () async {
    final b = book();
    final heard = <String>{};
    for (var i = 0; i < jokesArabic.length; i++) {
      heard.add(await b.tellFromBank(arabic: true));
    }
    expect(heard.length, jokesArabic.length);
  });

  test('the English bank never repeats within a cycle', () async {
    final b = book();
    final heard = <String>[];
    for (var i = 0; i < jokesEnglish.length; i++) {
      heard.add(await b.tellFromBank(arabic: false));
    }
    expect(heard.toSet().length, heard.length);
  });

  test('what was told is remembered after a restart', () async {
    final first = book();
    final a = await first.tellFromBank(arabic: true);
    final again = book();
    await again.load();
    expect(again.told, contains(a));
    final b = await again.tellFromBank(arabic: true);
    expect(b, isNot(a));
  });

  test('a reworded joke is not fresh, a different one is', () async {
    final b = book();
    await b.remember(
        'Why did the puppy sit in the shade? It did not want to be a hot dog!');
    expect(
      b.isFresh(
          'Why did the puppy sit in the shade? Because it did not want to be a hot dog.'),
      isFalse,
    );
    expect(
        b.isFresh('What do you call a pile of kittens? A meowntain!'), isTrue);
  });

  test('Arabic spelling variants count as the same words', () {
    expect(JokeBook.normalize('أنا هنا!'), JokeBook.normalize('انا هنا'));
  });

  test('joke requests are recognised in both languages', () {
    expect(JokeBook.asksForJoke('tell me a joke'), isTrue);
    expect(JokeBook.asksForJoke('قل لي نكتة'), isTrue);
    expect(JokeBook.asksForJoke('اضحكني'), isTrue);
    expect(JokeBook.asksForJoke('how are you'), isFalse);
  });

  test('the model is told what not to repeat', () async {
    final b = book();
    await b.remember('A joke about bones.');
    final prompt = b.aiInstruction(petName: 'Rafi', arabic: false);
    expect(prompt, contains('A joke about bones.'));
    expect(prompt, contains('Rafi'));
  });
}
