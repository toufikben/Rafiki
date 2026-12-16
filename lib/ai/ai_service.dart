import 'dart:async';
import 'dart:math';

import '../core/models/pet_state.dart';
import '../core/utils/diag_log.dart';
import '../l10n/app_localizations.dart';
import 'chat_context.dart';
import 'chat_fallback_policy.dart';
import 'chat_fast_path.dart';
import 'chat_free_mode.dart';
import 'chat_language.dart';
import 'chat_memory.dart';
import 'hybrid_recall.dart';
import 'intent_gate.dart';
import 'joke_book.dart';
import 'learning_profile.dart';
import 'llamadart_chat_engine.dart';
import 'local_chat_service.dart';
import 'local_model_manager.dart';
import 'pet_action.dart';
import 'riddle_game.dart';
import 'semantic_memory.dart';

/// Lightweight on-device pet intelligence.
///
/// Reactions are instant and local; conversation goes through the installed
/// model when there is one; long-term memory and AI-written jokes sit on top.
/// Nothing here talks to a server.
class AIService {
  AIService({
    ChatMemory? memory,
    LocalChatService? chat,
    JokeBook? jokes,
    SemanticMemory? semantic,
  })  : memory = memory ?? ChatMemory(),
        jokes = jokes ?? JokeBook(),
        semantic = semantic ?? SemanticMemory() {
    _localChat = chat ?? LocalChatService();
  }

  final Random _random = Random();

  /// The chat service in use. Replaced wholesale when the active brain
  /// changes format (plugin .litertlm <-> llamadart GGUF), so the field
  /// is late-assigned rather than final: creating a LocalChatService is
  /// free, replacing it is how an install takes effect without a restart.
  late LocalChatService _localChat;

  /// Path of the GGUF brain currently driving chat, or null when the
  /// plugin engine is in use. Compared in [refreshEngineFromActiveModel]
  /// so a no-change refresh never rebuilds the service under a live chat.
  String? _activeGgufPath;
  final ChatMemory memory;

  /// Meaning-based memory. Inert until an embedding brain is installed: it
  /// answers "no" rather than throwing, and recall falls back to words.
  final SemanticMemory semantic;

  /// Every joke told, so none is told twice.
  final JokeBook jokes;

  /// The riddle game played in the chat.
  final RiddleGame riddles = RiddleGame();
  bool _ready = false;

  /// AI joke cache: one line generated in the background, served once, in
  /// the style it was written for.
  String? _pendingJoke;
  String _pendingLevel = 'kids';
  DateTime? _lastJokeAttempt;

  /// Minimum spacing between two AI-generated jokes. Generation runs on the
  /// CPU and competes with the animation, so it is rationed.
  static const Duration jokeInterval = Duration(minutes: 3);

  bool get isReady => _ready;
  LocalChatService get localChat => _localChat;

  Future<void> init() async {
    _ready = true;
    // The chat engine is intentionally NOT initialized here: native model
    // loading can only fail by killing the process (uncatchable), so it
    // must never run at startup. The first chat message opens the session.
    await memory.load();
    // If the chosen brain is a GGUF file, chat runs on llama.cpp from the
    // first message; otherwise the plugin engine stays. Resolved here, at
    // startup, so no session ever opens on the wrong engine.
    await refreshEngineFromActiveModel();
    // Once a week, fold the fact list back down: merge the same fact said in
    // different words, drop events that are over, and protect the name and
    // birthday from the count bound. No model, no network, and every value
    // kept is a value the person actually said.
    await memory.compactIfDue();
    await jokes.load();
  }

  bool get localModelAvailable => _localChat.hasActiveModel;

