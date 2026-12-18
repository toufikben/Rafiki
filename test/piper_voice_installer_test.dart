import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/ai/piper_voice_installer.dart';

/// Removing an installed voice only touches the filesystem, so the real
/// installer can be exercised without the native runtime or the network.
void main() {
  group('PiperVoiceInstaller.remove', () {
    late Directory root;

    setUp(() async {
      root = await Directory.systemTemp.createTemp('piper_remove_test');
    });

    tearDown(() async {
      if (root.existsSync()) await root.delete(recursive: true);
    });

    test('deletes the voice folder and reports true', () async {
      final voiceDir = Directory(
          '${root.path}${Platform.pathSeparator}voice${Platform.pathSeparator}ar');
      await voiceDir.create(recursive: true);
      await File('${voiceDir.path}${Platform.pathSeparator}model.onnx')
          .writeAsBytes(const [1, 2, 3]);

      expect(await PiperVoiceInstaller().remove(voiceDir), isTrue);
      expect(voiceDir.existsSync(), isFalse);
    });

    test('a missing folder is already removed and reports true', () async {
      final absent = Directory(
          '${root.path}${Platform.pathSeparator}voice${Platform.pathSeparator}gone');
      expect(await PiperVoiceInstaller().remove(absent), isTrue);
    });
  });
}
