import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/engine/trick_book.dart';

void main() {
  late Directory dir;
  setUp(() async => dir = await Directory.systemTemp.createTemp('tricks'));
  tearDown(() async => dir.delete(recursive: true));

  TrickBook book([int seed = 1]) => TrickBook(
        fileProvider: () async => File('${dir.path}/t.json'),
        random: Random(seed),
      );

  test('commands are understood in English and Arabic dialects', () {
    expect(TrickBook.parse('sit'), Trick.sit);
    expect(TrickBook.parse('Rafiq, lie down please'), Trick.lieDown);
    expect(TrickBook.parse('اجلس'), Trick.sit);
    expect(TrickBook.parse('أقعد يا رفيق'), Trick.sit);
    expect(TrickBook.parse('هات يدك'), Trick.paw);
    expect(TrickBook.parse('نط'), Trick.jump);
    expect(TrickBook.parse('how are you'), isNull);
  });

  test('praise words', () {
    expect(TrickBook.isPraise('good boy!'), isTrue);
    expect(TrickBook.isPraise('شاطر'), isTrue);
    expect(TrickBook.isPraise('sit'), isFalse);
  });

  test('practice with praise masters a trick; skill survives restarts',
      () async {
    final b = book();
    var done = 0;
    for (var i = 0; i < 80 && !b.mastered(Trick.sit); i++) {
      final now = DateTime(2026, 1, 1).add(Duration(minutes: i));
      if (await b.attempt(Trick.sit, now: now) == TrickResult.done) {
        done++;
        expect(await b.praise(now: now.add(const Duration(seconds: 2))),
            Trick.sit);
      }
    }
    expect(b.mastered(Trick.sit), isTrue);
    expect(done, greaterThan(3));
    final again = book(2);
    await again.load();
    expect(again.mastered(Trick.sit), isTrue);
    expect(again.mastered(Trick.jump), isFalse);
  });

  test('praise too late or without a success teaches nothing', () async {
    final b = book(3);
    expect(await b.praise(), isNull);
    TrickResult r;
    var i = 0;
    do {
      r = await b.attempt(Trick.spin, now: DateTime(2026, 1, 1, 0, i++));
    } while (r != TrickResult.done);
    expect(await b.praise(now: DateTime(2026, 1, 1, 5)), isNull);
  });
}