  /// Streams the reply (whole text so far per event) and records both sides
  /// of the exchange in memory once it is finished.
  ///
  /// [onAction] fires when the model chose to *do* something instead of say
  /// something. It is the same single inference that would otherwise have
  /// written the reply: the tool menu rides on the conversation session, so
  /// the app no longer pays for a second model call to decide whether the
  /// message was a request.
  Stream<String> chatStream({
    required PetState pet,
    required String text,
    String? userLanguage,
    bool preferGpu = false,
    ChatContext? context,
    bool useModel = true,
    String jokeLevel = 'kids',
    Future<void> Function(PetAction action)? onAction,
  }) async* {
    await memory.load();
    await memory.add(ChatMessage(fromUser: true, text: text));
    final detected = ChatLanguageDetector.detect(text);
    final arabic = detected == ChatLanguage.unknown
        ? userLanguage == 'ar'
        : detected == ChatLanguage.arabic;
    // Free mode (adult, opt-in): every message goes straight to the model —
    // no canned fast-path line, no joke/riddle routing and no intent gate —
    // so the model answers whatever was asked in its own words.
    final freeMode = useModel && await ChatFreeMode.isEnabled();
    // A joke request is answered by the joke book, so the joke is new.
    if (!freeMode && JokeBook.asksForJoke(text)) {
      riddles.stop();
      final joke = useModel
          ? await tellJoke(
              pet: pet, arabic: arabic, preferGpu: preferGpu, level: jokeLevel)
          : await jokes.tellFromBank(arabic: arabic);
      yield joke;
      await memory.add(ChatMessage(fromUser: false, text: joke));
      return;
    }
    // The riddle game: a request starts a round, the next lines are guesses.
    if (!freeMode && (RiddleGame.asksForRiddle(text) || riddles.active)) {
      final reply = RiddleGame.asksForRiddle(text) && !riddles.active
          ? riddles.start(arabic: arabic)
          : riddles.guess(text).reply;
      yield reply;
      await memory.add(ChatMessage(fromUser: false, text: reply));
      return;
    }
    // The messages that do not deserve a model. A greeting, a thank-you, a
    // goodnight: the app already has lines for these, written with the pet's
    // own name and state, and answering them instantly reads as more alive
    // than a two-second generation. `ChatFallbackPolicy` could always write
    // them - the flaw was that it was only consulted *after* the model had
    // been asked, so the cheapest messages paid the most. Anything with
    // content in it falls through to the model untouched.
    final fast = freeMode ? null : ChatFastPath.decide(text);
    if (fast != null) {
      final quick = fast.kind == FastPathKind.greeting ||
              fast.kind == FastPathKind.howAreYou
          // These two read the pet's real state: a stressed pet does not
          // answer "how are you" with "super happy".
          ? ChatFallbackPolicy.respond(pet: pet, text: text, memory: memory)
          : ChatFastPath.lineFor(
              fast.kind,
              english: !arabic,
              userName: memory.userName,
            );
      if (quick != null) {
        ChatFastPath.answered++;
        DiagLog.event('chat: fast path (${fast.kind.name})');
        yield quick;
        await memory.add(ChatMessage(fromUser: false, text: quick));
        return;
      }
    }
    // `I-06`: the gate runs before the model is touched. A prompt-extraction
    // attempt is answered locally rather than entered into the context, and a
    // fact the context already carries is answered from that context without
    // asking a model to repeat it.
    final intent = freeMode
        ? const IntentVerdict(Intent.model, slots: {}, canAnswer: false)
        : IntentGate.classify(
            text,
            canAnswerMemory: context != null,
          );
    if (intent.intent == Intent.refused) {
      final refusal = arabic
          ? 'لا أستطيع تغيير قواعدك، لكني هنا للحديث معك.'
          : 'I can\'t change my rules, but I\'m here to talk.';
      DiagLog.event('chat: intent gate (refused)');
      yield refusal;
      await memory.add(ChatMessage(fromUser: false, text: refusal));
      return;
    }
    if (intent.intent == Intent.memoryQuery &&
        intent.canAnswer &&
        context != null) {
      final fact = _answerFromContext(intent.slots['topic'], context, arabic);
      if (fact != null) {
        DiagLog.event('chat: intent gate (${intent.slots['topic']})');
        yield fact;
        await memory.add(ChatMessage(fromUser: false, text: fact));
        return;
      }
    }
    // Notes for the model: the user's day, how they sound, and older lines
    // of conversation that relate to this one.
    final english = !arabic;
    final notes = <String>[];
    if (context != null) {
      notes.add(english
          ? 'Today: ${context.describe(english: true)}'
          : 'اليوم: ${context.describe(english: false)}');
    }
    final moodHint =
        ChatContext.moodHint(ChatContext.moodOf(text), english: english);
    if (moodHint != null) notes.add(moodHint);
    final recalled =
        await HybridRecall(memory: memory, semantic: semantic).related(text);
    if (recalled.messages.isNotEmpty) {
      final lines = recalled.messages
          .map((m) => '"${m.text}"')
          .join(english ? ', ' : '، ');
      notes.add(english
          ? 'earlier your person told you: $lines'
          : 'سبق أن قال لك صاحبك: $lines');
      if (recalled.usedSemantic) {
        DiagLog.event('chat: recall used meaning');
      }
    }
    // Every line the person writes becomes a searchable memory once an
    // embedding brain is installed. Queued, never awaited here: the reply must
    // not wait for a forward pass.
    semantic.remember(text);
    var last = '';
    await for (final value in _localChat.stream(
      pet: pet,
      text: text,
      memory: memory,
      userLanguage: userLanguage,
      preferGpu: preferGpu,
      notes: notes,
      useModel: useModel,
      onAction: onAction,
    )) {
      last = value;
      yield value;
    }
    if (last.isNotEmpty) {
      await memory.add(ChatMessage(fromUser: false, text: last));
    }
  }

