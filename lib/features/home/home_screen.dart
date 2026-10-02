import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../ai/learning_profile.dart';
import '../../ai/pet_remarks.dart';
import '../../core/constants/pet_species.dart';
import '../../core/models/behavior_type.dart';
import '../../core/models/pet_state.dart';
import '../../core/utils/background_pause.dart';
import '../../core/utils/diag_log.dart';
import '../../core/utils/keyboard_settle.dart';
import '../../engine/behavior_engine.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/pet_provider.dart';
import '../../render/pet_painter.dart';
import '../../render/pet_2d/flat_dog_motion.dart';
import '../../render/pet_2d/flat_dog_stage.dart';
import '../../render/pet_2d/pet_emotion.dart';
import '../../render/pet_2d/pet_speech_bubble.dart';
import '../../render/pet_2d/pet_touch_response.dart';
import '../../services/ad_service.dart';
import '../../services/audio_service.dart';
import '../../services/interaction_sounds.dart';
import '../../services/remark_ticker.dart';
import '../settings/settings_screen.dart';
import 'manual_test_controls.dart';
import 'pet_status_hud.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen>
    with SingleTickerProviderStateMixin, PauseInBackground {
  late AnimationController _animController;
  final BehaviorEngine _engine = BehaviorEngine();
  final DogAudioController _dogAudio = DogAudioController();

  /// The learned preferences are asked for on every tick and change only when
  /// something is actually learned, so they are decoded once per change rather
  /// than ten times a second.
  final LearningProfileReader _profiles = LearningProfileReader();
  bool _manualControlsEnabled = false;
  String _manualMood = 'neutral';
  Timer? _behaviorTimer;
  Offset _cursor = const Offset(200, 400);

  /// The behaviour the picture should show right now, in the tester's words
  /// when manual control is on and the simulation's otherwise. It lives in a
  /// notifier because the engine changes it without rebuilding this widget, and
  /// the HUD has to follow along.
  final ValueNotifier<BehaviorType> _motion =
      ValueNotifier<BehaviorType>(BehaviorType.idle);

  /// The flat 2D pet and the layer that answers the user's hand. Kept per
  /// screen because the motion carries history: springs must not reset when a
  /// widget rebuilds, or the pet visibly "snaps" back to neutral.
  final DogMotion _flatMotion = DogMotion(seed: DateTime.now().millisecond);
  late final PetTouchResponse _flatTouch =
      PetTouchResponse(motion: _flatMotion);

  /// The touch box the dog is allowed to claim, kept in a notifier so a
  /// roaming pet does not rebuild the widget tree.
  final ValueNotifier<Rect> _petHitRegion = ValueNotifier<Rect>(Rect.zero);

  /// What the pet is saying right now, shown above its head rather than in a
  /// banner at the bottom of the screen: the user is already looking there.
  final SpeechBubble _speech = SpeechBubble();

  /// The pet's own speaking schedule: the same one the floating stamp runs, so
  /// the companion keeps its habits wherever it is drawn.
  late final RemarkTicker _remarks = RemarkTicker(
    speech: _speech,
    nextLine: _lineForTheMoment,
  );

  /// Chat input lives as long as this screen, NOT the bottom sheet:
  /// disposing it when the sheet future completes runs while the sheet
  /// route is still mounted (exit animation), which corrupts teardown.
  final TextEditingController _chatController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 60),
    );
    _startClocks();
  }

  /// The work this screen does on a clock, started at launch and again every
  /// time the app comes back into view. Kept in one place so a resume can never
  /// stack a second behaviour timer on the first.
  void _startClocks() {
    _animController.repeat();
    _behaviorTimer?.cancel();
    _behaviorTimer = Timer.periodic(
      const Duration(milliseconds: 100),
      (_) => _behaviorTick(),
    );
    _remarks.start();
  }

  @override
  void pauseWork() {
    _animController.stop();
    _behaviorTimer?.cancel();
    _behaviorTimer = null;
    _remarks.stop();
  }

  @override
  void resumeWork() => _startClocks();

  /// The pet speaks when it feels like it, not when it is asked to. A need that
  /// hurts comes first, a joke comes when nothing does, and most ticks are
  /// silent so the companion never becomes a clock that talks.
  String? _lineForTheMoment(double roll) {
    if (!mounted) return null;
    final pet = ref.read(petProvider);
    final l10n = AppLocalizations.of(context);
    if (pet == null || l10n == null) return null;
    return spontaneousRemark(
      pet: pet,
      l10n: l10n,
      now: DateTime.now(),
      roll: roll,
    );
  }

  void _behaviorTick() {
    final pet = ref.read(petProvider);
    if (pet == null) return;
    _dogAudio.setSpecies(pet.species);
    final decision = _engine.tick(
      pet,
      const Duration(milliseconds: 100),
      _cursor,
      learningProfile: _profiles.forPet(pet),
    );
    if (_manualControlsEnabled) {
      pet.mood = _manualMood;
      pet.currentBehavior = _motion.value.name;
    } else if (_motion.value != _engine.currentBehavior) {
      _motion.value = _engine.currentBehavior;
    }
    _dogAudio.tick(behavior: decision.type, speed: decision.speed);
    // The mood the simulation holds becomes a feeling the pet can be seen and
    // heard to have. The face is sprung toward it, so changing mood reads as
    // the dog coming round rather than a different dog appearing.
    final emotion = emotionFor(mood: pet.mood, stress: pet.stress);
    _flatMotion.feel(emotion);
    _dogAudio.feel(emotion);
    if (decision.speed > 0) {
      ref.read(petProvider.notifier).movePet(
            decision,
            const Duration(milliseconds: 100),
          );
    }
  }

  @override
  void dispose() {
    _behaviorTimer?.cancel();
    _remarks.stop();
    _animController.dispose();
    _motion.dispose();
    _petHitRegion.dispose();
    _speech.dispose();
    _dogAudio.dispose();
    _chatController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pet = ref.watch(petProvider);
    if (pet == null) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      appBar: AppBar(
        title: Text(pet.name),
        actions: [
          IconButton(
            icon: const Icon(Icons.chat_bubble_outline),
            tooltip: l10n.chatLocally,
            onPressed: _openChat,
          ),
          IconButton(
            icon: const Icon(Icons.tune),
            tooltip: l10n.manualTestControls,
            onPressed: _showManualControls,
          ),
          IconButton(
            icon: const Icon(Icons.settings),
            tooltip: l10n.settings,
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SettingsScreen()),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _stat('🍖', pet.hunger),
                  _stat('⚡', pet.energy),
                  _stat('😊', pet.happiness),
                  _stat('💧', pet.cleanliness),
                  _stat('❤️', pet.affection),
                  _stat('🥤', pet.hydration),
                  _stat('🧘', 1.0 - pet.stress),
                ],
              ),
            ),
            Expanded(
              child: _buildPetViewport(pet),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _actionButton(l10n.feed, Icons.restaurant, () {
                    HapticFeedback.mediumImpact();
                    _showReaction('feed');
                    _playInteractionSound('feed');
                    ref.read(petProvider.notifier).feed();
                    AdService.showIfReady();
                  }),
                  _actionButton(l10n.play, Icons.sports_esports, () {
                    HapticFeedback.heavyImpact();
                    _showReaction('play');
                    _playInteractionSound('play');
                    ref.read(petProvider.notifier).play();
                  }),
                  _actionButton(l10n.pet, Icons.favorite, () {
                    HapticFeedback.lightImpact();
                    _showReaction('pet');
                    _playInteractionSound('pet');
                    ref.read(petProvider.notifier).petPet();
                  }),
                  _actionButton(l10n.clean, Icons.cleaning_services, () {
                    HapticFeedback.mediumImpact();
                    _showReaction('clean');
                    _playInteractionSound('clean');
                    ref.read(petProvider.notifier).clean();
                  }),
                  _actionButton(l10n.drink, Icons.water_drop, () {
                    HapticFeedback.lightImpact();
                    _showReaction('drink');
                    _playInteractionSound('drink');
                    ref.read(petProvider.notifier).drink();
                  }),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Plays the species-correct one-shot for an interaction. Dogs are owned
  /// by [_dogAudio] alone (bark/whine with cooldowns); every other species
  /// follows the shared policy mapping so cat sounds never layer over dog
  /// sounds and bunnies only get the generic happy cue.
  void _playInteractionSound(String action) {
    final pet = ref.read(petProvider);
    if (pet == null) return;
    if (pet.species == PetSpecies.dog) {
      _dogAudio.interaction(action);
      // Being washed is answered with the one move every wet dog makes, so the
      // interaction is visible as well as audible.
      if (action == 'clean') _flatMotion.shakeOff();
      return;
    }
    playInteractionSound(pet.species, action);
  }

  Future<void> _showReaction(String context) async {
    final reaction = await ref.read(petProvider.notifier).react(context);
    if (!mounted || reaction == null) return;
    _speech.say(reaction, seconds: 5);
  }

  Widget _buildPetViewport(PetState pet) {
    if (pet.species == PetSpecies.dog) {
      return Stack(
        fit: StackFit.expand,
        children: [
          FlatDogStage(
            motion: _flatMotion,
            touch: _flatTouch,
            animation: _animController,
            behavior: () => _motion.value,
            velocityX: () => pet.velocityX,
            travelPxPerSecond: (viewportWidth) =>
                pet.velocityX / BehaviorEngine.worldWidth * viewportWidth,
            world: () => Offset(
              pet.posX / BehaviorEngine.worldWidth,
              pet.posY / BehaviorEngine.worldHeight,
            ),
            onCursor: (position) => _cursor = position,
            hitRegion: _petHitRegion,
          ),
          Positioned(
            top: 16,
            left: 16,
            right: 16,
            child: ValueListenableBuilder<BehaviorType>(
              valueListenable: _motion,
              builder: (context, motion, _) =>
                  PetStatusHud(pet: pet, behavior: motion),
            ),
          ),
          _speechLayer(),
        ],
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        GestureDetector(
          onPanUpdate: (details) => _cursor = details.localPosition,
          onTapDown: (details) => _cursor = details.localPosition,
          child: AnimatedBuilder(
            animation: _animController,
            builder: (context, _) {
              return CustomPaint(
                painter: PetPainter(
                  pet: pet,
                  behavior: _motion.value,
                  animationTime: _animController.value * 60,
                  scale: 1.0,
                ),
                child: const SizedBox.expand(),
              );
            },
          ),
        ),
        _speechLayer(),
      ],
    );
  }

  /// The bubble floats over the animal, so it follows the hit box the stage
  /// publishes every frame. Species without a flat layout get the position the
  /// simulation holds for them.
  Widget _speechLayer() {
    final pet = ref.read(petProvider);
    return LayoutBuilder(
      builder: (context, constraints) {
        final viewport = Size(constraints.maxWidth, constraints.maxHeight);
        // The stage publishes the pet's box while it is building, and this
        // layer is its sibling: listening to the box itself would mark this
        // subtree dirty in the middle of that build. Ticking with the same
        // clock the stage ticks reads a box that is never more than a frame old.
        return AnimatedBuilder(
          animation: _animController,
          builder: (context, _) {
            final region = _petHitRegion.value;
            return SpeechBubbleLayer(
              speech: _speech,
              target: region == Rect.zero
                  // The legacy renderer centres the animal on its own position
                  // and draws the head roughly this far above it.
                  ? Rect.fromLTWH(
                      (pet?.posX ?? viewport.width / 2) - 55,
                      (pet?.posY ?? viewport.height * 0.6) - 45,
                      110,
                      80,
                    )
                  : region,
              viewport: viewport,
            );
          },
        );
      },
    );
  }

  Future<void> _showManualControls() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => ManualTestControls(
          enabled: _manualControlsEnabled,
          selectedMood: _manualMood,
          selectedBehavior: _motion.value,
          onToggle: (enabled) {
            setState(() => _manualControlsEnabled = enabled);
            setSheetState(() {});
          },
          onMoodSelected: (mood) {
            setState(() => _manualMood = mood);
            setSheetState(() {});
          },
          onBehaviorSelected: (behavior) {
            setState(() => _manualControlsEnabled = true);
            // The stage reads its behaviour from this notifier, so choosing here
            // is what actually changes what gets drawn.
            _motion.value = behavior;
            setSheetState(() {});
          },
          onReset: () {
            setState(() {
              _manualControlsEnabled = false;
              _manualMood = 'neutral';
            });
            _motion.value = _engine.currentBehavior;
            Navigator.pop(sheetContext);
          },
        ),
      ),
    );
  }

  Future<void> _openChat() async {
    DiagLog.event('chat: opened');
    // Chat text is cleared on every open; the controller itself stays
    // alive with this State (see field docs) and is never disposed here.
    _chatController.clear();
    final messages = <Map<String, String>>[];
    var loading = false;
    var canClose = false;
    var closing = false;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final l10n = AppLocalizations.of(context)!;
            Future<void> send() async {
              final text = _chatController.text.trim();
              if (text.isEmpty || loading) return;
              HapticFeedback.lightImpact();
              DiagLog.event('chat: send');
              _chatController.clear();
              // Dismiss the keyboard with every send: the sheet must never
              // be dismissed (drag/back) with a focused field, which trips
              // InheritedElement.debugDeactivated and red-screens the app.
              FocusScope.of(context).unfocus();
              setSheetState(() {
                messages.add({'role': 'user', 'text': text});
                loading = true;
              });
              final reply = await ref.read(petProvider.notifier).chat(text);
              if (!context.mounted) return;
              setSheetState(() {
                if (reply != null && reply.isNotEmpty) {
                  messages.add({'role': 'pet', 'text': reply});
                }
                loading = false;
              });
            }

            // System back and drag-dismiss also tear down this route: veto
            // the pop, settle the keyboard first (same red-screen guard as
            // the model dialog), then close programmatically.
            return PopScope(
              canPop: canClose,
              onPopInvokedWithResult: (didPop, _) async {
                if (didPop || closing) return;
                closing = true;
                DiagLog.event('chat: dismiss requested');
                final settled = await settleKeyboardForPop(context);
                if (!settled || !context.mounted) return;
                setSheetState(() => canClose = true);
                DiagLog.event('chat: closing');
                Navigator.pop(context);
              },
              child: SafeArea(
                child: Padding(
                  padding: EdgeInsets.only(
                    left: 16,
                    right: 16,
                    top: 12,
                    bottom: MediaQuery.viewInsetsOf(context).bottom + 12,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        l10n.localPetChat,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        l10n.chatOfflineNote,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),
                      if (messages.isEmpty && !loading)
                        Text(
                          l10n.chatEmpty,
                          textAlign: TextAlign.center,
                        ),
                      if (messages.isEmpty && !loading)
                        const SizedBox(height: 8),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 280),
                        child: ListView(
                          shrinkWrap: true,
                          children: messages.map((message) {
                            final isUser = message['role'] == 'user';
                            return Align(
                              alignment: isUser
                                  ? Alignment.centerRight
                                  : Alignment.centerLeft,
                              child: Container(
                                margin: const EdgeInsets.symmetric(vertical: 3),
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: isUser
                                      ? Colors.orange.shade100
                                      : Colors.brown.shade100,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(message['text'] ?? ''),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _chatController,
                              enabled: !loading,
                              onSubmitted: (_) => send(),
                              decoration: InputDecoration(
                                hintText: l10n.chatHint,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip:
                                loading ? l10n.stopResponse : l10n.sendMessage,
                            onPressed: loading
                                ? () async {
                                    await ref
                                        .read(petProvider.notifier)
                                        .cancelChat();
                                    if (context.mounted) {
                                      setSheetState(() => loading = false);
                                    }
                                  }
                                : send,
                            icon: loading
                                ? const Icon(Icons.stop_circle_outlined)
                                : const Icon(Icons.send),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
    DiagLog.event('chat: closed');
  }

  Widget _stat(String emoji, double value) {
    final percent = (value.clamp(0.0, 1.0) * 100).round();
    final label =
        '$emoji ${AppLocalizations.of(context)!.statPercent(percent)}';
    return Semantics(
      label: label,
      value: '$percent%',
      child: Column(
        children: [
          Text(emoji, style: const TextStyle(fontSize: 20)),
          const SizedBox(height: 4),
          SizedBox(
            width: 40,
            child: LinearProgressIndicator(
              value: value,
              backgroundColor: Colors.white12,
              color: value > 0.5
                  ? Colors.green
                  : value > 0.2
                      ? Colors.orange
                      : Colors.red,
            ),
          ),
        ],
      ),
    );
  }

  Widget _actionButton(String label, IconData icon, VoidCallback onTap) {
    return Column(
      children: [
        IconButton(
          onPressed: onTap,
          icon: Icon(icon),
          tooltip: label,
          style: IconButton.styleFrom(
            backgroundColor: const Color(0xFFFFB870).withValues(alpha: 0.2),
            padding: const EdgeInsets.all(12),
          ),
        ),
        Text(label, style: const TextStyle(fontSize: 12)),
      ],
    );
  }
}
