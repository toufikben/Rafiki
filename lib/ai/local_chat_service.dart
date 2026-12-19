import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/models/pet_state.dart';
import '../core/utils/diag_log.dart';
import 'chat_engine.dart';
import 'chat_fallback_policy.dart';
import 'chat_free_mode.dart';
import 'chat_language.dart';
import 'chat_memory.dart';
import 'flutter_gemma_chat_engine.dart';
import 'model_router.dart';
import 'pet_action.dart';
import 'recommended_models.dart';
import 'reply_guard.dart';
import 'weekly_memory.dart';

/// On-device chat adapter backed by a small LiteRT-LM model when installed.
///
/// The app remains usable without a model file: the stream falls back to a
/// local deterministic companion response.
///
/// Design notes, each one a bug the previous version had:
/// - **one inference per message.** The previous version called the model
///   twice for every message that might be an action: once in a throwaway
///   session to classify it, discarding the prose it generated, and again to
///   write the reply. Two model loads, two generations, for one sentence. The
///   tool menu is now attached to the conversation session itself, so a turn
///   that is an action produces a tool call and a turn that is not produces
///   prose, from the same generation;
/// - replies **stream** token by token, so the user sees the pet "typing";
/// - stopping uses the engine's own stop, keeps the session, and never puts
///   the next message on a fallback cooldown;
/// - the persona and what the pet remembers live in the system instruction,
///   and the vitals are sent only when they changed, so the context window is
///   spent on conversation instead of a status line repeated every turn;
/// - the session is rebuilt when the context budget is spent, the backend
///   changes, or a different model is installed;
/// - thinking is turned off and any reasoning block is stripped, so a
///   reasoning model never shows its scratchpad as the pet's words;
/// - one generation at a time: a second send waits for the first.
///
/// It talks to [ChatEngine], not to the plugin. That is what makes every
/// branch above testable without a phone: the lock, the budget, the cancel
/// path and the fallback ladder are ordinary Dart.
class LocalChatService {
  LocalChatService({
    ChatEngine? engine,
    this.maxTokens = 2048,
    this.contextBudgetChars = 6400,
    this.failedInitCooldown = const Duration(seconds: 20),
    this.promoteForLongForm,
  }) : _engine = engine ?? const FlutterGemmaChatEngine();

  final ChatEngine _engine;

  /// Asks for a model better suited to long-form prose, returning true when the
  /// active model actually changed.
  ///
  /// ## Why an injected callback and not a [ModelSwapService] field
  ///
  /// The service owns a conversation: a lock, a context budget, a live session.
  /// Swapping underneath that session would discard it, so the swap must never
  /// happen mid-conversation — and this class must not be able to do it by
  /// accident. A callback is called at exactly one point (see
  /// [_promoteForLongForm]) and nowhere else, which is a narrower guarantee
  /// than a service field would give.
  ///
  /// It is also why the install/registry machinery stays out of this file: its
  /// tests are milliseconds-fast because nothing here touches a model file.
  ///
  /// Set once at startup by [PetNotifier], because the answer depends on a
  /// stored preference and on the model registry, and neither belongs in a
  /// class that must be constructible in a widget test.
  Future<bool> Function()? promoteForLongForm;

  /// When the last promotion was attempted, so a conversation that rebuilds its
  /// session on every turn does not stat the model registry each time.
  DateTime? _lastPromoteAttempt;

  /// How long to wait between two attempts. A rebuild is cheap and frequent; a
  /// registry read is disk I/O.
  static const Duration promoteCooldown = Duration(seconds: 60);

  final int maxTokens;

  /// Roughly 3.5 characters per token for mixed Arabic/English: past this many
  /// characters of conversation the session is rebuilt from memory.
  ///
  /// 6400, not the old 4200: on device (2026-12-10) the budget was crossed
  /// within a handful of turns - the system instruction alone (persona +
  /// facts + recent turns) is roughly half of it - after which *every*
  /// message paid a full session rebuild (close + native open + prefill),
  /// which blocks the UI isolate for seconds and reads as a freeze before
  /// each answer. 6400 chars is ~1800 tokens at the same ratio, still
  /// inside the session's token budget with room for the reply.
  final int contextBudgetChars;
  final Duration failedInitCooldown;

  ChatSession? _session;
  _Profile _profile = _Profile.standard;
  bool _modelAvailable = false;
  String? _sessionModel;
  int _sessionChars = 0;

  /// The language the open session's system prompt was written in.
  ///
  /// Part of the reuse key, not decoration. The persona is built per language
  /// and lives inside the session's history, so a session opened while the app
  /// was in English keeps answering in English however the next turn is
  /// written — the model sees an English persona and an English conversation
  /// and follows them. Switching the app to Arabic used to leave this session
  /// in place, which is exactly why Arabic messages came back in English until
  /// the context budget happened to run out.
  ChatLanguage? _sessionLanguage;
  String? _lastStatus;
  DateTime? _lastFailedInit;
  bool _cancelRequested = false;
  bool _generating = false;
  Future<void> _lock = Future.value();

  /// True unless kids mode is on. Mirrored app-wide the way the ad gate is
  /// (`app.dart` calls [AdService.setKidsMode] from the same listener), because
  /// the side features that generate text — a document summary, a bedtime
  /// story, a diary page, a prepared joke — do not go through the chat screen
  /// and must not each remember to ask.
  bool _useModel = true;

  bool get isModelAvailable => _modelAvailable;
  bool get isGenerating => _generating;

  /// Whether the model may be used at all.
  ///
  /// `false` under kids mode. Read by [_throwaway], which is the single point
  /// every one-shot generation passes through, so the four side features are
  /// covered without each of them asking.
  bool get useModel => _useModel;
  set useModel(bool value) {
    if (_useModel == value) return;
    _useModel = value;
  }

  /// The action menu handed to the model on every session.
  ///
  /// Built once from [PetAction.schemas] so the declarations the model sees
  /// and the parser that validates its answer cannot drift apart.
  static final List<EngineTool> _tools = PetAction.schemas.entries
      .map((entry) => EngineTool(
            name: entry.key,
            description: _toolDescriptions[entry.key] ?? entry.key,
            schema: entry.value,
          ))
      .toList(growable: false);

  static const Map<String, String> _toolDescriptions = {
    'add_reminder': 'Set a reminder that rings later.',
    'add_task': 'Add something to the person\'s task list.',
    'log_mood': 'Record how the person says they feel.',
    'start_breathing': 'Start a guided breathing session.',
    'remember_fact': 'Store a lasting fact about the person.',
    'change_behavior': 'Do something physical right now.',
  };

