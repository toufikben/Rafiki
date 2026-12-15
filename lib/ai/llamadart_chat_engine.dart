import 'dart:io';
import 'dart:math' as math;

import 'package:llamadart/llamadart.dart' as ld;

import '../core/utils/diag_log.dart';
import 'chat_engine.dart';

/// [ChatEngine] backed by llamadart's llama.cpp runtime (GGUF files).
///
/// Why this exists: measured CPU decode through llama.cpp's kernels is
/// roughly 2-3x LiteRT-LM's CPU path on Tensor-class silicon (xebench
/// Qwen3-1.7B: 17.7 vs 6.7 tok/s), and llamadart exposes the thread
/// count that flutter_gemma never did. It sits behind the same seam as
/// the LiteRT engine, so the service, guard, hedge and fallbacks above
/// it are shared unchanged.
///
/// Status: spike. Compiled and covered by construction tests, but NOT
/// yet selected by AIService and with no catalog/install wiring — the
/// current default engine remains FlutterGemmaChatEngine until the
/// GGUF catalog entries land and on-device tok/s on the owner's phone
/// proves the win (see docs/STATUS.md research round).
/// How many llama.cpp threads a CPU topology described by per-core
/// performance scores (scheduler `cpu_capacity`, or max frequency as a
/// fallback) should run.
///
/// llama.cpp's compute threads meet at a barrier after every operation,
/// so a thread placed on a slow efficiency core stalls every step: on a
/// 2-big-core phone (the owner's Helio G85: 2× Cortex-A75 + 6× A55) three
/// threads are *slower* than two, because the third lands on an A55 and
/// drags each barrier to its pace. Counting only cores at or above
/// [bigRatio] of the fastest core's score, clamped to 1..4, sizes the
/// pool to the cores that can actually keep up. An empty or unreadable
/// topology keeps the historical default of 3.
int llamaThreadsForTopScores(List<int> scores, {double bigRatio = 0.7}) {
  if (scores.isEmpty) return 3;
  final top = scores.reduce(math.max);
  if (top <= 0) return 3;
  final big = scores.where((s) => s >= top * bigRatio).length;
  return big.clamp(1, 4);
}

class LlamaDartChatEngine implements ChatEngine {
  LlamaDartChatEngine({
    required this.modelPath,
    required this.modelIdForReport,
    int? threads,
  }) : threads = threads ?? _detectThreads();

  /// Absolute path of the GGUF file this engine owns.
  final String modelPath;

  /// The catalog id reported while this engine is the active one, in the
  /// same naming space the service compares session identity with.
  final String modelIdForReport;

  /// CPU threads for both prompt processing and decode, sized to the
  /// phone's fast cores by [_detectThreads] unless explicitly given.
  /// The cap stays well under the core count: sherpa TTS synthesis runs
  /// alongside generation (4+4 saturated the test phone into an ANR
  /// freeze, load average ~30), and on big.LITTLE phones a thread on a
  /// slow core stalls llama.cpp's per-operation barrier for all.
  final int threads;

  /// Reads the scheduler's per-core `cpu_capacity` (falling back to
  /// `cpuinfo_max_freq`) and sizes the pool via [llamaThreadsForTopScores].
  /// Any failure — non-Android, missing files — keeps the default of 3.
  static int _detectThreads() {
    if (!Platform.isAndroid) return 3;
    try {
      final capacities = _readCpuScores('cpu_capacity');
      if (capacities.length >= 2) return llamaThreadsForTopScores(capacities);
      final freqs = _readCpuScores('cpufreq/cpuinfo_max_freq');
      if (freqs.length >= 2) {
        // Max frequencies compress the gap (A55s clock near their A75
        // siblings), so the freq fallback needs a tighter ratio.
        return llamaThreadsForTopScores(freqs, bigRatio: 0.92);
      }
    } catch (_) {}
    return 3;
  }

