import 'package:flutter_gemma/flutter_gemma.dart';

/// How demanding a model is, shown as a simple tier in the "brain" screen.
enum ModelTier { light, smart, genius }

/// What a model can actually do, as opposed to how big it is.
///
/// The router used to choose by size alone: "the smallest for a one-liner, the
/// largest for a diary page". That answers "which is cheaper" and not "which is
/// capable", and the two are not the same question. With only a 230M installed,
/// "the largest available" *is* the 230M, so a diary page was routed to it and
/// the model dutifully produced four rambling sentences — worse than the
/// hand-written template the app already had.
///
/// Kept deliberately short. A capability that no model in the catalog declares
/// and no code checks is a schema entry that lies about being meaningful, so
/// `vision` and `ocr` are **not** here: OCR runs on Tesseract, which is a native
/// library rather than a model, and vision is not built. When a model that can
/// see is added, it declares [vision] and the router starts refusing tasks that
/// need it — that is the moment the value earns its place, not before.
enum ModelCapability {
  /// Holds a conversation: short replies, classification, one-line reactions.
  /// Every model in the catalog has this, which is what makes it the floor.
  conversation,

  /// Multi-sentence prose that has to stay coherent: a diary page, a bedtime
  /// story. Needs enough capacity that the sentences still refer to each other
  /// by the last one.
  longForm,

  /// Can be given the action menu — six tools with JSON Schemas — and use it
  /// without writing the call as prose.
  ///
  /// This one is here because its absence was observed, not predicted. A 230M
  /// brain handed the menu answered "what is the capital of Japan?" with
  /// tool-call machinery: the session opened fine on the right model, the
  /// generation ran, and every reply was thrown away by the guard as a leaked
  /// tool call, so the screen showed the offline line and looked like the model
  /// had never loaded. The conversation fallback for that model still works, and
  /// the app's rule-based action parser still sets reminders; only the model's
  /// own tool use is lost, which for a model this size was never real.
  toolUse,
}

/// Curated on-device model catalog.
///
/// No model binary is bundled or downloaded by this file. Every entry is a
/// `.litertlm` build published by `litert-community` on Hugging Face, with its
/// exact size and SHA-256 recorded from the repository metadata (2026-10-03).
/// After a download the file is hashed and rejected if it does not match, so
/// a tampered or truncated file can never reach the native engine.
///
/// [modelType] must match the flutter_gemma family type so the runtime
/// applies the right chat template.
class ModelRecommendation {
  const ModelRecommendation({
    required this.id,
    required this.label,
    required this.params,
    required this.approxSizeMB,
    required this.sizeBytes,
    required this.sha256,
    required this.license,
    required this.source,
    required this.notes,
    required this.modelType,
    required this.tier,
    required this.minRamGB,
    required this.capabilities,
    this.installUrl,
  });

  final String id;
  final String label;
  final String params;
  final int approxSizeMB;

  /// Exact size of the published file, for the free-space check.
  final int sizeBytes;

  /// Lower-case hex SHA-256 of the published file.
  final String sha256;
  final String license;

  /// Human-readable pointer to the official distribution (not a URL).
  final String source;
  final String notes;
  final ModelType modelType;
  final ModelTier tier;

  /// Recommended device RAM, so the UI can warn before a doomed install.
  final int minRamGB;

  /// GGUF builds run through llamadart's llama.cpp runtime, not the
  /// LiteRT-LM plugin — the brain screen and AIService branch on this.
  bool get isGguf => fileName.toLowerCase().endsWith('.gguf');

  /// What this model can be asked to do. See [ModelCapability].
  ///
  /// Declared per model rather than derived from [sizeBytes]: a size threshold
  /// would be a guess dressed as a fact, and the point of the field is that
  /// someone looked at each model and decided. Deriving it would also make the
  /// router's tests tautologies.
  final Set<ModelCapability> capabilities;

  /// True when this model can be given [capability].
  bool can(ModelCapability capability) => capabilities.contains(capability);
  final String? installUrl;

