import 'dart:io';

import 'package:flutter_gemma/flutter_gemma.dart';

import '../core/utils/diag_log.dart';
import 'embedding_catalog.dart';
import 'embedding_engine.dart';

/// The only file in the app that talks to the embedding runtime.
///
/// Everything else — what to remember, when to search, how to rank, what to do
/// when a vector is missing — lives in [SemanticMemory] and [SemanticIndex],
/// which are plain Dart and can be tested without a phone. This file exists so
/// the plugin types stop here.
class GemmaEmbeddingEngine implements EmbeddingEngine {
  GemmaEmbeddingEngine({required this.model});

  final EmbeddingRecommendation model;

  EmbeddingModel? _native;
  Future<void>? _opening;

  @override
  String get modelId => model.id;

  @override
  int get dimensions => model.dimensions;

  @override
  bool get isReady => _native != null;

  @override
  Future<void> ensureReady() => _opening ??= _open();

  Future<void> _open() async {
    if (_native != null) return;
    try {
      // `getActiveEmbedder` builds the model from the active spec, which is the
      // spec the install wrote and the one `hasActiveEmbedder` checks. Asking
      // for it by path instead would work on the phone that installed it and
      // fail on the next launch, because the active identity is what persists.
      final native = await FlutterGemma.getActiveEmbedder(
        preferredBackend: PreferredBackend.cpu,
      );
      _native = native;
      DiagLog.event('semantic: embedder open (${model.label})');
    } catch (error) {
      _opening = null;
      DiagLog.event('semantic: embedder open failed ($error)');
      rethrow;
    }
  }

  @override
  Future<List<double>> embed(String text, {required bool asQuery}) async {
    await ensureReady();
    final native = _native;
    if (native == null) {
      throw StateError('Embedding model is not loaded');
    }
    return native.generateEmbedding(
      text,
      taskType:
          asQuery ? TaskType.retrievalQuery : TaskType.retrievalDocument,
    );
  }

  @override
  Future<void> close() async {
    final native = _native;
    _native = null;
    _opening = null;
    try {
      await native?.close();
    } catch (_) {}
  }
}

/// Whether an embedding brain is installed and active right now.
bool hasInstalledEmbeddingModel() {
  try {
    return FlutterGemma.hasActiveEmbedder();
  } catch (_) {
    return false;
  }
}

/// Builds the engine for the installed embedding model, or null when there is
/// none.
///
/// Assigned to [defaultEmbeddingEngineFactory] at startup rather than imported
/// by `SemanticMemory`, so the plugin stays out of every file a test can reach.
/// A model that is present but will not build returns null instead of throwing:
/// the pet then falls back to word-based recall, which is what it did before
/// this existed.
Future<EmbeddingEngine?> buildDefaultEmbeddingEngine() async {
  if (!hasInstalledEmbeddingModel()) return null;
  final path = await resolveEmbeddingModelPath(defaultEmbeddingModel);
  if (path == null) {
    DiagLog.event('semantic: embedding model registered but no file on disk');
    return null;
  }
  return GemmaEmbeddingEngine(model: defaultEmbeddingModel);
}

/// Where the installed embedding model's `.tflite` lives, or null when it is
/// not installed.
///
/// `getModelPath` is documented as computed rather than stat-ed, so the file is
/// checked: an install whose bytes were cleared otherwise reports a path and
/// the first `embed` call fails somewhere much less informative.
Future<String?> resolveEmbeddingModelPath(EmbeddingRecommendation model) async {
  try {
    final path = await FlutterGemma.getModelPath(model.fileName);
    if (await File(path).exists()) return path;
    return null;
  } catch (_) {
    return null;
  }
}

/// Downloads and installs the embedding brain.
///
/// Two files, and both are required: the LiteRT graph and the SentencePiece
/// tokenizer it was trained with. A tokenizer from another model does not fail
/// — it tokenises into the wrong ids and the vectors land in the wrong place,
/// which reaches the person as a pet that recalls the wrong line.
///
/// [hfToken] is optional and only needed for the gated repositories. It is not
/// stored anywhere: it is used for this download and dropped.
Future<void> installEmbeddingModel({
  required EmbeddingRecommendation model,
  String? hfToken,
  void Function(int progress)? onModelProgress,
  void Function(int progress)? onTokenizerProgress,
}) async {
  final builder = FlutterGemma.installEmbedder()
      .modelFromNetwork(model.downloadUrl!, token: hfToken)
      .tokenizerFromNetwork(model.tokenizerUrl!, token: hfToken);
  if (onModelProgress != null) {
    builder.withModelProgress(onModelProgress);
  }
  if (onTokenizerProgress != null) {
    builder.withTokenizerProgress(onTokenizerProgress);
  }
  await builder.install();
  DiagLog.event('semantic: installed ${model.id}');
}

/// Removes the embedding model, its files and its identity.
Future<void> uninstallEmbeddingModel() async {
  try {
    await FlutterGemma.uninstallEmbedder();
    DiagLog.event('semantic: uninstalled');
  } catch (error) {
    DiagLog.event('semantic: uninstall failed ($error)');
  }
}