  /// True when a model is installed and selected, whether or not a session
  /// is open yet.
  ///
  /// Reads the plugin registry. A registry entry can outlive the file it names
  /// (see `LocalModelManager.listInstalled`), so this can be true while the
  /// bytes are gone — which is exactly the state that made the chat answer from
  /// templates while the UI still said a brain was installed. Screens that tell
  /// the person what is happening ask `LocalModelManager` instead, which stats
  /// the file.
  bool get hasActiveModel => _engine.hasModel;

  /// The catalog id of the brain this service is actually running on —
  /// the GGUF id on the llamadart engine, the plugin spec name otherwise.
  /// Diagnostics and the brain screen read the active brain from here so
  /// the label can never disagree with the engine answering chat.
  String? get activeModelId => _engine.activeModelId;

  static String _short(Object error) {
    final text = '$error'.replaceAll(RegExp(r'\s+'), ' ');
    return text.length <= 160 ? text : '${text.substring(0, 160)}…';
  }

  /// Whether the error means the engine session is gone rather than the turn
  /// being bad. Matched loosely on purpose: plugin versions phrase the same
  /// death as "Session is closed", "Channel closed", "session no longer
  /// exists". A false positive costs one rebuilt session and one retried turn,
  /// which is strictly better than answering every follow-up with the offline
  /// line until the app is restarted.
  static bool _isDeadSession(Object error) {
    final text = '$error'.toLowerCase();
    return (text.contains('session') || text.contains('channel')) &&
        (text.contains('clos') ||
            text.contains('dead') ||
            text.contains('gone') ||
            text.contains('no longer') ||
            text.contains('invalid'));
  }

  /// Bumped whenever the active model/session identity changes. UI can listen
  /// to refresh "brain ready" banners after installs/activations from other screens.
  final ValueNotifier<int> revision = ValueNotifier<int>(0);

  /// Forgets the open session (after a model install/uninstall or a backend
  /// switch) and lets the next message build a fresh one immediately.
  Future<void> invalidate() async {
    await _closeSession();
    _lastFailedInit = null;
    revision.value++;
  }

  /// How long the chat screen waits for the first token before showing the
  /// prepared fallback (`SpeculativeReply`).
  ///
  /// Sized by the active brain's tier, because the window is mostly spent
  /// before generation starts: loading a 1.2B session took ~15 s on the
  /// test phone (Diagnostics, 2026-12-12) and its first token came after
  /// the old flat 25 s had already cancelled the turn — every answer
  /// became the canned line while a better brain was installed. A bigger
  /// brain earns a longer window; the typing bubble stays visible
  /// throughout, which is honest, where a cancelled real answer is not.
  Duration get firstTokenPatience {
    final tier = catalogModelFor(_engine.activeModelId ?? '')?.tier;
    return switch (tier) {
      ModelTier.genius => const Duration(seconds: 150),
      ModelTier.smart => const Duration(seconds: 90),
      _ => const Duration(seconds: 25),
    };
  }

  /// Opens the standard chat session ahead of the first message, so the
  /// model load and system-prompt prefill happen while the person is still
  /// typing instead of after they press send.
  ///
  /// Fire-and-forget by design: every failure is already DiagLog-recorded
  /// inside [_ensureSession], and the worst case is the pre-existing
  /// behaviour (the session opens at send time instead). A language
  /// mismatch with the first real message still rebuilds, per the usual
  /// key — the win kept is the native model load, which is the slow part.
  Future<void> warmUpSession(
    PetState pet, {
    required String userLanguage,
    required bool preferGpu,
  }) async {
    if (!_useModel || _engine.activeModelId == null) return;
    try {
      final freeMode = await ChatFreeMode.isEnabled();
      final language = ModelRouter.languageFor('', userLanguage: userLanguage);
      await _ensureSession(
        profile: freeMode ? _Profile.free : _Profile.standard,
        preferGpu: preferGpu,
        buildInstruction: (toolsEnabled) => freeMode
            ? ChatFreeMode.instruction(language)
            : systemInstruction(
                pet,
                null,
                language,
                toolsEnabled: toolsEnabled,
              ),
        language: language,
        kind: TaskKind.conversation,
      );
    } catch (_) {
      // Warm-up must never surface as an error. `_ensureSession` has already
      // recorded the real reason in DiagLog; the preference read before it had
      // no such path, and the caller is `unawaited`, so a throw there became an
      // unhandled async error on every cold chat open.
    }
  }

  /// The session open currently in flight, if any.
  ///
  /// [warmUpSession] opens the session while the person types; a message
  /// sent during that window used to start a *second* open concurrently —
  /// two native sessions contending for the CPU, each waiting on the
  /// engine lock, and the first turn blowing past even the tier-sized
  /// hedge window. Concurrent callers now share the one open: the second
  /// awaits it, then re-checks whether the session that landed fits its
  /// own profile/language before deciding it needs another rebuild.
  Future<bool>? _opening;

  Future<bool> _ensureSession({
    required _Profile profile,
    required bool preferGpu,
    required String Function(bool toolsEnabled) buildInstruction,
    required ChatLanguage language,
    required TaskKind kind,
  }) async {
    final inFlight = _opening;
    if (inFlight != null) {
      try {
        await inFlight;
      } catch (_) {
        // The opener records its own failure; fall through and retry as
        // the opener for this caller's parameters.
      }
    }
    final opening = _ensureSessionInner(
      profile: profile,
      preferGpu: preferGpu,
      buildInstruction: buildInstruction,
      language: language,
      kind: kind,
    );
    _opening = opening;
    try {
      return await opening;
    } finally {
      if (identical(_opening, opening)) _opening = null;
    }
  }