  /// Answers a stored fact from [context], or null when the fact is absent.
  ///
  /// Null is essential: a question about steps on a phone with step tracking
  /// off must fall through to the model, not be answered with a made-up zero.
  static String? _answerFromContext(String? topic, ChatContext c, bool arabic) {
    return switch (topic) {
      'water' => arabic
          ? 'شربت ${c.waterToday} من ${c.waterGoal} أكواب ماء اليوم.'
          : 'You drank ${c.waterToday} of ${c.waterGoal} glasses of water today.',
      'steps' when c.stepsToday != null => arabic
          ? 'مشيت ${c.stepsToday} خطوة اليوم.'
          : 'You walked ${c.stepsToday} steps today.',
      'reminder' when c.nextReminder != null && c.nextReminderAt != null => arabic
          ? 'التذكير القادم ${c.nextReminder} الساعة ${c.nextReminderAt!.hour.toString().padLeft(2, '0')}:${c.nextReminderAt!.minute.toString().padLeft(2, '0')}.'
          : 'Your next reminder is ${c.nextReminder} at ${c.nextReminderAt!.hour.toString().padLeft(2, '0')}:${c.nextReminderAt!.minute.toString().padLeft(2, '0')}.',
      _ => null,
    };
  }

  Future<String> chat({
    required PetState pet,
    required String text,
    bool preferGpu = false,
  }) async {
    var last = '';
    await for (final value
        in chatStream(pet: pet, text: text, preferGpu: preferGpu)) {
      last = value;
    }
    return last;
  }

  Future<void> cancelChat() => _localChat.cancelGeneration();

  /// Called after a model is installed, removed or the backend changes.
  /// The brain changed under us (install/activate/delete on the brain
  /// screen): first sync the engine to the persisted selection, then
  /// drop the session. Syncing here — rather than at each call site —
  /// means no path can leave the running engine and the chosen brain
  /// disagreeing, which is exactly how the GGUF activation ended up
  /// invisible in the UI while chat ran on llama.cpp.
  Future<void> modelChanged() async {
    await refreshEngineFromActiveModel();
    await _localChat.invalidate();
  }

