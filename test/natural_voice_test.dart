import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/ai/natural_voice_manifest.dart';

/// The native engine cannot be exercised here, and pretending otherwise would
/// be worse than not testing it. What *can* be tested is the part that decides
/// whether the engine may run at all: the checksum, the exact file list, the
/// on/off flag, and the rate mapping a caller relies on.
void main() {
  group('the manifest', () {
    test('the checksum is pinned, not supplied by the build environment', () {
      // An environment variable was the first idea and was rejected: CI does
      // not pass it, so every release would have carried an empty checksum
      // and installed an unverified archive while appearing to check it.
      expect(NaturalVoiceManifest.sha256, matches(RegExp(r'^[0-9a-f]{64}$')));
    });

    test('the download points at the pinned sherpa-onnx release', () {
      expect(
        NaturalVoiceManifest.downloadUrl,
        contains('k2-fsa/sherpa-onnx/releases/download/tts-models/'),
      );
      expect(
        NaturalVoiceManifest.downloadUrl,
        endsWith('${NaturalVoiceManifest.archiveName}.tar.bz2'),
      );
    });

    test('the file list is exactly what the documented Dart API opens', () {
      // `voice.bin` is the filename in the archive; `voice_style.bin` was the
      // name of the *config field*, and confusing the two would have made a
      // fully installed voice report itself as missing forever.
      expect(NaturalVoiceManifest.files, contains('voice.bin'));
      expect(NaturalVoiceManifest.files, isNot(contains('voice_style.bin')));
      for (final name in [
        'duration_predictor.int8.onnx',
        'text_encoder.int8.onnx',
        'vector_estimator.int8.onnx',
        'vocoder.int8.onnx',
        'tts.json',
        'unicode_indexer.bin',
      ]) {
        expect(NaturalVoiceManifest.files, contains(name));
      }
      expect(NaturalVoiceManifest.files.toSet().length,
          NaturalVoiceManifest.files.length);
    });

    test('the rate used for a child maps to a slower engine speed', () {
      expect(NaturalVoiceManifest.speedForRate(0.5), 1.0);
      expect(NaturalVoiceManifest.speedForRate(0.25), lessThan(1.0));
      expect(NaturalVoiceManifest.speedForRate(0), 1.0);
      expect(NaturalVoiceManifest.speedForRate(-1), 1.0);
      expect(NaturalVoiceManifest.speedForRate(10), lessThanOrEqualTo(2.0));
    });
  });

  group('installation state', () {
    late Directory root;

    setUp(() {
      root = Directory.systemTemp.createTempSync('rafiq-voice-test');
    });

    tearDown(() {
      if (root.existsSync()) root.deleteSync(recursive: true);
    });

    test('a missing directory is not installed', () {
      final dir = NaturalVoiceManifest.directory(root);
      expect(dir.existsSync(), isFalse);
      expect(NaturalVoiceManifest.isInstalled(dir), isFalse);
    });

    test('a partial extraction is not installed', () {
      final dir = NaturalVoiceManifest.directory(root);
      dir.createSync(recursive: true);
      for (final name in NaturalVoiceManifest.files.take(3)) {
        File('${dir.path}${Platform.pathSeparator}$name')
            .writeAsStringSync('not really a model');
      }
      // A "folder exists" check would have passed here and failed on the first
      // word the child said, which is the worst moment to find a bad download.
      expect(NaturalVoiceManifest.isInstalled(dir), isFalse);
    });

    test('all files present means installed', () {
      final dir = NaturalVoiceManifest.directory(root);
      dir.createSync(recursive: true);
      for (final name in NaturalVoiceManifest.files) {
        File('${dir.path}${Platform.pathSeparator}$name')
            .writeAsStringSync('x');
      }
      expect(NaturalVoiceManifest.isInstalled(dir), isTrue);
    });

    test('absent flag means the system voice, not the neural one', () {
      final dir = NaturalVoiceManifest.directory(root);
      expect(NaturalVoiceManifest.isEnabled(dir), isFalse);
    });

    test('the flag round-trips', () async {
      final dir = NaturalVoiceManifest.directory(root);
      await NaturalVoiceManifest.setEnabled(dir, true);
      expect(NaturalVoiceManifest.isEnabled(dir), isTrue);
      await NaturalVoiceManifest.setEnabled(dir, false);
      expect(NaturalVoiceManifest.isEnabled(dir), isFalse);
    });

    test('a corrupt flag falls back to the system voice', () {
      final dir = NaturalVoiceManifest.directory(root);
      dir.createSync(recursive: true);
      NaturalVoiceManifest.enabledFlag(dir).writeAsStringSync('garbage');
      expect(NaturalVoiceManifest.isEnabled(dir), isFalse);
    });
  });
}