  String get fileName => Uri.parse(installUrl ?? '').pathSegments.last;
}

/// The default: best quality per megabyte on a mid-range phone, multilingual
/// with Arabic among its trained languages, and no "thinking" overhead.
const defaultRecommendedModelId = 'lfm2.5-1.2b';

const _hf = 'https://huggingface.co/litert-community';

/// Options, ordered from the recommended default outward.
const recommendedModels = <ModelRecommendation>[
  ModelRecommendation(
    id: 'lfm2.5-1.2b',
    label: 'LFM2.5 1.2B',
    params: '1.2B',
    approxSizeMB: 702,
    sizeBytes: 736015744,
    // Re-verified 2026-12-11 against Hugging Face (X-Linked-ETag): upstream
    // re-exported the file at the same size, so the previous pin
    // (96041e6c...) made every in-app download fail verification.
    sha256: 'e904729a8a8a0160658cb7cd22992e270a0547c05cc45b08c47ece5c0e29425b',
    license: 'LFM Open License v1.0 (free under US\$10M revenue)',
    source: 'litert-community/LFM2.5-1.2B-Instruct',
    notes: 'Recommended. Fast on CPU, good Arabic and English, warm replies.',
    modelType: ModelType.general,
    tier: ModelTier.smart,
    minRamGB: 4,
    // 1.2B is the smallest thing here that keeps a diary page coherent to its
    // last sentence. Judged, not measured: the 230M was tried on the same
    // prompt and produced four sentences that stopped referring to each other.
    capabilities: {
      ModelCapability.conversation,
      ModelCapability.longForm,
      ModelCapability.toolUse,
    },
    installUrl:
        '$_hf/LFM2.5-1.2B-Instruct/resolve/main/LFM2.5-1.2B-Instruct_int4.litertlm',
  ),
  ModelRecommendation(
    id: 'lfm2.5-230m',
    label: 'LFM2.5 230M',
    params: '0.23B',
    approxSizeMB: 169,
    // Size and hash re-verified 2026-12-11 against Hugging Face
    // (X-Linked-Size / X-Linked-ETag): upstream re-exported the file
    // (176,756,720 -> 176,816,128 bytes), stale-pinning it broke the
    // in-app download verification the same way as the 1.2B above.
    sizeBytes: 176816128,
    sha256: 'edca94b195d5d2e88a6066d219df5168a619c92b63e81958e6efc4a03e335b21',
    license: 'LFM Open License v1.0 (free under US\$10M revenue)',
    source: 'litert-community/LFM2.5-230M',
    notes: 'Tiny and very fast, for older phones. Simpler replies.',
    modelType: ModelType.general,
    tier: ModelTier.light,
    minRamGB: 2,
    // Conversation only, and deliberately: this is the model for an old phone,
    // and a phone that cannot run anything bigger is better served by the
    // hand-written diary template than by a rambling 230M.
    //
    // No [ModelCapability.toolUse]: verified on a Realme device, this brain
    // handed the six-tool menu answered an ordinary question with tool-call
    // machinery, every reply was rejected by the guard, and the app fell back to
    // the offline line — which to the person looked exactly like the model never
    // loading. Without the menu it holds an ordinary conversation, which is what
    // this model is for.
    capabilities: {ModelCapability.conversation},
    installUrl: '$_hf/LFM2.5-230M/resolve/main/LFM2.5-230M_int4.litertlm',
  ),
  ModelRecommendation(
    id: 'gemma4-e2b',
    label: 'Gemma 4 E2B',
    params: '~5B (2B effective)',
    approxSizeMB: 2468,
    sizeBytes: 2588147712,
    sha256: '181938105e0eefd105961417e8da75903eacda102c4fce9ce90f50b97139a63c',
    license: 'Apache-2.0',
    source: 'litert-community/gemma-4-E2B-it-litert-lm',
    notes: 'Best conversation and Arabic, for recent phones with 6 GB+ RAM.',
    modelType: ModelType.gemma4,
    tier: ModelTier.genius,
    minRamGB: 6,
    capabilities: {
      ModelCapability.conversation,
      ModelCapability.longForm,
    },
    installUrl:
        '$_hf/gemma-4-E2B-it-litert-lm/resolve/main/gemma-4-E2B-it.litertlm',
  ),
  ModelRecommendation(
    id: 'qwen3-0.6b',
    label: 'Qwen3 0.6B',
    params: '0.6B',
    approxSizeMB: 585,
    // Upstream replaced qwen3_0_6b_mixed_int4.litertlm (now 404) with
    // Qwen3-0.6B.litertlm; size and hash re-verified 2026-12-11 against
    // Hugging Face (X-Linked-Size / X-Linked-ETag).
    sizeBytes: 613722264,
    sha256: 'c5f39b4191926786c3e6668b62af4d6eb15248dfc7a5348252a9b406f33f2108',
    license: 'Apache-2.0',
    source: 'litert-community/Qwen3-0.6B',
    notes: 'Light alternative. Thinking mode is disabled for speed.',
    modelType: ModelType.qwen3,
    tier: ModelTier.light,
    minRamGB: 3,
    // 0.6B sits between the two, and is placed with the small ones on the side
    // that matters: it is a fast chat model, not a prose writer. The tier field
    // says "light" already; this is the same judgement in the vocabulary the
    // router reads.
    capabilities: {ModelCapability.conversation},
    installUrl: '$_hf/Qwen3-0.6B/resolve/main/Qwen3-0.6B.litertlm',
  ),
  // GGUF builds (llama.cpp via llamadart). Same weights as their LiteRT
  // siblings where both exist; the engine — and its CPU speed — differ.
  // Sizes and hashes verified against Hugging Face on 2026-12-12
  // (X-Linked-Size / X-Linked-ETag on the resolve URLs).
  ModelRecommendation(
    id: 'lfm2.5-1.2b-gguf',
    label: 'LFM2.5 1.2B (GGUF)',
    params: '1.2B',
    approxSizeMB: 697,
    sizeBytes: 730895584,
    sha256: '856aeee6d85ac684b1db8dee48795b44fc06731ecda03aee36ece682413a9b9a',
    license: 'LFM Open License v1.0 (free under US\$10M revenue)',
    source: 'unsloth/LFM2.5-1.2B-Instruct-GGUF',
    notes: 'Same brain as the recommended 1.2B, through llama.cpp: faster '
        'CPU decode with explicit threads. Needs the GGUF engine.',
    modelType: ModelType.general,
    tier: ModelTier.smart,
    minRamGB: 4,
    capabilities: {
      ModelCapability.conversation,
      ModelCapability.longForm,
    },
    installUrl:
        'https://huggingface.co/unsloth/LFM2.5-1.2B-Instruct-GGUF/resolve/main/LFM2.5-1.2B-Instruct-Q4_K_M.gguf',
  ),
  ModelRecommendation(
    id: 'qwen3-1.7b-gguf',
    label: 'Qwen3 1.7B (GGUF)',
    params: '1.7B',
    approxSizeMB: 1056,
    sizeBytes: 1107409472,
    sha256: 'b139949c5bd74937ad8ed8c8cf3d9ffb1e99c866c823204dc42c0d91fa181897',
    license: 'Apache-2.0',
    source: 'unsloth/Qwen3-1.7B-GGUF',
    notes: 'Best measured Arabic at this size, clean Apache license. '
        'Through llama.cpp its CPU decode measured ~17.7 tok/s on '
        'Tensor-class phones (vs ~6.7 through LiteRT CPU).',
    modelType: ModelType.qwen3,
    tier: ModelTier.smart,
    minRamGB: 6,
    capabilities: {
      ModelCapability.conversation,
      ModelCapability.longForm,
    },
    installUrl:
        'https://huggingface.co/unsloth/Qwen3-1.7B-GGUF/resolve/main/Qwen3-1.7B-Q4_K_M.gguf',
  ),
];

