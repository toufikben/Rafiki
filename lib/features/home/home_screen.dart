import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_overlay_window/flutter_overlay_window.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../ai/chat_language.dart';
import '../../ai/learning_profile.dart';
import '../../ai/noticing.dart';
import '../../ai/pet_remarks.dart';
import '../../core/constants/pet_species.dart';
import '../../core/models/behavior_type.dart';
import '../../core/models/pet_state.dart';
import '../../core/utils/background_pause.dart';
import '../../data/database.dart';
import '../../engine/behavior_engine.dart';
import '../../engine/evolution_system.dart';
import '../../engine/needs_system.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/pet_provider.dart';
import '../../providers/pet_settle_provider.dart';
import '../../render/dog/dog_brain.dart';
import '../../render/dog/dog_stage.dart';
import '../../render/pet_2d/pet_emotion.dart';
import '../../render/pet_2d/pet_speech_bubble.dart';
import '../../render/pet_2d/flat_pet_layout.dart';
import '../../render/pet_2d/ground_trail.dart';
import '../../render/pet_2d/room_light.dart';
import '../../render/pet_2d/window_rain.dart';
import '../../render/dog/dog_rig.dart';
import '../../render/dog/dog_look.dart';
import '../../services/ad_service.dart';
import '../../services/audio_service.dart';
import '../../providers/habits_provider.dart';
import '../../services/home_widget_service.dart';
import '../../services/purchase_service.dart';
import '../../wellbeing/habits_store.dart';
import '../../wellbeing/steps_service.dart';

import '../../services/notification_service.dart';
import '../../services/remark_ticker.dart';
import '../../services/sensory_service.dart';
import '../chat/chat_screen.dart';
import '../settings/settings_screen.dart';
import '../wellbeing/wellbeing_screen.dart';
import 'care_reminders.dart';
import 'fetch_game.dart';
import 'toys.dart';
import 'manual_test_controls.dart';
import 'pet_status_hud.dart';
import '../../services/world_sense.dart';
import '../../core/kids_mode.dart';
import '../kids/emotion_words.dart';
import '../kids/parent_pin.dart';
import '../kids/play_clock.dart';
import '../kids/play_clock_widgets.dart';
import '../../services/voice_service.dart';
import '../../services/call_sense.dart';
import '../../engine/trick_book.dart';
import '../../engine/voice_commands.dart';
import '../wardrobe/wardrobe_screen.dart';
import '../../render/dog/pet_look.dart';
import '../../services/haptics.dart';

/// The handful of pet facts the home screen's own chrome draws.
///
/// A record compares by value, so Riverpod only rebuilds the screen when one
/// of these actually changes, instead of on every one-second simulation tick.
typedef _HomeView = ({
  String name,
  int stage,
  double growth,
  DogLook look,
  bool asleep,
});

/// How far along the whole lifespan [pet] is, 0 (newborn) .. 1 (adult).
///
/// Not the same number the progress bar shows: that one is progress *within*
/// the current stage and resets at every evolution. This one never goes
/// backwards, which is what a body needs - a pet that evolves must not shrink
/// back to a puppy while the bar fills again.
double _overallGrowthOf(PetState? pet) {
  if (pet == null) return 1.0;
  final last = EvolutionSystem.stages.length - 1;
  if (last <= 0) return 1.0;
  final stage = pet.evolutionStage.clamp(0, last);
  final current = EvolutionSystem.stages[stage];
  final within = stage >= last
      ? 1.0
      : ((pet.experiencePoints - current.requiredXP) /
              (EvolutionSystem.stages[stage + 1].requiredXP -
                  current.requiredXP))
          .clamp(0.0, 1.0);
  return ((stage + within) / last).clamp(0.0, 1.0);
}

/// How far through its whole life [pet] is, 0 (just born) .. 1 (at the end).
///
/// Not the same thing as [_overallGrowthOf], and the difference is the point.
/// Growth stops at adulthood: a four-year-old dog is the same size as a
/// two-year-old one. Life does not stop. This number keeps rising after the
/// body has finished, which is what lets the coat grey and the muzzle fade.
///
/// A fixed horizon is used rather than a species lifespan because nothing in
/// the app models death; the animal is a companion, not a simulation. Ten years
/// is long enough that a real pet's first year already shows the first grey.
double _lifeFractionOf(PetState? pet) {
  if (pet == null) return 0.0;
  const lifespanDays = 3650;
  final days = EvolutionSystem.ageDays(pet);
  return (days / lifespanDays).clamp(0.0, 1.0);
}

final _homeViewProvider = Provider<_HomeView?>((ref) {
  return ref.watch(petProvider.select((pet) {
    if (pet == null) return null;
    final stage =
        pet.evolutionStage.clamp(0, EvolutionSystem.stages.length - 1);
    final current = EvolutionSystem.stages[stage];
    final isMax = stage >= EvolutionSystem.stages.length - 1;
    final next = isMax
        ? current.requiredXP
        : EvolutionSystem.stages[stage + 1].requiredXP;
    final growth = isMax || next <= current.requiredXP
        ? 1.0
        : ((pet.experiencePoints - current.requiredXP) /
                (next - current.requiredXP))
            .clamp(0.0, 1.0);
    return (
      name: pet.name,
      stage: stage,
      growth: growth,
      look: pet.look,
      asleep: pet.asleep,
    );
  }));
});

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

/// One care action shown in the bottom bar.
class _CareAction {
  const _CareAction(this.id, this.icon, this.color);
  final String id;
  final IconData icon;
  final Color color;
}

const _actions = <_CareAction>[
  _CareAction('feed', Icons.restaurant_rounded, Color(0xFFFFB25B)),
  _CareAction('drink', Icons.water_drop_rounded, Color(0xFF6EC6FF)),
  _CareAction('play', Icons.sports_baseball_rounded, Color(0xFF9BE15D)),
  _CareAction('pet', Icons.favorite_rounded, Color(0xFFFF7EB3)),
  _CareAction('clean', Icons.bubble_chart_rounded, Color(0xFFB39DFF)),
  _CareAction('sleep', Icons.bedtime_rounded, Color(0xFF8C9EFF)),
];

