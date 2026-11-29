import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/ai/chat_memory.dart';
import 'package:rafiq/ai/letter_store.dart';
import 'package:rafiq/ai/letter_writer.dart';

void main() {
  final now = DateTime(2026, 11, 29, 14, 30);

  group('LetterWriter', () {
    test('an empty month writes no letter', () {
      expect(LetterWriter.write(const [], now: now), isNull);
    });

    test('the seal is 30 days from the day it was written', () {
      final letter = LetterWriter.write(
        [
          MemoryFact(kind: 'name', value: 'Toufik', at: DateTime(2026, 11, 5)),
        ],
        now: now,
      )!;
      expect(letter.writtenAt, DateTime(2026, 11, 29));
      expect(letter.opensAt, DateTime(2026, 12, 29));
      expect(letter.isSealed(now), isTrue);
      expect(letter.isSealed(DateTime(2026, 12, 29)), isFalse);
    });

    test('the letter quotes what was said and invents nothing', () {
      final letter = LetterWriter.write(
        [
          MemoryFact(kind: 'name', value: 'Toufik', at: DateTime(2026, 11, 5)),
          MemoryFact(
              kind: 'likes', value: 'football', at: DateTime(2026, 11, 6)),
          MemoryFact(
              kind: 'event',
              value: 'exam on Tuesday',
              at: DateTime(2026, 11, 7)),
        ],
        now: now,
      )!;
      expect(letter.body, contains('Toufik'));
      expect(letter.body, contains('football'));
      expect(letter.body, contains('exam on Tuesday'));
      // No interpretation, no advice, no feelings attributed to the child.
      expect(letter.body.toLowerCase(), isNot(contains('brave')));
      expect(letter.body.toLowerCase(), isNot(contains('proud')));
      expect(letter.body.toLowerCase(), isNot(contains('sad')));
    });

    test('facts older than 30 days are not in the letter', () {
      final letter = LetterWriter.write(
        [
          MemoryFact(kind: 'name', value: 'Old', at: DateTime(2026, 10, 1)),
          MemoryFact(kind: 'likes', value: 'New', at: DateTime(2026, 11, 20)),
        ],
        now: now,
      )!;
      expect(letter.body, isNot(contains('Old')));
      expect(letter.body, contains('New'));
    });

    test('a fact written late in the evening is still in the month', () {
      final letter = LetterWriter.write(
        [
          MemoryFact(
              kind: 'likes', value: 'chess', at: DateTime(2026, 11, 29, 23, 0)),
        ],
        now: DateTime(2026, 11, 29, 23, 30),
      )!;
      expect(letter.body, contains('chess'));
    });

    test('distinct values of one kind are all quoted', () {
      final letter = LetterWriter.write(
        [
          MemoryFact(
              kind: 'likes', value: 'football', at: DateTime(2026, 11, 5)),
          MemoryFact(kind: 'likes', value: 'chess', at: DateTime(2026, 11, 6)),
        ],
        now: now,
      )!;
      expect(letter.body, contains('football and chess'));
    });

    test('the Arabic letter uses Arabic sentences but keeps the facts', () {
      final letter = LetterWriter.write(
        [
          MemoryFact(
              kind: 'likes', value: 'كرة القدم', at: DateTime(2026, 11, 5)),
        ],
        now: now,
        english: false,
      )!;
      expect(letter.body, contains('كرة القدم'));
      expect(letter.body, contains('قلت لي'));
    });

    test('one id per 30-day window, so a rebuild cannot write it twice', () {
      final a = LetterWriter.write(
          [MemoryFact(kind: 'name', value: 'A', at: now)],
          now: now)!;
      final b = LetterWriter.write(
          [MemoryFact(kind: 'name', value: 'B', at: now)],
          now: now)!;
      expect(a.id, b.id);
      expect(a.body, isNot(b.body));
    });

    test('a different day has a different id', () {
      final a = LetterWriter.idFor(DateTime(2026, 11, 29));
      final b = LetterWriter.idFor(DateTime(2026, 12, 29));
      expect(a, isNot(b));
    });

    test('writeIfDue refuses an existing window', () async {
      final dir = await Directory.systemTemp.createTemp('letters_a');
      final store = LetterStore(
          fileProvider: () async => File('${dir.path}/letters.json'));
      final facts = [
        MemoryFact(kind: 'name', value: 'Toufik', at: DateTime(2026, 11, 5)),
      ];
      await LetterWriter.writeIfDue(store, facts, now: now);
      await LetterWriter.writeIfDue(store, facts, now: now);
      expect(store.letters, hasLength(1));
      await dir.delete(recursive: true);
    });

    test('writeIfDue waits a full 30 days even on a different day', () async {
      final dir = await Directory.systemTemp.createTemp('letters_gap');
      final store = LetterStore(
          fileProvider: () async => File('${dir.path}/letters.json'));
      final facts = [
        MemoryFact(kind: 'name', value: 'Toufik', at: DateTime(2026, 11, 5)),
      ];
      await LetterWriter.writeIfDue(store, facts, now: now);
      await LetterWriter.writeIfDue(
        store,
        facts,
        now: now.add(const Duration(days: 3)),
      );
      expect(store.letters, hasLength(1));
      await LetterWriter.writeIfDue(
        store,
        [
          ...facts,
          MemoryFact(kind: 'likes', value: 'chess', at: DateTime(2026, 12, 20)),
        ],
        now: now.add(const Duration(days: 31)),
      );
      expect(store.letters, hasLength(2));
      await dir.delete(recursive: true);
    });
  });

  group('LetterStore', () {
    test('round-trips a letter through JSON', () async {
      final dir = await Directory.systemTemp.createTemp('letters_b');
      final store = LetterStore(
          fileProvider: () async => File('${dir.path}/letters.json'));
      final original = LetterWriter.write(
        [
          MemoryFact(kind: 'name', value: 'Toufik', at: DateTime(2026, 11, 5)),
        ],
        now: now,
      )!;
      await store.add(original);

      final reloaded = LetterStore(
          fileProvider: () async => File('${dir.path}/letters.json'));
      await reloaded.load();
      expect(reloaded.letters, hasLength(1));
      expect(reloaded.letters.first.body, original.body);
      expect(reloaded.letters.first.opensAt, original.opensAt);
      await dir.delete(recursive: true);
    });

    test('a corrupt file does not stop the app', () async {
      final dir = await Directory.systemTemp.createTemp('letters_c');
      final file = File('${dir.path}/letters.json');
      await file.writeAsString('{not json');
      final store = LetterStore(fileProvider: () async => file);
      await store.load();
      expect(store.letters, isEmpty);
      await dir.delete(recursive: true);
    });

    test('clear removes every letter', () async {
      final dir = await Directory.systemTemp.createTemp('letters_d');
      final store = LetterStore(
          fileProvider: () async => File('${dir.path}/letters.json'));
      await store.add(LetterWriter.write(
        [
          MemoryFact(kind: 'name', value: 'Toufik', at: DateTime(2026, 11, 5)),
        ],
        now: now,
      )!);
      expect(store.letters, isNotEmpty);
      await store.clear();
      expect(store.letters, isEmpty);
      await dir.delete(recursive: true);
    });
  });
}
