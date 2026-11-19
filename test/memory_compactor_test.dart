import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/ai/chat_memory.dart';
import 'package:rafiq/ai/memory_compactor.dart';

void main() {
  final now = DateTime(2026, 11, 18, 12);

  MemoryFact fact(String kind, String value, {int daysAgo = 0}) => MemoryFact(
        kind: kind,
        value: value,
        at: now.subtract(Duration(days: daysAgo)),
      );

  group('merging the same fact said twice', () {
    test('two spellings of one like become one fact', () {
      final report = MemoryCompactor.compact([
        fact('likes', 'football'),
        fact('likes', 'playing football'),
      ], now: now);

      expect(report.merged, 1);
      expect(report.facts.length, 1);
      expect(report.facts.single.value, 'playing football',
          reason: 'the longer wording is the one with more of what was said');
    });

    test('an Arabic proclitic does not make a new fact', () {
      // "المباراة" and "مباراة" are the same word to a reader. The tokenizer
      // strips the article, so they must be the same fact to the compactor.
      final report = MemoryCompactor.compact([
        fact('event', 'المباراة غدا'),
        fact('event', 'مباراة غدا'),
      ], now: now);

      expect(report.merged, 1);
      expect(report.facts.length, 1);
    });

    test('two different likes stay two likes', () {
      final report = MemoryCompactor.compact([
        fact('likes', 'football'),
        fact('likes', 'drawing'),
      ], now: now);

      expect(report.merged, 0);
      expect(report.facts.length, 2);
    });

    test('the same word under different kinds is not a duplicate', () {
      final report = MemoryCompactor.compact([
        fact('likes', 'football'),
        fact('dislikes', 'football'),
      ], now: now);

      expect(report.merged, 0);
      expect(report.facts.length, 2);
    });

    test('two facts that differ only by a number are not merged', () {
      // "thing 0" and "thing 1" share every word. The tokenizer drops
      // one-character words, so a rule based on words alone called these
      // identical and silently kept one of them.
      final report = MemoryCompactor.compact([
        fact('likes', 'thing 0'),
        fact('likes', 'thing 1'),
      ], now: now);

      expect(report.merged, 0);
      expect(report.facts.length, 2);
      expect(report.facts.map((f) => f.value),
          containsAll(<String>['thing 0', 'thing 1']));
    });

    test('Arabic-Indic digits are numbers too', () {
      final report = MemoryCompactor.compact([
        fact('event', 'موعد يوم ٥'),
        fact('event', 'موعد يوم ٦'),
      ], now: now);

      expect(report.merged, 0);
      expect(report.facts.length, 2);
    });

    test('the newest timestamp survives a merge', () {
      final report = MemoryCompactor.compact([
        fact('likes', 'football', daysAgo: 9),
        fact('likes', 'football too', daysAgo: 1),
      ], now: now);

      expect(report.facts.single.at, now.subtract(const Duration(days: 1)));
    });
  });

  group('events that are over', () {
    test('a three-week-old event is dropped', () {
      final report = MemoryCompactor.compact(
        [fact('event', 'exam tomorrow', daysAgo: 22)],
        now: now,
      );

      expect(report.droppedStale, 1);
      expect(report.facts, isEmpty);
    });

    test('an event from this week is kept', () {
      final report = MemoryCompactor.compact(
        [fact('event', 'exam tomorrow', daysAgo: 3)],
        now: now,
      );

      expect(report.droppedStale, 0);
      expect(report.facts.single.value, 'exam tomorrow');
    });

    test('a like is never stale, however old', () {
      final report = MemoryCompactor.compact(
        [fact('likes', 'football', daysAgo: 400)],
        now: now,
      );

      expect(report.facts.single.value, 'football');
    });
  });

  group('the count bound', () {
    test('the name survives a full list', () {
      final facts = <MemoryFact>[
        fact('name', 'Toufik', daysAgo: 60),
        for (var i = 0; i < ChatMemory.maxFacts; i++)
          fact('likes', 'thing number $i', daysAgo: 50 - i),
      ];

      final report = MemoryCompactor.compact(facts,
          now: now, maxFacts: ChatMemory.maxFacts);

      expect(report.facts.length, ChatMemory.maxFacts);
      expect(report.facts.map((f) => f.value), contains('Toufik'),
          reason: 'the count bound must never be allowed to forget the person');
    });

    test('the birthday survives a full list', () {
      final facts = <MemoryFact>[
        for (var i = 0; i < ChatMemory.maxFacts; i++)
          fact('likes', 'thing number $i', daysAgo: 50 - i),
        fact('birthday', '12 May', daysAgo: 1),
      ];

      final report = MemoryCompactor.compact(facts,
          now: now, maxFacts: ChatMemory.maxFacts);

      expect(report.facts.map((f) => f.value), contains('12 May'));
    });

    test('the oldest non-pinned fact is the one that goes', () {
      final facts = <MemoryFact>[
        for (var i = 0; i < ChatMemory.maxFacts + 2; i++)
          fact('likes', 'thing number $i', daysAgo: 40 - i),
      ];

      final report = MemoryCompactor.compact(facts,
          now: now, maxFacts: ChatMemory.maxFacts);

      expect(report.droppedForRoom, 2);
      expect(report.facts.map((f) => f.value),
          isNot(contains('thing number 0')));
      expect(report.facts.map((f) => f.value), contains('thing number 41'));
    });
  });

  group('honesty of the result', () {
    test('every kept value is a value the person actually said', () {
      final input = [
        fact('likes', 'football'),
        fact('likes', 'playing football'),
        fact('event', 'exam tomorrow', daysAgo: 1),
        fact('event', 'old trip', daysAgo: 90),
        fact('name', 'Toufik'),
      ];
      final values = input.map((f) => f.value).toSet();

      final report = MemoryCompactor.compact(input, now: now);

      for (final kept in report.facts) {
        expect(values, contains(kept.value),
            reason: 'compaction must never invent or rewrite a memory');
      }
    });

    test('running it twice changes nothing the second time', () {
      final input = [
        fact('likes', 'football'),
        fact('likes', 'playing football'),
        fact('event', 'exam', daysAgo: 40),
        fact('name', 'Toufik'),
      ];

      final once = MemoryCompactor.compact(input, now: now);
      final twice = MemoryCompactor.compact(once.facts, now: now);

      expect(twice.changed, isFalse);
      expect(
          twice.facts.map((f) => f.value), once.facts.map((f) => f.value));
    });

    test('an empty list is not an error', () {
      final report = MemoryCompactor.compact(const [], now: now);

      expect(report.changed, isFalse);
      expect(report.before, 0);
      expect(report.after, 0);
    });
  });

  group('the weekly clock', () {
    late Directory dir;
    late ChatMemory memory;

    setUp(() {
      dir = Directory.systemTemp.createTempSync('rafiq_memory_');
      memory = ChatMemory(
        fileProvider: () async => File('${dir.path}/memory.json'),
      );
    });

    tearDown(() {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });

    test('compaction runs when it is due and not again the same week',
        () async {
      memory.remember(fact('likes', 'football'), save: true);
      memory.remember(fact('likes', 'playing football'), save: true);

      final first = await memory.compactIfDue(now: now);
      expect(first, isNotNull);
      expect(first!.merged, 1);
      expect(memory.facts.length, 1);

      final second =
          await memory.compactIfDue(now: now.add(const Duration(days: 3)));
      expect(second, isNull,
          reason: 'opening the app ten times a day must do the work once');
    });

    test('the clock survives a restart', () async {
      memory.remember(fact('likes', 'football'), save: true);
      await memory.compactIfDue(now: now);

      final reopened = ChatMemory(
        fileProvider: () async => File('${dir.path}/memory.json'),
      );
      await reopened.load();

      expect(reopened.lastCompactedAt, isNotNull);
      expect(await reopened.compactIfDue(now: now.add(const Duration(days: 2))),
          isNull);
      expect(await reopened.compactIfDue(now: now.add(const Duration(days: 8))),
          isNotNull,
          reason: 'a week later the list is due again');
    });

    test('a cleared memory forgets the clock too', () async {
      memory.remember(fact('likes', 'football'), save: true);
      await memory.compactIfDue(now: now);

      await memory.clear();

      expect(memory.lastCompactedAt, isNull);
      expect(await memory.compactIfDue(now: now), isNotNull);
    });
  });
}
