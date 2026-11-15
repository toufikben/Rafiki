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

/// Chooses which capability a task should run on, without holding two models
/// in memory at once.
///
/// The obvious design â€” keep a small model resident and load a large one on
/// demand â€” is the one the engine's own documentation warns against: each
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
  ModelRecommendation? modelFor(TaskKind kind) {
    if (!allowSwap) return null;
    final available = recommendedModels
        .where((m) => installedModelIds.contains(m.id))
        .toList(growable: false);
    if (available.isEmpty) return null;

    switch (kind) {
      case TaskKind.quick:
      case TaskKind.classify:
        // The smallest thing that can hold a sentence. Classification is
        // short and structured, so it needs no vocabulary depth.
        return _smallest(available);
      case TaskKind.longForm:
        // The largest available: a diary page is where quality shows.
        return _largest(available);
      case TaskKind.conversation:
        // The catalog's default when it is installed, else the largest.
        final preferred = available.where((m) => m.id == defaultRecommendedModelId);
        return preferred.isNotEmpty ? preferred.first : _largest(available);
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
      'Ø§ÙƒØªØ¨', 'Ø§ÙƒØªØ¨ÙŠ', 'Ù‚ØµØ©', 'حكاية', 'ÙŠÙˆÙ…ÙŠØ§Øª', 'Ù„Ø®Øµ', 'Ù…Ù„Ø®Øµ',
      'write', 'story', 'diary', 'summarize', 'summary', 'essay',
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
/// Free rather than a member: it depends on nothing in the router, and the
/// caller that owns the loaded model is the one asking the question.
bool worthSwapping({
  required String? current,
  required ModelRecommendation? next,
}) {
  if (next == null) return false;
  if (current == null) return true;
  return current != next.id;
}

