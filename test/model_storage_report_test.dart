import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/ai/local_model_manager.dart';
import 'package:rafiq/services/model_vault_service.dart';

/// The plugin's own storage stats only count files it manages, so a model
/// installed from the file picker — the common path after the vault work —
/// rendered as "0.0 MB in 0 file(s)" on a phone holding 176 MB of weights.
/// The sizes the dialog shows must come from the registered paths instead.
void main() {
  group('LocalModelManager.storageReport', () {
    late Directory directory;

    setUp(() async {
      directory = await Directory.systemTemp.createTemp('rafiq_storage_');
    });

    tearDown(() async {
      if (await directory.exists()) await directory.delete(recursive: true);
    });

    LocalModelManager managerWith(Map<String, int> fileSizes) {
      for (final entry in fileSizes.entries) {
        File('${directory.path}/${entry.key}')
            .writeAsBytesSync(List<int>.filled(entry.value, 3));
      }
      return LocalModelManager(
        installedLister: () async => fileSizes.keys.toList(),
        pathResolver: (fileName) async => '${directory.path}/$fileName',
      );
    }

    test('sums the bytes of every installed model', () async {
      final report = await managerWith({
        'a.litertlm': 1000,
        'b.litertlm': 2500,
      }).storageReport();

      expect(report.totalBytes, 3500);
      expect(report.fileCount, 2);
    });

    test('skips a registered model whose bytes are gone', () async {
      final report = await managerWith({'gone.litertlm': 1}).storageReport();
      final stale = LocalModelManager(
        installedLister: () async => ['missing.litertlm'],
        pathResolver: (fileName) async => '${directory.path}/$fileName',
      );

      expect(report.totalBytes, 1);
      expect((await stale.storageReport()).totalBytes, 0);
      expect((await stale.storageReport()).fileCount, 0);
    });

    test('resolves each installed name through the plugin registry', () async {
      final resolved = <String>[];
      final manager = LocalModelManager(
        installedLister: () async => ['x.litertlm', 'y.litertlm'],
        pathResolver: (fileName) async {
          resolved.add(fileName);
          return '${directory.path}/absent';
        },
      );

      await manager.storageReport();

      expect(resolved, ['x.litertlm', 'y.litertlm']);
    });
  });

  group('formatVaultEntryLabel', () {
    test('shows the size when the vault knows it', () {
      expect(
        formatVaultEntryLabel('LFM2.5-230M_int4.litertlm', 176756720),
        'LFM2.5-230M_int4.litertlm (~169 MB)',
      );
    });

    test('omits the size rather than claiming a model is empty', () {
      expect(formatVaultEntryLabel('model.litertlm', 0), 'model.litertlm');
    });
  });
}