  /// Swaps the chat engine to match the persisted active brain: a chosen
  /// GGUF runs on llamadart (llama.cpp), anything else on the plugin
  /// engine this service was constructed with. No-op when the active
  /// GGUF path has not changed, so brain-screen churn (install,
  /// activate, delete) can call it freely; the replaced service is
  /// invalidated so no session survives on a dead engine.
  Future<void> refreshEngineFromActiveModel() async {
    final gguf = await LocalModelManager().activeGguf();
    if (gguf?.path == _activeGgufPath) return;
    final previous = _localChat;
    _activeGgufPath = gguf?.path;
    _localChat = gguf == null
        ? LocalChatService()
        : LocalChatService(
            engine: LlamaDartChatEngine(
              modelPath: gguf.path,
              modelIdForReport: gguf.id,
            ),
          );
    await previous.invalidate();
  }

  Future<String> generateReaction({
    required PetState pet,
    required String context,
    required AppLocalizations l10n,
  }) async {
    if (!_ready) await init();
    return localReaction(pet, context, l10n);
  }

  /// Idempotent readiness gate.
  Future<void> ensureReady() async {
    if (!_ready) await init();
  }

  /// Learns from a local interaction outcome. The reward is explicit and
  /// bounded so one accidental tap cannot permanently change the pet's
  /// personality.
  ///
  /// Synchronous on purpose: it mutates [pet] in place with no await, so a
  /// caller can capture state, apply needs, record the interaction, and
  /// publish a clone as one uninterruptible step.
  void recordInteractionSync({
    required PetState pet,
    required String action,
    required double reward,
  }) {
    final profile = LearningProfile.fromPet(pet);
    profile.learn(action, reward);
    profile.writeTo(pet);
    pet.totalInteractions++;
    pet.lastInteraction = DateTime.now();
  }

  String _pick(List<String> options) =>
      options[_random.nextInt(options.length)];

  /// The instant, offline line for an interaction or context.
  String localReaction(PetState pet, String context, AppLocalizations l10n) {
    final name = pet.name;
    final g = pet.gender == 'f' ? 'f' : 'm';
    final profile = LearningProfile.fromPet(pet);
    final hungry = pet.hunger < 0.3;
    final tired = pet.energy < 0.25;
    final happy = pet.happiness > 0.75;
    final trusted = pet.trustLevel > 0.65 || pet.affection > 0.7;

    final options = switch (context) {
      'greeting' => trusted
          ? <String>[
              l10n.reactionGreetWarmOne(name),
              l10n.reactionGreetWarmTwo(name),
              l10n.reactionGreetWarmThree(name),
            ]
          : <String>[
              l10n.reactionGreetShyOne(name),
              l10n.reactionGreetShyTwo(name),
              l10n.reactionGreetShyThree(name),
            ],
      'ignored' => <String>[
          hungry
              ? l10n.reactionIgnoredHungry(name)
              : l10n.reactionIgnoredWaiting(name),
          tired
              ? l10n.reactionIgnoredTired(name)
              : l10n.reactionIgnoredNudge(name),
        ],
      'feed' => <String>[
          l10n.reactionFeedOne(name),
          l10n.reactionFeedTwo(name),
          l10n.reactionFeedThree(name),
        ],
      'play' => <String>[
          l10n.reactionPlayOne(name),
          l10n.reactionPlayTwo(name),
          l10n.reactionPlayThree(name),
        ],
      'pet' => <String>[
          l10n.reactionPetOne(name),
          l10n.reactionPetTwo(name),
          l10n.reactionPetThree(name),
        ],
      'stroke' => <String>[
          l10n.reactionStrokeOne(name, g),
          l10n.reactionStrokeTwo(name, g),
          l10n.reactionPetOne(name),
        ],
      'clean' => <String>[
          l10n.reactionCleanOne(name),
          l10n.reactionCleanTwo(name),
        ],
      'drink' => <String>[
          l10n.reactionDrinkOne(name),
          l10n.reactionDrinkTwo(name),
        ],
      'sleep' => <String>[l10n.reactionSleep(name, g)],
      'refuse_full' => <String>[l10n.reactionRefuseFull(name, g)],
      'refuse_tired' => <String>[l10n.reactionRefuseTired(name, g)],
      'refuse_clean' => <String>[l10n.reactionRefuseClean(name, g)],
      'refuse_notThirsty' => <String>[l10n.reactionRefuseNotThirsty(name, g)],
      'refuse_notTired' => <String>[l10n.reactionRefuseNotTired(name, g)],
      'evolution' => <String>[
          l10n.reactionEvolvedOne(name),
          l10n.reactionEvolvedTwo(name),
        ],
      _ => <String>[
          // "Full of energy" only when it really is.
          happy && !tired && pet.energy > 0.45
              ? l10n.reactionIdleCheerful(name)
              : l10n.reactionIdleClose(name),
        ],
    };

    // The "I noticed you like this" line is a rare treat, not a refrain.
    final learnedHint = profile.preferredInteraction();
    if (context == learnedHint &&
        profile.samples >= 5 &&
        _random.nextDouble() < 0.15) {
      return l10n.reactionLearned(name, _actionWord(l10n, context));
    }
    return _pick(options);
  }

