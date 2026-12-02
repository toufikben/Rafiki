import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/features/medicine/medicine_screen.dart';
import 'package:rafiq/l10n/app_localizations.dart';
import 'package:rafiq/wellbeing/medicine.dart';
import 'package:rafiq/wellbeing/medicine_reminders.dart';
import 'package:rafiq/wellbeing/medicine_store.dart';

/// A store backed by a file in the test's own temporary directory, so the
/// save/load path is exercised rather than stubbed.
MedicineStore _storeFor(Directory dir, DateTime Function() clock) =>
    MedicineStore(
      fileProvider: () async => File('${dir.path}/medicines.json'),
      clock: clock,
    );

/// A reminders object that records what it was asked to do instead of touching
/// the platform notification plugin, which does not exist under `flutter test`.
class _RecordingReminders extends MedicineReminders {
  const _RecordingReminders();

  @override
  Future<void> apply(
    List<Medicine> medicines, {
    required DateTime now,
    required String Function(String name) title,
    required String body,
  }) async {}

  @override
  Future<void> cancelFor(String medicineId) async {}
}

/// Pumps the screen with a store that is already loaded.
///
/// The load is awaited through `runAsync` because it does real file I/O, and
/// fake time in a widget test does not advance real I/O: waiting for it with
/// `pumpAndSettle` would spin the loading indicator until the test timed out.
Future<void> _pumpScreen(
  WidgetTester tester,
  MedicineStore store,
  DateTime now,
) async {
  await tester.runAsync(() => store.load());
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('en'),
      home: MedicineScreen(
        store: store,
        clock: () => now,
        reminders: const _RecordingReminders(),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
}

void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('medicine_store_test');
  });

  tearDown(() async {
    // A widget test can still hold the store's file open when the body ends;
    // losing a temp directory is not a test failure, so the cleanup is best
    // effort rather than fatal.
    try {
      if (await dir.exists()) await dir.delete(recursive: true);
    } on FileSystemException {
      // Left to the OS temp cleaner.
    }
  });

  final fixed = DateTime(2026, 12, 2, 9);

  Medicine make({int? remaining, List<String> taken = const []}) =>
      Medicine(
        id: 'bp',
        name: 'Blood pressure',
        times: const [480, 1200],
        remaining: remaining,
        dosesPerDay: 2,
        takenLog: taken,
      );

  test('a saved medicine is there after a reload', () async {
    final first = _storeFor(dir, () => fixed);
    await first.load();
    await first.save(make(remaining: 10));

    final second = _storeFor(dir, () => fixed);
    await second.load();
    expect(second.medicines, hasLength(1));
    expect(second.medicines.first.name, 'Blood pressure');
    expect(second.medicines.first.remaining, 10);
  });

  test('saving the same id twice replaces rather than duplicates', () async {
    final store = _storeFor(dir, () => fixed);
    await store.load();
    await store.save(make(remaining: 10));
    await store.save(make(remaining: 8));
    expect(store.medicines, hasLength(1));
    expect(store.medicines.first.remaining, 8);
    expect(store.medicines.first.takenLog, isEmpty);
  });

  test('taking a dose lowers the tracked supply by one', () async {
    final store = _storeFor(dir, () => fixed);
    await store.load();
    await store.save(make(remaining: 10));
    await store.markTaken('bp', DateTime(2026, 12, 2, 8));
    expect(store.medicines.first.remaining, 9);
    expect(store.medicines.first.takenLog, hasLength(1));
  });

  test('the supply never goes below zero', () async {
    final store = _storeFor(dir, () => fixed);
    await store.load();
    await store.save(make(remaining: 0));
    await store.markTaken('bp', DateTime(2026, 12, 2, 8));
    expect(store.medicines.first.remaining, 0);
  });

  test('undoing a dose restores the record but not the supply', () async {
    // Deliberately not symmetric: a person who marked a dose by mistake and
    // then undid it still consumed the pill if they took it, and guessing
    // which is which would be worse than leaving the count alone.
    final store = _storeFor(dir, () => fixed);
    await store.load();
    await store.save(make(remaining: 10));
    await store.markTaken('bp', DateTime(2026, 12, 2, 8));
    await store.markNotTaken('bp', DateTime(2026, 12, 2, 8));
    expect(store.medicines.first.takenLog, isEmpty);
  });

  test('a taken dose survives a reload', () async {
    final first = _storeFor(dir, () => fixed);
    await first.load();
    await first.save(make(remaining: 10));
    await first.markTaken('bp', DateTime(2026, 12, 2, 8));

    final second = _storeFor(dir, () => fixed);
    await second.load();
    expect(second.medicines.first.takenAt(DateTime(2026, 12, 2, 8)), isTrue);
  });

  test('removing a medicine forgets it on disk too', () async {
    final first = _storeFor(dir, () => fixed);
    await first.load();
    await first.save(make());
    await first.remove('bp');

    final second = _storeFor(dir, () => fixed);
    await second.load();
    expect(second.medicines, isEmpty);
  });

  test('the next-up medicine is the one due soonest', () async {
    final store = _storeFor(dir, () => fixed);
    await store.load();
    await store.save(Medicine(id: 'late', name: 'Late', times: const [1260]));
    await store.save(Medicine(id: 'soon', name: 'Soon', times: const [600]));
    expect(store.nextUp()!.name, 'Soon');
  });

  test('a corrupt file loads as empty instead of crashing', () async {
    final file = File('${dir.path}/medicines.json');
    await file.writeAsString('{ not json');
    final store = _storeFor(dir, () => fixed);
    await store.load();
    expect(store.medicines, isEmpty);
  });

  test('a new id does not collide with an existing one', () async {
    final store = _storeFor(dir, () => fixed);
    await store.load();
    await store.save(Medicine(id: 'pill', name: 'pill', times: const [480]));
    expect(store.newId('pill'), 'pill-2');
  });

  test('a name with no latin or arabic letters still gets an id', () async {
    final store = _storeFor(dir, () => fixed);
    await store.load();
    expect(store.newId('!!!'), 'med');
  });

  test('the diagnostics summary carries no medicine names', () async {
    // Names are free text a person typed and may identify them.
    final store = _storeFor(dir, () => fixed);
    await store.load();
    await store.save(make(remaining: 10));
    final summary = store.diagnosticsSummary();
    expect(summary, isNot(contains('Blood pressure')));
    expect(summary, contains('"doses":2'));
  });

  test('importing a backup adds only what is missing', () async {
    final store = _storeFor(dir, () => fixed);
    await store.load();
    await store.save(make());
    final added = await store.importJson(
      Medicine.encodeList([
        make(),
        Medicine(id: 'other', name: 'Other', times: const [600]),
      ]),
    );
    expect(added, 1);
    expect(store.medicines, hasLength(2));
  });

  test('the list notifies listeners so the card redraws', () async {
    final store = _storeFor(dir, () => fixed);
    await store.load();
    var notified = 0;
    store.addListener(() => notified++);
    await store.save(make());
    expect(notified, 1);
  });

  testWidgets('the screen shows an empty state before anything is added',
      (tester) async {
    final store = _storeFor(dir, () => fixed);
    await _pumpScreen(tester, store, fixed);
    expect(find.text('No medicines yet.'), findsOneWidget);
    expect(
      find.text(
        'This is a reminder, not a medical device. Follow your prescription.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('the card states the next dose and marks it taken',
      (tester) async {
    final store = _storeFor(dir, () => fixed);
    await tester.runAsync(() async {
      await store.load();
      await store.save(make(remaining: 10));
    });
    await _pumpScreen(tester, store, fixed);

    expect(find.text('Blood pressure'), findsOneWidget);
    // At 09:00 the 08:00 dose was due and 20:00 is next.
    expect(find.textContaining('8:00 PM'), findsOneWidget);
    // Both of yesterday's 20:00 and today's 08:00 are inside the 24h window.
    expect(find.textContaining('Doses missed in 24 hours: 2'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Took it'));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump();
    await tester.pump();

    expect(store.medicines.first.takenLog, hasLength(1));
    expect(store.medicines.first.remaining, 9);
    expect(find.widgetWithText(OutlinedButton, 'Undo'), findsOneWidget);
  });
}