class _HomeScreenState extends ConsumerState<HomeScreen>
    with SingleTickerProviderStateMixin, PauseInBackground {
  final BehaviorEngine _engine = BehaviorEngine();

  /// Dog, cat or bunny: one procedural engine with each species' body and
  /// habits.
  late final DogBrain _brain = DogBrain(
    seed: DateTime.now().millisecond + 1,
    kind: PetKind.of(ref.read(petProvider)?.species ?? 'dog'),
    // The body starts at the age the pet is now, not at newborn: a pet that
    // was already three days old when this build first ran must not be drawn
    // as a puppy for the rest of its life.
    growth: _overallGrowthOf(ref.read(petProvider)),
  );
  final DogAudioController _dogAudio = DogAudioController();
  final LearningProfileReader _profiles = LearningProfileReader();
  final ValueNotifier<Rect> _petHitRegion = ValueNotifier<Rect>(Rect.zero);
  final ValueNotifier<BehaviorType> _motion =
      ValueNotifier<BehaviorType>(BehaviorType.idle);
  final SpeechBubble _speech = SpeechBubble();
  late final RemarkTicker _remarks = RemarkTicker(
    speech: _speech,
    nextLine: _lineForTheMoment,
    interval: const Duration(seconds: 25),
  );

  /// Floating "+5 XP" labels.
  final List<_Toast> _toasts = <_Toast>[];
  StreamSubscription<PetEvent>? _events;
  StreamSubscription<Uri?>? _widgetClicks;
  StreamSubscription<Object?>? _steps;
  StreamSubscription<SenseEvent>? _sense;
  bool _active = true;

  /// Whether the last simulation tick was a play tick, so the *start* of play
  /// can be told from the middle of it.
  bool _wasPlaying = false;

  /// The last emotion the pet said out loud, so `AT-11` names a feeling once
  /// when it arrives rather than every frame it lasts.
  PetEmotion? _namedEmotion;

  /// What the floor remembers: prints behind the animal and the warm patch it
  /// leaves when it sleeps. Owned by the screen because the floor paints it and
  /// the simulation advances it, and those are two different widgets.
  final GroundTrail _trail = GroundTrail();

  /// Repaint clock for the floor.
  ///
  /// The trail is mutable state on one instance, so a painter cannot notice it
  /// changed by comparing references. This notifier is bumped on the frames
  /// where something is still fading, which is the only time the floor has to
  /// be redrawn — a floor with no prints and no warm patch never repaints.
  final ValueNotifier<int> _trailTick = ValueNotifier<int>(0);

  /// Whether the pet was asleep on the previous tick, so lying down can be told
  /// from lying there.
  bool _wasAsleep = false;
  bool _ramadan = false;

  /// `WD-06`: rain on the window. A setting, not a sensor reading.
  bool _rain = false;

  /// `AT-04`: the hour the room's light is pinned to, or null to follow the
  /// clock. Loaded with the other settings rather than read per frame.
  int? _roomHour;

  /// `WD-07`: the room's toy, chosen by species. A cat gets a string, a dog a
  /// ball, a rabbit a box, because those are three different reasons to play.
  ToyBox? _toys;
  final ValueNotifier<int> _toyTick = ValueNotifier<int>(0);

  /// Whether the animal is already inside its toy's reach, so one approach is
  /// one bat rather than sixty a second.
  bool _toyTouched = false;

  /// Seconds since the screen opened, used only to animate the rain.
  ///
  /// Fed by the frame clock like everything else: the rain must not read
  /// `DateTime.now()`, or two frames a second apart would produce a jump.
  double _clock = 0;
  final FetchGame _fetch = FetchGame();
  final ValueNotifier<int> _ballTick = ValueNotifier<int>(0);
  bool _manualControlsEnabled = false;
  String _manualMood = 'neutral';
  Size _viewport = Size.zero;

  /// Where the finger last touched the floor, in world units.
  Offset _cursorWorld = const Offset(
      BehaviorEngine.worldWidth / 2, BehaviorEngine.worldHeight / 2);

  /// Legacy renderer clock for the cat and the bunny.
  Timer? _legacyTimer;
  late final AnimationController _legacyClock =
      AnimationController(vsync: this, duration: const Duration(seconds: 60));

  @override
  void initState() {
    super.initState();
    _events = ref.read(petProvider.notifier).events.listen(_onPetEvent);
    // A chat action ("play!", "sit!") asks the engine to show a behaviour.
    ref
        .read(petProvider.notifier)
        .behaviorRequest
        .addListener(_onBehaviorRequest);
    _remarks.start();
    _startLegacyIfNeeded();
    unawaited(_handleWidgetLaunch());
    unawaited(_startSteps());
    _startSense();
    _widgetClicks = HomeWidgetService.clicks.listen((uri) {
      if (uri?.host == HomeWidgetService.feedHost) _perform('feed');
    });
    Database.getSettings().then((s) {
      if (!mounted) return;
      setState(() {
        _ramadan = s.ramadanMode;
        _rain = s.windowRain;
        _roomHour = s.roomHour >= 0 ? s.roomHour : null;
        _listenForName = s.listenForName;
        VoiceService.instance.voiceLanguage =
            s.voiceLanguage.isEmpty ? 'auto' : s.voiceLanguage;
      });
      // The sensory settings are not `setState` state: nothing in the build
      // reads them, the brain does. Applied after the frame so the first paint
      // is not held up by a database read that is already async.
      //
      // `AT-03`: the slider is the source of truth now, but a row saved by the
      // previous build has `motionScale` at its default 1.0 and `reduceMotion`
      // at whatever the old switch was set to. Taking the smaller of the two
      // honours both: a person who turned motion fully off before the slider
      // existed must not be given full motion back on upgrade.
      _brain.stillBody = s.reduceMotion;
      _brain.motionScale = s.reduceMotion ? 0.0 : s.motionScale;
      _brain.particles.flashing = !s.dimFlashing;
      // `AT-05`: no sound the child did not ask for. Distinct from the sound
      // switches, which decide whether sound is allowed at all — this decides
      // whether it may arrive unannounced.
      _brain.spontaneousSounds = s.spontaneousSounds;
      // `PLAN_SCREENSHOTS_AR.md` §2.4: work mode. Read on every settings
      // change rather than at startup, so switching it takes effect on the
      // animal that is already on screen instead of on the next launch.
      _brain.initiates = s.animalInitiates;
      if (_listenForName) _startNameLoop();
    }).catchError((_) {});
    unawaited(_dream());
  }

  // --- The dream -----------------------------------------------------------

  /// Whether the morning's dream has already been said in this session.
  ///
  /// A pet that repeats its dream every time the screen rebuilds is a pet with
  /// a stuck record. Said once, then it is simply what happened last night.
  bool _dreamTold = false;

  /// Writes tonight's dream if one is due, and says it if it is still morning.
  Future<void> _dream() async {
    final service = ref.read(dreamServiceProvider);
    final english = Localizations.localeOf(context).languageCode != 'ar';
    try {
      // Writing is separate from saying: the dream is recorded even when the
      // moment to say it has passed, so the person can find it later and so a
      // later launch has something real to recall.
      if (service.shouldDream() != null) {
        final pet = ref.read(petProvider);
        if (pet == null) return;
        final habits = ref.read(habitsProvider);
        await habits.load();
        // The mood of the day being dreamt about, not of right now: at 7 a.m.
        // today's mood is unlogged and would overwrite yesterday's.
        final yesterday = DateTime.now().subtract(const Duration(days: 1));
        final moodEntry = habits.moods
            .where((m) =>
                m.day.year == yesterday.year &&
                m.day.month == yesterday.month &&
                m.day.day == yesterday.day)
            .lastOrNull;
        await service.dreamNow(
          petName: pet.name,
          english: english,
          useModel: !ref.read(kidsModeProvider).enabled,
          userName: ref.read(petProvider.notifier).ai.memory.userName,
          water: habits.waterToday,
          steps: habits.stepsToday,
          mood: moodEntry?.mood,
        );
      }
      if (!mounted || _dreamTold) return;
      final line = service.morningLine(english: english);
      if (line == null) return;
      _dreamTold = true;
      // Deliberately a speech bubble, not a dialog: nothing to dismiss, and it
      // disappears on its own the way a remark does.
      _speech.say(line, seconds: 9);
    } catch (error) {
      // A dream is a delight, never a startup dependency.
      debugPrint('Dream failed: $error');
    }
  }

  // --- Calling the dog by name ----------------------------------------------

  /// The home screen listens for the dog's name while it is open.
  bool _listenForName = false;
  bool _nameLoopRunning = false;

  /// After hearing its name the dog keeps listening for a few seconds, so
  /// "Rafiq… jump!" with a pause in the middle still works.
  DateTime? _calledAt;

  Future<void> _toggleListenForName() async {
    final l10n = AppLocalizations.of(context)!;
    setState(() => _listenForName = !_listenForName);
    try {
      final s = await Database.getSettings();
      s.listenForName = _listenForName;
      await Database.saveSettings(s);
    } catch (_) {}
    if (!mounted) return;
    final name = ref.read(petProvider)?.name ?? '';
    if (_listenForName) {
      _speech.say(l10n.voiceCallHint(name), seconds: 4);
      Future<void>.delayed(const Duration(milliseconds: 4500), () {
        if (mounted && _listenForName) {
          _speech.say(l10n.whistleHint(name), seconds: 4);
        }
      });
      _startNameLoop();
    } else {
      _stopNameLoop();
    }
  }

  /// Another screen (the chat's mic) borrowed the microphone.
  bool _micLent = false;

  void _registerMicSharing() {
    final voice = VoiceService.instance;
    voice.onMicNeeded = () {
      _micLent = true;
      _stopCalls();
    };
    voice.onMicFree = () {
      _micLent = false;
      Future<void>.delayed(const Duration(milliseconds: 300), () {
        if (_nameLoopRunning && mounted && _active && !_windowOpen) {
          _startCalls();
        }
      });
    };
  }

  void _startNameLoop() {
    _registerMicSharing();
    if (_nameLoopRunning) return;
    _nameLoopRunning = true;
    // The sound analysis starts once the screen has settled, so it never
    // competes with the first frames.
    Future<void>.delayed(const Duration(seconds: 2), () {
      if (_nameLoopRunning && mounted && _active && !_windowOpen) _startCalls();
    });
  }

  void _stopNameLoop() {
    _nameLoopRunning = false;
    _stopCalls();
    unawaited(VoiceService.instance.stopListening());
  }

  // --- The ear: sounds first, words on demand ---------------------------------
  //
  // Android gives the microphone to one app at a time: while the app on
  // screen records, the speech recogniser (another app) hears silence. So
  // the ear does not keep the recogniser open. The app's own sound analysis
  // listens all the time (no internet, no beep) and notices a voice, a
  // whistle or a clap; only then does it hand the microphone to the
  // recogniser for one short sentence, and take it back after.

  StreamSubscription<CallKind>? _calls;

  /// True while the recogniser has the microphone.
  bool _windowOpen = false;

  void _startCalls() {
    if (_calls != null || _windowOpen || _micLent) return;
    _calls = CallSense.events().listen(
      _onCall,
      onError: (Object error) {
        // Usually the microphone permission was still being asked: try
        // again shortly while the ear is open.
        debugPrint('Call sense: $error');
        _calls = null;
        Future<void>.delayed(const Duration(seconds: 4), () {
          if (_nameLoopRunning && mounted && _active) _startCalls();
        });
      },
      cancelOnError: true,
    );
  }

  void _stopCalls() {
    _calls?.cancel();
    _calls = null;
  }

  /// A voice makes the dog prick its ears and listen; a whistle brings it
  /// running, happy; a clap makes it look; a double clap gets it excited.
  /// Each then opens a short listening window for a command.
  void _onCall(CallKind kind) {
    if (!mounted || !_active || _windowOpen) return;
    // Another screen is on top (chat, wardrobe): the dog is not listening.
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
    final pet = ref.read(petProvider);
    if (pet == null) return;
    final l10n = AppLocalizations.of(context)!;
    switch (kind) {
      case CallKind.voice:
        // Its own voice from the speaker is not someone talking to it.
        if (VoiceService.instance.speaking.value) return;
        _brain.lookAt(const Offset(0, -170), hold: 4);
        _brain.flash(PetEmotion.surprise, seconds: 0.6);
        unawaited(_openWindow(trusted: false));
        return;
      case CallKind.whistle:
        _onCalled();
        _brain.flash(PetEmotion.joy, seconds: 2);
        _brain.perform(DogAction.wiggle);
        _brain.bark();
        _cursorWorld = const Offset(BehaviorEngine.worldWidth / 2, 0);
        _engine.force(BehaviorType.followingCursor, const Duration(seconds: 3));
        ref.read(petProvider.notifier).shareHabit('pet', xp: 1, change: (p) {
          p.happiness = math.min(1.0, p.happiness + 0.02);
        });
        _speech.say(l10n.whistleCome(pet.name), seconds: 3);
      case CallKind.clap:
        _onCalled();
        _brain.perform(DogAction.headTilt);
        // A sudden noise is the one thing all three species share, and each
        // answers it in its own way: a dog barks and hops back, a cat freezes
        // and stares, a rabbit goes rigid and thumps. The app already knew the
        // dog half - it just did not distinguish "look at that" from "that was
        // sudden".
        if (_brain.profile.barksAtNoise) {
          _brain.perform(DogAction.alarmBark);
        } else {
          _brain.perform(DogAction.startle);
        }
        _speech.say(l10n.clapLook(pet.name), seconds: 2.5);
      case CallKind.doubleClap:
        _onCalled();
        _brain.flash(PetEmotion.joy, seconds: 2);
        _brain.perform(DogAction.jump);
        _brain.bark();
        _brain.particles.hearts(_brain.skeleton.headCenter, count: 5);
        _speech.say(l10n.clapLook(pet.name), seconds: 2.5);
    }
    unawaited(ref.read(diaryProvider).count('voice'));
    // After the bark, listen for what comes next ("…sit!").
    Future<void>.delayed(const Duration(milliseconds: 900), () {
      if (mounted && _active) unawaited(_openWindow(trusted: true));
    });
  }

  /// Hands the microphone to the recogniser for one sentence, shows what it
  /// hears, acts on it, and gives the microphone back to the sound analysis.
  ///
  /// [trusted]: the person clearly addressed the dog (a whistle, a clap, the
  /// mic button), so a bare command counts. A window opened by any voice
  /// accepts a command only with the name or as a short order ("sit!",
  /// "اقفز"), so a television talking does not boss the dog around.
  Future<bool> _openWindow({required bool trusted}) async {
    if (_windowOpen || !mounted) return false;
    final pet = ref.read(petProvider);
    if (pet == null) return false;
    final voice = VoiceService.instance;
    _windowOpen = true;
    if (trusted) _calledAt = DateTime.now();
    final l10nNow = AppLocalizations.of(context)!;
    final arabicNow = Localizations.localeOf(context).languageCode == 'ar';

    // Best: the recogniser takes our own audio, including the words said
    // just before the window opened ("Rafiq…"). The sound analysis keeps
    // running throughout.
    if (_calls != null && PetHearing.supported) {
      final locale = await voice.recognizerLocale(arabicNow);
      final also = await voice.extraLanguages(arabicNow);
      var heard = false;
      var acted = false;
      var lastPartial = '';
      final ok = await PetHearing.listen(
        locale: locale,
        alsoLanguages: also,
        onPartial: (words) {
          if (!mounted || words.trim().isEmpty || acted) return;
          heard = true;
          lastPartial = words.trim();
          final understood = VoiceCommands.understand(words, pet.name);
          if (understood.calledByName && !_recentlyCalled) _onCalled();
          _speech.say(l10nNow.voiceHeard(words.trim()), seconds: 3);
          // Act the moment a command is clear. Google often holds the final
          // result until the window times out, which made the dog react
          // seconds late, as if it had not obeyed.
          final short = words.trim().split(RegExp(r'\s+')).length <= 3;
          if (understood.command != null &&
              (understood.calledByName ||
                  trusted ||
                  _recentlyCalled ||
                  short)) {
            acted = true;
            unawaited(
                _onHeard(words.trim(), direct: trusted, shortOrder: true));
            unawaited(PetHearing.stop());
          }
        },
        onFinal: (words) {
          // Some recognisers end with an empty final after good partials:
          // then the last partial is the sentence.
          final sentence = words.isNotEmpty ? words : lastPartial;
          if (sentence.isEmpty || acted) return;
          heard = true;
          acted = true;
          unawaited(_onHeard(sentence, direct: trusted, shortOrder: true));
        },
        onError: (code) {
          if (!mounted || !trusted) return;
          if (code == PetHearing.errorNetwork ||
              code == PetHearing.errorServer ||
              code == PetHearing.errorLanguageUnavailable) {
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text(l10nNow.voiceNeedsNetwork),
              duration: const Duration(seconds: 7),
            ));
          }
        },
        onEnd: () {
          _windowOpen = false;
          if (!acted && lastPartial.isNotEmpty && mounted) {
            acted = true;
            unawaited(_onHeard(lastPartial, direct: trusted, shortOrder: true));
            return;
          }
          if (!mounted || heard || !trusted) return;
          _brain.perform(DogAction.headTilt);
          _speech.say(l10nNow.voiceHeardNothing(pet.name), seconds: 4);
        },
      );
      if (ok) {
        debugPrint('Hear: window in $locale +$also (own audio)');
        return true;
      }
    }

    // Fallback: hand the microphone over. Words said before this moment are
    // lost, so after a voice the dog asks "Yes?" and waits for the command.
    _stopCalls();
    if (!trusted) _speech.say(l10nNow.voiceYes(pet.name), seconds: 2.5);
    // Let the recorder release the microphone first.
    await Future<void>.delayed(const Duration(milliseconds: 150));
    if (!mounted) return false;
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    final l10n = AppLocalizations.of(context)!;
    var heardWords = false;
    void finish() {
      if (!_windowOpen) return;
      _windowOpen = false;
      Future<void>.delayed(const Duration(milliseconds: 300), () {
        if (_nameLoopRunning && mounted && _active) _startCalls();
      });
    }

    final ok = await voice.listen(
      arabic: arabic,
      command: true,
      onPartial: (words) {
        if (!mounted || words.trim().isEmpty) return;
        heardWords = true;
        if (VoiceCommands.mentions(words, pet.name) && !_recentlyCalled) {
          _onCalled();
        }
        _speech.say(l10n.voiceHeard(words.trim()), seconds: 3);
      },
      onFinal: (words) {
        if (words.isNotEmpty) {
          heardWords = true;
          unawaited(_onHeard(words, direct: trusted, shortOrder: true));
        }
      },
    );
    if (!ok) {
      finish();
      return false;
    }
    void watch() {
      if (voice.listening.value) return;
      voice.listening.removeListener(watch);
      finish();
    }

    if (voice.listening.value) {
      voice.listening.addListener(watch);
    } else {
      finish();
    }
    if (trusted) _explainSilence(() => heardWords);
    return true;
  }

  bool get _recentlyCalled =>
      _calledAt != null &&
      DateTime.now().difference(_calledAt!) < const Duration(seconds: 7);

  /// Its name: the dog stops, turns to face the person and pricks its ears.
  void _onCalled() {
    final pet = ref.read(petProvider);
    if (pet == null) return;
    _calledAt = DateTime.now();
    if (pet.asleep) ref.read(petProvider.notifier).wake();
    pet.velocityX = 0;
    pet.velocityY = 0;
    _engine.force(BehaviorType.idle, const Duration(seconds: 5));
    _brain.lookAt(const Offset(0, -170), hold: 6);
    _brain.flash(PetEmotion.surprise, seconds: 0.8);
    Sense.selectionClick();
  }

  /// Words for the language [heard] was said in.
  ///
  /// The recogniser already knows which language it was listening in, and the
  /// text itself says so too, so the reply is built before anything is said
  /// rather than after. Falls back to the displayed language, which is what
  /// `l10n` used to be unconditionally.
  Future<AppLocalizations> _spokenLocalizations(String heard) async {
    final spoken = ChatLanguageDetector.detect(heard);
    if (spoken == ChatLanguage.unknown) return AppLocalizations.of(context)!;
    return ref
        .read(petProvider.notifier)
        .localizationsIn(spoken == ChatLanguage.arabic ? 'ar' : 'en');
  }

  Future<void> _onHeard(String words,
      {bool direct = false, bool shortOrder = false}) async {
    if (!mounted || words.isEmpty) return;
    // The animal answers in the language it was spoken to, not the language the
    // menus are drawn in. Someone with an English phone who says "تعال" used to
    // get "gatto: Coming!" — an English line in answer to an Arabic command.
    final l10n = await _spokenLocalizations(words);
    final pet = ref.read(petProvider);
    if (pet == null) return;
    final heard = VoiceCommands.understand(words, pet.name);
    debugPrint('Voice: "$words" name=${heard.calledByName} '
        'command=${heard.command?.intent.name}${heard.command?.trick != null ? '/${heard.command!.trick!.name}' : ''} '
        'trusted=$direct');
    if (heard.calledByName && _calledAt == null) _onCalled();
    // A short order ("sit!", "اقفز") counts even when the recogniser
    // caught the sentence after the name had already been said.
    final order = shortOrder &&
        heard.command != null &&
        words.trim().split(RegExp(r'\s+')).length <= 3;
    if (!heard.calledByName && !_recentlyCalled && !direct && !order) return;
    if (order && !heard.calledByName && !_recentlyCalled) _onCalled();
    _calledAt = DateTime.now();
    final command = heard.command;
    if (command == null) {
      _brain.perform(DogAction.headTilt);
      _speech.say(
        direct ? l10n.trickUnknown(pet.name, words) : l10n.voiceYes(pet.name),
        seconds: direct ? 3.5 : 2.5,
      );
      return;
    }
    _calledAt = null;
    unawaited(ref.read(diaryProvider).count('voice'));
    switch (command.intent) {
      case VoiceIntent.trick:
        await _onCommand(words);
      case VoiceIntent.praise:
        await _praiseTrick();
      case VoiceIntent.love:
        _brain.react('pet');
        _brain.particles.hearts(_brain.skeleton.headCenter, count: 8);
        ref.read(petProvider.notifier).shareHabit('pet', xp: 2, change: (p) {
          p.affection = math.min(1.0, p.affection + 0.05);
        });
        _speech.say(l10n.voiceLove(pet.name), seconds: 3);
      case VoiceIntent.come:
        _cursorWorld = const Offset(BehaviorEngine.worldWidth / 2, 0);
        _engine.force(BehaviorType.followingCursor, const Duration(seconds: 3));
        _speech.say(l10n.voiceComing(pet.name), seconds: 2.5);
      case VoiceIntent.dance:
        _brain.dance(seconds: 8);
        _speech.say(l10n.senseMusic(pet.name), seconds: 3);
      case VoiceIntent.sleep:
        _brain.settle(DogPosture.lie, seconds: 10);
        _brain.perform(DogAction.yawn);
        _speech.say(l10n.voiceSleepy(pet.name), seconds: 3);
      case VoiceIntent.joke:
        final ai = ref.read(petProvider.notifier).ai;
        // The joke is told in the language the person just spoke. `l10n` here
        // is the one `_spokenLocalizations` chose from the transcript, not the
        // app's display language; reading `context` at this point was also an
        // await-gap violation.
        final arabic = l10n.localeName == 'ar';
        final joke = await ai.tellJoke(
          pet: pet,
          arabic: arabic,
          preferGpu: pet.preferGpuChat,
          level: await _jokeLevel(),
        );
        if (!mounted) return;
        _speech.say(joke, seconds: 6);
        unawaited(VoiceService.instance.speak(joke, arabic: arabic));
      case VoiceIntent.play:
        await _perform('play');
      case VoiceIntent.hello:
        _brain.perform(DogAction.wiggle);
        _speech.say(l10n.voiceHello(pet.name), seconds: 2.5);
      case VoiceIntent.eat:
        await _perform('feed');
      case VoiceIntent.drink:
        await _perform('drink');
      case VoiceIntent.bath:
        await _perform('clean');
      case VoiceIntent.wake:
        if (pet.asleep) ref.read(petProvider.notifier).wake();
        _brain.settle(DogPosture.stand, seconds: 2);
        _brain.perform(DogAction.stretch);
        _speech.say(l10n.voiceAwake(pet.name), seconds: 2.5);
      case VoiceIntent.stop:
        pet.velocityX = 0;
        pet.velocityY = 0;
        _engine.force(BehaviorType.idle, const Duration(seconds: 8));
        _brain.settle(DogPosture.sit, seconds: 8);
        _speech.say(l10n.voiceStay(pet.name), seconds: 2.5);
    }
  }

  /// The joke style the user picked; kids mode always means kids.
  Future<String> _jokeLevel() async {
    if (ref.read(kidsModeProvider).enabled) return 'kids';
    try {
      return (await Database.getSettings()).jokeLevel;
    } catch (_) {
      return 'kids';
    }
  }

  void _startLegacyIfNeeded() {
    // Every species now lives on the procedural rig: the old flat painter's
    // clock is only kept for a pet whose species is unknown.
    final pet = ref.read(petProvider);
    if (pet == null || PetSpecies.all.contains(pet.species)) return;
    _legacyClock.repeat();
    _legacyTimer?.cancel();
    _legacyTimer = Timer.periodic(
      const Duration(milliseconds: 50),
      (_) => _simulate(0.05),
    );
  }

  @override
  void pauseWork() {
    setState(() => _active = false);
    _stopSense();
    if (_nameLoopRunning) _stopNameLoop();
    _remarks.stop();
    _legacyTimer?.cancel();
    _legacyClock.stop();
    unawaited(AudioService.stopAll());
    final pet = ref.read(petProvider);
    if (pet != null) {
      unawaited(_scheduleReminders(pet));
      unawaited(_updateWidget(pet, force: true));
    }
  }

  Future<void> _updateWidget(PetState pet, {bool force = false}) async {
    final l10n = await ref.read(petProvider.notifier).localizations();
    await HomeWidgetService.update(pet, l10n, force: force);
  }

  /// Opened from the widget's Feed button: feed once the screen is up.
  Future<void> _handleWidgetLaunch() async {
    if (await HomeWidgetService.launchedToFeed() && mounted) {
      await _perform('feed');
    }
  }

  /// Real steps become walks with the pet, when the user turned it on.
  Future<void> _startSteps() async {
    final habits = ref.read(habitsProvider);
    await habits.load();
    if (!habits.stepsEnabled || _steps != null) return;
    _steps = StepsService.listen((counter) async {
      final earned = await habits.recordStepCounter(counter);
      if (earned <= 0 || !mounted) return;
      unawaited(ref.read(diaryProvider).count('walk', earned));
      ref.read(petProvider.notifier).shareHabit(
        'walk',
        xp: 5 * earned,
        change: (p) {
          p.happiness = math.min(1.0, p.happiness + 0.05 * earned);
          p.affection = math.min(1.0, p.affection + 0.04 * earned);
        },
      );
      final pet = ref.read(petProvider);
      if (pet != null && mounted) {
        _speech.say(AppLocalizations.of(context)!.stepsWalkEarned(pet.name));
      }
    });
  }

  @override
  void resumeWork() {
    setState(() => _active = true);
    _startSense();
    if (_listenForName) _startNameLoop();
    unawaited(_startSteps());
    _remarks.start();
    _startLegacyIfNeeded();
    // Time passed while the app was closed, and the animal lived through it.
    // A fright last night should be fainter this morning, not frozen at the
    // intensity it had when the phone was put down. Simulated from the
    // interaction clock rather than wall-clock since the process started,
    // because a backgrounded app is not a paused animal.
    final pet = ref.read(petProvider);
    if (pet != null) {
      final hours = DateTime.now().difference(pet.lastInteraction).inHours;
      if (hours > 0) _brain.letTimePass(hours);
    }
    // `BH-36`: a phone opened at one in the morning is a tired person, and the
    // animal in the same room is tired too.
    _brain.lateNightYawn(DateTime.now().hour);
    // You came back. A cat says so with its tail; a dog says it by wagging
    // into the middle of the room. Either way the animal noticed, which is the
    // difference between a pet and a wallpaper.
    _brain.greetOnReturn();
  }

  Future<void> _scheduleReminders(PetState pet) async {
    final l10n = await ref.read(petProvider.notifier).localizations();
    await NotificationService.scheduleCare(
      careRemindersFor(pet, l10n, DateTime.now()),
    );
  }

  // --- Tricks by voice -----------------------------------------------------------

  bool _trickHintShown = false;

  /// Listens for one sentence: a trick ("sit", "اجلس"…), praise ("good
  /// boy", "شاطر") or anything the name loop understands ("I love you",
  /// "come", "dance"…), with or without the name. What the recogniser hears
  /// shows in the bubble, and silence or a missing network is explained.
  Future<void> _trainByVoice() async {
    final voice = VoiceService.instance;
    final l10n = AppLocalizations.of(context)!;
    final pet = ref.read(petProvider);
    if (pet == null) return;
    if (pet.asleep) ref.read(petProvider.notifier).wake();
    if (_nameLoopRunning) {
      // The ear is open: the tap calls the dog and opens a window at once.
      if (_windowOpen) return;
      _onCalled();
      if (!await _openWindow(trusted: true) && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.micUnavailable)),
        );
      }
      return;
    }
    if (voice.listening.value) {
      await voice.stopListening();
      return;
    }
    if (!_trickHintShown) {
      _trickHintShown = true;
      _speech.say(l10n.trickHint(pet.name), seconds: 3);
    }
    _brain.lookAt(const Offset(0, -170), hold: 6);
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    var heardWords = false;
    final ok = await voice.listen(
      arabic: arabic,
      command: true,
      onPartial: (words) {
        if (!mounted || words.trim().isEmpty) return;
        heardWords = true;
        _speech.say(l10n.voiceHeard(words.trim()), seconds: 3);
      },
      onFinal: (words) {
        if (words.isEmpty) return;
        heardWords = true;
        _calledAt = DateTime.now();
        unawaited(_onHeard(words, direct: true));
      },
    );
    if (!ok) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.micUnavailable)),
        );
      }
      return;
    }
    _explainSilence(() => heardWords);
  }

  /// When a listening session ends without a single word, the dog says so,
  /// and a network problem gets a hint about the offline language pack.
  void _explainSilence(bool Function() heardSomething) {
    final voice = VoiceService.instance;
    void report() {
      Future<void>.delayed(const Duration(milliseconds: 500), () {
        if (!mounted || heardSomething()) return;
        final pet = ref.read(petProvider);
        if (pet == null) return;
        final l10n = AppLocalizations.of(context)!;
        final error = voice.lastError.value ?? '';
        if (error.contains('network') ||
            error.contains('server') ||
            error.contains('language')) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(l10n.voiceNeedsNetwork),
            duration: const Duration(seconds: 7),
          ));
        }
        _brain.perform(DogAction.headTilt);
        _speech.say(l10n.voiceHeardNothing(pet.name), seconds: 4);
      });
    }

    if (!voice.listening.value) {
      report();
      return;
    }
    late final VoidCallback check;
    check = () {
      if (voice.listening.value) return;
      voice.listening.removeListener(check);
      report();
    };
    voice.listening.addListener(check);
  }

  Future<void> _onCommand(String heard) async {
    if (!mounted || heard.isEmpty) return;
    final l10n = await _spokenLocalizations(heard);
    final pet = ref.read(petProvider);
    if (pet == null) return;
    final book = ref.read(trickProvider);
    if (TrickBook.isPraise(heard)) {
      await _praiseTrick();
      return;
    }
    final trick = TrickBook.parse(heard);
    if (trick == null) {
      _brain.perform(DogAction.headTilt);
      _speech.say(l10n.trickUnknown(pet.name, heard), seconds: 3.5);
      return;
    }
    final wasMastered = book.mastered(trick);
    final result = await book.attempt(trick);
    if (!mounted) return;
    unawaited(ref.read(diaryProvider).count('trick'));
    _engine.force(BehaviorType.idle, const Duration(seconds: 6));
    if (result == TrickResult.confused) {
      _brain.perform(DogAction.headTilt);
      _brain.flash(PetEmotion.surprise, seconds: 1.5);
      _speech.say(l10n.trickConfused(pet.name), seconds: 3);
      return;
    }
    switch (trick) {
      case Trick.sit:
        _brain.settle(DogPosture.sit, seconds: 6);
      case Trick.lieDown:
        _brain.settle(DogPosture.lie, seconds: 7);
      case Trick.paw:
        _brain.settle(DogPosture.beg, seconds: 3.5);
      case Trick.spin:
        _brain.perform(DogAction.chaseTail);
      case Trick.speak:
        _brain.bark();
      case Trick.jump:
        _brain.perform(DogAction.jump);
      case Trick.rollOver:
        _brain.settle(DogPosture.lie, seconds: 4);
        _brain.perform(DogAction.bellyKick);
    }
    if (!wasMastered && book.mastered(trick)) {
      _brain.particles.sparkles(_brain.skeleton.headCenter, count: 16);
      ref.read(petProvider.notifier).shareHabit('play', xp: 20, change: (p) {
        p.happiness = math.min(1.0, p.happiness + 0.1);
      });
      _speech.say(l10n.trickMastered(pet.name, _trickName(l10n, trick)),
          seconds: 4);
      _showToast('+20 XP');
    } else {
      _speech.say(l10n.trickDone(pet.name), seconds: 3);
    }
  }

  /// A pat, a stroke or "good boy" just after a trick: the lesson sticks.
  Future<void> _praiseTrick() async {
    final trick = await ref.read(trickProvider).praise();
    if (trick == null || !mounted) return;
    final l10n = AppLocalizations.of(context)!;
    final pet = ref.read(petProvider);
    _brain.react('pet');
    ref.read(petProvider.notifier).shareHabit('play', xp: 3, change: (p) {
      p.affection = math.min(1.0, p.affection + 0.03);
    });
    _showToast('+3 XP');
    if (pet != null) _speech.say(l10n.trickPraised(pet.name), seconds: 2.5);
  }

  String _trickName(AppLocalizations l10n, Trick t) => switch (t) {
        Trick.sit => l10n.trickSit,
        Trick.lieDown => l10n.trickLieDown,
        Trick.paw => l10n.trickPaw,
        Trick.spin => l10n.trickSpin,
        Trick.speak => l10n.trickSpeak,
        Trick.jump => l10n.trickJump,
        Trick.rollOver => l10n.trickRollOver,
      };

  void _showTricks() {
    final l10n = AppLocalizations.of(context)!;
    final book = ref.read(trickProvider);
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          children: [
            Text(l10n.trickBookTitle,
                style: Theme.of(ctx).textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(l10n.trickBookHelp,
                style: const TextStyle(color: Colors.white70)),
            const SizedBox(height: 12),
            for (final t in Trick.values)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(_trickName(l10n, t)),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '"${TrickBook.words[t]!.firstWhere(
                        (w) => arabic == RegExp('[؀-ۿ]').hasMatch(w),
                        orElse: () => TrickBook.words[t]!.first,
                      )}"',
                      style: const TextStyle(color: Colors.white60),
                    ),
                    const SizedBox(height: 4),
                    LinearProgressIndicator(
                      value: book.skill(t),
                      minHeight: 6,
                      borderRadius: BorderRadius.circular(4),
                      color: book.mastered(t)
                          ? const Color(0xFF9BE15D)
                          : const Color(0xFFFFB870),
                    ),
                  ],
                ),
                trailing: book.mastered(t)
                    ? const Icon(Icons.emoji_events_rounded,
                        color: Color(0xFFFFC94A))
                    : Text('${(book.skill(t) * 100).round()}%'),
              ),
          ],
        ),
      ),
    );
  }

  // --- The phone's senses --------------------------------------------------------

  /// Shake, tilt, darkness, the charger and music: the dog notices them, only
  /// while this screen is on show.
  void _startSense() {
    final pet = ref.read(petProvider);
    if (pet == null || _sense != null) return;
    _sense = WorldSense.events().listen(_onSense);
  }

  void _stopSense() {
    _sense?.cancel();
    _sense = null;
  }

  void _onSense(SenseEvent e) {
    final pet = ref.read(petProvider);
    final l10n = AppLocalizations.of(context);
    if (!mounted || pet == null || l10n == null) return;
    final name = pet.name;
    final asleep = pet.asleep;
    switch (e.kind) {
      case SenseKind.shake:
        if (asleep) ref.read(petProvider.notifier).wake();
        _brain.makeDizzy();
        _engine.force(BehaviorType.idle, const Duration(seconds: 4));
        Sense.mediumImpact();
        // A shake is the loudest, least explicable thing a phone can do. The
        // animal cants its head all the way: it has no idea what just happened.
        _brain.wonderAboutSomething();
        _speech.say(l10n.senseDizzy(name, pet.gender), seconds: 3.5);
      case SenseKind.tilt:
        if (asleep || _fetch.active) return;
        // `BH-37`: downhill is not only where the animal runs. When the phone
        // is laid flat the screen becomes a floor with a low edge, and an
        // animal on a slope does not sprint to the bottom - it walks there and
        // then stops, because the bottom is where the interesting smells
        // collect. The walk is the engine's; the stopping is a short hold
        // rather than a permanent force, so it does not become a wall.
        _cursorWorld = Offset(
          e.value > 0 ? 0.0 : BehaviorEngine.worldWidth,
          pet.posY,
        );
        _engine.force(BehaviorType.followingCursor, const Duration(seconds: 2));
        // Then it inspects the edge it arrived at, which is what an animal does
        // with any new boundary.
        _brain.arriveSomewhereNew();
      case SenseKind.dark:
        if (asleep) return;
        // `BH-40`: the light going out is not an announcement, it is a cue.
        // An animal in a dark room goes to the warmest lit thing it can find -
        // here, the screen - and settles next to it rather than in the middle
        // of the floor. Yawning is the same behaviour arriving a beat earlier.
        _brain.perform(DogAction.yawn);
        _brain.settle(DogPosture.lie, seconds: 120);
        _speech.say(l10n.senseDark(name), seconds: 4);
      case SenseKind.light:
        if (asleep) return;
        // `BH-41`: light in a dark room wakes an animal up, and the first thing
        // it does is look at where the light came from.
        _brain.flash(PetEmotion.surprise, seconds: 1.2);
        _brain.perform(DogAction.lookAround);
        _speech.say(l10n.senseLight(name), seconds: 3);
      case SenseKind.charging:
        if (asleep) return;
        // `BH-39`: an animal does not merely notice the charger, it arranges
        // itself around the warm thing. Three turns on the spot before lying
        // down is the same behaviour a dog performs on a bed it means to keep,
        // which is why this reuses that action instead of inventing a wiggle.
        _brain.react('feed');
        _brain.perform(DogAction.turnBeforeSleep);
        _brain.settle(DogPosture.lie, seconds: 90);
        _speech.say(l10n.senseCharging(name), seconds: 4);
      case SenseKind.batteryLow:
        if (asleep) return;
        // A low battery is a *known* sound: the animal has heard this phone
        // complain before. It checks, briefly, rather than puzzling at it.
        _brain.glanceAtSomething();
        _brain.perform(DogAction.yawn);
        _speech.say(l10n.senseBatteryLow(name, e.value.round()), seconds: 4.5);
      case SenseKind.music:
        if (asleep) return;
        // `BH-38`: dancing is the whole body. `dance()` drives the bounce; the
        // brain decides whether the species' own display joins in, because only
        // it knows which action that is and whether the animal is in a state to
        // perform it.
        _brain.dance(seconds: 600);
        _brain.showOffToMusic();
        _speech.say(l10n.senseMusic(name), seconds: 3.5);
      case SenseKind.musicStopped:
        _brain.dance(seconds: 0);
      case SenseKind.unplugged:
        break;
    }
  }

  /// The chat asked the pet to do something physical. The engine holds it
  /// for a few seconds, then the pet's own choices resume.
  void _onBehaviorRequest() {
    final requested = ref.read(petProvider.notifier).behaviorRequest.value;
    if (requested == null || !mounted) return;
    final type =
        BehaviorType.values.where((t) => t.name == requested).firstOrNull;
    if (type == null) return;
    _engine.force(type, const Duration(seconds: 5));
    _brain.react(requested);
  }

  @override
  void dispose() {
    ref
        .read(petProvider.notifier)
        .behaviorRequest
        .removeListener(_onBehaviorRequest);
    _stopSense();
    _stopCalls();
    VoiceService.instance
      ..onMicNeeded = null
      ..onMicFree = null;
    _nameLoopRunning = false;
    _events?.cancel();
    _widgetClicks?.cancel();
    _steps?.cancel();
    _legacyTimer?.cancel();
    _legacyClock.dispose();
    _remarks.stop();
    _motion.dispose();
    _ballTick.dispose();
    _petHitRegion.dispose();
    _speech.dispose();
    _dogAudio.dispose();
    _trailTick.dispose();
    _toyTick.dispose();
    super.dispose();
  }

  // --- Simulation ----------------------------------------------------------------

  /// One step of behaviour and movement, on the stage's frame clock.
  /// The last moment a tap was allowed through, for the `touchDelayMs` filter.
  DateTime _lastAllowedTap = DateTime.fromMillisecondsSinceEpoch(0);

  /// Whether a tap should reach the pet right now.
  ///
  /// `touchDelayMs` is a filter, not a latency: a tap inside the window is
  /// dropped, not deferred. The setting exists because an instant reaction to
  /// every accidental brush is noise, and a queue of deferred reactions is
  /// more noise, not less.
  bool _tapAllowed() {
    if (!SensoryService.delaysTaps) return true;
    final now = DateTime.now();
    final elapsed = now.difference(_lastAllowedTap).inMilliseconds;
    if (elapsed < SensoryService.touchDelayMs) return false;
    _lastAllowedTap = now;
    return true;
  }

  /// `AT-11`: puts a word beside the animal's face when that face changes.
  ///
  /// The twelve emotions are already drawn legibly through a nine-channel face.
  /// A word beside them turns the drawing into a label a child can borrow,
  /// which is the therapeutic mechanism rather than decoration — but only if
  /// the word holds still long enough to be read. So:
  ///
  /// - it fires on a *change*, not on a schedule;
  /// - the words come from `EmotionWords`, which has no intensity and no
  ///   exclamation;
  /// - a new emotion replaces the old line, because the bubble is transient
  ///   and the child is looking at the face now, not at the last one.
  ///
  /// Breadth of scope is deliberate: this runs in kids mode only. In the adult
  /// app the animal naming its feelings unprompted would be a strange thing to
  /// read; for a child learning the vocabulary it is the whole feature.
  void _maybeNameEmotion(PetState pet) {
    final emotion = _brain.emotion;
    if (emotion == _namedEmotion) return;
    _namedEmotion = emotion;
    final line = EmotionWords.forEmotion(
      emotion,
      arabic: Localizations.localeOf(context).languageCode == 'ar',
      female: pet.gender == 'f',
    );
    // A null means this emotion has no word yet. Saying nothing is the correct
    // answer: a wrong label on a face teaches the wrong pairing, and looks like
    // confidence while doing it.
    if (line == null) return;
    _speech.say(line, seconds: 3.5);
  }

  void _simulate(double dt) {
    final pet = ref.read(petProvider);
    if (pet == null) return;
    final kidsMode = ref.read(kidsModeProvider).enabled;
    _clock += dt;
    _brain.personality = pet.personality;
    _dogAudio.setSpecies(pet.species);
    final delta = Duration(microseconds: (dt * 1e6).round());
    final decision = _engine.tick(
      pet,
      delta,
      _cursorWorld + const Offset(40, 40),
      learningProfile: _profiles.forPet(pet),
      // `WD-07`: when the animal decides to play, it goes to its toy. The box
      // is created in `_stepFloor`, which runs after this on the first frame,
      // so a null here on frame one is correct rather than a bug.
      toyAt: _toys?.main?.at,
    );
    if (_manualControlsEnabled) {
      // Testing only: shows a mood without writing it into the saved pet.
      _brain.feel(emotionFor(mood: _manualMood, stress: 0));
    } else {
      if (_motion.value != _engine.currentBehavior) {
        _motion.value = _engine.currentBehavior;
      }
      final full = 1 - pet.hunger;
      final emotion = emotionFor(
        mood: pet.mood,
        stress: pet.stress,
        energy: pet.energy,
        fullness: full,
        asleep: pet.asleep,
      );
      _brain.feel(emotion);
      _dogAudio.feel(emotion);
    }
    // Hunger and thirst live in the simulation, but the *look* of them lives in
    // the body. The brain is told the numbers so it can lift the head and send
    // the eyes searching, which is the half of hunger a mouth shape cannot say.
    _brain.noteNeeds(
      fullness: 1 - pet.hunger,
      hydration: pet.hydration,
    );
    _dogAudio.tick(behavior: decision.type, speed: decision.speed);
    // `AU-11`: where the animal stands, so its voice and its body sounds come
    // from where it is instead of the centre of the screen. `posX` is 0..world
    // width; -1 is hard left, 1 hard right.
    _dogAudio.place((pet.posX / BehaviorEngine.worldWidth) * 2 - 1);
    // `AU-05`: the purr's strength, not just its existence.
    _dogAudio.purrLevel(_brain.purrLevel);
    // A dog leans on a person who is within reach. The only "person" the app
    // can see is the finger on the floor, so that is what proximity means
    // here - and it is the honest reading of the gesture, not a stand-in for
    // something else.
    final near = (_cursorWorld - Offset(pet.posX, pet.posY)).distance < 90;
    _brain.notePersonNearby(near);
    // The moment play *begins* is the moment an animal with energy to spare
    // overflows. Detected as a transition, so it fires once when the behaviour
    // changes rather than every frame the engine keeps choosing play.
    if (decision.type == BehaviorType.playing && _wasPlaying == false) {
      _brain.zoomies(energy: pet.energy);
    }
    _wasPlaying = decision.type == BehaviorType.playing;
    // `AT-11`: the pet names its own face.
    //
    // Only in kids mode, and only when the emotion *changes*: a word that
    // rewrote itself every frame would be unreadable, and the whole point is
    // that a child has time to pair the word with the face. `_namedEmotion`
    // holds the last one spoken so the comparison is one enum inequality per
    // frame rather than string work.
    if (kidsMode) _maybeNameEmotion(pet);
    // `AT-13`: the child named a feeling on another screen; the animal answers
    // here, where it actually lives. Consumed once so a settled posture is an
    // event rather than a mode.
    final settle = ref.read(petSettleRequestProvider);
    if (settle != null) {
      _brain.settle(settle.posture, seconds: settle.seconds.toDouble());
      if (settle.emotion != null) _brain.flash(settle.emotion!, seconds: 4);
      ref.read(petSettleRequestProvider.notifier).consume();
    }
    ref.read(petProvider.notifier).movePet(decision, delta);
    _stepFetch(dt, pet);
    _stepFloor(dt, pet);
  }

  /// `WD-02` / `WD-04`: advance what the floor remembers.
  ///
  /// The floor is fed the pet's *feet* in viewport pixels, because that is what
  /// the floor is painted in. Deriving it here — rather than inside the painter
  /// — keeps the two from disagreeing: the pet is drawn from [FlatPetLayout],
  /// so its prints are laid from the same layout and cannot drift off it.
  ///
  /// Prints are only laid while the animal is on the ground and actually
  /// moving; a carried pet does not print, and neither does a sleeping one.
  void _stepFloor(double dt, PetState pet) {
    _trail.step(dt);
    // `WD-07`: the toy rolls, flicks or sits there, depending on what it is.
    _toys ??= ToyBox(kind: pet.species);
    final toys = _toys!;
    // `WD-08`: the room keeps up with the animal. A puppy's ball is smaller
    // than the grown dog's, and a rabbit's box has to keep fitting the rabbit.
    toys.growTo(_overallGrowthOf(pet));
    toys.step(dt);
    final viewport = _viewport;
    if (!viewport.isEmpty) {
      final layout = FlatPetLayout(
        viewport: viewport,
        world: _worldNormalized(pet),
        scale: 0.55 * (0.75 + _overallGrowthOf(pet) * 0.35),
      );
      final asleep = pet.asleep;
      if (asleep && !_wasAsleep) {
        // Lying down is a place, not a motion: one patch where the body is.
        _trail.settleToSleep(
          layout.feet - Offset(0, layout.bodyHeight * 0.12),
          size: layout.bodyWidth * 0.55,
        );
      } else if (!asleep && _wasAsleep) {
        _trail.wokeUp();
      } else if (!asleep) {
        final ground =
            (pet.velocityX / BehaviorEngine.worldWidth * viewport.width).abs() +
                (pet.velocityY / BehaviorEngine.worldHeight * viewport.height)
                    .abs();
        if (ground > 4) {
          _trail.stepPaw(
            layout.feet,
            // A step is roughly a fifth of the body, so the spacing grows with
            // the animal and with how close it is to the camera — which is
            // exactly how the print itself should scale.
            stride: layout.bodyWidth * 0.22,
            facing: _brain.facing,
          );
        }
      }
      _wasAsleep = asleep;
    }
    // `WD-07`: the animal reached its toy. Interest decides whether it actually
    // plays - a toy it has ignored all afternoon is not batted at from across
    // the room just because the animal happened to walk past it.
    //
    // Gated on a cooldown, because the pet stands inside the reach for many
    // frames at a time: without it, one approach would bat the ball sixty times
    // a second and send it through the wall.
    final toy = toys.main;
    if (toy != null && !pet.asleep) {
      final here = Offset(pet.posX, pet.posY);
      final inReach = toys.isWithinReach(here);
      if (!inReach) {
        _toyTouched = false;
      } else if (!_toyTouched && toys.interestOf(here) > 0.35) {
        _toyTouched = true;
        toys.touch(here, force: (pet.energy * 1.4).clamp(0.5, 1.4));
        _brain.react('play');
      }
    }
    // Only wake the painter while something is still visible: a floor with no
    // prints and no warm patch is a static picture and must not cost a frame.
    // Rain is the exception - it is always moving while it is on.
    if (_rain || _trail.prints.isNotEmpty || _trail.sleepSpot != null) {
      _trailTick.value++;
    }
    if (toys.main?.isMoving ?? false) _toyTick.value++;
  }

  /// Fetch overrides where the dog is heading until the ball is back.
  void _stepFetch(double dt, PetState pet) {
    if (!_fetch.active) return;
    final target = _fetch.step(
      dt,
      Offset(pet.posX, pet.posY),
      onPhase: (phase) {
        switch (phase) {
          case FetchPhase.lying:
            _dogAudio.cue(DogCue.bark, 0);
          case FetchPhase.carried:
            _dogAudio.cue(DogCue.yip, 0);
          case FetchPhase.dropped:
            _brain.react('pet');
            ref.read(petProvider.notifier).applyHabit((p) {
              p.happiness = math.min(1.0, p.happiness + 0.05);
              p.experiencePoints += 2;
            });
            _showToast('+2 XP');
          default:
            break;
        }
      },
    );
    if (target != null) {
      _cursorWorld = target;
      _engine.force(
        BehaviorType.followingCursor,
        const Duration(milliseconds: 400),
      );
    }
    _ballTick.value++;
  }

  Offset _worldNormalized(PetState pet) => Offset(
        pet.posX / BehaviorEngine.worldWidth,
        pet.posY / BehaviorEngine.worldHeight,
      );

  Offset _velocityNormalized(PetState pet) => Offset(
        pet.velocityX / BehaviorEngine.worldWidth,
        pet.velocityY / BehaviorEngine.worldHeight,
      );

  /// A viewport point on the floor, as world coordinates (x across, y depth).
  Offset _viewportToWorld(Offset p) {
    if (_viewport.isEmpty) return _cursorWorld;
    final depth = ((0.92 - p.dy / _viewport.height) / 0.34).clamp(0.0, 1.0);
    return Offset(
      (p.dx / _viewport.width * BehaviorEngine.worldWidth)
          .clamp(0.0, BehaviorEngine.worldWidth),
      depth * BehaviorEngine.worldHeight,
    );
  }

  // --- Events ------------------------------------------------------------------

  void _onPetEvent(PetEvent event) {
    if (!mounted) return;
    final evolved = event.evolvedTo;
    if (evolved != null) {
      _brain.react('evolved');
      unawaited(_celebrateEvolution(evolved));
      return;
    }
    final outcome = event.outcome!;
    if (!outcome.accepted) {
      _brain.react('refuse');
    } else {
      unawaited(ref.read(diaryProvider).count(outcome.action));
      _brain.react(outcome.action);
      switch (outcome.action) {
        case 'feed':
          _engine.force(BehaviorType.eating, const Duration(seconds: 4));
        case 'drink':
          _engine.force(BehaviorType.eating, const Duration(seconds: 3));
        case 'play':
          final p = ref.read(petProvider);
          if (p != null && !_fetch.active) {
            // Playing is a real game of fetch for the dog.
            _fetch.throwBall(
              worldWidth: BehaviorEngine.worldWidth,
              worldHeight: BehaviorEngine.worldHeight,
            );
          } else {
            _engine.force(BehaviorType.playing, const Duration(seconds: 5));
          }
        case 'clean':
          _engine.force(BehaviorType.idle, const Duration(seconds: 2));
        case 'walk':
          _engine.force(BehaviorType.walking, const Duration(seconds: 5));
      }
      if (outcome.xp > 0) _showToast('+${outcome.xp} XP');
    }
    unawaited(_say(outcome.action, outcome));
    unawaited(_maybeAskForNotifications());
    unawaited(_refreshOverlay());
    final pet = ref.read(petProvider);
    if (pet != null) unawaited(_updateWidget(pet));
  }

  /// Hands the floating pet its fresh state directly.
  Future<void> _refreshOverlay() async {
    try {
      final json = ref.read(petProvider.notifier).overlaySnapshot();
      if (json != null && await FlutterOverlayWindow.isActive()) {
        await FlutterOverlayWindow.shareData(json);
      }
    } catch (_) {}
  }

  Future<void> _say(String context, InteractionOutcome outcome) async {
    final line =
        await ref.read(petProvider.notifier).react(context, outcome: outcome);
    if (!mounted || line == null) return;
    _speech.say(line, seconds: 4.5);
  }

  void _showToast(String text) {
    final region = _petHitRegion.value;
    setState(() {
      _toasts.add(_Toast(
        text: text,
        at: region == Rect.zero
            ? Offset(_viewport.width / 2, _viewport.height / 2)
            : region.topCenter,
        key: UniqueKey(),
      ));
    });
  }

  Future<void> _celebrateEvolution(int stage) async {
    final pet = ref.read(petProvider);
    if (pet == null || !mounted) return;
    final l10n = AppLocalizations.of(context)!;
    Sense.heavyImpact();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.auto_awesome, color: Colors.amber, size: 48),
        title: Text(
          l10n.evolvedTitle(pet.name, stageName(l10n, stage), pet.gender),
          textAlign: TextAlign.center,
        ),
        content: Text(l10n.lookHowBig, textAlign: TextAlign.center),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('🎉'),
          ),
        ],
      ),
    );
  }

  /// The pet asks for notifications only after the user has cared for it a
  /// few times, and only once.
  bool _askedThisSession = false;
  Future<void> _maybeAskForNotifications() async {
    if (_askedThisSession) return;
    final pet = ref.read(petProvider);
    if (pet == null || pet.totalInteractions < 3) return;
    _askedThisSession = true;
    final settings = await Database.getSettings();
    if (settings.notificationsAsked || !mounted) return;
    settings.notificationsAsked = true;
    await Database.saveSettings(settings);
    if (!mounted) return;
    final l10n = AppLocalizations.of(context)!;
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.notifications_active_outlined),
        title: Text(l10n.notifAskTitle),
        content: Text(l10n.notifAskBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.notNow),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.allow),
          ),
        ],
      ),
    );
    if (yes == true) await NotificationService.requestPermission();
  }

  // --- Remarks -----------------------------------------------------------------

  String _cachedJokeLevel = 'kids';

  /// The pet's own decision to speak about the person, not about itself.
  final Noticing _noticing = Noticing();

  /// Yesterday's logged mood (0..4), or null when it was not logged.
  int? _yesterdayMood(HabitsStore habits) {
    if (!habits.isLoaded) return null;
    final y = DateTime.now().subtract(const Duration(days: 1));
    for (final entry in habits.moods) {
      if (entry.day.year == y.year &&
          entry.day.month == y.month &&
          entry.day.day == y.day) {
        return entry.mood;
      }
    }
    return null;
  }

  String? _lineForTheMoment(double roll) {
    if (!mounted) return null;
    final pet = ref.read(petProvider);
    final l10n = AppLocalizations.of(context);
    if (pet == null || l10n == null || pet.asleep) return null;
    final ai = ref.read(petProvider.notifier).ai;
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    // Before the pet talks about itself, it checks whether it noticed
    // something about the person's day. Needs outrank stories: a hungry pet
    // says it is hungry, and the noticing waits for a later moment.
    final habits = ref.read(habitsProvider);
    final now = DateTime.now();
    final notice = _noticing.next(
      now: now,
      away: now.difference(pet.lastInteraction),
      followUp: ai.memory.followUpCandidate(now),
      water: habits.isLoaded ? habits.waterToday : null,
      steps: habits.isLoaded ? habits.stepsToday : null,
      yesterdayMood: _yesterdayMood(habits),
      needIsUrgent:
          pet.hunger < 0.3 || pet.hydration < 0.3 || pet.energy < 0.25,
    );
    if (notice != null) return noticeText(l10n, notice, pet.name);
    // Ask the model for the next joke in the background, when it may (never
    // in kids mode: the built-in jokes only).
    final kids = ref.read(kidsModeProvider).enabled;
    unawaited(_jokeLevel().then((l) => _cachedJokeLevel = l));
    if (!kids) {
      unawaited(ai.prepareAiJoke(
        pet: pet,
        arabic: arabic,
        preferGpu: pet.preferGpuChat,
        level: _cachedJokeLevel,
      ));
    }
    final line = spontaneousRemark(
      pet: pet,
      l10n: l10n,
      now: now,
      roll: roll,
    );
    // When the pet chose to joke, it tells one it has never told: the
    // model's if one is ready, otherwise the next from the joke bank.
    final isJoke = line != null &&
        (line == l10n.remarkJokeOne(pet.name) ||
            line == l10n.remarkJokeTwo(pet.name) ||
            line == l10n.remarkJokeThree(pet.name) ||
            line == l10n.remarkJokeFour(pet.name));
    if (isJoke) {
      unawaited(ref.read(diaryProvider).count('joke'));
      final aiJoke = kids ? null : ai.takeAiJoke(level: _cachedJokeLevel);
      if (aiJoke != null) return aiJoke;
      if (ai.jokes.isLoaded) {
        final joke = ai.jokes.nextFromBank(
            arabic: arabic, level: kids ? 'kids' : _cachedJokeLevel);
        unawaited(ai.jokes.remember(joke));
        return joke;
      }
    }
    return line;
  }

  // --- Actions -----------------------------------------------------------------

  Future<void> _perform(String id) async {
    final notifier = ref.read(petProvider.notifier);
    final pet = ref.read(petProvider);
    if (pet == null) return;
    Sense.lightImpact();

    switch (id) {
      case 'feed':
        await notifier.feed();
      case 'drink':
        await notifier.drink();
      case 'play':
        await notifier.play();
      case 'pet':
        await notifier.petPet();
      case 'clean':
        await notifier.clean();
      case 'sleep':
        await notifier.sleep();
    }
  }

  /// Golden treat: free once a day with AnimAi+, otherwise for a rewarded
  /// video the user chooses to watch. Never shown unasked.
  Future<void> _goldenTreat() async {
    final l10n = AppLocalizations.of(context)!;
    final habits = ref.read(habitsProvider);
    await habits.load();
    if (!mounted) return;
    if (PurchaseService.isPremium) {
      if (habits.treatUsedToday) return;
      await habits.markTreat();
      _giveTreat();
      return;
    }
    final watch = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon:
            const Icon(Icons.auto_awesome, color: Color(0xFFFFC94A), size: 40),
        title: Text(l10n.rewardTreat),
        content: Text(l10n.rewardTreatDesc),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.notNow),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.allow),
          ),
        ],
      ),
    );
    if (watch == true) AdService.showRewarded(onReward: _giveTreat);
  }

  void _giveTreat() {
    if (!mounted) return;
    giveGoldenTreat(ref);
    _brain.react('feed');
    _brain.particles.sparkles(_brain.skeleton.headCenter, count: 12);
    _engine.force(BehaviorType.eating, const Duration(seconds: 4));
    _showToast('+15 XP');
    setState(() {});
  }

  void _openChat() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const ChatScreen()),
    );
  }

  // --- Build -------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    // Only what this screen actually draws is watched. The simulation
    // publishes a fresh PetState every second, and watching the whole object
    // rebuilt this 1,900-line tree at 1 Hz for nothing: the title, the look
    // and the growth bar change on the order of minutes, not seconds.
    final view = ref.watch(_homeViewProvider);
    if (view == null) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context)!;
    final stage = EvolutionSystem.stages[view.stage];
    final pet = ref.read(petProvider)!;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 12,
        title: _TitleWithLevel(pet: pet, l10n: l10n),
        actions: [
          IconButton(
            icon: const Icon(Icons.wb_sunny_rounded),
            tooltip: l10n.dailyTitle,
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const WellbeingScreen()),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.checkroom_rounded),
            tooltip: l10n.wardrobeTitle(view.name),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const WardrobeScreen()),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.chat_bubble_rounded),
            tooltip: l10n.chatLocally,
            onPressed: _openChat,
          ),
          if (kDebugMode)
            IconButton(
              icon: const Icon(Icons.tune),
              tooltip: l10n.manualTestControls,
              onPressed: _showManualControls,
            ),
          IconButton(
            icon: const Icon(Icons.settings_rounded),
            tooltip: l10n.settings,
            onPressed: () async {
              // In kids mode, settings are for parents.
              final kids = ref.read(kidsModeProvider);
              if (kids.enabled) {
                final pin =
                    await askParentPin(context, title: l10n.pinForParents);
                if (pin == null || !context.mounted) return;
                if (!kids.verify(pin)) {
                  ScaffoldMessenger.of(context)
                      .showSnackBar(SnackBar(content: Text(l10n.pinWrong)));
                  return;
                }
              }
              if (!context.mounted) return;
              await Navigator.push(
                context,
                MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            _StatsRow(pet: pet, l10n: l10n),
            Expanded(child: _buildViewport(pet, stage.scaleFactor)),
            _ActionBar(onAction: _perform, l10n: l10n),
          ],
        ),
      ),
    );
  }

  Widget _buildViewport(PetState pet, double growth) {
    return LayoutBuilder(
      builder: (context, constraints) {
        _viewport = Size(constraints.maxWidth, constraints.maxHeight);
        return DragTarget<String>(
          onAcceptWithDetails: (details) => _perform(details.data),
          builder: (context, candidates, _) => Stack(
            fit: StackFit.expand,
            children: [
              // Floor: a tap calls the pet over.
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (d) {
                  _cursorWorld = _viewportToWorld(d.localPosition);
                  // The same gesture, and the two species answer it
                  // differently - which is the honest version of "a dog
                  // follows your point and a cat looks at your finger". The
                  // app has exactly one pointing gesture, so it should not
                  // pretend to have two.
                  if (_brain.profile.followsTheTap) {
                    _engine.force(
                      BehaviorType.followingCursor,
                      const Duration(seconds: 3),
                    );
                    // A dog that has been sent somewhere new reads it with its
                    // nose before it does anything else.
                    _brain.arriveSomewhereNew();
                  } else {
                    _brain.lookAt(
                      const Offset(0, -150),
                      hold: 2.5,
                    );
                  }
                  if (pet.asleep) ref.read(petProvider.notifier).wake();
                },
                child: _Floor(
                  highlight: candidates.isNotEmpty,
                  trail: _trail,
                  repaint: _trailTick,
                  rain: _rain,
                  clock: () => _clock,
                  pinnedHour: _roomHour,
                  ramadan: _ramadan &&
                      Localizations.localeOf(context).languageCode == 'ar',
                ),
              ),
              DogStage(
                brain: _brain,
                active: _active,
                world: () => _worldNormalized(ref.read(petProvider) ?? pet),
                velocity: () =>
                    _velocityNormalized(ref.read(petProvider) ?? pet),
                behavior: () => _motion.value,
                hitRegion: _petHitRegion,
                look: pet.look,
                semanticLabel: AppLocalizations.of(context)!
                    .petSemantics(pet.name, _motion.value.name),
                // A puppy fills about 40% of the width, an adult ~60%.
                scale: 0.55,
                sizeScale: 0.75 + growth * 0.35,
                age: _lifeFractionOf(pet),
                night: DateTime.now().hour >= 20 || DateTime.now().hour < 6,
                energy: () => ref.read(petProvider)?.energy ?? 1.0,
                onTick: _simulate,
                onCue: _dogAudio.cue,
                onTapPet: () {
                  // The `touchDelayMs` filter: an accidental brush should not
                  // make the animal react. A tap that lands inside the window
                  // of the previous one is swallowed rather than queued —
                  // queueing would make a restless finger produce a burst of
                  // reactions afterwards, which is the opposite of calm.
                  if (!_tapAllowed()) return;
                  Sense.selectionClick();
                  final p = ref.read(petProvider);
                  if (p != null && p.asleep) {
                    ref.read(petProvider.notifier).wake();
                  }
                  unawaited(_praiseTrick());
                },
                onStroke: () {
                  ref.read(petProvider.notifier).stroke();
                  // `AU-10`: the sound of a hand on the animal, per species -
                  // a purr from a cat, a soft huff from a dog, a small squeak
                  // from a rabbit.
                  _dogAudio.stroke();
                  unawaited(_praiseTrick());
                },
                onTouch: () {
                  // Stop under the finger so it can be stroked or lifted.
                  final p = ref.read(petProvider);
                  if (p == null || p.asleep) return;
                  p.velocityX = 0;
                  p.velocityY = 0;
                  _engine.force(BehaviorType.idle, const Duration(seconds: 3));
                },
                onDragX: (x) {
                  final p = ref.read(petProvider);
                  if (p == null) return;
                  p.posX = x * BehaviorEngine.worldWidth;
                  p.velocityX = 0;
                },
              ),
              IgnorePointer(
                child: CustomPaint(
                  painter: FetchBallPainter(
                    game: _fetch,
                    facingLeft: () => _brain.facing < 0,
                    repaint: _ballTick,
                  ),
                  child: const SizedBox.expand(),
                ),
              ),
              // `WD-07`: the room's toy, on the floor under the animal.
              IgnorePointer(
                child: CustomPaint(
                  painter: _ToyPainter(() => _toys, repaint: _toyTick),
                  child: const SizedBox.expand(),
                ),
              ),
              Positioned(
                top: 10,
                left: 12,
                right: 12,
                child: ValueListenableBuilder<BehaviorType>(
                  valueListenable: _motion,
                  builder: (context, motion, _) =>
                      PetStatusHud(pet: pet, behavior: motion),
                ),
              ),
              ValueListenableBuilder<Rect>(
                valueListenable: _petHitRegion,
                builder: (context, region, _) => SpeechBubbleLayer(
                  speech: _speech,
                  target: region == Rect.zero
                      ? Rect.fromCenter(
                          center: Offset(
                              _viewport.width / 2, _viewport.height * 0.6),
                          width: 110,
                          height: 80,
                        )
                      : region,
                  viewport: _viewport,
                ),
              ),
              Positioned(
                left: 68,
                bottom: 12,
                child: FloatingActionButton.small(
                  heroTag: 'ear',
                  tooltip: AppLocalizations.of(context)!.voiceCallToggle,
                  backgroundColor: _listenForName
                      ? const Color(0xFF2FBF71)
                      : const Color(0xFF34365C),
                  onPressed: _toggleListenForName,
                  child: Icon(_listenForName
                      ? Icons.hearing_rounded
                      : Icons.hearing_disabled_rounded),
                ),
              ),
              Positioned(
                left: 12,
                bottom: 12,
                child: ValueListenableBuilder<bool>(
                  valueListenable: VoiceService.instance.listening,
                  builder: (context, listening, _) => GestureDetector(
                    onLongPress: _showTricks,
                    child: FloatingActionButton.small(
                      heroTag: 'train',
                      tooltip: AppLocalizations.of(context)!.trickTrain,
                      backgroundColor: listening
                          ? Colors.redAccent
                          : const Color(0xFF34365C),
                      onPressed: _trainByVoice,
                      child: Icon(listening
                          ? Icons.mic
                          : Icons.record_voice_over_rounded),
                    ),
                  ),
                ),
              ),
              if (!ref.read(kidsModeProvider).enabled)
                Positioned(
                  right: 12,
                  bottom: 12,
                  child: _GoldenTreatButton(
                    premiumAvailable: PurchaseService.isPremium &&
                        !ref.read(habitsProvider).treatUsedToday,
                    onTap: _goldenTreat,
                  ),
                ),
              // Kids mode: the time left, and the warning before the wall.
              // Both read from the same `PlayClock`, computed here so the ring
              // and the banner can never disagree about how much is left.
              if (ref.read(kidsModeProvider).enabled) ...[
                Builder(
                  builder: (context) {
                    final kids = ref.watch(kidsModeProvider);
                    final clock = PlayClock(
                      limitMinutes: kids.limitMinutes,
                      usedMinutes: kids.minutesToday,
                    );
                    if (!clock.hasLimit) return const SizedBox.shrink();
                    return Stack(
                      children: [
                        Positioned(
                          right: 12,
                          top: 12,
                          child: PlayClockRing(clock: clock),
                        ),
                        if (clock.warning != null)
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 96,
                            child: Center(
                              child: PlayWarningBanner(
                                warning: clock.warning!,
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ],
              for (final toast in _toasts)
                _FloatingToast(
                  key: toast.key,
                  toast: toast,
                  onDone: () => setState(() => _toasts.remove(toast)),
                ),
            ],
          ),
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
            _engine.force(behavior, const Duration(seconds: 20));
            _motion.value = behavior;
            setSheetState(() {});
          },
          onReset: () {
            setState(() {
              _manualControlsEnabled = false;
              _manualMood = 'neutral';
            });
            _engine.force(BehaviorType.idle, Duration.zero);
            Navigator.pop(sheetContext);
          },
        ),
      ),
    );
  }
}

String stageName(AppLocalizations l10n, int stage) => switch (stage) {
      0 => l10n.stageBaby,
      1 => l10n.stageChild,
      2 => l10n.stageTeen,
      _ => l10n.stageAdult,
    };

class _TitleWithLevel extends StatelessWidget {
  const _TitleWithLevel({required this.pet, required this.l10n});
  final PetState pet;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final stages = EvolutionSystem.stages;
    final stage = pet.evolutionStage.clamp(0, stages.length - 1);
    final current = stages[stage].requiredXP;
    final isMax = stage == stages.length - 1;
    final next = isMax ? current : stages[stage + 1].requiredXP;
    // The XP is there but the pet is still too young to grow.
    final waitDays = !isMax && pet.experiencePoints >= next
        ? EvolutionSystem.daysUntil(pet, stage + 1)
        : 0;
    final progress = isMax
        ? 1.0
        : ((pet.experiencePoints - current) / (next - current)).clamp(0.0, 1.0);
    final name = stageName(l10n, stage);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          pet.name,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
          overflow: TextOverflow.ellipsis,
        ),
        // Level on its own line so it is never cut off by the actions.
        Text(
          isMax
              ? l10n.levelMax(name)
              : waitDays > 0
                  ? l10n.levelGrowsIn(name, waitDays)
                  : l10n.levelProgress(name, pet.experiencePoints, next),
          style: const TextStyle(fontSize: 10.5, color: Colors.white70),
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.fade,
        ),
        const SizedBox(height: 3),
        SizedBox(
          width: 120,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 4,
              backgroundColor: Colors.white12,
              color: const Color(0xFFFFC94A),
            ),
          ),
        ),
      ],
    );
  }
}