  Future<bool> _ensureSessionInner({
    required _Profile profile,
    required bool preferGpu,
    required String Function(bool toolsEnabled) buildInstruction,
    required ChatLanguage language,
    required TaskKind kind,
  }) async {
    var activeName = _engine.activeModelId;
    // The backend this session will actually run on: the person's setting,
    // or the auto-probe verdict (see [_effectivePreferGpu]). Resolved before
    // the reuse check so a probe upgrade rebuilds exactly once.
    final gpu = await _effectivePreferGpu(preferGpu);
    // A session is reusable when it is built for the same model, the same
    // backend, the same language and the same output budget, and it has room
    // left. The output budget is part of the key because a bedtime story needs
    // more room than a greeting, and that ceiling is fixed when the session is
    // created; the language is part of it because the persona is baked into
    // the history and cannot be retranslated after the fact.
    final reusable = _session != null &&
        _profile == profile &&
        _sessionIsSameBackend(gpu) &&
        _sessionModel == activeName &&
        _sessionLanguage == language &&
        _sessionChars < contextBudgetChars;
    if (reusable) return true;
    // Name why, for the diagnostics screen: a rebuild is seconds of native
    // work, and "the app froze before answering" reports were indistinguishable
    // from a hang until the reason was recorded. Language switches rebuild by
    // design (the persona is baked in); budget rebuilds should be rare at the
    // current budget - if this fires every turn on device, the budget or the
    // instruction length is wrong again.
    final reason = _session == null
        ? 'first'
        : _profile != profile
            ? 'profile'
            : !_sessionIsSameBackend(gpu)
                ? 'backend'
                : _sessionModel != activeName
                    ? 'model'
                    : _sessionLanguage != language
                        ? 'language'
                        : 'budget';
    DiagLog.event('chat: session rebuild ($reason)');
    // Let the typing indicator paint before the synchronous-feeling native
    // close/open below blocks the isolate. Without this yield the frame
    // never presents and the whole rebuild reads as a freeze.
    await Future<void>.delayed(Duration.zero);
    // The session is being rebuilt anyway, so this is the one moment a swap
    // costs no history: there is no live session to discard. Doing it anywhere
    // else in this class would throw away turns the person is reading.
    await _closeSession();
    if (kind == TaskKind.longForm && await _promoteForLongForm()) {
      // The registry's active model changed, so the name to open and the name
      // recorded on the session must both be re-read.
      activeName = _engine.activeModelId;
    }
    if (activeName == null) return false;
    // No native tools on the conversation session, whatever the catalogue
    // declares. The 230M lesson (catalogue note) repeated itself on the
    // 1.2B on the owner's phone (2026-12-12, Diagnostics): ordinary
    // questions produced spurious tool calls — one literally named after
    // the pet — each rejected, a second full generation burned, then
    // call-shaped prose the guard rejected again: every answer became
    // the offline line after a long wait. A catalogue capability proven
    // in the lab is not proof on this device/engine pairing. Chat stays
    // a conversation; actions return via a path that does not tax every
    // ordinary reply.
    const toolsEnabled = false;
    final systemInstruction = buildInstruction(toolsEnabled);
    final failed = _lastFailedInit;
    if (failed != null &&
        DateTime.now().difference(failed) < failedInitCooldown) {
      return false;
    }
    try {
      // Mark before the attempt: if this open kills the process (the
      // documented GPU-create segfault), the next launch finds 'trying'
      // on disk and never auto-tries GPU on this device again.
      if (gpu && !preferGpu) await _markGpuTrying();
      _session = await _engine.open(ChatOpenRequest(
        systemInstruction: systemInstruction,
        preferGpu: gpu,
        maxTokens: maxTokens,
        maxOutputTokens: profile.maxOutputTokens,
        // 0.5, not the old 0.8: this session answers children's questions.
        // At 0.8 the small brains invented facts confidently (a capital
        // city came back as "Tori"); steadier sampling keeps the warmth in
        // the wording and the invention out of the facts. Free mode is an
        // adult conversation with no persona, so it gets a slightly more
        // natural 0.7 while staying below the inventing range. Stories keep
        // their own hotter generation path.
        temperature: profile == _Profile.free ? 0.7 : 0.5,
        tools: _tools,
        // The menu is offered on the conversation session itself so a request
        // and a chat are one generation, not two.
        //
        // Offered only to a brain that declares it can use it. A 230M given the
        // menu answered an ordinary question with tool-call machinery, the guard
        // rejected every reply, and the app fell back to the offline line for
        // every message — indistinguishable, from the sofa, from the model not
        // loading at all. Declared per model rather than guessed from its size:
        // `recommended_models.dart` records which models were tried.
        toolsEnabled: toolsEnabled,
      ));
      _modelAvailable = true;
      _profile = profile;
      _sessionGpu = gpu;
      if (gpu && !preferGpu) await _markGpuOk();
      _sessionModel = activeName;
      _sessionLanguage = language;
      _sessionChars = systemInstruction.length;
      _lastStatus = null;
      return true;
    } catch (error) {
      _session = null;
      _modelAvailable = false;
      _lastFailedInit = DateTime.now();
      DiagLog.event('chat-engine: fallback (${_short(error)})');
      return false;
    }
  }

  bool _sessionGpu = false;

  bool _sessionIsSameBackend(bool preferGpu) => _sessionGpu == preferGpu;

  // --- GPU auto-probe -----------------------------------------------------
  //
  // CPU generation of the smart tier is the remaining reply-latency wall
  // (~38 s first turn on the test phone), and the GPU delegate is the one
  // large lever left — but its documented failure is a native segfault
  // during engine creation on some Mali/Adreno drivers, which no Dart
  // catch can survive. So the probe is crash-safe by construction:
  // 'trying' is persisted BEFORE the first auto GPU open; a process that
  // dies mid-open leaves it on disk, and the next launch converts it to
  // 'bad' and stays on CPU forever (the person's own GPU toggle still
  // wins). A completed open promotes 'trying' to 'ok'.
  static const String _gpuProbeKey = 'chat_gpu_probe';
  String _gpuProbeState = '';
  bool _gpuProbeLoaded = false;

  /// Loads the persisted verdict once. Returns false when preferences are
  /// unreadable right now (plugin missing in a test, platform hiccup):
  /// the caller then honors only the explicit setting and never probes,
  /// and the load is retried on the next session instead of latching a
  /// permanent CPU verdict from one transient failure.
  Future<bool> _loadGpuProbe() async {
    if (_gpuProbeLoaded) return true;
    try {
      final prefs = await SharedPreferences.getInstance();
      var state = prefs.getString(_gpuProbeKey) ?? '';
      if (state == 'trying') {
        state = 'bad';
        await prefs.setString(_gpuProbeKey, 'bad');
        DiagLog.event(
            'chat: gpu probe died on a previous launch, staying on cpu');
      }
      _gpuProbeState = state;
      _gpuProbeLoaded = true;
      return true;
    } catch (_) {
      return false;
    }
  }

  bool _autoGpuEligible() {
    final tier = catalogModelFor(_engine.activeModelId ?? '')?.tier;
    return tier == ModelTier.smart || tier == ModelTier.genius;
  }

