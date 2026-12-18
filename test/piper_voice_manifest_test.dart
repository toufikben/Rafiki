import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/ai/piper_voice_manifest.dart';

/// Manifest rules only (same split as the natural voice): which voice
/// serves which reply language, what "installed" means, and the
/// enable flag. Synthesis itself needs the native runtime.
void main() {
  group('PiperVoiceManifest.forLanguageTag', () {
    test('Arabic tags route to the Arabic voice', () {
      expect(PiperVoiceManifest.forLanguageTag('ar')?.id, 'ar');
      expect(PiperVoiceManifest.forLanguageTag('ar-DZ')?.id, 'ar');
      expect(PiperVoiceManifest.forLanguageTag('ar_SA')?.id, 'ar');
    });

    test('English tags route to the English voice', () {
      expect(PiperVoiceManifest.forLanguageTag('en')?.id, 'en');
      expect(PiperVoiceManifest.forLanguageTag('en-GB')?.id, 'en');
    });

    test('languages without a Piper voice return null', () {
      expect(PiperVoiceManifest.forLanguageTag('fr'), isNull);
      expect(PiperVoiceManifest.forLanguageTag('ja'), isNull);
      expect(PiperVoiceManifest.forLanguageTag(''), isNull);
    });
  });

  group('PiperVoiceManifest pins', () {
    test('every voice is hash-pinned with a plausible size', () {
      expect(PiperVoiceManifest.voices.length, 2);
      for (final voice in PiperVoiceManifest.voices) {
        expect(voice.sha256.length, 64, reason: voice.id);
        expect(voice.sizeBytes, greaterThan(60 * 1024 * 1024));
        expect(voice.sizeBytes, lessThan(80 * 1024 * 1024));
        expect(voice.downloadUrl, contains('sherpa-onnx'));
        expect(voice.espeakVoice, isNotEmpty);
      }
      expect(PiperVoiceManifest.byId('ar')?.espeakVoice, 'ar');
      expect(PiperVoiceManifest.byId('en')?.espeakVoice, 'en-us');
    });
  });

  group('PiperVoiceManifest installation state', () {
    late Directory docs;

    setUp(() async {
      docs = await Directory.systemTemp.createTemp('piper_manifest');
    });

    tearDown(() async {
      if (docs.existsSync()) await docs.delete(recursive: true);
    });

    final arabic = PiperVoiceManifest.voices.firstWhere((v) => v.id == 'ar');

    Future<void> writeInstalledFiles(Directory voiceDir) async {
      // The caller may or may not have made the folder already; writing the
      // model must not depend on that.
      await voiceDir.create(recursive: true);
      await File('${voiceDir.path}${Platform.pathSeparator}${arabic.modelFile}')
          .writeAsBytes(const [0]);
      await File('${voiceDir.path}${Platform.pathSeparator}tokens.txt')
          .writeAsBytes(const [0]);
      for (final name in PiperVoiceManifest.espeakDataFiles) {
        final file = File(
          '${voiceDir.path}${Platform.pathSeparator}'
          '${name.replaceAll('/', Platform.pathSeparator)}',
        );
        await file.parent.create(recursive: true);
        await file.writeAsBytes(const [0]);
      }
    }

    test('not installed until model, tokens and espeak data all exist',
        () async {
      final voiceDir = PiperVoiceManifest.voiceDirectory(docs, arabic);
      expect(PiperVoiceManifest.isInstalled(voiceDir, arabic), isFalse);

      await voiceDir.create(recursive: true);
      await File('${voiceDir.path}${Platform.pathSeparator}${arabic.modelFile}')
          .writeAsBytes(const [0]);
      expect(PiperVoiceManifest.isInstalled(voiceDir, arabic), isFalse);

      await writeInstalledFiles(voiceDir);
      expect(PiperVoiceManifest.isInstalled(voiceDir, arabic), isTrue);

      // A bare espeak-ng-data folder is not enough: the phonemizer opens
      // phontab/phondata, so a partial unpack must not claim installed.
      final essential = File(
        '${voiceDir.path}${Platform.pathSeparator}espeak-ng-data'
        '${Platform.pathSeparator}phondata',
      );
      await essential.delete();
      expect(PiperVoiceManifest.isInstalled(voiceDir, arabic), isFalse);
    });

    test('enable flag defaults off and round-trips', () async {
      final root = PiperVoiceManifest.rootDirectory(docs);
      expect(PiperVoiceManifest.isEnabled(root), isFalse);
      await PiperVoiceManifest.setEnabled(root, true);
      expect(PiperVoiceManifest.isEnabled(root), isTrue);
      await PiperVoiceManifest.setEnabled(root, false);
      expect(PiperVoiceManifest.isEnabled(root), isFalse);
    });

    test('handles is true only when enabled and the voice is installed',
        () async {
      final voiceDir = PiperVoiceManifest.voiceDirectory(docs, arabic);
      await writeInstalledFiles(voiceDir);
      expect(PiperVoiceManifest.handles(docs, 'ar'), isFalse);

      await PiperVoiceManifest.setEnabled(
          PiperVoiceManifest.rootDirectory(docs), true);
      expect(PiperVoiceManifest.handles(docs, 'ar-DZ'), isTrue);
      expect(PiperVoiceManifest.handles(docs, 'en'), isFalse);
      expect(PiperVoiceManifest.handles(docs, 'fr'), isFalse);
    });
  });
}