class _StatsRow extends StatelessWidget {
  const _StatsRow({required this.pet, required this.l10n});
  final PetState pet;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final stats = <(String, double, IconData, Color)>[
      (
        l10n.statFood,
        pet.hunger,
        Icons.restaurant_rounded,
        const Color(0xFFFFB25B)
      ),
      (
        l10n.statWater,
        pet.hydration,
        Icons.water_drop_rounded,
        const Color(0xFF6EC6FF)
      ),
      (
        l10n.statEnergy,
        pet.energy,
        Icons.bolt_rounded,
        const Color(0xFFFFE066)
      ),
      (
        l10n.statHappy,
        pet.happiness,
        Icons.mood_rounded,
        const Color(0xFF9BE15D)
      ),
      (
        l10n.statClean,
        pet.cleanliness,
        Icons.bubble_chart_rounded,
        const Color(0xFFB39DFF)
      ),
      (
        l10n.statLove,
        pet.affection,
        Icons.favorite_rounded,
        const Color(0xFFFF7EB3)
      ),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          for (final (label, value, icon, color) in stats)
            _StatRing(
                label: label,
                value: value,
                icon: icon,
                color: color,
                l10n: l10n),
        ],
      ),
    );
  }
}

class _StatRing extends StatelessWidget {
  const _StatRing({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    required this.l10n,
  });
  final String label;
  final double value;
  final IconData icon;
  final Color color;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final percent = (value.clamp(0.0, 1.0) * 100).round();
    final low = value < 0.25;
    final ringColor = low ? const Color(0xFFFF6B6B) : color;
    return Semantics(
      label: l10n.statSemantics(label, percent),
      excludeSemantics: true,
      child: SizedBox(
        width: 52,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 40,
              height: 40,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  CircularProgressIndicator(
                    value: value.clamp(0.0, 1.0),
                    strokeWidth: 4,
                    backgroundColor: Colors.white12,
                    color: ringColor,
                  ),
                  Icon(icon, size: 18, color: ringColor),
                ],
              ),
            ),
            const SizedBox(height: 3),
            Text(
              label,
              style: const TextStyle(fontSize: 10, color: Colors.white70),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionBar extends StatelessWidget {
  const _ActionBar({required this.onAction, required this.l10n});
  final ValueChanged<String> onAction;
  final AppLocalizations l10n;

  String _label(String id) => switch (id) {
        'feed' => l10n.feed,
        'drink' => l10n.drink,
        'play' => l10n.play,
        'pet' => l10n.pet,
        'clean' => l10n.clean,
        _ => l10n.sleep,
      };

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 8, 6, 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        border: const Border(top: BorderSide(color: Colors.white10)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          for (final action in _actions)
            _ActionButton(
              action: action,
              label: _label(action.id),
              onTap: () => onAction(action.id),
            ),
        ],
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.action,
    required this.label,
    required this.onTap,
  });
  final _CareAction action;
  final String label;
  final VoidCallback onTap;

  Widget _bubble({double scale = 1}) => Container(
        width: 46 * scale,
        height: 46 * scale,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: action.color.withValues(alpha: 0.22),
          border: Border.all(color: action.color.withValues(alpha: 0.6)),
        ),
        child: Icon(action.icon, color: action.color, size: 24 * scale),
      );

  @override
  Widget build(BuildContext context) {
    // Food and water can be dragged onto the pet as well as tapped.
    final draggable = action.id == 'feed' || action.id == 'drink';
    final button = Semantics(
      button: true,
      label: label,
      child: InkResponse(
        onTap: onTap,
        radius: 30,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _bubble(),
            const SizedBox(height: 4),
            Text(label, style: const TextStyle(fontSize: 11)),
          ],
        ),
      ),
    );
    if (!draggable) return button;
    return Draggable<String>(
      data: action.id,
      feedback: Material(color: Colors.transparent, child: _bubble(scale: 1.3)),
      childWhenDragging: Opacity(opacity: 0.4, child: button),
      child: button,
    );
  }
}

