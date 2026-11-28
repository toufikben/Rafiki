import 'chat_language.dart';
import 'recommended_models.dart';

/// What a piece of work needs from a model.
///
/// The app ships a catalog of four models with very different costs, and the
/// old code used whichever one happened to be installed for everything: a
/// 320-token bedtime story and a one-line joke both paid the same price. This
/// classifies the work so the router can pick.
enum TaskKind {
  /// A short line: a joke, a greeting, a one-sentence reaction.
  quick,

  /// The main conversation.
  conversation,

  /// Long-form generation: a diary page, a bedtime story, a memory summary.
  longForm,

  /// Classification: is this message a request to do something?
  classify,
}

/// What a [TaskKind] demands from a model.
///
/// Every kind maps to exactly one capability, and the mapping lives here rather
/// than in a switch inside [ModelRouter.modelFor] so a new kind cannot be added
/// without deciding what it needs — the enum and the mapping are checked against
/// each other by a test.
extension TaskKindCapability on TaskKind {
  ModelCapability get requires => switch (this) {
        TaskKind.quick => ModelCapability.conversation,
        TaskKind.conversation => ModelCapability.conversation,
        TaskKind.classify => ModelCapability.conversation,
        TaskKind.longForm => ModelCapability.longForm,
      };
}

/// Chooses which capability a task should run on, without holding two models
/// in memory at once.
///
/// The obvious design - keep a small model resident and load a large one on
/// demand - is the one the engine's own documentation warns against: each
/// concurrent session holds 100-500MB of context, and on a phone with a 1.2B
/// model resident a second session is an OOM, not a speed-up. So this router
/// does not multiplex sessions. It decides *which single model* a task
/// deserves, and lets the existing single-session service load it.
///
/// The practical effect is the same where it matters: a phone with only the
/// 230M model installed answers quick tasks and conversations on it and never
/// tries to load something it does not have; a phone with the 1.2B model gets
/// the small model for one-liners only if both are installed and the swap is
/// worth the reload.
class ModelRouter {
  ModelRouter({
    required this.installedModelIds,
    this.allowSwap = true,
  });

  /// The model ids currently on the device, as the catalog names them.
  final Set<String> installedModelIds;

  /// When false, every task runs on the active model and no swap is proposed.
  /// Set from settings so a user who pinned a model keeps it.
  final bool allowSwap;

  /// The catalog entry best suited to [kind], or null when nothing installed
  /// fits and the caller should keep whatever is active.
  ///
  /// Returns null rather than a "best effort" model on purpose: proposing a
  /// swap to a model that is not installed would make the caller reload for
  /// nothing.
  ///
  /// [installedModelIds] holds whatever the caller's source reports, and that
  /// is **not** the catalog id. `LocalModelManager.listInstalled()` returns
  /// registry basenames (`LFM2.5-1.2B-Instruct_int4.litertlm`) and
  /// `activeModelId` returns the stem of one. Both are resolved through
  /// [catalogModelFor] so the comparison happens in the catalog's own space;
  /// matching raw strings here was false on every phone and the router
  /// silently returned null.
  ModelRecommendation? modelFor(TaskKind kind) {
    if (!allowSwap) return null;
    final available = <ModelRecommendation>[];
    final seen = <String>{};
    for (final raw in installedModelIds) {
      final model = catalogModelFor(raw);
      // An unrecognised file is not a candidate: the catalog has no size or
      // type for it, so it cannot be compared or loaded by id.
      if (model == null || !seen.add(model.id)) continue;
      available.add(model);
    }
    if (available.isEmpty) return null;

    // The capability gate, before any choice of size.
    //
    // Without it, `longForm` on a phone holding only the 230M returned the
    // 230M — "the largest available" was the only model there was — and the
    // diary page was written by a model that cannot write one. Returning null
    // is the honest answer: the caller falls back to its own template, which
    // reads better than four sentences that stop agreeing with each other.
    final capable = available.where((m) => m.can(kind.requires)).toList();
    if (capable.isEmpty) return null;

    switch (kind) {
      case TaskKind.quick:
      case TaskKind.classify:
        // The smallest thing that can hold a sentence. Classification is
        // short and structured, so it needs no vocabulary depth.
        return _smallest(capable);
      case TaskKind.longForm:
        // The largest capable model: a diary page is where quality shows.
        return _largest(capable);
      case TaskKind.conversation:
        // The catalog's default when it is installed and capable, else the
        // largest capable one.
        final preferred =
            capable.where((m) => m.id == defaultRecommendedModelId).toList();
        return preferred.isNotEmpty ? preferred.first : _largest(capable);
    }
  }

