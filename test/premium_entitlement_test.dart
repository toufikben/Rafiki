import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isar/isar.dart';
import 'package:rafiq/core/models/pet_state.dart';
import 'package:rafiq/data/database.dart';
import 'package:rafiq/features/wardrobe/wardrobe_screen.dart';
import 'package:rafiq/providers/pet_provider.dart';
import 'package:rafiq/services/ad_service.dart';
import 'package:rafiq/services/entitlement_store.dart';
import 'package:rafiq/services/purchase_service.dart';

void main() {
  late Directory directory;
  late Directory support;
  late String databaseName;
  late StreamController<bool> grants;

  setUp(() async {
    // AdService is process-global static state; reset between tests so
    // assertions measure this test's seeding, not a previous one's.
    AdService.setPremium(false);
    grants = StreamController<bool>.broadcast();
    await Isar.initializeIsarCore(download: true);
    databaseName = 'premium_${DateTime.now().microsecondsSinceEpoch}';
    directory = await Directory.systemTemp.createTemp('rafiq_premium_');
    support = await Directory.systemTemp.createTemp('rafiq_support_');
    EntitlementStore.debugDirectoryOverride = support;
    await Database.init(directory: directory.path, name: databaseName);
  });

  tearDown(() async {
    await Database.close(deleteFromDisk: true);
    EntitlementStore.debugDirectoryOverride = null;
    if (await directory.exists()) {
      await directory.delete(recursive: true);
    }
    if (await support.exists()) {
      await support.delete(recursive: true);
    }
    await grants.close();
  });

  ProviderContainer bootContainer({bool fakeGrants = true}) {
    final container = ProviderContainer(
      overrides: [
        if (fakeGrants)
          premiumGrantStreamProvider.overrideWithValue(grants.stream),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  test('a purchase grant marks the pet premium, suppresses ads, persists',
      () async {
    final container = bootContainer();
    final notifier = container.read(petProvider.notifier);
    await notifier.createPet('Nimbus', 'dog');
    expect(container.read(petProvider)!.isPremium, isFalse);
    expect(AdService.isPremium, isFalse);

    // Simulate the billing plugin reporting a purchased/restored product.
    grants.add(true);
    await Future<void>.delayed(Duration.zero);

    final pet = container.read(petProvider)!;
    expect(pet.isPremium, isTrue);
    expect(pet.premiumSince, isNotNull);
    expect(AdService.isPremium, isTrue);

    // A duplicate grant is idempotent: the original premiumSince survives.
    final since = pet.premiumSince;
    grants.add(true);
    await Future<void>.delayed(Duration.zero);
    expect(container.read(petProvider)!.premiumSince, since);

    // The entitlement must survive process death, so it has to be persisted.
    await notifier.persistedToDisk;
    final stored = await Database.getPet();
    expect(stored!.isPremium, isTrue);
    expect(stored.premiumSince, isNotNull);
  });

  test('the pet display cache survives restart, the store still decides ads',
      () async {
    // Manually managed: the first container must be torn down before the
    // second boots, so it deliberately skips the addTearDown auto-dispose.
    final first = ProviderContainer(
      overrides: [
        premiumGrantStreamProvider.overrideWithValue(grants.stream),
      ],
    );
    await first.read(petProvider.notifier).createPet('Nimbus', 'dog');
    grants.add(true);
    await Future<void>.delayed(Duration.zero);
    expect(first.read(petProvider)!.isPremium, isTrue);
    await first.read(petProvider.notifier).persistedToDisk;
    first.dispose();
    AdService.setPremium(false);

    // Fresh container on the same database emulates a cold start.
    // The static flag is still false: the grant arrived on a fake stream that
    // never touched PurchaseService, so anything the second boot believes has
    // to come from disk. That is the point of the assertion below.
    expect(PurchaseService.isPremium, isFalse);
    final second = bootContainer();
    await second.read(petProvider.notifier).initialized;

    expect(second.read(petProvider)!.isPremium, isTrue,
        reason: 'the display cache is restored so the pet keeps its look');
    expect(second.read(petProvider)!.name, 'Nimbus');
    expect(
      AdService.isPremium,
      isFalse,
      reason: 'only the store may turn ads off; a restored field must not',
    );
    expect(
      const Unlock(premium: true)
          .isOpen(second.read(petProvider)!,
              premiumUser: PurchaseService.isPremium),
      isFalse,
      reason: 'a restored field must not open paid content either',
    );
  });

  group('the entitlement bypass is closed', () {
    // The bug: `Unlock.isOpen` accepted the pet's persisted `isPremium` field
    // as proof of purchase. The field survives a backup-and-restore, so paid
    // content unlocked with no store transaction behind it. These tests fail
    // on the old code and pass only on the single-authority version.

    test('a forged pet field does not unlock a premium wardrobe item', () {
      final pet = PetState()
        ..name = 'Nimbus'
        ..species = 'dog'
        ..isPremium = true
        ..evolutionStage = 5
        ..totalInteractions = 999;

      const crown = Unlock(premium: true);
      expect(
        crown.isOpen(pet, premiumUser: false),
        isFalse,
        reason: 'pet.isPremium alone must never open a paid item',
      );
      // The same pet with the store's answer opens it.
      expect(crown.isOpen(pet, premiumUser: true), isTrue);
    });

    test('a forged pet field does not suppress ads at startup', () async {
      // Persist a pet that claims premium, with no store grant anywhere.
      final now = DateTime.now();
      final seeded = PetState()
        ..name = 'Nimbus'
        ..species = 'dog'
        ..birthDate = now
        ..lastInteraction = now
        ..lastFed = now
        ..lastPlayed = now
        ..lastUpdated = now
        ..isPremium = true;
      await Database.savePet(seeded);
      AdService.setPremium(false);

      final container = bootContainer();
      await container.read(petProvider.notifier).initialized;

      expect(PurchaseService.isPremium, isFalse);
      expect(
        AdService.isPremium,
        isFalse,
        reason: 'the persisted pet field must not turn ads off by itself',
      );
    });

    test('a real grant still works when the store is the source', () async {
      // This must go through the service, not through the fake stream. The pet
      // listens to `PurchaseService.entitlementChanges`, so a grant injected
      // into the stream proves the *listener* works while saying nothing about
      // whether the store is the authority. Feeding the service is the honest
      // simulation of a billing callback.
      PurchaseService.debugReset();
      // No fake stream here: the point is that the real wiring carries a real
      // store answer all the way to the pet.
      final container = bootContainer(fakeGrants: false);
      await container.read(petProvider.notifier).createPet('Nimbus', 'dog');
      await PurchaseService.debugRecordStoreAnswer(premium: true);
      await Future<void>.delayed(Duration.zero);
      expect(PurchaseService.entitlementSource, EntitlementSource.store);
      expect(AdService.isPremium, isTrue);
      const crown = Unlock(premium: true);
      expect(
        crown.isOpen(container.read(petProvider)!,
            premiumUser: PurchaseService.isPremium),
        isTrue,
        reason: 'a genuine grant must not be blocked by the fix',
      );
    });
  });

  group('EntitlementStore', () {
    test('a cached grant is honoured inside the grace window', () async {
      await EntitlementStore.write(premium: true, at: DateTime.now());
      final read = await EntitlementStore.read();
      expect(read.premium, isTrue);
      expect(read.source, EntitlementSource.cache);
    });

    test('a cached grant expires past the grace window', () async {
      await EntitlementStore.write(
        premium: true,
        at: DateTime.now().subtract(EntitlementStore.grace + const Duration(days: 1)),
      );
      final read = await EntitlementStore.read();
      expect(read.premium, isFalse);
      expect(read.source, EntitlementSource.none);
    });

    test('a revocation overwrites the cached grant', () async {
      await EntitlementStore.write(premium: true, at: DateTime.now());
      await EntitlementStore.write(premium: false, at: DateTime.now());
      final read = await EntitlementStore.read();
      expect(read.premium, isFalse,
          reason: 'a lapsed subscription must not survive in the cache');
    });

    test('clear removes the cache', () async {
      await EntitlementStore.write(premium: true, at: DateTime.now());
      await EntitlementStore.clear();
      final read = await EntitlementStore.read();
      expect(read.premium, isFalse);
      expect(read.source, EntitlementSource.none);
    });

    test('a corrupt cache is not a grant', () async {
      final file = File('${support.path}/rafiq_entitlement.json');
      await file.writeAsString('{ this is not json');
      final read = await EntitlementStore.read();
      expect(read.premium, isFalse);
      expect(read.source, EntitlementSource.none);
    });
  });
}
