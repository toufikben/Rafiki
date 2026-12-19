import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:piper_phonemize/piper_phonemize.dart' as piper_phonemize;
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa_onnx;

import 'arabic_speech_text.dart';
import 'piper_voice_manifest.dart';
import 'voice_pcm.dart';

/// The native side of the optional fast (Piper/VITS) voice.
///
/// Same shape as [NaturalVoiceEngine]: synthesis runs in a long-lived
/// worker isolate (the synchronous native call must never block the UI
/// isolate), one [sherpa_onnx.OfflineTts] per installed voice is loaded
/// once and reused, and every failure rethrows into VoiceService's
/// fallback ladder (natural voice, then system voice).
///
/// Piper is single-pass where Supertonic runs six diffusion steps, so
/// its synthesis latency is a fraction of the natural voice's — that is
/// the whole reason it exists here: streamed chat clauses start
/// speaking sooner and the seams between them shrink.
class PiperVoiceEngine {
  final Map<String, sherpa_onnx.OfflineTts> _ttsByVoice =
      <String, sherpa_onnx.OfflineTts>{};
  final Map<String, String> _loadedFrom = <String, String>{};

  static bool _bindingsReady = false;
  static bool _phonemizerBindingsReady = false;
  static String? _phonemizerDataDir;

  /// Synthesis threads: up to 2, same cap as the natural voice (the
  /// freeze that capped it was thread saturation during generation).
  static final int _synthThreads =
      Platform.numberOfProcessors.clamp(1, 2).toInt();

  String _file(Directory dir, String name) =>
      '${dir.path}${Platform.pathSeparator}$name';

  /// sherpa-onnx 2.x removed its embedded espeak-ng phonemizer, so a Piper
  /// VITS model given raw text produces no audio at all. Text has to be
  /// converted to espeak phoneme code points first and handed to
  /// [OfflineTtsGenerationConfig.phonemeCodepoints]. The phonemizer keeps
  /// one process-global espeak state; initialising again returns 0 (already
  /// ready), while a negative return is a real failure.
  void _ensurePhonemizer(Directory dir) {
    if (!_phonemizerBindingsReady) {
      piper_phonemize.initBindings();
      _phonemizerBindingsReady = true;
    }
    final dataDir = _file(dir, 'espeak-ng-data');
    if (_phonemizerDataDir == null) {
      final rc = piper_phonemize.PiperPhonemize.initialize(dataDir);
      if (rc < 0) {
        throw StateError('piper phonemizer failed to initialise ($rc)');
      }
      _phonemizerDataDir = dataDir;
    }
  }

  sherpa_onnx.OfflineTts _prepare(PiperVoice voice, Directory dir) {
    if (!_bindingsReady) {
      sherpa_onnx.initBindings();
      _bindingsReady = true;
    }
    final existing = _ttsByVoice[voice.id];
    if (existing != null && _loadedFrom[voice.id] == dir.path) {
      return existing;
    }
    // One Piper model stays resident at a time. Holding the Arabic and the
    // English voice together, on top of the natural voice and the language
    // model, is what pushed the 6 GB test phone into full swap and froze
    // the app; switching language now reloads in about a second instead.
    for (final other in _ttsByVoice.keys.toList(growable: false)) {
      if (other == voice.id) continue;
      _ttsByVoice.remove(other)?.free();
      _loadedFrom.remove(other);
    }
    existing?.free();
    final vits = sherpa_onnx.OfflineTtsVitsModelConfig(
      model: _file(dir, voice.modelFile),
      tokens: _file(dir, 'tokens.txt'),
    );
    final config = sherpa_onnx.OfflineTtsConfig(
      model: sherpa_onnx.OfflineTtsModelConfig(
        vits: vits,
        numThreads: _synthThreads,
        debug: false,
      ),
    );
    final tts = sherpa_onnx.OfflineTts(config);
    _ttsByVoice[voice.id] = tts;
    _loadedFrom[voice.id] = dir.path;
    return tts;
  }

