import 'dart:io';

/// The one voice this app is allowed to download, described without touching
/// the native engine.
///
/// Keeping the manifest free of plugin imports is deliberate: the rules about
/// which files must exist, which hash they must have and when the voice is
/// usable are the part that can be wrong, and they are the part a plain unit
/// test can check on any machine without an Android emulator.
///
/// Why this voice and not the ones that sound better on paper:
///
/// - `OmniVoice` is 0.8B Python/PyTorch with CC-BY-NC weights. The app sells
///   `AnimAi+`, so those weights cannot ship, and there is no Flutter path.
/// - `ar_JO-kareem-medium` (Piper) is built on the non-commercial Lessac
///   recordings, so it cannot ship either.
/// - `Nabra-82M` is Apache-2.0 but was trained on diacritized Arabic; every
///   sentence this app writes is undiacritized, so it would guess the short
///   vowels and be less human than the system voice it replaces.
/// - `supertonic-3-ar` is OpenRAIL-M. Commercial use is allowed, it reads
///   ordinary undiacritized Arabic (its own samples use plain text), and it
///   needs no espeak-ng data - which matters because espeak-ng is GPL-3.0 and
///   would attach that obligation to the native library.
///
/// OpenRAIL-M has one duty that concerns us directly: machine-generated speech
/// must be disclosed. `legal_information_screen.dart` carries that line.
class NaturalVoiceManifest {
  const NaturalVoiceManifest._();

  static const String id = 'supertonic3-ar';
  static const String archiveName =
      'sherpa-onnx-supertonic-3-tts-int8-2026-05-11';

  /// Published release asset, pinned by [sha256] below. Nothing is installed
  /// from an unpinned URL: the app already checks LLM weights the same way.
  static const String downloadUrl =
      'https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/'
      'sherpa-onnx-supertonic-3-tts-int8-2026-05-11.tar.bz2';

  /// SHA-256 of the published release asset, computed locally from the
  /// downloaded file before this line was written. A voice model is native
  /// code's input as much as the LLM is, and an unverified archive is the same
  /// class of problem. A builder-supplied environment variable was tried and
  /// rejected: CI does not pass it, so every build would have had an empty
  /// checksum and silently skipped verification.
  static const String sha256 =
      '82fa96f91c4ef8abaae3a14a3f4153facf88bed821d1f7331cec2700f432c427';

  /// The archive holds more languages than Arabic. Only the files the engine
  /// needs are kept, so the app never carries a model it did not choose.
  static const List<String> files = <String>[
    'duration_predictor.int8.onnx',
    'text_encoder.int8.onnx',
    'vector_estimator.int8.onnx',
    'vocoder.int8.onnx',
    'tts.json',
    'unicode_indexer.bin',
    'voice.bin',
  ];

  /// Where the unpacked voice lives. Kept under its own id so a second voice
  /// could be added later without either overwriting the other.
  static Directory directory(Directory appDocuments) =>
      Directory('${appDocuments.path}${Platform.pathSeparator}voice'
          '${Platform.pathSeparator}$id');

  /// True only when every file the engine will open is on disk.
  ///
  /// Checking all of them matters: a partially unpacked voice that passes a
  /// "is the folder there?" check fails on the first word a child says, which
  /// is the worst possible moment to discover a download was interrupted.
  static bool isInstalled(Directory dir) {
    if (!dir.existsSync()) return false;
    return files.every((name) => File('${dir.path}${Platform.pathSeparator}$name')
        .existsSync());
  }

  /// The flag is a one-byte file rather than a field on `AppSettings`: adding
  /// a field there changes every Isar offset, and a voice preference is not
  /// worth a schema migration. It is also easy to reason about when absent -
  /// absent means the system voice, which is what shipped before this feature.
  static File enabledFlag(Directory dir) =>
      File('${dir.path}${Platform.pathSeparator}enabled.txt');

  static bool isEnabled(Directory dir) {
    try {
      return enabledFlag(dir).readAsStringSync().trim() == '1';
    } catch (_) {
      return false;
    }
  }

  static Future<void> setEnabled(Directory dir, bool enabled) async {
    if (!dir.existsSync()) await dir.create(recursive: true);
    await enabledFlag(dir).writeAsString(enabled ? '1' : '0');
  }

  /// Maps the app's existing `rate` onto the engine's `speed`.
  ///
  /// Both are multipliers of normal speed, so this is a direct scale, not an
  /// inverse. `flutter_tts` uses 0.5 for the slow, child-friendly voice the app
  /// has always used, and sherpa-onnx uses 1.0 for normal - hence `rate * 2`.
  ///
  /// The first version divided instead: a slower `rate` produced a *faster*
  /// engine speed. A test caught it before it reached a child, which is the
  /// only reason the pet would not have started talking twice as fast when the
  /// natural voice was switched on.
  static double speedForRate(double rate) {
    if (rate <= 0) return 1.0;
    return (rate * 2.0).clamp(0.5, 2.0);
  }
}
