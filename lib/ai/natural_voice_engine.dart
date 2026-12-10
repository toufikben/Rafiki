import 'dart:io';

import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa_onnx;

import 'natural_voice_manifest.dart';

/// The native side of the optional natural voice.
///
/// Everything that can be decided without the plugin lives in
/// [NaturalVoiceManifest], so this file is the only place that imports
/// `sherpa_onnx`. A failure here never silences the pet: [VoiceService] catches
/// it and falls back to the system voice it used before this feature existed.
class NaturalVoiceEngine {
  sherpa_onnx.OfflineTts? _tts;
  Directory? _loadedFrom;

  /// The plugin refuses to create any runtime object before this runs
  /// ("Please initialize sherpa-onnx first"). It was never called anywhere
  /// in the app, so every synthesis attempt threw before reaching the native
  /// library and the pet always fell back to the system voice — in every
  /// language, with the failure invisible because it was only a debugPrint
  /// (a no-op in release builds). Verified on device 2026-12-10: the voice
  /// files were installed and switched on, yet every utterance used the
  /// phone's stock TTS.
  static bool _bindingsReady = false;

  /// Builds the engine for [dir], reusing it when the directory is unchanged.
  ///
  /// Rebuilding on every word would reload roughly 120 MB from disk for each
  /// sentence, which on the test phone is long enough that a child has stopped
  /// listening before the pet starts speaking.
  Future<void> _prepare(Directory dir) async {
    if (!_bindingsReady) {
      sherpa_onnx.initBindings();
      _bindingsReady = true;
    }
    if (_tts != null && _loadedFrom?.path == dir.path) return;
    await free();
    final native = sherpa_onnx.OfflineTtsSupertonicModelConfig(
      durationPredictor: _file(dir, 'duration_predictor.int8.onnx'),
      textEncoder: _file(dir, 'text_encoder.int8.onnx'),
      vectorEstimator: _file(dir, 'vector_estimator.int8.onnx'),
      vocoder: _file(dir, 'vocoder.int8.onnx'),
      ttsJson: _file(dir, 'tts.json'),
      unicodeIndexer: _file(dir, 'unicode_indexer.bin'),
      voiceStyle: _file(dir, 'voice.bin'),
    );
    final config = sherpa_onnx.OfflineTtsConfig(
      model: sherpa_onnx.OfflineTtsModelConfig(
        supertonic: native,
        numThreads: 2,
        debug: false,
      ),
    );
    _tts = sherpa_onnx.OfflineTts(config);
    _loadedFrom = dir;
  }

  static String _file(Directory dir, String name) =>
      '${dir.path}${Platform.pathSeparator}$name';

  /// Synthesizes [text] to a WAV file and returns its path.
  ///
  /// [lang] is a code from [SpokenLanguage.naturalVoiceLanguages] — the model
  /// speaks 31 languages and picks phonetics from this value alone, so passing
  /// the wrong one produces speech that is wrong but not silent.
  ///
  /// A fresh path is used per call so playback cannot start reading a file
  /// that a previous, still-playing utterance is about to overwrite. The
  /// file is owned by [VoiceService], which removes it after playback.
  Future<String> synthesize({
    required Directory dir,
    required String text,
    required String lang,
    required double speed,
  }) async {
    await _prepare(dir);
    final generation = sherpa_onnx.OfflineTtsGenerationConfig(
      sid: 0,
      numSteps: 8,
      speed: speed,
      extra: <String, String>{'lang': lang},
    );
    final audio = _tts!.generateWithConfig(text: text, config: generation);
    final path = '${dir.path}${Platform.pathSeparator}'
        'spoken-${DateTime.now().microsecondsSinceEpoch}.wav';
    sherpa_onnx.writeWave(
      filename: path,
      samples: audio.samples,
      sampleRate: audio.sampleRate,
    );
    return path;
  }

  Future<void> free() async {
    _tts?.free();
    _tts = null;
    _loadedFrom = null;
  }
}