/// Draws the room's toy. A thin wrapper so the painter can rebuild when the toy
/// moves without the whole screen rebuilding.
///
/// Takes a *getter*, not a value: `_toys` is created on the first simulation
/// frame, which is after the first build, and nothing rebuilds the screen when
/// it happens. A captured null would leave the toy invisible for the whole
/// session - the same reason `FetchBallPainter` takes `facingLeft` as a
/// function.
class _ToyPainter extends CustomPainter {
  _ToyPainter(this.toys, {super.repaint});

  final ToyBox? Function() toys;

  @override
  void paint(Canvas canvas, Size size) {
    final box = toys();
    if (box == null) return;
    ToyPainter.paintOn(canvas, box, size);
  }

  @override
  bool shouldRepaint(_ToyPainter oldDelegate) => true;
}

class _Floor extends StatelessWidget {
  const _Floor({
    required this.highlight,
    this.trail,
    this.repaint,
    this.rain = false,
    this.clock,
    this.ramadan = false,
    this.pinnedHour,
  });
  final bool highlight;
  final GroundTrail? trail;

  /// Ticked by the simulation while anything on the floor is still fading.
  final Listenable? repaint;

  /// `WD-06`: rain on the glass.
  final bool rain;

  /// Seconds elapsed, for the rain. A getter, so the rain keeps moving between
  /// builds.
  final double Function()? clock;