  String _actionWord(AppLocalizations l10n, String action) => switch (action) {
        'feed' => l10n.feed,
        'play' => l10n.play,
        'pet' || 'stroke' => l10n.pet,
        'clean' => l10n.clean,
        'drink' => l10n.drink,
        _ => action,
      };

  /// An AI-written joke if one is ready, otherwise null (the caller then uses
  /// the built-in jokes). Consuming it schedules the next one.
  String? takeAiJoke({String level = 'kids'}) {
    final joke = _pendingJoke;
    if (joke != null && level != _pendingLevel) return null;
    _pendingJoke = null;
    if (joke != null) unawaited(jokes.remember(joke));
    return joke;
  }

  /// A joke never told before: the ready AI one, a fresh one from the model,
  /// or the next one from the built-in bank.
  Future<String> tellJoke({
    required PetState pet,
    required bool arabic,
    bool preferGpu = false,
    String level = 'kids',
  }) async {
    await jokes.load();
    final ready = takeAiJoke(level: level);
    if (ready != null) return ready;
    if (_localChat.hasActiveModel && !_localChat.isGenerating) {
      for (var attempt = 0; attempt < 2; attempt++) {
        final joke = await _localChat.oneShot(
          instruction: jokes.aiInstruction(
            petName: pet.name,
            arabic: arabic,
            userName: memory.userName,
            level: level,
          ),
          language: arabic ? ChatLanguage.arabic : ChatLanguage.english,
          preferGpu: preferGpu,
        );
        if (joke != null && jokes.isFresh(joke)) {
          await jokes.remember(joke);
          return joke;
        }
      }
    }
    return jokes.tellFromBank(arabic: arabic, level: level);
  }

  /// Generates the next joke in the background when allowed: a model is
  /// installed, no chat is in flight, and enough time has passed.
  Future<void> prepareAiJoke({
    required PetState pet,
    required bool arabic,
    bool preferGpu = false,
    String level = 'kids',
  }) async {
    if (_pendingJoke != null || !_localChat.hasActiveModel) return;
    if (_localChat.isGenerating) return;
    final now = DateTime.now();
    final last = _lastJokeAttempt;
    if (last != null && now.difference(last) < jokeInterval) return;
    _lastJokeAttempt = now;
    await jokes.load();
    final joke = await _localChat.oneShot(
      instruction: jokes.aiInstruction(
        petName: pet.name,
        arabic: arabic,
        userName: memory.userName,
        level: level,
      ),
      language: arabic ? ChatLanguage.arabic : ChatLanguage.english,
      preferGpu: preferGpu,
    );
    // A joke too close to one already told is thrown away.
    if (joke != null && jokes.isFresh(joke)) {
      _pendingJoke = joke;
      _pendingLevel = level;
    }
  }

  Future<void> dispose() async {
    await _localChat.dispose();
  }
}
