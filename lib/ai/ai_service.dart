import 'dart:math';

import '../core/models/pet_state.dart';
import '../l10n/app_localizations.dart';
import 'learning_profile.dart';
import 'local_chat_service.dart';

/// Lightweight on-device pet intelligence.
///
/// It is intentionally offline: needs, mood, trust, species, and a small
/// stochastic response policy are enough to make the companion feel alive
/// without shipping a large language model or exposing an API key.
class AIService {
  final Random _random = Random();
  final LocalChatService _localChat = LocalChatService();
  bool _ready = false;

  bool get isReady => _ready;

  Future<void> init() async {
    _ready = true;
    // The chat engine is intentionally NOT initialized here: native model
    // loading can only fail by killing the process (uncatchable), so it
    // must never run at startup. The first chat message triggers
    // LocalChatService.ensureSession (with cooldown + diagnostics) instead.
  }

  bool get localModelAvailable => _localChat.isModelAvailable;

  Future<String> chat({
    required PetState pet,
    required String text,
    bool preferGpu = false,
  }) {
    return _localChat.send(pet: pet, text: text, preferGpu: preferGpu);
  }

  Future<void> cancelChat() => _localChat.cancelGeneration();

  Future<String> generateReaction({
    required PetState pet,
    required String context,
    required AppLocalizations l10n,
  }) async {
    if (!_ready) await init();
    return _localReaction(pet, context, l10n);
  }

  /// Idempotent readiness gate. Callers that must mutate shared state
  /// without an intervening await should hoist this to the top of the
  /// operation so the only real async gap happens before they capture it.
  Future<void> ensureReady() async {
    if (!_ready) await init();
  }

  /// Learns from a local interaction outcome. The reward is deliberately
  /// explicit and bounded so one accidental tap cannot permanently change
  /// the pet's personality.
  ///
  /// This is synchronous on purpose: it mutates [pet] in place with no
  /// await, so a caller can capture state, apply needs, record the
  /// interaction, and publish a clone as one uninterruptible step. Use
  /// [ensureReady] beforehand if initialization may still be pending.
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

  String _localReaction(PetState pet, String context, AppLocalizations l10n) {
    final name = pet.name;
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
      'clean' => <String>[
          l10n.reactionCleanOne(name),
          l10n.reactionCleanTwo(name),
        ],
      'drink' => <String>[
          l10n.reactionDrinkOne(name),
          l10n.reactionDrinkTwo(name),
        ],
      'evolution' => <String>[
          l10n.reactionEvolvedOne(name),
          l10n.reactionEvolvedTwo(name),
        ],
      _ => <String>[
          happy
              ? l10n.reactionIdleCheerful(name)
              : l10n.reactionIdleClose(name),
        ],
    };

    final learnedHint = profile.preferredInteraction();
    if (context == learnedHint && profile.samples >= 3) {
      return l10n.reactionLearned(name, _actionWord(l10n, context));
    }
    return options[_random.nextInt(options.length)];
  }

  /// The learned line names the interaction the pet came to prefer, and only
  /// the words the app carries know what that interaction is called in the
  /// language the user reads.
  String _actionWord(AppLocalizations l10n, String action) => switch (action) {
        'feed' => l10n.feed,
        'play' => l10n.play,
        'pet' => l10n.pet,
        'clean' => l10n.clean,
        'drink' => l10n.drink,
        _ => action,
      };

  Future<void> dispose() async {
    await _localChat.dispose();
  }
}