  final bool ramadan;

  /// `AT-04`: the hour the light is pinned to, or null to follow the clock.
  ///
  /// Null is not "midnight": it means the wall clock decides, which is the
  /// behaviour the app has always had. A pinned hour freezes the room so the
  /// child's environment stops changing without them.
  final int? pinnedHour;

  @override
  Widget build(BuildContext context) {
    // The pin is applied here, at the one place the hour is read, rather than
    // in `RoomLight`: the class is pure arithmetic on whatever hour it is
    // given, and teaching it to consult a setting would make the geometry
    // untestable without a database.
    final hour = pinnedHour ?? DateTime.now().hour;
    return CustomPaint(
      painter: _FloorPainter(
        highlight: highlight,
        hour: hour,
        minute: pinnedHour == null ? DateTime.now().minute : 0,
        trail: trail,
        rain: rain,
        clock: clock,
        repaint: repaint,
        ramadan: ramadan,
      ),
    );
  }
}

/// A soft room: wall, floor and a window whose sky follows the time of day.
class _FloorPainter extends CustomPainter {
  _FloorPainter({
    required this.highlight,
    required this.hour,
    this.minute = 0,
    this.trail,
    this.rain = false,
    this.clock,
    super.repaint,
    this.ramadan = false,
  });
  final bool highlight;
  final int hour;

