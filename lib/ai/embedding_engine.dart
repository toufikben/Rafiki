/// The native half of semantic memory: turns text into a vector.
///
/// Deliberately its own file with no imports beyond `dart:` types. The
/// implementation imports the `flutter_gemma` plugin, and a unit test cannot
/// create one — so everything that decides *what* is remembered, *when* it is
/// searched and *how* results are used is written against this interface and
/// tested with a hand-written fake. Only the arithmetic inside the model needs
/// a phone.
abstract class EmbeddingEngine {
  /// The catalog id of the model behind this engine.
  String get modelId;

  /// Width of the vectors it produces.
  int get dimensions;

  /// True when the native model is loaded and can answer.
  bool get isReady;

  /// Loads the model. Safe to call often; the plugin owns the singleton.
  Future<void> ensureReady();

  /// The vector for [text].
  ///
  /// [asQuery] selects the task prefix. EmbeddingGemma is trained with distinct
  /// prefixes for a search query and for a stored document, and using the
  /// document prefix for a query measurably degrades ranking — the model is
  /// looking for a different shape.
  Future<List<double>> embed(String text, {required bool asQuery});

  Future<void> close();
}

/// Builds a ready engine for the installed embedding model, or null when none
/// is installed.
///
/// A settable top-level binding rather than an import, so this file and
/// `SemanticMemory` stay free of the plugin. `main.dart` assigns it at startup;
/// a test assigns its own. Leaving it unset is the "no embedding brain"
/// configuration, and semantic memory then reports itself inert instead of
/// failing.
Future<EmbeddingEngine?> Function()? defaultEmbeddingEngineFactory;
