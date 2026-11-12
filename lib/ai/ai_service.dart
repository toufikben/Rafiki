import 'dart:async';
import 'dart:math';

import '../core/models/pet_state.dart';
import '../l10n/app_localizations.dart';
import 'chat_context.dart';
import 'chat_language.dart';
import 'chat_memory.dart';
import 'joke_book.dart';
import 'learning_profile.dart';
import 'local_chat_service.dart';
import 'pet_action.dart';
import 'riddle_game.dart';

/// Lightweight on-device pet intelligence.
///
/// Reactions are instant and local; conversation goes through the installed
/// model when there is one; long-term memory and AI-written jokes sit on top.
/// Nothing here talks to a server.
class AIService {
  AIService({ChatMemory? memory, LocalChatService? chat, JokeBook? jokes})
      : memory = memory ?? ChatMemory(),
        jokes = jokes ?? JokeBook(),
        _localChat = chat ?? LocalChatService();

  final Random _random = Random();
  final LocalChatService _localChat;
  final ChatMemory memory;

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
    await jokes.load();
  }

  bool get localModelAvailable => _localChat.hasActiveModel;

  /// Streams the reply (whole text so far per event) and records both sides
  /// of the exchange in memory once it is finished.
  Stream<String> chatStream({
    required PetState pet,
    required String text,
    String? userLanguage,
    bool preferGpu = false,
    ChatContext? context,
    bool useModel = true,
    String jokeLevel = 'kids',
  }) async* {
    await memory.load();
    await memory.add(ChatMessage(fromUser: true, text: text));
    final detected = ChatLanguageDetector.detect(text);
    final arabic = detected == ChatLanguage.unknown
        ? userLanguage == 'ar'
        : detected == ChatLanguage.arabic;
    // A joke request is answered by the joke book, so the joke is new.
    if (JokeBook.asksForJoke(text)) {
      riddles.stop();
      final joke = useModel
          ? await tellJoke(pet: pet, arabic: arabic, preferGpu: preferGpu, level: jokeLevel)
          : await jokes.tellFromBank(arabic: arabic);
      yield joke;
      await memory.add(ChatMessage(fromUser: false, text: joke));
      return;
    }
    // The riddle game: a request starts a round, the next lines are guesses.
    if (RiddleGame.asksForRiddle(text) || riddles.active) {
      final reply = RiddleGame.asksForRiddle(text) && !riddles.active
          ? riddles.start(arabic: arabic)
          : riddles.guess(text).reply;
      yield reply;
      await memory.add(ChatMessage(fromUser: false, text: reply));
      return;
    }
    // Notes for the model: the user's day, how they sound, and older lines
    // of conversation that relate to this one.
    final english = !arabic;
    final notes = <String>[];
    if (context != null) {
      notes.add(english
          ? 'Today: ${context.describe(english: true)}'
          : 'Ø§Ù„ÙŠÙˆÙ…: ${context.describe(english: false)}');
    }
    final moodHint =
        ChatContext.moodHint(ChatContext.moodOf(text), english: english);
    if (moodHint != null) notes.add(moodHint);
    final recalled = ChatRecall.related(memory, text);
    if (recalled.isNotEmpty) {
      final lines = recalled.map((m) => '"${m.text}"').join(english ? ', ' : 'ØŒ ');
      notes.add(english
          ? 'earlier your person told you: $lines'
          : 'Ø³Ø¨Ù‚ Ø£Ù† Ù‚Ø§Ù„ Ù„Ùƒ ØµØ§Ø­Ø¨Ùƒ: $lines');
    }
    var last = '';
    await for (final value in _localChat.stream(
      pet: pet,
      text: text,
      memory: memory,
      userLanguage: userLanguage,
      preferGpu: preferGpu,
      notes: notes,
      useModel: useModel,
    )) {
      last = value;
      yield value;
    }
    if (last.isNotEmpty) {
      await memory.add(ChatMessage(fromUser: false, text: last));
    }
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

  /// Whether the person's message is a request to do something, and if so
  /// what. Returns null for ordinary conversation, for a model that is not
  /// installed, and for any action that fails validation.
  Future<PetAction?> detectAction({
    required PetState pet,
    required String text,
    String? userLanguage,
    bool preferGpu = false,
  }) {
    return _localChat.detectAction(
      pet: pet,
      text: text,
      memory: memory,
      userLanguage: userLanguage,
      preferGpu: preferGpu,
    );
  }

  /// Called after a model is installed, removed or the backend changes.
  Future<void> modelChanged() => _localChat.invalidate();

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
    final now = DateTime.now();
    // Learn the action in the context it happened in as well as in general:
    // "likes play" is a preference, "likes play in the evening when excited"
    // is a personality.
    profile.learnInContext(
      action: action,
      reward: reward,
      at: now,
      mood: pet.mood,
    );
    profile.writeTo(pet);
    pet.totalInteractions++;
    pet.lastInteraction = now;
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