  /// Synthesizes [text] with [voice] from [voiceDir] to a WAV file.
  /// [speed] is the sherpa speed multiplier (1.0 = normal).
  Future<String> synthesize({
    required PiperVoice voice,
    required Directory voiceDir,
    required String text,
    required double speed,
  }) async {
    _ensurePhonemizer(voiceDir);
    // Arabic takes the clean-up pass and a small speed offset before the
    // phonemizer sees it. English is already handled correctly by espeak-ng
    // and any change there would alter a voice the owner has approved.
    final spoken =
        voice.espeakVoice == 'ar' ? ArabicSpeechText.normalise(text) : text;
    final effectiveSpeed = voice.espeakVoice == 'ar'
        ? (speed * ArabicSpeechText.speedFactor).clamp(0.5, 2.0)
        : speed;
    final sentences = piper_phonemize.PiperPhonemize.phonemize(
      spoken,
      voice: voice.espeakVoice,
    ).where((sentence) => sentence.isNotEmpty).toList(growable: false);
    if (sentences.isEmpty) {
      throw StateError('piper phonemizer returned no phonemes');
    }
    final tts = _prepare(voice, voiceDir);
    final generation = sherpa_onnx.OfflineTtsGenerationConfig(
      sid: 0,
      speed: effectiveSpeed,
      phonemeCodepoints: sentences,
    );
    final audio = tts.generateWithConfig(text: '', config: generation);
    if (audio.samples.isEmpty) {
      throw StateError('piper produced no audio samples');
    }
    final tightened = tightenSpeechSilence(
      audio.samples,
      sampleRate: audio.sampleRate,
    );
    final path = '${voiceDir.path}${Platform.pathSeparator}'
        'piper-${voice.id}-${DateTime.now().microsecondsSinceEpoch}.wav';
    sherpa_onnx.writeWave(
      filename: path,
      samples:
          tightened.isEmpty ? audio.samples : Float32List.fromList(tightened),
      sampleRate: audio.sampleRate,
    );
    return path;
  }

  Future<void> free() async {
    for (final tts in _ttsByVoice.values) {
      tts.free();
    }
    _ttsByVoice.clear();
    _loadedFrom.clear();
    _stopWorker();
  }

  // --- Synthesis in a worker isolate (same pattern as the natural voice)

  Isolate? _worker;
  SendPort? _workerPort;
  ReceivePort? _workerReplies;
  bool _workerFailed = false;
  Completer<SendPort>? _workerStart;
  int _workerSeq = 0;
  final Map<int, Completer<String>> _workerPending = <int, Completer<String>>{};

  Future<String> synthesizeIsolated({
    required PiperVoice voice,
    required Directory voiceDir,
    required String text,
    required double speed,
  }) async {
    try {
      await _ensureWorker();
    } catch (_) {
      _workerFailed = true;
    }
    final port = _workerPort;
    if (_workerFailed || port == null) {
      return synthesize(
          voice: voice, voiceDir: voiceDir, text: text, speed: speed);
    }
    final id = ++_workerSeq;
    final completer = Completer<String>();
    _workerPending[id] = completer;
    port.send(<Object?>[id, voice.id, voiceDir.path, text, speed]);
    return completer.future;
  }

  Future<void> _ensureWorker() async {
    if (_workerPort != null || _workerFailed) return;
    // One spawn at a time: two callers that overlap the spawn both saw
    // `_worker == null` and started their own isolate, loading the model
    // twice. The second caller now waits on the first start.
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
        _piperVoiceWorkerMain,
        replies.sendPort,
        debugName: 'rafiq-piper-voice',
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
      starting.completeError(StateError('piper voice worker stopped'));
    }
    _workerReplies?.close();
    _workerReplies = null;
    for (final pending in _workerPending.values) {
      if (!pending.isCompleted) {
        pending.completeError(StateError('piper voice worker stopped'));
      }
    }
    _workerPending.clear();
  }
}

/// The worker isolate's entry point: owns one [PiperVoiceEngine] and
/// answers synthesis requests by id.
void _piperVoiceWorkerMain(SendPort mainPort) {
  final requests = ReceivePort();
  mainPort.send(requests.sendPort);
  final engine = PiperVoiceEngine();
  requests.listen((Object? message) async {
    if (message is! List || message.length != 5) return;
    final id = message[0] as int;
    final voice = PiperVoiceManifest.byId(message[1] as String);
    if (voice == null) {
      mainPort.send(<Object?>[id, null, 'unknown piper voice']);
      return;
    }
    try {
      final path = await engine.synthesize(
        voice: voice,
        voiceDir: Directory(message[2] as String),
        text: message[3] as String,
        speed: (message[4] as num).toDouble(),
      );
      mainPort.send(<Object?>[id, path, null]);
    } catch (error) {
      mainPort.send(<Object?>[id, null, '$error']);
    }
  });
}
