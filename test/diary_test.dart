import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/diary/diary_store.dart';

void main() {
  late Directory dir;
  setUp(() async => dir = await Directory.systemTemp.createTemp('diary'));
  tearDown(() async => dir.delete(recursive: true));

  DiaryStore store(DateTime Function() clock) => DiaryStore(
        fileProvider: () async => File('${dir.path}/d.json'),
        clock: clock,
      );

  test('counts per day and keeps them across restarts', () async {
    var now = DateTime(2026, 10, 7, 10);
    final a = store(() => now);
    await a.count('feed');
    await a.count('feed');
    await a.count('walk', 3);
    now = DateTime(2026, 10, 8, 9);
    await a.count('play');
    final b = store(() => now);
    await b.load();
    expect(b.logFor(DateTime(2026, 10, 7))['feed'], 2);
    expect(b.logFor(DateTime(2026, 10, 7))['walk'], 3);
    expect(b.logFor(DateTime(2026, 10, 8))['play'], 1);
    expect(b.logFor(DateTime(2026, 10, 9)).total, 0);
  });

  test('pages are kept newest first, one per day', () async {
    final s = store(() => DateTime(2026, 10, 8));
    await s.addPage(const DiaryPage(day: '2026-10-07', text: 'one'));
    await s.addPage(const DiaryPage(day: '2026-10-08', text: 'two'));
    await s.addPage(const DiaryPage(day: '2026-10-07', text: 'one again'));
    expect(s.pages.map((p) => p.text), ['two', 'one again']);
  });

  test('a template page tells what really happened', () {
    final facts = DayFacts(
      petName: 'Rafi',
      userName: 'Sara',
      log: DayLog('2026-10-07', {'feed': 2, 'joke': 1}),
      water: 7,
      tasksDone: 2,
      gratitude: 'tea with mom',
      mood: 4,
    );
    final en = facts.template(english: true, random: Random(1));
    expect(en, startsWith('Dear diary'));
    expect(en, contains('Sara'));
    expect(en, contains('tea with mom'));
    expect(en, contains('2 tasks'));
    final ar = facts.template(english: false, random: Random(1));
    expect(ar, contains('عزيزي الدفتر'));
    expect(facts.forModel(english: true), contains('meals: 2'));
  });

  test('a quiet day still gets a page', () {
    final facts = DayFacts(petName: 'Rafi', log: DayLog('2026-10-07'));
    expect(facts.template(english: true, random: Random(2)),
        contains('quiet day'));
  });
}
