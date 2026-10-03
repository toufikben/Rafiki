import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/ai/local_model_manager.dart';

/// The system file dialog hands the app a copy under `cache/file_picker/`,
/// and the plugin registers exactly that path. The cache is Android's to
/// purge whenever it needs room, so a model the user installed a week ago
/// can silently stop loading. The bytes have to be somewhere the app owns
/// before the install is handed over.
void main() {
  late Directory picker;
  late Directory managed;
  late List<String> handedTo;

  setUp(() async {
    picker = await Directory.systemTemp.createTemp('rafiq_picker_');
    managed = await Directory.systemTemp.createTemp('rafiq_managed_');
    handedTo = [];
  });

  tearDown(() async {
    if (await picker.exists()) await picker.delete(recursive: true);
    if (await managed.exists()) await managed.delete(recursive: true);
  });

  File pickedModel(String name, int bytes) {
    final file = File('${picker.path}/$name');
    file.writeAsBytesSync(List<int>.filled(bytes, 11));
    return file;
  }

  LocalModelManager manager() => LocalModelManager(
        modelStorageDirectory: () async => managed.path,
        fileInstaller: (path, modelType, onProgress) async {
          handedTo.add(path);
        },
      );

  test('installs a picked model from bytes the app owns, not the picker cache',
      () async {
    final source = pickedModel('LFM2.5-230M_int4.litertlm', 1024 * 1024);

    await manager().installFromFile(path: source.path);

    expect(handedTo, hasLength(1));
    final installed = handedTo.single;
    expect(
      installed.startsWith('${picker.path}/'),
      isFalse,
      reason: 'a path under the cache can be purged at any time',
    );
    expect(File(installed).existsSync(), isTrue);
    expect(File(installed).lengthSync(), await source.length());
  });

  test('reinstalling a name replaces the bytes it kept', () async {
    final source = pickedModel('m.litertlm', 1024 * 1024);
    await manager().installFromFile(path: source.path);
    source.writeAsBytesSync(List<int>.filled(2 * 1024 * 1024, 5));

    await manager().installFromFile(path: source.path);

    expect(File(handedTo.last).lengthSync(), 2 * 1024 * 1024);
  });
}
