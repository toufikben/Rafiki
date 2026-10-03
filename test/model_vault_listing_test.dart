import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/services/model_vault_service.dart';

/// A model file the user placed in `Download/RafiqModels` themselves — by
/// cable, from a browser, from another app — sits on disk but was never
/// inserted through MediaStore, so a MediaStore-only query never lists it
/// and the vault screen offers nothing to link. The native side now reports
/// both sources and the Dart side reconciles them into one row per file.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('rafiq/model_vault');

  Future<void> stubVault(
    Future<Object?> Function(MethodCall call) handler,
  ) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, handler);
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );
  }

  Map<String, Object?> row(String name, int sizeBytes) =>
      {'name': name, 'sizeBytes': sizeBytes};

  Future<void> respondWith({
    required List<Map<String, Object?>> mediaStore,
    required List<Map<String, Object?>> directory,
  }) =>
      stubVault((call) async {
        expect(call.method, 'listVault');
        return {'mediaStore': mediaStore, 'directory': directory};
      });

  test('lists a model the directory scan found and MediaStore never heard of',
      () async {
    await respondWith(
      mediaStore: [],
      directory: [row('dropped-in.litertlm', 176756720)],
    );

    final entries = await ModelVaultService.listVault();

    expect(entries.map((e) => e.name), ['dropped-in.litertlm']);
    expect(entries.single.sizeBytes, 176756720);
  });

  test('shows one row when both sources know the same file', () async {
    await respondWith(
      mediaStore: [row('exported.litertlm', 400)],
      directory: [row('exported.litertlm', 400)],
    );

    final entries = await ModelVaultService.listVault();

    expect(entries.map((e) => e.name), ['exported.litertlm']);
  });

  test('uses the size that is actually known when a source reports zero',
      () async {
    await respondWith(
      mediaStore: [row('unscanned.litertlm', 0)],
      directory: [row('unscanned.litertlm', 123456)],
    );

    final entries = await ModelVaultService.listVault();

    expect(entries.single.sizeBytes, 123456);
  });

  test('ignores sidecars and anything that is not a model file', () async {
    await respondWith(
      mediaStore: [row('exported.litertlm.json', 90)],
      directory: [
        row('notes.txt', 12),
        row('MODEL.LITERTLM', 700),
      ],
    );

    final entries = await ModelVaultService.listVault();

    expect(entries.map((e) => e.name), ['MODEL.LITERTLM']);
  });
}
