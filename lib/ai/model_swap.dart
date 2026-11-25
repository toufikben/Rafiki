import 'local_model_manager.dart';
import 'model_router.dart';
import 'recommended_models.dart';

/// What a swap decision came to, in a form a screen can show and a test can
/// assert.
enum SwapOutcome {
  /// The active model is already the right one. Nothing to do.
  alreadyRight,

  /// The router found nothing better installed, so the active model stays.
  noBetterModel,

  /// A better model is installed, but the reload costs more than it buys.
  notWorthIt,

  /// The swap was performed and the active model changed.
  swapped,

  /// A swap was warranted but the caller forbade it (the user pinned a model).
  pinned,
}

/// The result of asking whether a task deserves a different model.
class SwapDecision {
  const SwapDecision(this.outcome, {this.from, this.to, this.error});

  final SwapOutcome outcome;

  /// The model that was active before, as the engine names it (a stem).
  final String? from;

  /// The catalog entry that was chosen, when one was.
  final ModelRecommendation? to;

  /// Set when [SwapOutcome.swapped] failed halfway: the active model is
  /// unchanged and the caller must not assume otherwise.
  final Object? error;

  bool get didSwap => outcome == SwapOutcome.swapped;

  /// One line for the diagnostics screen. Never shown in the pet's voice.
  String describe() => switch (outcome) {
        SwapOutcome.alreadyRight => 'already on the right model',
        SwapOutcome.noBetterModel => 'no better model installed',
        SwapOutcome.notWorthIt => 'a better model exists, reload not worth it',
        SwapOutcome.pinned => 'user pinned a model, no swap',
        SwapOutcome.swapped =>
          'swapped ${from ?? 'none'} -> ${to?.label ?? 'none'}',
      };
}

/// Decides, and if warranted performs, a change of the active model for one
/// task.
///
/// ## Why this is not inside [LocalChatService]
///
/// The service owns a conversation: a lock, a context budget, a live session
/// whose history cannot be retranslated. Swapping a model underneath it would
/// discard that history, so the service must never do it mid-conversation. A
/// model swap belongs to the entry points that start a *new* piece of work —
/// the diary page, the bedtime story — where there is no history to lose.
///
/// Keeping it here also keeps [LocalChatService] free of the install/registry
/// machinery, so its tests stay the milliseconds-fast ones they are.
///
/// ## Why the id spaces are resolved, not compared
///
/// The three strings this app holds for one model do not match:
/// `lfm2.5-1.2b` (catalog), `LFM2.5-1.2B-Instruct_int4.litertlm` (registry),
/// `LFM2.5-1.2B-Instruct_int4` (active spec). Every comparison here goes
/// through [catalogModelFor] so the decision happens in one space.
class ModelSwapService {
  ModelSwapService({
    LocalModelManager? manager,
    Future<List<String>> Function()? installedFn,
    Future<void> Function(String fileName)? activateFn,
    String? Function()? activeFn,
  })  : _installedFn = installedFn ??
            (manager ?? LocalModelManager()).listInstalled,
        _activateFn = activateFn ??
            (manager ?? LocalModelManager()).activate,
        _activeFn = activeFn ??
            (() => (manager ?? LocalModelManager()).activeModelFileName);

  final Future<List<String>> Function() _installedFn;
  final Future<void> Function(String fileName) _activateFn;
  final String? Function() _activeFn;

  /// The active model as the registry names it (a file name, or null).
  ///
  /// Deliberately the *file* name and not the stem: [catalogModelFor] accepts
  /// both, and the file name is what activation needs when comparing.
  String? get activeModelName => _activeFn();

  /// Whether [kind] deserves a different model, and makes it active when the
  /// answer is yes and [allowSwap] permits it.
  ///
  /// [allowSwap] comes from settings: a user who pinned a model keeps it.
  Future<SwapDecision> prepareFor(
    TaskKind kind, {
    bool allowSwap = true,
  }) async {
    final active = _activeFn();
    if (!allowSwap) {
      return SwapDecision(SwapOutcome.pinned, from: active);
    }
    List<String> installed;
    try {
      installed = await _installedFn();
    } catch (error) {
      // The registry is unreadable: the active model is still whatever it is,
      // and failing here must not stop the diary from being written.
      return SwapDecision(
        SwapOutcome.noBetterModel,
        from: active,
        error: error,
      );
    }
    final router = ModelRouter(
      installedModelIds: installed.toSet(),
      allowSwap: allowSwap,
    );
    final target = router.modelFor(kind);
    if (target == null) {
      return SwapDecision(SwapOutcome.noBetterModel, from: active);
    }
    // Already on it? `worthSwapping` answers that in the catalog's space, so a
    // stem on one side and a catalog id on the other still match.
    if (!worthSwapping(current: active, next: target)) {
      final same = catalogModelFor(active ?? '')?.id == target.id;
      return SwapDecision(
        same ? SwapOutcome.alreadyRight : SwapOutcome.notWorthIt,
        from: active,
        to: target,
      );
    }
    try {
      // The registry names files; activation takes a file name.
      await _activateFn(_fileNameFor(target, installed) ?? target.fileName);
    } catch (error) {
      return SwapDecision(
        SwapOutcome.noBetterModel,
        from: active,
        to: target,
        error: error,
      );
    }
    return SwapDecision(SwapOutcome.swapped, from: active, to: target);
  }

  /// The registry entry that resolves to [target], so activation is given the
  /// exact name the registry uses rather than the catalog's URL basename.
  ///
  /// These are usually identical, but a file installed from the picker can
  /// carry any name the person chose; activating the catalog's guess would
  /// then fail on a model that is present.
  static String? _fileNameFor(
    ModelRecommendation target,
    List<String> installed,
  ) {
    for (final name in installed) {
      if (catalogModelFor(name)?.id == target.id) return name;
    }
    return null;
  }
}
