import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/ai/local_model_manager.dart';

/// A model installed with `fromFile()` is registered where it already lives
/// (the file picker's own directory), not in the app documents folder. The
/// vault export must follow that registered path or it reports the bytes as
/// missing for every locally picked model.
void main() {
  group('LocalModelManager.installedFilePath', () {
    late Directory directory;

    setUp(() async {
      directory = await Directory.systemTemp.createTemp('rafiq_model_path_');
    });

    tearDown(() async {
      if (await directory.exists()) await directory.delete(recursive: true);
    });

    test('returns the registered path even when it is outside documents',
        () async {
      final picked = File('${directory.path}/LFM2.5-230M_int4.litertlm')
        ..writeAsBytesSync(List<int>.filled(64, 7));
      final manager = LocalModelManager(
        pathResolver: (fileName) async => picked.path,
      );

      expect(
        await manager.installedFilePath('LFM2.5-230M_int4.litertlm'),
        picked.path,
      );
    });

    test('throws when the registered path no longer has bytes', () async {
      final gone = '${directory.path}/deleted.litertlm';
      final manager = LocalModelManager(
        pathResolver: (fileName) async => gone,
      );

      expect(
        () => manager.installedFilePath('deleted.litertlm'),
        throwsStateError,
      );
    });
  });
}
