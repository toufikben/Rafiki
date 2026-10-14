import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/services/review_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('asks only after three days, then monthly, three times at most', () async {
    final dir = await Directory.systemTemp.createTemp('review');
    var now = DateTime(2026, 10, 1);
    final r = ReviewService(fileProvider: () async => File('${dir.path}/r.json'), clock: () => now);
    expect(await r.mayAsk(), isFalse, reason: 'day 0');
    now = now.add(const Duration(days: 3));
    for (var i = 0; i < ReviewService.maxAsks; i++) {
      expect(await r.mayAsk(), isTrue, reason: 'ask ${i + 1}');
      await r.afterHappyMoment();
      expect(await r.mayAsk(), isFalse, reason: 'not again this month');
      now = now.add(const Duration(days: 31));
    }
    expect(await r.mayAsk(), isFalse, reason: 'never more than three times');
  });

  test('the developer joke comes at most every three days', () async {
    final dir = await Directory.systemTemp.createTemp('pitch');
    var now = DateTime(2026, 10, 1);
    final r = ReviewService(fileProvider: () async => File('${dir.path}/r.json'), clock: () => now);
    expect(await r.mayPitch(), isFalse, reason: 'not on the first day');
    now = now.add(const Duration(days: 2));
    expect(await r.mayPitch(), isTrue);
    now = now.add(const Duration(days: 1));
    expect(await r.mayPitch(), isFalse);
    now = now.add(const Duration(days: 3));
    expect(await r.mayPitch(), isTrue);
  });
}