  /// The backend a new session should use. A 'bad' probe verdict wins
  /// over every request — including the person's own GPU toggle: on the
  /// test phone the delegate segfaults at engine creation (tombstone,
  /// 2026-12-13), and honouring the toggle there would crash-loop every
  /// chat open instead of failing once. Otherwise the explicit setting
  /// wins; absent it, a proven ('ok') or first-time probe on
  /// smart/genius tiers, never on light tiers where CPU is already fast
  /// enough to not risk the probe.
  Future<bool> _effectivePreferGpu(bool requested) async {
    if (!await _loadGpuProbe()) return requested;
    if (_gpuProbeState == 'bad') return false;
    if (requested) return true;
    return _autoGpuEligible();
  }

  Future<void> _markGpuTrying() async {
    if (_gpuProbeState.isNotEmpty) return;
    _gpuProbeState = 'trying';
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_gpuProbeKey, 'trying');
    } catch (_) {}
  }

  Future<void> _markGpuOk() async {
    if (_gpuProbeState != 'trying') return;
    _gpuProbeState = 'ok';
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_gpuProbeKey, 'ok');
      DiagLog.event('chat: gpu probe ok');
    } catch (_) {}
  }

  /// Runs the promotion callback, at most once per [promoteCooldown].
  ///
  /// Every failure is swallowed. A phone whose registry is unreadable, or whose
  /// chosen model will not activate, must still be able to write a diary page
  /// with the model it already had: routing is an optimisation, and an
  /// optimisation that can stop the app from working is not one.
  Future<bool> _promoteForLongForm() async {
    final promote = promoteForLongForm;
    if (promote == null) return false;
    final now = DateTime.now();
    final last = _lastPromoteAttempt;
    if (last != null && now.difference(last) < promoteCooldown) return false;
    _lastPromoteAttempt = now;
    try {
      final changed = await promote();
      if (changed) {
        DiagLog.event('chat: promoted model for long-form');
        // The next session must be built on the new model, and any cached
        // failure belonged to the old one.
        _lastFailedInit = null;
      }
      return changed;
    } catch (error) {
      DiagLog.event('chat: promote failed (${_short(error)})');
      return false;
    }
  }

  /// Streams the pet's reply. Each event is the whole reply so far (not a
  /// delta), already cleaned, so the UI can simply show the latest value.
  ///
  /// [onAction] is awaited when the model chooses to *do* something instead of
  /// say something. It is called at most once per turn, and the words that
  /// would have followed are suppressed: the app supplies its own confirmation
  /// ("Reminder set for …"), so letting the model add a sentence as well would
  /// say it twice.
  ///
  /// Awaited rather than fired and forgotten: the caller's confirmation has to
  /// exist before the stream ends, or the UI shows nothing for an action that
  /// already happened.
  Stream<String> stream({
    required PetState pet,
    required String text,
    ChatMemory? memory,
    String? userLanguage,
    bool preferGpu = false,
    List<String> notes = const <String>[],
    bool useModel = true,
    Future<void> Function(PetAction action)? onAction,
  }) {
    final controller = StreamController<String>();
    final previous = _lock;
    final done = Completer<void>();
    _lock = done.future;
    () async {
      await previous;
      try {
        await _run(
          controller: controller,
          pet: pet,
          text: text,
          memory: memory,
          userLanguage: userLanguage,
          preferGpu: preferGpu,
          notes: notes,
          useModel: useModel,
          onAction: onAction,
        );
      } catch (error) {
        // `_run` guards its own generation loop, but its preamble is not
        // guarded: `ChatFreeMode.isEnabled()` is a preference read and it can
        // throw. Without this the closure's error went unhandled and the stream
        // closed with zero events, so the chat screen showed an empty bubble
        // instead of the offline line it has for every other failure.
        DiagLog.event('chat: turn failed (${_short(error)})');
        if (!controller.isClosed) {
          controller.add(
            ChatFallbackPolicy.respond(pet: pet, text: text, memory: memory),
          );
        }
      } finally {
        _generating = false;
        done.complete();
        await controller.close();
      }
    }();
    return controller.stream;
  }

  /// Convenience for callers that want the final text only.
  Future<String> send({
    required PetState pet,
    required String text,
    ChatMemory? memory,
    String? userLanguage,
    bool preferGpu = false,
    bool useModel = true,
  }) async {
    var last = '';
    await for (final value in stream(
      pet: pet,
      text: text,
      memory: memory,
      userLanguage: userLanguage,
      preferGpu: preferGpu,
      useModel: useModel,
    )) {
      last = value;
    }
    return last;
  }

  Future<void> _run({
    required StreamController<String> controller,
    required PetState pet,
    required String text,
    ChatMemory? memory,
    String? userLanguage,
    required bool preferGpu,
    List<String> notes = const <String>[],
    bool useModel = true,
    Future<void> Function(PetAction action)? onAction,
  }) async {
    // Kids mode: the simple built-in brain only, never the model.
    if (!useModel || !_useModel) {
      controller.add(
        // `AT-10`: the same words give the same answer. `useModel: false` is
        // exactly the kids-mode signal — it is set from
        // `!kidsModeProvider.enabled` at every call site — so the stability
        // flag is derived here rather than threaded through four signatures
        // that would each have to remember it.
        ChatFallbackPolicy.respond(
          pet: pet,
          text: text,
          memory: memory,
          stable: true,
        ),
      );
      return;
    }
    final language = ModelRouter.languageFor(text, userLanguage: userLanguage);
    // Free mode: the owner asked for the model's own answer with no persona
    // length rules or word/language filter. Default stays exactly as before.
    final freeMode = await ChatFreeMode.isEnabled();
    // A long-form request is answered at a length that fits a long-form
    // answer. The previous ceiling trimmed every reply to 320 characters,
    // which silently truncated exactly the requests that asked for more.
    final kind = ModelRouter.classifyMessage(text);
    final profile = freeMode
        ? _Profile.free
        : kind == TaskKind.longForm
            ? _Profile.longForm
            : _Profile.standard;
    final turn = _turnText(pet, text, language, notes);
    _cancelRequested = false;
    _generating = true;
    // A native session can die under us (engine error, memory pressure, a
    // plugin race). When it does, the honest move is to throw the corpse away
    // and ask once more on a fresh session before declaring the turn lost;
    // one retry is enough — a second failure means the real cause is not a
    // dead session, and showing the fallback then is the honest answer.
    for (var attempt = 0;; attempt++) {
      // Passed as a builder, not a finished string: a long-form turn may promote
      // to a bigger model inside `_ensureSession`, and the instruction has to
      // match the model that is actually opened.
      final ready = await _ensureSession(
        profile: profile,
        preferGpu: preferGpu,
        buildInstruction: (toolsEnabled) => freeMode
            ? ChatFreeMode.instruction(language)
            : systemInstruction(
                pet,
                memory,
                language,
                toolsEnabled: toolsEnabled,
              ),
        language: language,
        kind: kind,
      );
      final session = _session;
      if (!ready || session == null) {
        DiagLog.event(
          attempt == 0
              ? 'chat: fallback (no session)'
              : 'chat: fallback (no session after rebuild)',
        );
        controller.add(
          ChatFallbackPolicy.respond(pet: pet, text: text, memory: memory),
        );
        return;
      }

      final buffer = StringBuffer();
      var shown = '';
      var actionFired = false;
      // One frame for the typing indicator before addUser stages the turn
      // into the native conversation (a synchronous-feeling prefill on the
      // UI isolate right after a rebuild). Without it the indicator never
      // paints and the whole turn reads as a freeze.
      await Future<void>.delayed(Duration.zero);
      // Generation watchdog: if the native side produces no token within
      // the tier's hedge window, stop it from the service side too. The
      // chat screen's hedge already cancels the turn at the same bound,
      // but a wedged native generation that never yields would keep its
      // threads spinning indefinitely (device freeze, load ~30,
      // 2026-12-15) — this makes the service itself guarantee the turn
      // ends and the fallback path runs.
      Timer? watchdog;
      try {
        await session.addUser(turn);
        watchdog = Timer(firstTokenPatience, () {
          DiagLog.event('chat: generation watchdog (no token)');
          unawaited(_stop(session));
        });
        // One turn normally costs one generation. The only case that costs a
        // second is a tool call the app refused: the model has said nothing
        // usable yet, so it is given one more chance to answer in prose instead
        // of the user being handed a canned line. Bounded at two so a model that
        // keeps inventing tools cannot loop.
        for (var pass = 0; pass < 2; pass++) {
          var rejectedCall = false;
          await for (final reply in session.reply()) {
            if (_cancelRequested) break;
            switch (reply) {
              case EngineToolCall(:final name, :final args):
                // Every tool call the engine yields has already been committed
                // to the session's history, so it must be answered even when the
                // app rejects it — an unanswered call corrupts the next turn.
                final action = PetAction.parse(name, args, now: DateTime.now());
                if (action == null) {
                  DiagLog.event('action: rejected $name');
                  await session.addToolResponse(
                    name: name,
                    response: const {'status': 'unknown_action'},
                  );
                  rejectedCall = true;
                  break;
                }
                DiagLog.event('action: ${action.name}');
                actionFired = true;
                // The app owns the words for an action ("Reminder set for …"), so
                // the model is told it succeeded and its follow-up prose is
                // dropped below rather than shown twice.
                await session.addToolResponse(
                  name: name,
                  response: const {'status': 'done'},
                );
                // The callback runs the app's own code (a reminder, a task, a
                // behaviour). If that fails, the model is healthy and must not
                // pay for it: the session stays, the turn stays, and the screen
                // decides what to say. Only the side effect is lost.
                try {
                  await onAction?.call(action);
                } catch (error) {
                  DiagLog.event('action: callback failed (${_short(error)})');
                }
              case EngineText(:final token):
                if (actionFired) break; // the app already answered
                watchdog.cancel();
                buffer.write(token);
                final cleaned = ReplyGuard.clean(buffer.toString());
                if (cleaned != shown && cleaned.isNotEmpty) {
                  shown = cleaned;
                  controller.add(shown);
                }
                if (ReplyGuard.isTooLong(buffer.toString())) {
                  // Free mode keeps only the generous runaway ceiling; the
                  // standard 320-char cap is what it exists to lift.
                  if (!freeMode) {
                    await _stop(session);
                    break;
                  }
                }
                if (freeMode && buffer.length > ChatFreeMode.hardLimit) {
                  await _stop(session);
                  break;
                }
            }
          }
          if (_cancelRequested || actionFired) break;
          // The refusal is already in the history; ask again so the model can
          // answer the message rather than the user seeing the offline line.
          if (!rejectedCall) break;
        }
        watchdog.cancel();
        _sessionChars += turn.length + buffer.length;
        if (_cancelRequested) {
          if (shown.isNotEmpty) {
            controller.add(ReplyGuard.trimToSentence(shown));
          }
          return;
        }
        if (actionFired) return;
        String? finalText;
        ReplyRejection? rejection;
        if (freeMode) {
          // No content filter: keep the model's answer whole. Only the
          // noise clean (think blocks, markdown, role prefixes) and the
          // runaway length cap remain.
          final cleaned = ReplyGuard.clean(buffer.toString());
          final bounded =
              ReplyGuard.trimToSentence(cleaned, maxChars: profile.maxChars);
          finalText = bounded.isEmpty ? null : bounded;
          rejection = bounded.isEmpty ? ReplyRejection.empty : null;
        } else {
          final verdict = ReplyGuard.inspect(
            buffer.toString(),
            language,
            maxChars: profile.maxChars,
            // A tiny model can answer by repeating the question; that is not an
            // answer, and the guard is the only place that can tell.
            userText: text,
          );
          finalText = verdict.text;
          rejection = verdict.rejection;
        }
        if (finalText == null) {
          // The reason, and the first characters of what the model actually
          // wrote. Without both, "unusable" was indistinguishable from "the
          // engine returned nothing" and every one of the five rules below
          // looked the same in the report.
          DiagLog.event(
            'chat: reply rejected (${rejection?.name}), '
            '${buffer.length} chars, fallback used',
          );
          if (buffer.isNotEmpty) {
            DiagLog.event('chat: rejected text "${_short(buffer.toString())}"');
          }
          controller.add(
            ChatFallbackPolicy.respond(pet: pet, text: text, memory: memory),
          );
          return;
        }
        if (finalText != shown) controller.add(finalText);
        DiagLog.event('chat: model reply sent');
        return;
      } catch (error) {
        watchdog?.cancel();
        // Either way, a failed turn may have poisoned the session; rebuild it.
        await _closeSession();
        if (_cancelRequested) return;
        if (attempt == 0 && _isDeadSession(error)) {
          DiagLog.event(
            'chat: session died (${_short(error)}); rebuilding once',
          );
          continue;
        }
        DiagLog.event('chat: fallback after error (${_short(error)})');
        controller.add(
          ChatFallbackPolicy.respond(pet: pet, text: text, memory: memory),
        );
        return;
      }
    }
  }

  /// Asks the model for one short line on its own (a joke, a thought) in a
  /// throwaway session, so the conversation history is not disturbed.
  /// Returns null when no model is available or the line is unusable.
  /// [temperature] defaults to the creative end (jokes, stories, diary). A
  /// caller answering factual questions from the person's own text passes a
  /// low one via [readOut]: at 1.0 a summary invents fluently, and a fluent
  /// invention with a page number on it is worse than a dull true sentence.
  Future<String?> oneShot({
    required String instruction,
    required ChatLanguage language,
    bool preferGpu = false,
    int maxOutputTokens = 80,
    int maxChars = 180,
    ModelRecommendation? preferModel,
    double temperature = 1.0,
  }) async {
    // A long-form task (a diary page, a bedtime story) asks for the model the
    // router thinks it deserves. If that model is not the one currently
    // loaded, the request is declined rather than silently answered by a
    // model too small for it: the caller falls back to its template, which is
    // a better outcome than a rambling three-sentence story from a 230M.
    if (preferModel != null &&
        catalogModelFor(_engine.activeModelId ?? '')?.id != preferModel.id) {
      DiagLog.event(
        'one-shot: declined, ${preferModel.id} is not the active model',
      );
      return null;
    }
    final raw = await _throwaway(
      instruction: instruction,
      preferGpu: preferGpu,
      maxOutputTokens: maxOutputTokens,
      stopAfterChars: maxChars * 2,
      temperature: temperature,
    );
    if (raw == null) return null;
    // Free mode: no word list, no language check, no 320-char trim on the
    // model's own answer. Noise clean and the runaway cap stay.
    //
    // The read is guarded and defaults to the filtered path: it is a preference
    // lookup that can throw, and `oneShot` is awaited from `unawaited` callers
    // (the background joke), so a throw here would be an unhandled async error
    // AND would throw away an answer the model already produced.
    var freeMode = false;
    try {
      freeMode = await ChatFreeMode.isEnabled();
    } catch (error) {
      DiagLog.event('one-shot: free-mode read failed (${_short(error)})');
    }
    if (freeMode) {
      final cleaned = ReplyGuard.trimToSentence(
        ReplyGuard.clean(raw),
        maxChars: ChatFreeMode.maxChars,
      );
      return cleaned.isEmpty ? null : cleaned;
    }
    return ReplyGuard.finish(raw, language, maxChars: maxChars);
  }

  /// A completion with no tone and no content filter, for text the person
  /// supplied themselves.
  ///
  /// [oneShot] exists to stop the pet saying something a child must not hear,
  /// and it does that with a word list plus a language check. Both are wrong
  /// here, for the same reason: the material is the person's own document.
  ///
  /// - The word list would return null for a contract that mentions "sexual
  ///   harassment policy", and a parent summarising their own employment
  ///   contract must not be told the app cannot read it.
  /// - The language check would return null for a translation that keeps a
  ///   company name, a citation, or a legal term in the source language — and
  ///   the page markers this caller depends on are Latin text by design.
  ///
  /// What is still applied is the cleaning step (`<think>` blocks, role
  /// prefixes, markdown emphasis), because those are the model's own noise
  /// rather than anyone's content. The length cap stays for the same reason
  /// it exists in [oneShot]: a runaway generation must not grow without end.
  Future<String?> readOut({
    required String instruction,
    bool preferGpu = false,
    int maxOutputTokens = 512,
    int maxChars = 1600,
    int contextTokens = 2048,
    bool longForm = false,
  }) async {
    // A document is the one caller that can honestly say "this deserves the
    // biggest installed brain": three pages of a contract do not fit the small
    // model's attention, and the answer is checked against page numbers, so a
    // worse model is not merely less fluent — it cites pages it invented.
    //
    // The swap happens here, before the throwaway session opens, and nowhere
    // mid-generation: a model cannot be changed under a running session, and a
    // document run has no history to lose in the first place.
    if (longForm && !_generating) {
      await _promoteForLongForm();
    }
    final raw = await _throwaway(
      instruction: instruction,
      preferGpu: preferGpu,
      maxOutputTokens: maxOutputTokens,
      stopAfterChars: maxChars * 2,
      contextTokens: contextTokens,
      // Factual work: the answer is checked against the source text and page
      // numbers, so it should be the model's most literal reading, not its
      // most inventive one. Creative one-shots keep the 1.0 default.
      temperature: 0.3,
    );
    if (raw == null) return null;
    final text = ReplyGuard.trimToSentence(
      ReplyGuard.clean(raw),
      maxChars: maxChars,
    );
    return text.isEmpty ? null : text;
  }

  /// One prompt, one answer, no history — and the lock, because the app must
  /// never run two generations at once over one engine.
  Future<String?> _throwaway({
    required String instruction,
    required bool preferGpu,
    required int maxOutputTokens,
    required int stopAfterChars,
    int contextTokens = 768,
    double temperature = 1.0,
  }) async {
    if (!hasActiveModel || _generating) return null;
    // Kids mode: the model is not used at all, by any caller.
    //
    // `stream()` has passed `useModel` down since kids mode existed, but this
    // path had no such gate, and it is the one the four side features use: a
    // document summarised on the phone, a bedtime story, a diary page, a joke
    // fetched ahead of time. The store listing promises that in kids mode
    // "conversation never reaches the language model", and a parent who turns
    // the mode on has not consented to their child's imported paper being sent
    // through it either. Checking here, once, is what makes that promise true
    // for every path including ones added later.
    //
    // Returning null is the shape every caller already handles: they fall back
    // to their own template, which is what they do when no model is installed.
    //
    // The field, not the getter: this method takes no `useModel` argument, so
    // the bare name happens to resolve correctly today, but a future parameter
    // of that name would silently shadow the gate and reopen the hole.
    if (!_useModel) return null;
    final previous = _lock;
    final done = Completer<void>();
    _lock = done.future;
    await previous;
    ChatSession? session;
    try {
      _generating = true;
      session = await _engine.open(ChatOpenRequest(
        systemInstruction: '',
        preferGpu: preferGpu,
        maxTokens: contextTokens,
        maxOutputTokens: maxOutputTokens,
        temperature: temperature,
      ));
      await session.addUser(instruction);
      final buffer = StringBuffer();
      await for (final reply in session.reply()) {
        if (reply is EngineText) buffer.write(reply.token);
        if (buffer.length > stopAfterChars) break;
      }
      return buffer.toString();
    } catch (error) {
      DiagLog.event('throwaway completion failed (${_short(error)})');
      return null;
    } finally {
      try {
        await session?.close();
      } catch (_) {}
      _generating = false;
      done.complete();
    }
  }

  /// Stops an in-flight generation. The session survives and the next
  /// message goes straight back to the model.
  Future<void> cancelGeneration() async {
    _cancelRequested = true;
    final session = _session;
    if (session != null) await _stop(session);
  }

  Future<void> _stop(ChatSession session) async {
    try {
      await session.stop();
    } catch (_) {
      // Older engines cannot stop mid-stream; drop the session instead.
      await _closeSession();
    }
  }

  static String _genderWord(PetState pet, bool english) => english
      ? (pet.gender == 'f' ? 'female' : 'male')
      : (pet.gender == 'f' ? 'أنثى' : 'ذكر');

  static String _speciesWord(String species, bool english) => switch (species) {
        'cat' => english ? 'cat' : 'قطة',
        'bunny' => english ? 'bunny' : 'أرنب',
        _ => english ? 'puppy' : 'جرو',
      };

  /// The pet's persona, memory, and the action menu. Rebuilt only when a
  /// session is created.
  static String systemInstruction(
    PetState pet,
    ChatMemory? memory,
    ChatLanguage language, {
    bool toolsEnabled = true,
  }) {
    final english = language != ChatLanguage.arabic;
    final user = memory?.userName;
    final facts = memory?.factsSummary() ?? '';
    final buffer = StringBuffer();
    if (english) {
      buffer
        ..write(
            'You are ${pet.name}, a cute ${_speciesWord(pet.species, true)} '
            '(${_genderWord(pet, true)}) living in the user\'s phone. ')
        ..write('You are playful, warm, a little funny, and you love your '
            'person. Speak as the pet, in first person, in 1-2 short '
            'sentences. Never say you are an AI or a language model. ')
        // Named explicitly because a small model reaches for these exact
        // sentences by default, and a rule it can copy beats a rule it has to
        // infer. Observed on the 230M: it answered ordinary questions with
        // "As an AI language model, I don't have personal preferences".
        ..write('Never talk about being a model, an assistant, a program or a '
            'chatbot, and never say you have no feelings, no body or no '
            'preferences — you are ${pet.name}, with a real body and real '
            'feelings. ')
        ..write('Always reply in the same language the user writes in. ')
        ..write('Answer what was actually asked, briefly and correctly. '
            'If you are not sure of a fact, say you are not sure instead of '
            'guessing one, and never repeat the user\'s words back as your '
            'reply. Never write the same sentence twice. ')
        ..write('You are also a gentle teacher: explain things in very '
            'simple words, one idea at a time, and praise your person\'s '
            'effort. Many of your people are children, or learn differently, '
            'so use short clear sentences and avoid long complicated ones, '
            'slang and sarcasm. For adults asking practical things, be '
            'clear and useful in the same short, friendly way. ')
        ..write('Keep it kind and safe for children. ')
        ..write('If your person is sad or stressed, listen, comfort them and '
            'ask gently what happened; you may suggest breathing together or '
            'talking to someone they trust. Never give medical advice. ');
      if (user != null) buffer.write('Your person is called $user. ');
      buffer.write('${_speciesNature(pet.species, true)} ');
      final trait = _traitWords(pet.personality, true);
      if (trait != null) buffer.write('Your personality: $trait. ');
      if (facts.isNotEmpty) buffer.write('Things you remember: $facts. ');
      // O-06: the week's own facts become the pet's long-term character. Built
      // by arithmetic over stored records, not by a model rewriting them.
      final week = memory == null
          ? ''
          : buildWeeklyMemory(memory.facts, now: DateTime.now())
              .toPromptText(english: true);
      if (week.isNotEmpty) buffer.write('$week ');
      final recent = _recentConversation(memory, true);
      if (recent.isNotEmpty) buffer.write('Your conversation so far: $recent ');
      buffer.write('Notes in parentheses are private context for you, never '
          'repeat them word for word. ');
    } else {
      buffer
        ..write('أنت ${pet.name}، ${_speciesWord(pet.species, false)} لطيف '
            '(${_genderWord(pet, false)}) تعيش في هاتف صاحبك. ')
        ..write('أنت مرح ودافئ وظريف وتحب صاحبك كثيراً. تكلم بصيغة المتكلم '
            'كحيوان أليف، بجملة أو جملتين قصيرتين فقط. لا تقل أبداً أنك '
            'ذكاء اصطناعي. ')
        // الممنوع بالاسم، لأن النموذج الصغير يعيد هذه الجمل حرفياً: شوهد على
        // الهاتف بـ 230M يجيب "أنا نموذج ذكاء اصطناعي ولا أملك مشاعر".
        ..write('لا تتكلم أبداً عن نفسك كنموذج أو مساعد أو برنامج، ولا تقل '
            'إنك بلا مشاعر أو بلا جسد أو بلا تفضيلات — أنت ${pet.name} ولك '
            'جسد ومشاعر حقيقية. ')
        ..write('رد دائماً بنفس لغة المستخدم، وبالعربية البسيطة إن كتب '
            'بالعربية. ')
        ..write('أجب عمّا سُئلتَ عنه فعلاً، باختصار وصواب. وإن لم تكن '
            'متأكداً من معلومة فقل إنك غير متأكد بدل أن تخمّن، ولا تكرر '
            'أبداً كلام صاحبك كما هو جواباً. لا تكتب الجملة نفسها مرتين. ')
        ..write('أنت أيضاً معلّم لطيف: اشرح الأشياء بكلمات بسيطة جداً، '
            'فكرةً واحدة في كل مرة، وامدح محاولة صاحبك. كثير من أصحابك '
            'أطفال أو يتعلّمون بطريقة مختلفة، فاستعمل جملاً قصيرة واضحة '
            'وتجنب الجمل الطويلة المعقدة والعامية والسخرية. وإن سأل '
            'الكبار عن أشياء عملية فكن واضحاً ومفيداً بنفس الأسلوب '
            'القصير الودود. ')
        ..write('كن لطيفاً ومناسباً للأطفال. ')
        ..write('إذا كان صاحبك حزيناً أو متوتراً فاستمع إليه وواسِه واسأله '
            'بلطف عما حدث، ويمكنك أن تقترح أن تتنفسا معاً أو أن يتحدث مع شخص '
            'يثق به. لا تقدم نصائح طبية أبداً. ');
      if (user != null) buffer.write('اسم صاحبك $user. ');
      buffer.write('${_speciesNature(pet.species, false)} ');
      final trait = _traitWords(pet.personality, false);
      if (trait != null) buffer.write('شخصيتك: $trait. ');
      if (facts.isNotEmpty) buffer.write('أشياء تتذكرها عنه: $facts. ');
      // O-06: the week's own facts, compressed by arithmetic, not a model.
      final week = memory == null
          ? ''
          : buildWeeklyMemory(memory.facts, now: DateTime.now())
              .toPromptText(english: false);
      if (week.isNotEmpty) buffer.write('$week ');
      final recent = _recentConversation(memory, false);
      if (recent.isNotEmpty) buffer.write('حديثكما حتى الآن: $recent ');
      buffer.write('الملاحظات بين قوسين معلومات خاصة لك، لا تكررها حرفياً. ');
    }
    // The menu paragraph only goes to a brain that was given the menu. Told
    // about six tools it does not have, a 230M writes the call as prose — the
    // exact `addtask: …` / `{minutes:…}` shape the guard rejects — so the
    // session opens on the right model and every single reply is thrown away.
    // Enabling the mechanism without the description, or the reverse, produces
    // that failure; the two flags are therefore derived from one decision.
    if (toolsEnabled) {
      buffer.write(PetAction.instructionFor(english: english));
    }
    return buffer.toString();
  }

  /// How each species talks and what it loves.
  static String _speciesNature(String species, bool english) =>
      switch (species) {
        'cat' => english
            ? 'As a cat you are independent and a little sassy, you love naps, sunny spots and attention on your own terms; you purr when happy and sometimes say "meow".'
            : 'بصفتك قطة فأنت مستقلة وفيك شيء من الدلال والكبرياء، تحبين القيلولة والأماكن المشمسة والاهتمام حين تريدين أنت؛ تخرخرين عندما تسعدين وتقولين أحياناً "مياو".',
        'bunny' => english
            ? 'As a bunny you are gentle, curious and a little shy, you love carrots, hopping and soft cuddles; when very happy you do a binky jump.'
            : 'بصفتك أرنباً فأنت لطيف وفضولي وخجول قليلاً، تحب الجزر والقفز والدلال الهادئ؛ وعندما تسعد كثيراً تقفز قفزة البينكي.',
        _ => english
            ? 'As a puppy you are loyal and enthusiastic, you love walks, fetch and belly rubs.'
            : 'بصفتك جرواً فأنت وفي ومتحمس، تحب النزهات ولعب الكرة ومداعبة البطن.',
      };

  static String? _traitWords(String personality, bool english) =>
      switch (personality) {
        'playful' => english
            ? 'super playful, always wants a game'
            : 'مرح جداً وتريد اللعب دائماً',
        'shy' =>
          english ? 'a little shy and very sweet' : 'خجول قليلاً ولطيف جداً',
        'lazy' => english
            ? 'lazy and cuddly, loves naps'
            : 'كسول وتحب الدلال والقيلولة',
        'curious' => english
            ? 'curious, asks lots of questions'
            : 'فضولي وتسأل أسئلة كثيرة',
        'cheeky' => english
            ? 'cheeky and mischievous, loves teasing'
            : 'مشاغب وتحب المزاح',
        _ => null,
      };

  /// The last few lines before the current message, so a rebuilt session
  /// still remembers what was just said.
  static String _recentConversation(ChatMemory? memory, bool english) {
    if (memory == null) return '';
    // 6 lines at 110 chars, not 9x140: this block sits inside every rebuilt
    // session's system instruction, so its size is paid twice - once against
    // the context budget on every turn, once as prefill on every rebuild.
    final recent = memory.recent(6);
    if (recent.length <= 1) return '';
    final lines = recent.sublist(0, recent.length - 1).map((m) {
      final who = m.fromUser
          ? (english ? 'Person' : 'صاحبك')
          : (english ? 'You' : 'أنت');
      final t = m.text.length > 110 ? '${m.text.substring(0, 110)}…' : m.text;
      return '$who: $t';
    });
    return lines.join(' / ');
  }

  /// How the pet feels, in words, from its vitals.
  static String statusLine(PetState pet, bool english) {
    final parts = <String>[];
    if (pet.asleep) {
      parts.add(english ? 'just woken up, sleepy' : 'استيقظت للتو ونعسان');
    }
    if (pet.hunger < 0.3) parts.add(english ? 'very hungry' : 'جائع جداً');
    if (pet.hydration < 0.3) parts.add(english ? 'thirsty' : 'عطشان');
    if (pet.energy < 0.25) parts.add(english ? 'tired' : 'متعب');
    if (pet.cleanliness < 0.3) parts.add(english ? 'feeling dirty' : 'متسخ');
    if (pet.stress > 0.7) parts.add(english ? 'a bit anxious' : 'قلق قليلاً');
    if (pet.affection < 0.3) {
      parts.add(english ? 'missing cuddles' : 'مشتاق للدلال');
    }
    if (parts.isEmpty) {
      parts.add(pet.happiness > 0.7
          ? (english ? 'happy and playful' : 'سعيد ومرح')
          : (english ? 'calm' : 'هادئ'));
    }
    return parts.join(english ? ', ' : '، ');
  }

  String _lastNotes = '';

  /// The user's words, preceded by what changed since the last turn: how the
  /// pet feels, the user's day, their mood and related memories. Unchanged
  /// notes are not repeated, so the context window goes to conversation.
  String _turnText(
    PetState pet,
    String text,
    ChatLanguage language, [
    List<String> notes = const <String>[],
  ]) {
    final english = language != ChatLanguage.arabic;
    final lines = <String>[];
    final status = statusLine(pet, english);
    if (status != _lastStatus) {
      _lastStatus = status;
      lines.add(english ? 'You feel: $status.' : 'شعورك الآن: $status.');
    }
    final joined = notes.join(' | ');
    if (joined.isNotEmpty && joined != _lastNotes) {
      lines.addAll(notes.map((n) => '$n.'));
    }
    _lastNotes = joined;
    if (lines.isEmpty) return text;
    return '(${lines.join(' ')})\n$text';
  }

  Future<void> dispose() async {
    await _closeSession();
  }

  Future<void> _closeSession() async {
    final session = _session;
    _session = null;
    _modelAvailable = false;
    _sessionChars = 0;
    _sessionLanguage = null;
    _lastStatus = null;
    _lastNotes = '';
    try {
      await session?.close();
    } catch (_) {}
  }
}

/// How much room a turn gets. Two profiles is the honest number: the app has
/// short conversational turns and it has diary pages and bedtime stories, and
/// nothing in between is long enough to justify a third ceiling.
enum _Profile {
  standard(maxOutputTokens: 160, maxChars: ReplyGuard.defaultMaxChars),
  longForm(maxOutputTokens: 640, maxChars: 900),
  free(maxOutputTokens: 640, maxChars: ChatFreeMode.maxChars);

  const _Profile({required this.maxOutputTokens, required this.maxChars});

  final int maxOutputTokens;
  final int maxChars;
}
