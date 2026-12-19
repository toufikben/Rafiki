import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa_onnx;

import 'natural_voice_manifest.dart';
import 'voice_pcm.dart';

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

  /// Synthesis threads: up to 2, never more than the phone has cores.
  ///
  /// Capped at 2 (was 4) after a device freeze with load average ~30:
  /// streamed speech synthesises *while* the brain generates, and
  /// 4 sherpa threads + the LLM's own threads + TTS playback saturated
  /// every core until the OS froze the UI. Two threads keep sentence
  /// turnaround near-instant without starving generation.
  static final int _synthThreads =
      Platform.numberOfProcessors.clamp(1, 2).toInt();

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
        // Two threads (capped at the core count): the class comment above
        // records why 4 was reduced to 2. Synthesis runs in the worker
        // isolate, so these threads never touch the UI.
        numThreads: _synthThreads,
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
      // 6 diffusion steps, not the default 8. Independent benchmarks
      // (supertonic3 BENCHMARKS, Parrot, voice-edge-benches) measure
      // 8->6 at ~1.4x faster end-to-end with quality at the floor
      // other shippers settled on (5-6 steps; below that the voice
      // turns metallic). The vector estimator is 86-91% of latency,
      // so step count is the one real lever Supertonic exposes.
      numSteps: 6,
      speed: speed,
      extra: <String, String>{'lang': lang},
    );
    final audio = _tts!.generateWithConfig(text: text, config: generation);
    // Supertonic leaves 300-600 ms of leading silence, ~300 ms at every
    // punctuation mark and 500-700 ms at the end. Streamed chunks are played
    // back-to-back, so all of that would be heard as a late start and long
    // pauses at commas and sentence ends. Tighten it before writing the WAV;
    // if the model produced nothing, keep the original so the caller's
    // failure handling sees the same empty audio as before.
    final tightened = tightenSpeechSilence(
      audio.samples,
      sampleRate: audio.sampleRate,
    );
    final path = '${dir.path}${Platform.pathSeparator}'
        'spoken-${DateTime.now().microsecondsSinceEpoch}.wav';
    sherpa_onnx.writeWave(
      filename: path,
      samples:
          tightened.isEmpty ? audio.samples : Float32List.fromList(tightened),
      sampleRate: audio.sampleRate,
    );
    return path;
  }

  Future<void> free() async {
    _tts?.free();
    _tts = null;
    _loadedFrom = null;
    _stopWorker();
  }

  // --- Synthesis in a worker isolate -------------------------------------
  //
  // `generateWithConfig` is a synchronous native call: on the UI isolate a
  // long chat answer blocks the whole interface for seconds while the pet
  // "pronounces" it — the freeze that remained after the chat-session fix,
  // because it lived in the mouth, not the brain. The engine therefore
  // lives in a long-lived worker isolate (the ~120 MB model is loaded once
  // there, not per utterance) and the UI isolate only waits on a port.

  Isolate? _worker;
  SendPort? _workerPort;
  ReceivePort? _workerReplies;
  bool _workerFailed = false;
  Completer<SendPort>? _workerStart;
  int _workerSeq = 0;
  final Map<int, Completer<String>> _workerPending = <int, Completer<String>>{};

  /// Like [synthesize], but the native work runs in the worker isolate.
  ///
  /// Falls back to the direct call when a worker cannot be spawned, so a
  /// platform without isolates degrades to the old behaviour instead of
  /// going silent. Errors from the worker are rethrown for the caller's
  /// existing fallback-to-system-voice handling.
  Future<String> synthesizeIsolated({
    required Directory dir,
    required String text,
    required String lang,
    required double speed,
  }) async {
    try {
      await _ensureWorker();
    } catch (_) {
      _workerFailed = true;
    }
    final port = _workerPort;
    if (_workerFailed || port == null) {
      return synthesize(dir: dir, text: text, lang: lang, speed: speed);
    }
    final id = ++_workerSeq;
    final completer = Completer<String>();
    _workerPending[id] = completer;
    port.send(<Object?>[id, dir.path, text, lang, speed]);
    return completer.future;
  }

  Future<void> _ensureWorker() async {
    if (_workerPort != null || _workerFailed) return;
    // One spawn at a time. `warmUpNatural` fires at app start and can overlap
    // the first spoken line; both calls used to see `_worker == null` while
    // the spawn was still pending and each opened its own isolate, loading
    // the ~120 MB model twice. Later callers wait on the one start.
    final existing = _workerStart;
    if (existing != null) {
      await existing.future;
      return;
    }
    final starting = Completer<SendPort>();
    _workerStart = starting;
    final replies = ReceivePort();
    _workerReplies = replies;
    replies.listen((Object? message) {
      if (message is SendPort) {
        _workerPort = message;
        if (!starting.isCompleted) starting.complete(message);
        return;
      }
      if (message is List && message.length == 3) {
        final pending = _workerPending.remove(message[0] as int);
        if (pending == null || pending.isCompleted) return;
        final error = message[2] as String?;
        if (error != null) {
          pending.completeError(StateError(error));
        } else {
          pending.complete(message[1] as String);
        }
      }
    });
    try {
      _worker = await Isolate.spawn(
        _naturalVoiceWorkerMain,
        replies.sendPort,
        debugName: 'rafiq-natural-voice',
        errorsAreFatal: false,
      );
    } catch (error, stack) {
      _workerStart = null;
      _workerReplies = null;
      replies.close();
      if (!starting.isCompleted) starting.completeError(error, stack);
    }
    await starting.future;
  }

  void _stopWorker() {
    _worker?.kill(priority: Isolate.immediate);
    _worker = null;
    _workerPort = null;
    final starting = _workerStart;
    _workerStart = null;
    if (starting != null && !starting.isCompleted) {
      starting.completeError(StateError('voice worker stopped'));
    }
    _workerReplies?.close();
    _workerReplies = null;
    for (final pending in _workerPending.values) {
      if (!pending.isCompleted) {
        pending.completeError(StateError('voice worker stopped'));
      }
    }
    _workerPending.clear();
  }
}

/// The worker isolate's entry point: owns one [NaturalVoiceEngine] (model
/// loaded once, reused) and answers synthesis requests by id.
void _naturalVoiceWorkerMain(SendPort mainPort) {
  final requests = ReceivePort();
  mainPort.send(requests.sendPort);
  final engine = NaturalVoiceEngine();
  requests.listen((Object? message) async {
    if (message is! List || message.length != 5) return;
    final id = message[0] as int;
    try {
      final path = await engine.synthesize(
        dir: Directory(message[1] as String),
        text: message[2] as String,
        lang: message[3] as String,
        speed: (message[4] as num).toDouble(),
      );
      mainPort.send(<Object?>[id, path, null]);
    } catch (error) {
      mainPort.send(<Object?>[id, null, '$error']);
    }
  });
}