/// The catalog entry treated as the default recommendation.
ModelRecommendation get defaultRecommendedModel => recommendedModels.firstWhere(
      (model) => model.id == defaultRecommendedModelId,
      orElse: () => recommendedModels.first,
    );

/// Catalog entry for an installed file name, if it is one of ours.
ModelRecommendation? recommendationForFileName(String fileName) {
  final lower = fileName.toLowerCase();
  for (final model in recommendedModels) {
    if (model.installUrl != null && model.fileName.toLowerCase() == lower) {
      return model;
    }
  }
  return null;
}

/// Catalog entry by id, or null when the id is not one of ours.
///
/// Needed because the router is asked "is this swap worth it" with only an id
/// in hand, and answering that needs the *sizes* on both sides.
ModelRecommendation? modelById(String id) {
  for (final model in recommendedModels) {
    if (model.id == id) return model;
  }
  return null;
}

/// File suffixes the model manager recognises, copied from the plugin's
/// `FileNameUtils.supportedExtensions`.
///
/// A fixed list rather than "everything after the last dot", because the model
/// names themselves contain dots: `lfm2.5-1.2b` stripped at its last dot becomes
/// `lfm2.5-1`, which matches no catalog entry. The plugin strips the same list,
/// so the stem computed here is the string the active spec really carries.
const _modelExtensions = <String>[
  '.litertlm',
  '.tflite',
  '.task',
  '.model',
  '.bin',
  '.json',
];