  static List<int> _readCpuScores(String leaf) {
    final scores = <int>[];
    for (var i = 0; i < 16; i++) {
      final file = File('/sys/devices/system/cpu/cpu$i/$leaf');
      if (!file.existsSync()) break;
      final value = int.tryParse(file.readAsStringSync().trim());
      if (value != null) scores.add(value);
    }
    return scores;
  }

  @override
  bool get hasModel => File(modelPath).existsSync();

  @override
  String? get activeModelId => hasModel ? modelIdForReport : null;

  @override
  Future<ChatSession> open(ChatOpenRequest request) async {
    // Prefill runs in large chunks (micro-batch 512), so its barrier
    // cost is amortised over hundreds of tokens and the slow cores
    // genuinely help there; decode re-meets the barrier every token,
    // which is why [threads] stays sized to the fast cores while the
    // batch pool may borrow two more. On the owner's G85 that is
    // decode 2 / prefill 4 instead of 2/2 for both.
    final batchThreads = math.min(Platform.numberOfProcessors, threads + 2);
    final engine = await ld.LlamaEngine.load(
      ld.LlamaModel(ld.ModelSource.path(modelPath)),
      params: ld.ModelParams(
        numberOfThreads: threads,
        numberOfThreadsBatch: batchThreads,
        contextSize: request.maxTokens,
      ),
      backend: ld.LlamaBackend(),
    );
    DiagLog.event(
      'chat-engine: session open ($modelIdForReport, llama.cpp, '
      'threads $threads batch $batchThreads)',
    );
    final session = ld.ChatSession(
      engine,
      systemPrompt: request.systemInstruction,
      maxContextTokens: request.maxTokens,
    );
    return _LlamaDartSession(engine, session, request);
  }
}

class _LlamaDartSession implements ChatSession {
  _LlamaDartSession(this._engine, this._session, this._request);

  final ld.LlamaEngine _engine;
  final ld.ChatSession _session;
  final ChatOpenRequest _request;
  String? _pendingUser;

  @override
  Future<void> addUser(String text) async {
    _pendingUser = text;
  }

  @override
  Future<void> addToolResponse({
    required String name,
    required Map<String, dynamic> response,
  }) async {
    // The conversation session opens without tools today, so this is
    // unreachable in practice; keep the seam honest if that changes.
    _session.addMessage(
      ld.LlamaChatMessage.withContent(
        role: ld.LlamaChatRole.tool,
        content: [
          ld.LlamaToolResultContent(id: name, name: name, result: response),
        ],
      ),
    );
  }

  @override
  Stream<EngineReply> reply() async* {
    final text = _pendingUser ?? '';
    _pendingUser = null;
    // Thinking stays off for interactive chat (same choice as the LiteRT
    // engine): hundreds of reasoning tokens would land before the first
    // visible word at phone decode speeds. Tool-call fragments are
    // ignored for the same reason the service disables the menu: a
    // fragment stream that was never collected cannot become a
    // validated call, and surfacing it as text would leak scaffolding.
    await for (final chunk in _session.create(
      [ld.LlamaTextContent(text)],
      params: ld.GenerationParams(
        maxTokens: _request.maxOutputTokens,
        temp: _request.temperature,
        topK: 40,
        topP: 0.95,
        // Flush every token piece to Dart immediately. The defaults
        // (8 tokens / 512 bytes) batch native output before the UI and
        // the streaming-speech queue ever see it — at phone decode
        // speeds that is seconds of artificial silence between bursts.
        streamBatchTokenThreshold: 1,
        streamBatchByteThreshold: 1,
      ),
      enableThinking: false,
    )) {
      final token = chunk.text;
      if (token.isNotEmpty) yield EngineText(token);
    }
  }

  @override
  Future<void> stop() async {
    _engine.cancelGeneration();
  }

  @override
  Future<void> close() async {
    await _engine.dispose();
  }
}
