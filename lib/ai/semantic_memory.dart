import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../core/utils/atomic_write.dart';
import '../core/utils/diag_log.dart';
import 'embedding_engine.dart';
import 'semantic_index.dart';

/// Semantic memory that survives restarts.
///
/// Owns three things the rest of the app should not have to:
///
/// 1. **When to spend the model.** Embedding a line is a forward pass; doing it
///    on every message would make chat feel slower than no memory at all. Lines
///    are embedded in a serial queue, at most once each, and a failure leaves
///    the line un-embedded rather than remembered wrongly.
/// 2. **When the file is stale.** The index records the model that produced it,
///    and an index from another model is rebuilt instead of mixed.
/// 3. **When to say nothing.** No engine, no model, or a model that will not
///    load returns an empty result. The caller falls back to the lexical
///    scorer, so the pet keeps working — it just stops being clever about
///    synonyms, which is what it was before this existed.
class SemanticMemory {
  SemanticMemory({
    EmbeddingEngine? engine,
    Future<EmbeddingEngine?> Function()? engineFactory,
    Future<File> Function()? fileProvider,
  })  : _engine = engine,
        _engineFactory = engineFactory,
        _fileProvider = fileProvider;

  /// Set when the caller handed one in, or built on first use.
  EmbeddingEngine? _engine;

  /// How to build an engine when none was handed in.
  ///
  /// Falls back to the top-level binding that `main.dart` assigns, so the
  /// plugin stays out of this file and a test can run without it.
  final Future<EmbeddingEngine?> Function()? _engineFactory;

  final Future<File> Function()? _fileProvider;

  SemanticIndex? _index;
  bool _unavailable = false;
  Future<void>? _loading;
  Future<void> _queue = Future<void>.value();
  bool _dirty = false;

  /// The engine in use, or null when there is no embedding model.
  EmbeddingEngine? get engine => _engine;

  bool get isReady => !_unavailable && (_engine?.isReady ?? false);

  int get length => _index?.length ?? 0;

  /// A one-line description for diagnostics, in the user's words.
  String get description {
    final engine = _engine;
    if (engine == null) return 'not installed';
    final index = _index;
    if (index == null) return 'loading';
    return '${index.length} lines, ${index.dimensions} dimensions';
  }

  Future<File> _file() async {
    final provider = _fileProvider;
    if (provider != null) return provider();
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/rafiq_semantic.json');
  }

  /// Loads the model and the index, or reports that neither is possible.
  Future<void> load() => _loading ??= _load();

  Future<void> _load() async {
    try {
      final engine = _engine ??= await _buildEngine();
      if (engine == null) {
        _unavailable = true;
        return;
      }
      final index = SemanticIndex(
        modelId: engine.modelId,
        dimensions: engine.dimensions,
      );
      final file = await _file();
      if (await file.exists()) {
        final raw = jsonDecode(await file.readAsString());
        final loaded = SemanticIndex.fromJson(
          raw,
          modelId: engine.modelId,
          dimensions: engine.dimensions,
        );
        if (loaded != null) {
          _index = loaded;
          DiagLog.event('semantic: loaded ${loaded.length} lines');
          return;
        }
        // A foreign or corrupt index is discarded, not merged. Merging vectors
        // from two spaces produces numbers that look like scores and mean
        // nothing, and the symptom would be a pet that recalls the wrong line
        // with confidence.
        DiagLog.event('semantic: index discarded (model changed)');
      }
      _index = index;
    } catch (error) {
      _unavailable = true;
      DiagLog.event('semantic: unavailable ($error)');
    }
  }

  /// Builds an engine from the binding, or null when there is no model.
  Future<EmbeddingEngine?> _buildEngine() async {
    final factory = _engineFactory ?? defaultEmbeddingEngineFactory;
    if (factory == null) return null;
    try {
      return await factory();
    } catch (error) {
      DiagLog.event('semantic: engine build failed ($error)');
      return null;
    }
  }

  /// Adds [text] to the index, embedding it in the background queue.
  ///
  /// Returns immediately. A line is remembered once its vector exists; the
  /// alternative — blocking the reply on a forward pass — puts a second of
  /// latency on every message that mentions anything.
  void remember(String text) {
    final trimmed = text.trim();
    if (trimmed.length < 4) return;
    _queue = _queue.then((_) => _embedAndStore(trimmed)).catchError((Object e) {
      DiagLog.event('semantic: remember failed ($e)');
    });
  }

  Future<void> _embedAndStore(String text) async {
    await load();
    final engine = _engine;
    final index = _index;
    if (engine == null || index == null || _unavailable) return;
    if (index.contains(text)) return;
    try {
      await engine.ensureReady();
      final vector = await engine.embed(text, asQuery: false);
      index.put(text, vector);
      _dirty = true;
      await _save();
    } catch (error) {
      DiagLog.event('semantic: embed failed ($error)');
    }
  }

  /// Waits for queued embeddings to finish. Used by tests and by diagnostics.
  Future<void> settle() => _queue;

  /// Re-checks whether an embedding model is installed.
  ///
  /// Called after an install or an uninstall. Without this, a phone that
  /// started with no model stays "unavailable" for the rest of the process and
  /// the newly installed brain never gets used — the person installs 171 MB and
  /// nothing changes, which is the worst possible outcome for a download that
  /// size.
  void invalidate() {
    _unavailable = false;
    _loading = null;
    _engine = null;
  }

  /// [limit] remembered lines closest in meaning to [query].
  Future<List<SemanticHit>> search(String query, {int limit = 2}) async {
    await load();
    final engine = _engine;
    final index = _index;
    if (engine == null || index == null || _unavailable || index.isEmpty) {
      return const <SemanticHit>[];
    }
    try {
      await engine.ensureReady();
      final vector = await engine.embed(query, asQuery: true);
      return index.search(vector, limit: limit);
    } catch (error) {
      DiagLog.event('semantic: search failed ($error)');
      return const <SemanticHit>[];
    }
  }

  Future<void> _save() async {
    if (!_dirty) return;
    final index = _index;
    if (index == null) return;
    _dirty = false;
    try {
      final file = await _file();
      await writeAtomically(file, jsonEncode(index.toJson()));
    } catch (error) {
      _dirty = true;
      debugPrint('Semantic index save failed: $error');
    }
  }

  /// Forgets everything. Called by "delete all data".
  Future<void> clear() async {
    _index?.clear();
    _dirty = true;
    await _save();
    try {
      final file = await _file();
      if (await file.exists()) await file.delete();
    } catch (_) {}
  }

  Future<void> dispose() async {
    await _queue;
    await _save();
    await _engine?.close();
    _engine = null;
    _index = null;
    _loading = null;
  }
}
