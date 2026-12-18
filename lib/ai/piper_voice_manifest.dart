import 'dart:io';

/// One downloadable Piper (VITS) voice: a single speaker in one language.
///
/// Piper is the fast alternative to the natural voice: one forward pass
/// per sentence instead of Supertonic's six diffusion steps, so on the
/// owner's Helio G85 a streamed clause renders in a fraction of the
/// time. It is used for streamed chat replies only; one-shot lines keep
/// the higher-quality natural voice.
///
/// Licensing, recorded honestly because the owner decides with eyes
/// open: the rhasspy/piper-voices cards tag both models below MIT, but
/// the Lessac recordings behind en_US-lessac are historically
/// non-commercial, and sherpa-onnx phonemizes Piper text with
/// espeak-ng (GPL-3.0). The archives are therefore never bundled in
/// the app bundle: they are fetched at runtime from the published
/// sherpa-onnx release URLs (or picked from a device file), verified
/// against the pins below, and stay inert until installed and enabled.
class PiperVoice {
  const PiperVoice({
    required this.id,
    required this.folder,
    required this.modelFile,
    required this.espeakVoice,
    required this.downloadUrl,
    required this.sha256,
    required this.sizeBytes,
  });

  /// Short routing key matched against a reply's primary language.
  final String id;

  /// Top-level folder inside the release tarball.
  final String folder;

  final String modelFile;

  /// espeak-ng voice name from the model's onnx.json (`espeak.voice`).
  final String espeakVoice;

  final String downloadUrl;

  /// SHA-256 of the published tarball, computed locally from the
  /// downloaded file before being pinned here (same rule as the LLM
  /// weights and the natural voice archive).
  final String sha256;

  final int sizeBytes;
}

/// The Piper voices the app may install, described without touching the
/// native engine (same separation as [NaturalVoiceManifest]).
class PiperVoiceManifest {
  const PiperVoiceManifest._();

  static const String id = 'piper-voice';

  static const List<PiperVoice> voices = <PiperVoice>[
    PiperVoice(
      id: 'ar',
      folder: 'vits-piper-ar_JO-kareem-medium',
      modelFile: 'ar_JO-kareem-medium.onnx',
      espeakVoice: 'ar',
      downloadUrl:
          'https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/'
          'vits-piper-ar_JO-kareem-medium.tar.bz2',
      sha256:
          '9ebbcea30e0fbd588f7b2cb45ee897d6aeb1bf5791cbc037a7b5a3f641e3dbce',
      sizeBytes: 67177830,
    ),
    PiperVoice(
      id: 'en',
      folder: 'vits-piper-en_US-lessac-medium',
      modelFile: 'en_US-lessac-medium.onnx',
      espeakVoice: 'en-us',
      downloadUrl:
          'https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/'
          'vits-piper-en_US-lessac-medium.tar.bz2',
      sha256:
          '9e3febfacf0abf4270172d2958bcec246032b7e88efc2720840cc80c93de334e',
      sizeBytes: 67230653,
    ),
  ];

  /// The fast voice for a reply language tag (`ar`, `ar-DZ`, `en-GB`…),
  /// or null when Piper has no voice for it — the caller then stays on
  /// the natural voice, exactly as before this feature existed.
  static PiperVoice? forLanguageTag(String tag) {
    final primary = tag.trim().toLowerCase().split(RegExp(r'[-_]')).first;
    for (final voice in voices) {
      if (voice.id == primary) return voice;
    }
    return null;
  }

  static PiperVoice? byId(String id) {
    for (final voice in voices) {
      if (voice.id == id) return voice;
    }
    return null;
  }

  /// Root under which every installed fast voice lives.
  static Directory rootDirectory(Directory appDocuments) =>
      Directory('${appDocuments.path}${Platform.pathSeparator}$id');

  /// One voice's unpacked folder (the tarball's own top folder).
  static Directory voiceDirectory(Directory appDocuments, PiperVoice voice) =>
      Directory('${rootDirectory(appDocuments).path}${Platform.pathSeparator}'
          '${voice.folder}');

  /// True when the fast voice for [langTag] is enabled and fully installed:
  /// the speech path will try Piper first for that language. Used at startup
  /// to skip warming the ~120 MB natural model when Piper will speak instead.
  static bool handles(Directory appDocuments, String langTag) {
    final voice = forLanguageTag(langTag);
    if (voice == null) return false;
    return isEnabled(rootDirectory(appDocuments)) &&
        isInstalled(voiceDirectory(appDocuments, voice), voice);
  }

  /// True only when everything the engine will open is on disk: the
  /// model, its token table, and the espeak-ng data files the phonemizer
  /// reads. A half-unpacked voice must never pass.
  static const List<String> espeakDataFiles = <String>[
    'espeak-ng-data/phontab',
    'espeak-ng-data/phondata',
    'espeak-ng-data/phonindex',
    'espeak-ng-data/intonations',
  ];

  static bool isInstalled(Directory voiceDir, PiperVoice voice) {
    if (!voiceDir.existsSync()) return false;
    final sep = Platform.pathSeparator;
    if (!File('${voiceDir.path}$sep${voice.modelFile}').existsSync() ||
        !File('${voiceDir.path}${sep}tokens.txt').existsSync()) {
      return false;
    }
    return espeakDataFiles.every((name) => File(
          '${voiceDir.path}$sep${name.split('/').join(sep)}',
        ).existsSync());
  }

  /// One enable flag for the whole fast-voice set, stored at the root
  /// (same one-byte convention as the natural voice).
  static File enabledFlag(Directory root) =>
      File('${root.path}${Platform.pathSeparator}enabled.txt');

  static bool isEnabled(Directory root) {
    try {
      return enabledFlag(root).readAsStringSync().trim() == '1';
    } catch (_) {
      return false;
    }
  }

  static Future<void> setEnabled(Directory root, bool enabled) async {
    if (!root.existsSync()) await root.create(recursive: true);
    await enabledFlag(root).writeAsString(enabled ? '1' : '0');
  }
}
