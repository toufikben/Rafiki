import 'dart:convert';
import 'dart:typed_data';

/// A store of sentences and the vectors that stand for them.
///
/// ## Why the index is its own class
///
/// The embedding model is native, slow to load, and absent until someone
/// installs it. None of that should be true of the arithmetic: cosine, ranking,
/// capacity, quantisation and the on-disk format are decisions this app makes,
/// and every one of them can be wrong on a phone where no test can reach the
/// model. So the model lives behind [EmbeddingEngine] and the index is plain
/// Dart that any unit test can drive with hand-written vectors.
///
/// ## Why int8 on disk
///
/// 768 dimensions as JSON doubles is about 20 KB per line. Four hundred lines
/// of that is an 8 MB file rewritten on every index change, on a phone, for a
/// feature whose whole point is that it is invisible. Quantised to one signed
/// byte per dimension it is 768 bytes a line plus base64 padding — about 410 KB
/// for the same four hundred lines — and the loss is smaller than the separation
/// between two unrelated sentences. The vectors are renormalised on load, so a
/// quantisation error changes a score in the third decimal, not the ranking.
class SemanticIndex {
  SemanticIndex({
    required this.modelId,
    required this.dimensions,
    int maxEntries = defaultMaxEntries,
  }) : _maxEntries = maxEntries;

  /// The model that produced these vectors.
  ///
  /// Load-bearing, not decoration. Two embedding models produce vectors in
  /// different spaces, and comparing one to the other returns numbers that look
  /// like scores and mean nothing. An index written by another model is
  /// discarded rather than mixed, because a silent wrong answer here reaches the
  /// person as "your pet forgot what you said".
  final String modelId;

  final int dimensions;
  final int _maxEntries;

  /// How many lines the index keeps.
  ///
  /// Recall only ever asks for the two best matches out of the recent
  /// conversation, and the conversation itself is capped at 200 messages. Four
  /// hundred leaves room for facts without letting the file grow without bound.
  static const int defaultMaxEntries = 400;

  final List<SemanticEntry> _entries = <SemanticEntry>[];

  List<SemanticEntry> get entries => List.unmodifiable(_entries);
  int get length => _entries.length;
  bool get isEmpty => _entries.isEmpty;