  /// The clock's minutes, so the light creeps instead of jumping on the hour.
  final int minute;

  /// `WD-06`: rain running down the glass. Set by the user, never guessed.
  final bool rain;

  /// Seconds elapsed, for the rain. A getter rather than a value, because the
  /// painter outlives the build: a fixed number would freeze the rain between
  /// setStates while the repaint notifier kept ticking.
  final double Function()? clock;

  /// Where the room's light is coming from. `WD-05`.
  RoomLight get light => RoomLight(hour: hour, minute: minute);

  /// The floor's memory: prints and the patch left by a sleeping body.
  ///
  /// Painted by the floor rather than by the pet, because it is the *floor*
  /// that remembers. Drawing it with the animal would make the marks move with
  /// it, which is the one thing a footprint cannot do.
  final GroundTrail? trail;

  final bool ramadan;

  @override
  void paint(Canvas canvas, Size size) {
    final night = hour >= 20 || hour < 6;
    final dusk = hour >= 17 && hour < 20;
    final horizon = size.height * 0.55;
    final wall = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: night
            ? const [Color(0xFF1B1D3A), Color(0xFF26284A)]
            : const [Color(0xFF2E3157), Color(0xFF3A3D66)],
      ).createShader(Rect.fromLTWH(0, 0, size.width, horizon));
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, horizon), wall);
    // Window.
    final win = Rect.fromLTWH(size.width * 0.62, size.height * 0.12,
        size.width * 0.26, size.height * 0.22);
    final sky = night
        ? const Color(0xFF0F1530)
        : dusk
            ? const Color(0xFFFFA36C)
            : const Color(0xFF8FD3FF);
    canvas.drawRRect(
      RRect.fromRectAndRadius(win, const Radius.circular(10)),
      Paint()..color = sky,
    );
    if (night) {
      canvas.drawCircle(win.topRight + const Offset(-18, 18), 8,
          Paint()..color = const Color(0xFFFFF4C2));
    } else {
      // `WD-05`: the sun is *in* the window and it moves across it. A fixed
      // disc in a fixed window is a sticker; a sun that climbs and sets is the
      // only thing in this room that agrees with the clock on the phone.
      final p = light.sunPhase;
      final sunX = win.left + win.width * (0.12 + 0.76 * p);
      final sunY = win.top + win.height * (0.62 - 0.46 * math.sin(p * math.pi));
      canvas.drawCircle(
        Offset(sunX, sunY),
        10,
        Paint()..color = const Color(0xFFFFE27A),
      );
    }
    final frame = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..color = const Color(0xFF6B5A8E);
    // `WD-06`: rain on the glass, drawn inside the frame so it reads as being
    // behind the window and not on the wall.
    if (rain) WindowRain(seconds: clock?.call() ?? 0).paintOn(canvas, win);
    canvas.drawRRect(
        RRect.fromRectAndRadius(win, const Radius.circular(10)), frame);
    canvas.drawLine(win.topCenter, win.bottomCenter, frame);
    // Floor.
    final floor = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: highlight
            ? const [Color(0xFF5B4A7A), Color(0xFF6B5A8E)]
            : const [Color(0xFF453A63), Color(0xFF574A78)],
      ).createShader(
          Rect.fromLTWH(0, horizon, size.width, size.height - horizon));
    canvas.drawRect(
        Rect.fromLTWH(0, horizon, size.width, size.height - horizon), floor);
    // `WD-05`: the pool of light the window throws onto the floor, before the
    // rug so the rug is lit by it rather than sitting on top of it.
    light.paintOn(canvas, size);
    // Rug.
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(size.width / 2, size.height * 0.84),
        width: size.width * 0.8,
        height: size.height * 0.16,
      ),
      Paint()..color = const Color(0x22FFFFFF),
    );
    if (ramadan) _paintRamadan(canvas, size, win);
    _paintTrail(canvas);
  }

  /// `WD-02` / `WD-04`: what the floor remembers.
  ///
  /// The drawing itself lives in [GroundTrailPainter] so it can be painted in a
  /// test without a widget tree — the marks are pure geometry, and a painter
  /// that only ever runs inside a build is a painter nobody can prove works.
  void _paintTrail(Canvas canvas) {
    final trail = this.trail;
    if (trail == null) return;
    GroundTrailPainter.paintOn(canvas, trail);
  }

  /// Ramadan decorations: a crescent in the window and a string of lanterns.
  void _paintRamadan(Canvas canvas, Size size, Rect win) {
    final gold = Paint()..color = const Color(0xFFFFC94A);
    final c = win.center + Offset(-win.width * 0.18, -win.height * 0.05);
    final r = win.height * 0.22;
    final crescent = Path()
      ..addOval(Rect.fromCircle(center: c, radius: r))
      ..addOval(Rect.fromCircle(
          center: c + Offset(r * 0.45, -r * 0.2), radius: r * 0.85))
      ..fillType = PathFillType.evenOdd;
    canvas.save();
    canvas.clipRect(win);
    canvas.drawPath(crescent, gold);
    canvas.restore();
    final string = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = const Color(0x99FFE7A8);
    final y0 = size.height * 0.06;
    final rope = Path()
      ..moveTo(0, y0)
      ..quadraticBezierTo(size.width / 2, y0 + 30, size.width, y0);
    canvas.drawPath(rope, string);
    final colors = [
      const Color(0xFFE5484D),
      const Color(0xFFFFC94A),
      const Color(0xFF4F8FD9),
      const Color(0xFF9BE15D)
    ];
    for (var i = 1; i <= 5; i++) {
      final t = i / 6;
      final x = size.width * t;
      final y = y0 + 30 * 4 * t * (1 - t) * 0.5 + 6;
      final body = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(x, y + 12), width: 12, height: 18),
        const Radius.circular(5),
      );
      canvas.drawLine(Offset(x, y - 2), Offset(x, y + 3), string);
      canvas.drawRRect(body, Paint()..color = colors[i % colors.length]);
      canvas.drawCircle(
          Offset(x, y + 12), 3, Paint()..color = const Color(0xCCFFF4C2));
    }
  }

  @override
  bool shouldRepaint(_FloorPainter old) =>
      old.highlight != highlight ||
      old.hour != hour ||
      old.minute != minute ||
      old.rain != rain ||
      (rain && old.clock?.call() != clock?.call()) ||
      old.ramadan != ramadan;
}

