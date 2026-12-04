/// The second kind of brain: one that does not write sentences.
///
/// A chat brain turns words into other words. An embedding brain turns words
/// into a point in space, and points that are close together mean the same
/// thing. That is the one thing the shipped `RootScorer` cannot do: it relates
/// "متضايق" to "ضغط" through shared letters, but it has no way to relate
/// "مديري ضغط عليّ" to "العمل مرهق" at all, because those sentences share no
/// word. A person notices exactly that failure ("I told you this last week"),
/// and no amount of extra prompt text fixes it.
///
/// Kept in its own file rather than appended to [recommendedModels] because it
/// is installed by a different code path (`FlutterGemma.installEmbedder`, which
/// needs a model **and** a tokenizer) and because the router must never propose
/// it: it cannot answer a message, so "the largest capable model" would be a
/// wrong answer for every [TaskKind].
class EmbeddingRecommendation {
  const EmbeddingRecommendation({
    required this.id,
    required this.label,
    required this.approxSizeMB,
    required this.sizeBytes,
    required this.sha256,
    required this.tokenizerSizeBytes,
    required this.tokenizerSha256,
    required this.license,
    required this.source,
    required this.notes,
    required this.minRamGB,
    required this.dimensions,
    this.gated = false,
    this.downloadUrl,
    this.tokenizerUrl,
  });

  final String id;
  final String label;
  final int approxSizeMB;

  /// Exact published size, for the free-space check and the progress estimate.
  final int sizeBytes;

  /// Lower-case hex SHA-256 of the published `.tflite`.
  final String sha256;

  /// Size and hash of the SentencePiece tokenizer that pairs with it.
  ///
  /// Not optional: the LiteRT embedding backend refuses to build a forward pass
  /// without a tokenizer path, and a tokenizer from a different model produces
  /// vectors in the wrong space — which does not fail, it just ranks badly.
  final int tokenizerSizeBytes;
  final String tokenizerSha256;

  final String license;

  /// Human-readable pointer to the official distribution.
  final String source;
  final String notes;
  final int minRamGB;

  /// Output width of the pooled vector. Recorded so the index file can say
  /// which model produced it and refuse vectors from another one.
  final int dimensions;

  /// True for repositories that require a Hugging Face account.
  ///
  /// Surfaced honestly in the UI: a download that will answer 401 is better
  /// refused with a sentence than attempted and reported as "no internet",
  /// which is what the generic error path would say.
  final bool gated;

  final String? downloadUrl;
  final String? tokenizerUrl;

  String get fileName => Uri.parse(downloadUrl ?? '').pathSegments.last;
  String get tokenizerFileName =>
      Uri.parse(tokenizerUrl ?? '').pathSegments.last;
}

/// The embedding brains this app can install. One entry, deliberately.
///
/// EmbeddingGemma-300M is the only on-device text embedder with a LiteRT build,
/// a permissive-enough licence for a paid app, and real Arabic coverage in the
/// multilingual space. A second entry would be a second vector space, and mixing
/// two spaces in one index silently ruins retrieval — so the index records the
/// model id and a different model is a reason to rebuild, not to add.
const recommendedEmbeddingModels = <EmbeddingRecommendation>[
  EmbeddingRecommendation(
    id: 'embeddinggemma-300m',
    label: 'EmbeddingGemma 300M',
    approxSizeMB: 171,
    sizeBytes: 179132472,
    sha256: 'ad09e81557203cb0e177abf9bf8727dfe138a7d394aa0f70f0b2ed16432e121a',
    tokenizerSizeBytes: 4683319,
    tokenizerSha256:
        'd6daa52d93d7aad10e8388bd526c4e501d914b47177398d1d9621f1fe48438c7',
    license: 'Gemma Terms of Use',
    source: 'litert-community/embeddinggemma-300m',
    notes: 'Finds what you meant, not just the words you used. Runs fully on '
        'this phone; nothing is uploaded.',
    minRamGB: 3,
    dimensions: 768,
    gated: true,
    downloadUrl: 'https://huggingface.co/litert-community/embeddinggemma-300m/'
        'resolve/main/embeddinggemma-300M_seq512_mixed-precision.tflite',
    tokenizerUrl: 'https://huggingface.co/litert-community/embeddinggemma-300m/'
        'resolve/main/sentencepiece.model',
  ),
];

/// The single catalog entry, or null when the id is not ours.
EmbeddingRecommendation? embeddingModelById(String id) {
  for (final model in recommendedEmbeddingModels) {
    if (model.id == id) return model;
  }
  return null;
}

/// The default embedding brain: the first, and currently the only, entry.
EmbeddingRecommendation get defaultEmbeddingModel =>
    recommendedEmbeddingModels.first;
