import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/core/models/app_settings.dart';
import 'package:rafiq/core/models/document.dart';
import 'package:rafiq/core/models/pet_state.dart';
import 'package:rafiq/data/database.dart';

/// "Delete all data" has to mean all of it.
///
/// The first version of this method cleared `petStates` and nothing else. The
/// settings row (language, kids-mode PIN, sensory choices) and the document
/// table (text extracted from files the person imported) survived, while the
/// privacy policy promised they would not. A wipe that leaves a copy behind is
/// worse than no button: the person stops looking for it.
void main() {
  late Directory dir;

  setUpAll(() async {
    dir = await Directory.systemTemp.createTemp('rafiq_wipe_test');
    await Database.init(directory: dir.path, name: 'wipe_test_db');
  });

  tearDownAll(() async {
    await Database.isar.close();
    if (await dir.exists()) await dir.delete(recursive: true);
  });

  test('the settings row does not survive the full wipe', () async {
    final settings = AppSettings()..languageMode = 'ar';
    await Database.saveSettings(settings);
    expect((await Database.getSettings()).languageMode, 'ar');

    await Database.deleteEverything();

    // A fresh row is returned rather than the saved one, so the language,
    // sensory profile and kids-mode PIN are all gone.
    final after = await Database.getSettings();
    expect(after.languageMode, isNot('ar'));
  });

  test('deleting only the pet keeps the person\'s settings', () async {
    // The narrower contract: removing a pet must not reset the language.
    await Database.saveSettings(AppSettings()..languageMode = 'ar');
    await Database.deleteAll();
    expect((await Database.getSettings()).languageMode, 'ar');
  });

  test('imported documents do not survive a wipe', () async {
    final now = DateTime.now();
    await Database.isar.writeTxn(() async {
      await Database.isar.documents.put(
        Document()
          ..title = 'A letter'
          ..sourcePath = '/tmp/a.txt'
          ..pagesText = 'what the letter said'
          ..importedAt = now,
      );
    });
    expect(await Database.isar.documents.count(), 1);

    await Database.deleteAll();

    expect(await Database.isar.documents.count(), 0);
  });

  test('the pet does not survive a wipe, which was the only part that worked',
      () async {
    final now = DateTime.now();
    await Database.savePet(
      PetState()
        ..name = 'Nimbus'
        ..species = 'dog'
        ..birthDate = now
        ..lastInteraction = now
        ..lastFed = now
        ..lastPlayed = now
        ..lastUpdated = now,
    );

    await Database.deleteAll();

    expect(await Database.getPet(), isNull);
  });

  test('one wipe clears all three collections at once', () async {
    final now = DateTime.now();
    await Database.savePet(
      PetState()
        ..name = 'Together'
        ..species = 'cat'
        ..birthDate = now
        ..lastInteraction = now
        ..lastFed = now
        ..lastPlayed = now
        ..lastUpdated = now,
    );
    await Database.saveSettings(AppSettings()..languageMode = 'en');
    await Database.isar.writeTxn(() async {
      await Database.isar.documents.put(
        Document()
          ..title = 'Second letter'
          ..sourcePath = '/tmp/b.txt'
          ..pagesText = 'text'
          ..importedAt = DateTime.now(),
      );
    });

    await Database.deleteEverything();

    expect(await Database.isar.petStates.count(), 0);
    expect(await Database.isar.appSettings.count(), 0);
    expect(await Database.isar.documents.count(), 0);
  });
}