  /// Adds or replaces the vector for [text].
  ///
  /// Replacing rather than appending because the same sentence said twice is
  /// one memory, and an index that stores it twice spends the second slot on a
  /// duplicate and pushes a real memory out when the cap is reached.
  ///
  /// A vector of the wrong width is refused rather than truncated: it means the
  /// caller mixed models, and a truncated vector would rank as noise instead of
  /// failing where the mistake is.
  void put(String text, List<double> vector, {bool fromUser = true}) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    if (vector.length != dimensions) {
      throw ArgumentError.value(
        vector.length,
        'vector',
        'expected $dimensions dimensions for $modelId',
      );
    }
    final unit = _normalise(vector);
    _entries.removeWhere((e) => e.text == trimmed);
    _entries
        .add(SemanticEntry(text: trimmed, vector: unit, fromUser: fromUser));
    if (_entries.length > _maxEntries) {
      // Oldest first: the list is in insertion order, so the head is the
      // memory that has survived the most turns and is the one to forget.
      _entries.removeRange(0, _entries.length - _maxEntries);
    }
  }

  /// Whether [text] already has a vector.
  bool contains(String text) {
    final trimmed = text.trim();
    return _entries.any((e) => e.text == trimmed);
  }

  /// The [limit] lines closest in meaning to [query], best first.
  ///
  /// Cosine similarity on unit vectors, which is a dot product — kept explicit
  /// rather than optimised into a loop nobody can read, because at four hundred
  /// entries the arithmetic is not the cost.
  List<SemanticHit> search(
    List<double> query, {
    int limit = 2,
    double minimumScore = 0.35,
  }) {
    if (query.length != dimensions || _entries.isEmpty) {
      return const <SemanticHit>[];
    }
    final q = _normalise(query);
    final hits = <SemanticHit>[];
    for (var i = 0; i < _entries.length; i++) {
      final e = _entries[i];
      var dot = 0.0;
      for (var d = 0; d < dimensions; d++) {
        dot += q[d] * e.vector[d];
      }
      if (dot >= minimumScore) {
        hits.add(SemanticHit(
          index: i,
          score: dot.clamp(0.0, 1.0),
          text: e.text,
          fromUser: e.fromUser,
        ));
      }
    }
    hits.sort((a, b) => b.score.compareTo(a.score));
    return hits.length > limit ? hits.sublist(0, limit) : hits;
  }

  /// The index as JSON, ready to be written to a file.
  Map<String, dynamic> toJson() => <String, dynamic>{
        'version': 1,
        'model': modelId,
        'dim': dimensions,
        'entries': <Map<String, dynamic>>[
          for (final e in _entries)
            <String, dynamic>{
              't': e.text,
              'u': e.fromUser,
              'v': _quantise(e.vector),
            },
        ],
      };

  /// Reads an index back, or null when the bytes belong to another model.
  ///
  /// Returns null rather than throwing: a stale or foreign index is a reason to
  /// rebuild, never a reason for the app to fail at startup.
  static SemanticIndex? fromJson(
    Object? raw, {
    required String modelId,
    required int dimensions,
    int maxEntries = defaultMaxEntries,
  }) {
    if (raw is! Map) return null;
    if (raw['model'] != modelId) return null;
    if (raw['dim'] != dimensions) return null;
    final index = SemanticIndex(
      modelId: modelId,
      dimensions: dimensions,
      maxEntries: maxEntries,
    );
    final entries = raw['entries'];
    if (entries is! List) return index;
    for (final entry in entries) {
      if (entry is! Map) continue;
      final text = entry['t'];
      final vector = _dequantise(entry['v'], dimensions);
      if (text is! String || vector == null) continue;
      index.put(text, vector, fromUser: entry['u'] != false);
    }
    return index;
  }

  /// Drops every stored vector, keeping the model identity.
  void clear() => _entries.clear();

  static List<double> _normalise(List<double> v) {
    var sum = 0.0;
    for (final x in v) {
      sum += x * x;
    }
    if (sum <= 0) return List<double>.filled(v.length, 0);
    final inv = 1 / _sqrt(sum);
    return <double>[for (final x in v) x * inv];
  }

  static double _sqrt(double x) {
    // Newton's method: `dart:math` is available, but this keeps the file free of
    // an import that a future WASM build would have to satisfy differently, and
    // six iterations is exact enough at this magnitude.
    if (x <= 0) return 0;
    var guess = x;
    for (var i = 0; i < 24; i++) {
      guess = 0.5 * (guess + x / guess);
    }
    return guess;
  }

  /// One signed byte per dimension, base64-encoded.
  static String _quantise(List<double> unit) {
    final bytes = Int8List(unit.length);
    for (var i = 0; i < unit.length; i++) {
      final scaled = (unit[i].clamp(-1.0, 1.0) * 127).round();
      bytes[i] = scaled;
    }
    // `base64Encode` iterates the list and rejects anything outside 0..255, and
    // a signed byte view hands it negatives for every component below zero —
    // which is half of a typical vector. A Uint8 view of the same bytes is the
    // same on disk and passes.
    return base64Encode(
      bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
    );
  }

  static List<double>? _dequantise(Object? raw, int dimensions) {
    if (raw is! String) return null;
    late final Uint8List bytes;
    try {
      bytes = base64Decode(raw);
    } catch (_) {
      return null;
    }
    if (bytes.length != dimensions) return null;
    final signed = bytes.buffer.asInt8List(bytes.offsetInBytes, dimensions);
    return <double>[for (final b in signed) b / 127.0];
  }
}

/// One remembered line and its unit vector.
class SemanticEntry {
  SemanticEntry({
    required this.text,
    required this.vector,
    required this.fromUser,
  });

  final String text;
  final List<double> vector;
  final bool fromUser;
}

/// One ranked line.
class SemanticHit {
  const SemanticHit({
    required this.index,
    required this.score,
    required this.text,
    required this.fromUser,
  });

  final int index;
  final double score;
  final String text;
  final bool fromUser;
}
