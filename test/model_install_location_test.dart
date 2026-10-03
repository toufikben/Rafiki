import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/ai/local_model_manager.dart';

/// The system file dialog copies what the user picked into the app cache and
/// hands back that path, and the plugin registers it as it stands. Android
/// purges the cache whenever it needs room, so a model installed a week ago
/// can silently stop loading. Bytes that come from the cache have to be moved
/// somewhere the app owns first — and bytes that did not come from there must
/// not be duplicated, because a model file is hundreds of megabytes.
void main() {
  late Directory cache;
  late Directory vault;
  late Directory managed;
  late List<String> handedTo;

  setUp(() async {
    cache = await Directory.systemTemp.createTemp('rafiq_cache_');
    vault = await Directory.systemTemp.createTemp('rafiq_vault_');
    managed = await Directory.systemTemp.createTemp('rafiq_managed_');
    handedTo = [];
  });

  tearDown(() async {
    for (final dir in [cache, vault, managed]) {
      if (await dir.exists()) await dir.delete(recursive: true);
    }
  });

  File model(Directory dir, String name, int bytes) =>
      File('${dir.path}/$name')..writeAsBytesSync(List<int>.filled(bytes, 11));

  LocalModelManager manager() => LocalModelManager(
        modelStorageDirectory: () async => managed.path,
        cacheDirectory: () async => cache.path,
        fileInstaller: (path, modelType, onProgress) async {
          handedTo.add(path);
        },
      );

  test('a model picked from the cache installs from bytes the app owns',
      () async {
    final picked = model(cache, 'LFM2.5-230M_int4.litertlm', 1024 * 1024);

    await manager().installFromFile(path: picked.path);

    expect(handedTo, hasLength(1));
    final installed = handedTo.single;
    expect(
      installed.startsWith('${cache.path}/'),
      isFalse,
      reason: 'a path under the cache can be purged at any time',
    );
    expect(File(installed).existsSync(), isTrue);
    expect(File(installed).lengthSync(), await picked.length());
  });

  test('reinstalling a name replaces the bytes it kept', () async {
    final picked = model(cache, 'm.litertlm', 1024 * 1024);
    await manager().installFromFile(path: picked.path);
    picked.writeAsBytesSync(List<int>.filled(2 * 1024 * 1024, 5));

    await manager().installFromFile(path: picked.path);

    expect(File(handedTo.last).lengthSync(), 2 * 1024 * 1024);
  });

  test('a vault model is registered where it lies, not copied a second time',
      () async {
    final shared = model(vault, 'LFM2.5-230M_int4.litertlm', 1024 * 1024);

    await manager().installFromFile(path: shared.path);

    expect(handedTo, [shared.path]);
    expect(managed.listSync(), isEmpty);
  });
}
