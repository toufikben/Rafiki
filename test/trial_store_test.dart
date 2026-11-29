import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/services/trial_store.dart';

/// The trial is a promise: 21 days from first open, never extended by a
/// reinstall over the same data, never left behind by a wipe.
void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('rafiki_trial_');
    TrialStore.debugDirectoryOverride = dir;
  });

  tearDown(() async {
    TrialStore.debugDirectoryOverride = null;
    if (await dir.exists()) await dir.delete(recursive: true);
  });

  test('a fresh install has no trial until first open', () async {
    expect(await TrialStore.startedAt(), isNull);
    expect(await TrialStore.isActive(), isFalse);
  });

  test('first open starts a 21-day trial', () async {
    final start = await TrialStore.ensureStarted();
    expect(start, isNotNull);
    expect(await TrialStore.isActive(), isTrue);
    expect(await TrialStore.daysLeft(), 21);
  });

  test('the clock is never reset by a second open', () async {
    final first = await TrialStore.ensureStarted();
    final second = await TrialStore.ensureStarted();
    expect(second, first);
  });

  test('a 20-day-old trial is still active', () async {
    final file = File('${dir.path}/${TrialStore.fileNameForTest}');
    final old = DateTime.now().subtract(const Duration(days: 20));
    await file.writeAsString(old.toIso8601String());
    expect(await TrialStore.isActive(), isTrue);
    expect(await TrialStore.daysLeft(), 1);
  });

  test('a 22-day-old trial has ended', () async {
    final file = File('${dir.path}/${TrialStore.fileNameForTest}');
    final old = DateTime.now().subtract(const Duration(days: 22));
    await file.writeAsString(old.toIso8601String());
    expect(await TrialStore.isActive(), isFalse);
    expect(await TrialStore.daysLeft(), 0);
  });

  test('a wipe removes the trial', () async {
    await TrialStore.ensureStarted();
    expect(await TrialStore.isActive(), isTrue);
    await TrialStore.clear();
    expect(await TrialStore.startedAt(), isNull);
    expect(await TrialStore.isActive(), isFalse);
  });
}