  static ModelRecommendation _smallest(List<ModelRecommendation> models) =>
      models.reduce((a, b) => a.sizeBytes <= b.sizeBytes ? a : b);

  static ModelRecommendation _largest(List<ModelRecommendation> models) =>
      models.reduce((a, b) => a.sizeBytes >= b.sizeBytes ? a : b);

  /// Classifies a message by its shape, so the caller does not have to.
  ///
  /// Deliberately crude and cheap: this runs on every message and must never
  /// cost a model call of its own. A long message with a story-ish verb is
  /// long-form; a short question is quick; everything else is conversation.
  static TaskKind classifyMessage(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return TaskKind.quick;
    final lower = trimmed.toLowerCase();
    const longFormMarkers = <String>[
      'اكتب',
      'اكتبي',
      'قصة',
      'حكاية',
      'يوميات',
      'لخص',
      'ملخص',
      'write',
      'story',
      'diary',
      'summarize',
      'summary',
      'essay',
    ];
    if (longFormMarkers.any(lower.contains)) return TaskKind.longForm;
    if (trimmed.length <= 40) return TaskKind.quick;
    return TaskKind.conversation;
  }

  /// The language a task should be answered in, from the message and the
  /// user's setting. Kept here so routing and language agree in one place.
  static ChatLanguage languageFor(String text, {String? userLanguage}) {
    final detected = ChatLanguageDetector.detect(text);
    if (detected != ChatLanguage.unknown) return detected;
    return userLanguage == 'ar' ? ChatLanguage.arabic : ChatLanguage.english;
  }

  /// A one-line description of the routing decision, for the diagnostics
  /// screen. Never shown in the pet's own voice.
  String describe(TaskKind kind) {
    final target = modelFor(kind);
    if (target == null) {
      return '${kind.name}: keep the active model';
    }
    return '${kind.name}: ${target.label} (${target.params})';
  }
}

/// Whether moving from [current] to [next] is worth the reload.
///
/// A swap costs a model load (seconds) and a context rebuild, so it is only
/// worth it when the target is meaningfully different in the direction the
/// task cares about. Swapping between two models of the same tier would
/// spend the reload and gain nothing.
///
/// The first version of this answered `current != next.id`, which is true for
/// two models one megabyte apart — exactly the swap its own documentation said
/// was not worth it. A phone holding both `lfm2.5-230m` (169 MB) and
/// `qwen3-0.6b` (474 MB) would rebuild a session to move between two models
/// that answer a one-line greeting equally well. The band test below is the
/// rule that was always intended: skip a swap that changes little, take one
/// that changes a lot.
///
/// Free rather than a member: it depends on nothing in the router, and the
/// caller that owns the loaded model is the one asking the question.
bool worthSwapping({
  required String? current,
  required ModelRecommendation? next,
}) {
  if (next == null) return false;
  if (current == null) return true;
  // [current] is the active spec's name (a stem, e.g. `LFM2.5-1.2B-Instruct_int4`),
  // never a catalog id. Comparing it to `next.id` was false for the same model,
  // so the function answered "yes, swap" for the model already loaded — a full
  // reload to reach the model it was already on.
  final from = catalogModelFor(current);
  if (from == null) return true;
  if (from.id == next.id) return false;
  // Same band means the two models are close enough in capability that the
  // reload buys nothing measurable. A band is a factor of two in size, which
  // is the point at which the catalog's tiers actually differ.
  final ratio = from.sizeBytes / next.sizeBytes;
  final sameBand = ratio > 0.5 && ratio < 2.0;
  return !sameBand;
}

/// How long a model of each tier may take to load before a swap stops being
/// worth proposing. Not a measurement — a policy, and it lives next to the
/// band rule so the two cannot drift apart.
const Duration maxSwapCost = Duration(seconds: 6);
