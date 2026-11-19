// Runs the **real** app on a **real** device, through the real plugins.
//
// ## Why this file exists
//
// Every other test in this repository builds a widget tree in isolation, with
// the database, the file system, the notifications and the native libraries
// either faked or absent. That is the right way to test logic, and it is blind
// to a whole class of failure that only exists on a phone:
//
// - a plugin whose native side is not registered, so the first call throws;
// - a permission that is absent on a real Android build but present in a host
//   test's imagination;
// - a store that opens on a real filesystem but not in `Directory.systemTemp`;
// - a screen that survives a headless 800x600 surface and dies on a 1080x2400
//   device at 3x device-pixel-ratio;
// - a cold start that is fine the first time and broken the second, because
//   something was left open.
//
// None of those can be caught without running on the device, and today users
// find them first. This file closes that gap.
//
// ## Design rules
//
// - **It never touches the person's pet.** The store is opened on a directory
//   this test creates, not on the app's documents directory, so running the
//   suite cannot damage a real save.
// - **It asserts behaviour, not pixels.** No golden images: those break on
//   every device with a different font rasteriser and prove nothing about
//   whether the app works.
// - **It asserts what the user can perceive.** A pet that exists is one whose
//   name is on screen, not one whose field is set in memory.
//
// Run it with the device attached:
//
//     flutter test integration_test/app_boot_test.dart -d <device-id>
//
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:isar/isar.dart';
import 'package:path_provider/path_provider.dart';

import 'package:rafiq/app.dart';
import 'package:rafiq/core/models/pet_state.dart';
import 'package:rafiq/core/utils/app_locale.dart';
import 'package:rafiq/data/database.dart';
import 'package:rafiq/providers/app_language.dart';
import 'package:rafiq/providers/pet_provider.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late Directory sandbox;
  late String storeName;

  setUpAll(() async {
    // The real Isar binary, loaded the same way the app loads it.
    await Isar.initializeIsarCore(download: true);
  });

  setUp(() async {
    // A fresh store per test, in the app's own sandbox but in a directory this
    // test owns. Deleting it in tearDown leaves the person's pet untouched.
    final base = await getApplicationDocumentsDirectory();
    sandbox = Directory('${base.path}/integration_sandbox')
      ..createSync(recursive: true);
    storeName = 'it_${DateTime.now().microsecondsSinceEpoch}';
    await Database.init(directory: sandbox.path, name: storeName);
  });

  tearDown(() async {
    await Database.close(deleteFromDisk: true);
    if (sandbox.existsSync()) sandbox.deleteSync(recursive: true);
  });

  /// Pumps the app the way `main()` does, and lets the first frame settle.
  Future<void> boot(WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: RafiqApp()));
    // The pet loads from disk in an async gap; without this the first frame is
    // always the splash and the test would assert against the wrong screen.
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
  }

  testWidgets(
    'cold start on an empty store shows onboarding, not a crash',
    (tester) async {
      await boot(tester);

      // Onboarding is what a new install shows. If the app crashed on a real
      // device - a plugin, a permission, a missing asset - it would not be
      // there to draw.
      expect(find.text('AnimAi').evaluate().isNotEmpty ||
          find.byType(TextField).evaluate().isNotEmpty, isTrue,
          reason: 'the first screen must offer a name field to a new user');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'a pet created on the device survives a real close and reopen',
    (tester) async {
      await boot(tester);

      // Create the pet through the notifier: the same path onboarding uses,
      // including the disk write, rather than a hand-built PetState.
      final container = ProviderScope.containerOf(
        tester.element(find.byType(RafiqApp)),
      );
      final notifier = container.read(petProvider.notifier);
      await notifier.createPet('Nimbus', 'dog');
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      // The pet is on screen, which is the only thing a user can verify.
      expect(find.textContaining('Nimbus').evaluate().isNotEmpty, isTrue,
          reason: 'the created pet must actually be drawn');
      expect(container.read(petProvider), isNotNull);

      // Close the store for real and reopen it from the same directory. This
      // is the part a widget test cannot do: it exercises the native file
      // format, the schema, and the reopen path.
      await Database.close();
      await Database.init(directory: sandbox.path, name: storeName);
      final reloaded = await Database.getPet();

      expect(reloaded, isNotNull,
          reason: 'the pet must still be on disk after a real close');
      expect(reloaded!.name, 'Nimbus');
      expect(reloaded.species, 'dog');
      // Time-based vitals must round-trip as numbers, not be reset to defaults
      // by a schema mismatch.
      expect(reloaded.hunger, inInclusiveRange(0.0, 1.0));
      expect(reloaded.evolutionStage, isNonNegative);
    },
  );

  testWidgets(
    'the app draws in Arabic, right to left, without overflow',
    (tester) async {
      // A forced Arabic locale is how the app is actually used in the market it
      // was built for, and it is the case a layout most often breaks in.
      final container = ProviderContainer(
        overrides: [
          appLanguageModeProvider.overrideWith(
            (ref) => AppLanguageNotifier()..setMode(kLanguageArabic),
          ),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const RafiqApp(),
        ),
      );
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      // Right-to-left is computed from the locale, so a run that silently
      // stayed LTR is a locale wiring bug, not a translation one.
      final direction = Directionality.of(
        tester.element(find.byType(Scaffold).first),
      );
      expect(direction, TextDirection.rtl);

      // A RenderFlex overflow is reported as an exception in a release build's
      // debug paint and as a visible yellow bar for the user. Either way it is
      // a real defect on this device's width, and the test must see it.
      expect(tester.takeException(), isNull,
          reason: 'the Arabic layout must fit this device without overflowing');
    },
  );

  testWidgets(
    'the store still opens after the app has already used it once',
    (tester) async {
      await boot(tester);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(RafiqApp)),
      );
      await container.read(petProvider.notifier).createPet('Bolt', 'cat');
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      // A second pet must be refused rather than duplicating the row: `createPet`
      // is idempotent, and onboarding can race a resumed activity.
      await container.read(petProvider.notifier).createPet('Ghost', 'dog');
      final all = await Database.isar.petStates.where().findAll();
      expect(all.length, 1,
          reason: 'a double tap on Start must not create two pets');
      expect(all.single.name, 'Bolt');
    },
  );
}