/// Strips a recognised model extension: `a_int4.litertlm` -> `a_int4`.
///
/// Leaves the name alone when it carries no known extension, which is the case
/// for the stem the active spec already holds.
String _stemOf(String name) {
  final lower = name.toLowerCase();
  for (final extension in _modelExtensions) {
    if (lower.endsWith(extension)) {
      return lower.substring(0, lower.length - extension.length);
    }
  }
  return lower;
}

/// The catalog entry for **any** of the three strings this app holds for the
/// same model.
///
/// Those three strings do not match each other, and the mismatch was silent:
///
/// | space | value | produced by |
/// |---|---|---|
/// | catalog id | `lfm2.5-1.2b` | this file |
/// | registry name | `LFM2.5-1.2B-Instruct_int4.litertlm` | `listInstalledModels()` |
/// | active name | `LFM2.5-1.2B-Instruct_int4` | `activeModelSpec.name` |
///
/// The plugin derives the last two from the file: `ModelInfo.id` is the
/// basename of the download URL, and `InferenceModelSpec.name` is that
/// basename with the extension stripped (`FileNameUtils.getBaseName`). Neither
/// is the catalog id.
///
/// So `installedModelIds.contains(m.id)` in [ModelRouter.modelFor] was false on
/// every phone, and the router returned null — meaning the diary and the
/// bedtime story fell back to their hand-written banks even with a 1.2B model
/// installed and working. The unit tests passed because they fed catalog ids
/// directly, which is exactly the input production never provides.
ModelRecommendation? catalogModelFor(String name) {
  final trimmed = name.trim();
  if (trimmed.isEmpty) return null;
  final byId = modelById(trimmed);
  if (byId != null) return byId;
  final lower = trimmed.toLowerCase();
  final lowerStem = _stemOf(lower);
  for (final model in recommendedModels) {
    if (model.installUrl == null) continue;
    final file = model.fileName.toLowerCase();
    if (file == lower) return model;
    // The active spec has already lost its extension.
    if (_stemOf(file) == lowerStem) return model;
  }
  return null;
}

/// Short storage guidance shown next to the model manager.
String modelStorageGuidance() =>
    'Model files are large (often 100+ MB). Wi-Fi is recommended, and the '
    'download confirmation always shows the estimated size before installing.';

/// Original verified download URL for an installed file name, matched
/// against the one-tap catalog. Recorded as vault sidecar provenance so a
/// re-linked file still shows where it came from. Null for unknown files.
String? sourceUrlForFileName(String fileName) =>
    recommendationForFileName(fileName)?.installUrl;
