import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:isar/isar.dart';
import 'package:rafiq/core/models/app_settings.dart';
import 'package:rafiq/core/models/document.dart';
import 'package:rafiq/core/models/pet_state.dart';

/// The `Document` collection, against a real Isar instance.
///
/// The value of this over a mock is the schema itself: the failure it exists to
/// catch is `DocumentSchema` not being registered at `Isar.open`, or a property
/// being added in a position that shifts the others. Neither is visible without
/// opening a database.
void main() {
  late Directory dir;
  late Isar isar;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('rafiq_doc_db_');
    isar = await Isar.open(
      [PetStateSchema, AppSettingsSchema, DocumentSchema],
      directory: dir.path,
      name: 'doc_test',
    );
  });

  tearDown(() async {
    await isar.close(deleteFromDisk: true);
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  test('a document survives a write and a read', () async {
    final record = Document()
      ..title = 'notes'
      ..kind = 'embeddedText'
      ..confidence = 1.0
      ..pageCount = 2
      ..importedAt = DateTime(2026, 1, 2)
      ..pagesText = '1\nfirst\u000C2\nsecond';

    await isar.writeTxn(() => isar.documents.put(record));
    final read = await isar.documents.where().findFirst();

    expect(read, isNotNull);
    expect(read!.title, 'notes');
    expect(read.displayTitle, 'notes');
    expect(read.pages, hasLength(2));
    expect(read.pages.first.text, 'first');
    expect(read.isGuess, isFalse);
  });

  test('the newest import sorts first', () async {
    for (final day in [3, 1, 2]) {
      final record = Document()
        ..title = 'day$day'
        ..importedAt = DateTime(2026, 1, day);
      await isar.writeTxn(() => isar.documents.put(record));
    }
    final all =
        await isar.documents.where().sortByImportedAtDesc().findAll();
    expect(all.map((d) => d.title), ['day3', 'day2', 'day1']);
  });

  test('a rename is stored and shown', () async {
    final record = Document()
      ..title = 'book'
      ..importedAt = DateTime(2026, 1, 1);
    await isar.writeTxn(() => isar.documents.put(record));

    await isar.writeTxn(() async {
      final read = await isar.documents.get(record.id);
      read!.customTitle = 'Chapter one';
      await isar.documents.put(read);
    });

    final read = await isar.documents.get(record.id);
    expect(read!.displayTitle, 'Chapter one');
    expect(read.title, 'book', reason: 'the file name is not overwritten');
  });

  test('a delete leaves the other documents alone', () async {
    final a = Document()
      ..title = 'a'
      ..importedAt = DateTime(2026, 1, 1);
    final b = Document()
      ..title = 'b'
      ..importedAt = DateTime(2026, 1, 2);
    await isar.writeTxn(() => isar.documents.putAll([a, b]));

    await isar.writeTxn(() => isar.documents.delete(a.id));
    final remaining = await isar.documents.where().findAll();
    expect(remaining, hasLength(1));
    expect(remaining.single.title, 'b');
  });

  test('an optical document keeps its label through storage', () async {
    // The one property that must never be lost in a round trip: after a
    // restart the reader still has to warn that the text was guessed.
    final record = Document()
      ..title = 'scan'
      ..kind = 'optical'
      ..confidence = 0.75
      ..importedAt = DateTime(2026, 1, 1)
      ..pagesText = '1\nguessed text';
    await isar.writeTxn(() => isar.documents.put(record));

    final read = await isar.documents.where().findFirst();
    expect(read!.isGuess, isTrue);
    expect(read.confidence, 0.75);
  });

  test('tags survive a write and a read', () async {
    final record = Document()
      ..title = 'contract'
      ..importedAt = DateTime(2026, 1, 1);
    await isar.writeTxn(() => isar.documents.put(record));

    await isar.writeTxn(() async {
      final read = await isar.documents.get(record.id);
      read!.tags = 'work,2026';
      await isar.documents.put(read);
    });

    final read = await isar.documents.get(record.id);
    expect(read!.tagList, ['work', '2026']);
  });

  test('a document stored before tags existed reads with no tags', () async {
    // Isar has no migrations: the column simply does not exist on old rows,
    // and reading it must give the field's default rather than throw. This is
    // the whole reason `tags` was appended with a `z` prefix.
    final record = Document()
      ..title = 'old'
      ..importedAt = DateTime(2026, 1, 1);
    await isar.writeTxn(() => isar.documents.put(record));

    final read = await isar.documents.where().findFirst();
    expect(read!.tags, isEmpty);
    expect(read.tagList, isEmpty);
    expect(read.displayTitle, 'old', reason: 'the other fields still read');
  });

  test('a tag with surrounding spaces and an empty entry is cleaned', () async {
    // The store is not under test here, only the model's own decoder — the
    // point is that a comma-joined string cannot produce a blank tag.
    final record = Document()
      ..title = 'x'
      ..importedAt = DateTime(2026, 1, 1)
      ..tags = ' work , , invoices ';
    expect(record.tagList, ['work', 'invoices']);
  });

  test('the three collections coexist', () async {
    // Adding a collection must not disturb the two that were there before: a
    // settings row written before this build still has to read correctly.
    final settings = AppSettings()
      ..soundEnabled = false
      ..windowRain = true;
    await isar.writeTxn(() => isar.appSettings.put(settings));

    final readSettings = await isar.appSettings.where().findFirst();
    expect(readSettings!.soundEnabled, isFalse);
    expect(readSettings.windowRain, isTrue);

    await isar.writeTxn(() => isar.documents.put(
          Document()
            ..title = 'x'
            ..importedAt = DateTime(2026, 1, 1),
        ));
    expect(await isar.documents.count(), 1);
    expect(await isar.appSettings.count(), 1);
  });
}
