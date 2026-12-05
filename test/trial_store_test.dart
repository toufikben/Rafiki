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

  test('a trial started in the future is over, not reopened', () async {
    // The clock was set back. `difference` goes negative, so an unguarded
    // `duration - elapsed` is larger than the whole trial and a long-expired
    // trial reads as fresh. This is the only way to extend a trial offline,
    // because the start file is never rewritten once it exists.
    final file = File('${dir.path}/${TrialStore.fileNameForTest}');
    final future = DateTime.now().add(const Duration(days: 5));
    await file.writeAsString(future.toIso8601String());

    expect(await TrialStore.isActive(), isFalse);
    expect(await TrialStore.daysLeft(), 0);
  });

  test('an expired trial whose clock moved back stays expired', () async {
    // The realistic sequence: the trial really ran out, then the date was
    // changed to a point before the start. Reading only `elapsed` would call
    // this a fresh 21 days.
    final file = File('${dir.path}/${TrialStore.fileNameForTest}');
    final started = DateTime.now().subtract(const Duration(days: 40));
    await file.writeAsString(started.toIso8601String());
    expect(await TrialStore.isActive(), isFalse);

    final rolledBack = DateTime.now().subtract(const Duration(days: 60));
    await file.writeAsString(rolledBack.toIso8601String());
    expect(await TrialStore.isActive(), isFalse);
    expect(await TrialStore.daysLeft(), 0);
  });

  test('a small clock correction forward still counts', () async {
    // NTP correcting a phone that was a couple of hours fast must not kill a
    // trial that has genuinely just begun.
    final file = File('${dir.path}/${TrialStore.fileNameForTest}');
    final slightlyAhead = DateTime.now().add(const Duration(hours: 2));
    await file.writeAsString(slightlyAhead.toIso8601String());

    expect(await TrialStore.isActive(), isTrue);
    expect(await TrialStore.daysLeft(), 21);
  });

  test('a wipe removes the trial', () async {
    await TrialStore.ensureStarted();
    expect(await TrialStore.isActive(), isTrue);
    await TrialStore.clear();
    expect(await TrialStore.startedAt(), isNull);
    expect(await TrialStore.isActive(), isFalse);
  });
}