class _Toast {
  _Toast({required this.text, required this.at, required this.key});
  final String text;
  final Offset at;
  final Key key;
}

class _FloatingToast extends StatefulWidget {
  const _FloatingToast({super.key, required this.toast, required this.onDone});
  final _Toast toast;
  final VoidCallback onDone;

  @override
  State<_FloatingToast> createState() => _FloatingToastState();
}

class _FloatingToastState extends State<_FloatingToast>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1300),
  )
    ..forward()
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed) widget.onDone();
    });

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final t = Curves.easeOut.transform(_c.value);
        return Positioned(
          left: widget.toast.at.dx - 40,
          top: widget.toast.at.dy - 20 - t * 50,
          width: 80,
          child: IgnorePointer(
            child: Opacity(
              opacity: (1 - _c.value).clamp(0.0, 1.0),
              child: Text(
                widget.toast.text,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFFFFD45E),
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                  shadows: [Shadow(blurRadius: 4, color: Colors.black54)],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// A small golden bone: appears only when a treat can actually be given.
class _GoldenTreatButton extends StatelessWidget {
  const _GoldenTreatButton(
      {required this.premiumAvailable, required this.onTap});

  final bool premiumAvailable;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: AdService.rewardReady,
      builder: (context, adReady, _) {
        if (!premiumAvailable && !adReady) return const SizedBox.shrink();
        return Semantics(
          button: true,
          label: AppLocalizations.of(context)!.rewardTreat,
          child: Material(
            color: const Color(0x33FFC94A),
            shape: const CircleBorder(
              side: BorderSide(color: Color(0xAAFFC94A)),
            ),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onTap,
              child: const Padding(
                padding: EdgeInsets.all(10),
                child: Icon(Icons.auto_awesome, color: Color(0xFFFFC94A)),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Exposed so the reward flow can reuse the same feel.
void giveGoldenTreat(WidgetRef ref) {
  ref.read(petProvider.notifier).applyHabit((p) {
    p.happiness = math.min(1.0, p.happiness + 0.2);
    p.hunger = math.min(1.0, p.hunger + 0.1);
    p.experiencePoints += 15;
    NeedsSystem.refreshMood(p);
  });
  AdService.loadRewarded();
}
