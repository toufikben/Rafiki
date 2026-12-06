import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/models/pet_state.dart';
import '../core/models/behavior_decision.dart';
import '../core/utils/app_locale.dart';
import '../engine/behavior_engine.dart';
import '../engine/needs_system.dart';
import '../engine/evolution_system.dart';
import '../ai/ai_service.dart';
import '../ai/model_router.dart';
import '../ai/model_swap.dart';
import '../ai/pet_action.dart';
import '../data/database.dart';
import '../l10n/app_localizations.dart';
import '../services/ad_service.dart';
import '../services/notification_service.dart';
import '../services/pet_snapshot.dart';
import '../services/entitlement_store.dart';
import '../services/purchase_service.dart';
import 'app_language.dart';

/// Distinguishes "still loading the saved pet" from "no pet exists yet" so
/// the UI shows a splash on cold start instead of flashing onboarding.
enum PetLoadStatus { loading, ready, empty }

final petLoadStatusProvider =
    StateProvider<PetLoadStatus>((ref) => PetLoadStatus.loading);

/// Purchase entitlement events. Overridable so tests can inject grants
/// without the platform billing plugin.
final premiumGrantStreamProvider = Provider<Stream<bool>>(
  (ref) => PurchaseService.entitlementChanges,
);

final petProvider = StateNotifierProvider<PetNotifier, PetState?>(
  (ref) => PetNotifier(ref, ref.watch(premiumGrantStreamProvider)),
);

/// Something the screen should show happening: an interaction's outcome or a
/// growth spurt. The pet's state alone cannot say "that just happened".
class PetEvent {
  const PetEvent.interaction(this.outcome) : evolvedTo = null;
  const PetEvent.evolved(int stage)
      : evolvedTo = stage,
        outcome = null;

  final InteractionOutcome? outcome;
  final int? evolvedTo;
}

class PetNotifier extends StateNotifier<PetState?> {
  final AIService _ai = AIService();
  final Ref _ref;
  final Stream<bool> _premiumChanges;
  StreamSubscription<bool>? _premiumSub;
  late final Future<void> _initFuture;
  Timer? _tickTimer;
  DateTime _lastUpdate = DateTime.now();
  DateTime _lastSave = DateTime.now();
  Future<void> _persistedToDisk = Future.value();
  AppLifecycleListener? _lifecycle;
  final StreamController<PetEvent> _events =
      StreamController<PetEvent>.broadcast();

  /// When each action was last performed, for cooldowns and diminishing XP.
  final Map<String, List<DateTime>> _recent = <String, List<DateTime>>{};

  /// The tick saves at most this often; interactions and pausing save at once.
  static const Duration saveEvery = Duration(seconds: 30);

  /// Same action faster than this is ignored: a double tap is one meal.
  static const Duration actionCooldown = Duration(milliseconds: 1200);

  /// A stroke from the finger counts at most this often.
  static const Duration strokeCooldown = Duration(seconds: 3);

  PetNotifier(this._ref, this._premiumChanges) : super(null) {
    _initFuture = _init();
  }

  /// Completes when startup initialization finishes. Exposed so tests can
  /// await deterministic startup.
  Future<void> get initialized => _initFuture;

  /// Completes once the latest entitlement persist has reached storage.
  Future<void> get persistedToDisk => _persistedToDisk;

  /// Interaction outcomes and growth, for animation and speech.
  Stream<PetEvent> get events => _events.stream;

  AIService get ai => _ai;

  /// Wires the router into the chat's session lifecycle.
  ///
  /// `PLAN_SCREENSHOTS_AR.md` phase 2 asked for `worthSwapping` to be bound to
  /// the session lifecycle. It cannot go inside `LocalChatService`: that class
  /// documents, correctly, that swapping a model under a live session discards
  /// the conversation. So the callback is invoked from the one place a session
  /// is already being rebuilt for another reason, and nowhere else.
  void _wireRouting() {
    _ai.localChat.promoteForLongForm = () async {
      try {
        // Read the preference every time: a person who pins a model in
        // settings should not have to restart the app for it to stop.
        final settings = await Database.getSettings();
        final decision = await ModelSwapService().prepareFor(
          TaskKind.longForm,
          allowSwap: settings.swapModels,
        );
        return decision.didSwap;
      } catch (error) {
        debugPrint('model promote failed: $error');
        return false;
      }
    };
  }

  Future<void> _init() async {
    _premiumSub = _premiumChanges.listen(_applyEntitlement);
    try {
      _lifecycle = AppLifecycleListener(
        onPause: _flush,
        onDetach: _flush,
        onHide: _flush,
        onResume: _onResume,
      );
    } catch (_) {
      // No binding (pure Dart tests): saving on pause is simply skipped.
    }
    try {
      if (!Database.isReady) await Database.init();
      _wireRouting();
      final loaded = await Database.getPet();
      // A pet created while loading (onboarding racing initialization) wins
      // over the stale snapshot read from disk.
      if (state == null) {
        if (loaded != null) {
          // Catch up on the time the app was closed, in one bounded step.
          NeedsSystem.update(
            loaded,
            DateTime.now().difference(loaded.lastUpdated),
          );
          EvolutionSystem.checkEvolution(loaded);
          state = loaded;
          _lastUpdate = DateTime.now();
          _startLoop();
          unawaited(_persist(loaded));
        }
      }
    } catch (error) {
      debugPrint('Pet load failed: $error');
    } finally {
      _setStatus(state != null ? PetLoadStatus.ready : PetLoadStatus.empty);
    }
    // The store is the only authority. This used to read `state.isPremium` and
    // grant ad-free from the persisted pet field, which made the field a second
    // source of entitlement: a restored backup carried it across, so the ads
    // stayed off with no transaction behind them. The store's cache
    // (EntitlementStore) is what covers the offline case, and it is loaded by
    // PurchaseService.init itself.
    if (PurchaseService.isPremium) {
      _applyEntitlement(true);
    } else {
      // No purchase, but the 21-day trial may still be running - and the
      // listing sells that trial as ad-free. Without this the pet's ad gate
      // started at false and stayed there until a purchase happened, so a
      // trial user was shown the rewarded-ad offer the copy says they will not
      // see. `main.dart` skipping ad init was masking it on the cold-start
      // path only.
      AdService.setPremium(PurchaseService.hasAccess);
    }
    await _ai.init();
  }

  /// Applies an entitlement change (purchase, restore, or a revoked
  /// subscription found during restore).
  void _applyEntitlement(bool premium) {
    // The stream carries the store's answer, but ads follow `hasAccess`: a
    // revoked subscription on a machine whose trial is still running must not
    // start showing ads before the trial is over.
    AdService.setPremium(premium || PurchaseService.hasAccess);
    final pet = state;
    if (pet == null || pet.isPremium == premium) return;
    pet.isPremium = premium;
    if (premium) {
      pet.premiumSince ??= DateTime.now();
    } else {
      pet.premiumSince = null;
    }
    state = pet.clone();
    _persistedToDisk = _persist(pet);
  }

  void _setStatus(PetLoadStatus status) {
    _ref.read(petLoadStatusProvider.notifier).state = status;
  }

  void _startLoop() {
    _tickTimer?.cancel();
    _tickTimer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => _tick(),
    );
  }

  void _onResume() {
    // The timer kept running, but a long background stretch is caught up in
    // one bounded step rather than through a burst of ticks.
    _tick();
  }

  void _tick() {
    final pet = state;
    if (pet == null) return;
    final now = DateTime.now();
    final elapsed = now.difference(_lastUpdate);
    if (elapsed.inMilliseconds < 900) return;
    _lastUpdate = now;

    NeedsSystem.update(pet, elapsed, now: now);
    _checkEvolution(pet);
    state = pet.clone();
    if (now.difference(_lastSave) >= saveEvery) {
      _lastSave = now;
      unawaited(_persist(pet));
    }
  }

  void _checkEvolution(PetState pet) {
    final before = pet.evolutionStage;
    if (EvolutionSystem.checkEvolution(pet)) {
      _events.add(PetEvent.evolved(pet.evolutionStage));
      unawaited(_onEvolution(pet.name, before, pet.evolutionStage));
    }
  }

  /// Saves now (and refreshes the floating companion's snapshot).
  Future<void> saveNow() => _flush();

  Future<void> _flush() async {
    final pet = state;
    if (pet == null) return;
    _lastSave = DateTime.now();
    await _persist(pet);
  }

  Future<void> _onEvolution(String name, int from, int to) async {
    try {
      final l10n = await localizations();
      await NotificationService.showEvolution(
        title: l10n.grewUp(name),
        body: l10n.lookHowBig,
      );
    } catch (error) {
      debugPrint('Evolution notification failed: $error');
    }
  }

  /// Neither the notification loop nor a reaction has a BuildContext, so the
  /// words are loaded through the same delegate MaterialApp uses, against the
  /// language the app is actually displaying.
  Future<AppLocalizations> localizations() async {
    final locale = resolveAppLocale(_ref.read(appLanguageModeProvider)) ??
        PlatformDispatcher.instance.locale;
    final supported = AppLocalizations.supportedLocales
        .any((l) => l.languageCode == locale.languageCode);
    return AppLocalizations.delegate
        .load(supported ? locale : const Locale('en'));
  }

  /// Words in [languageCode] (`'ar'`, `'en'`), whatever the app is displayed
  /// in.
  ///
  /// The pet answers in the language it was *spoken to*. A person whose phone
  /// is in English and who says "تعال" must not get "Coming!" back: the app's
  /// display language is a setting about menus, and the animal's reply is about
  /// the conversation. Falls back to the display language for anything the
  /// delegate does not have.
  Future<AppLocalizations> localizationsIn(String languageCode) async {
    final wanted = Locale(languageCode);
    final supported = AppLocalizations.supportedLocales
        .any((l) => l.languageCode == languageCode);
    if (!supported) return localizations();
    return AppLocalizations.delegate.load(wanted);
  }

  void movePet(BehaviorDecision decision, Duration delta) {
    if (state == null) return;
    final pet = state!;
    final dt = delta.inMicroseconds / 1e6;
    if (dt <= 0) return;

    const maxX = BehaviorEngine.worldWidth;
    const maxY = BehaviorEngine.worldHeight;

    if (decision.targetX != null && decision.targetY != null) {
      final dx = decision.targetX! - pet.posX;
      final dy = decision.targetY! - pet.posY;
      final dist = math.sqrt(dx * dx + dy * dy);
      if (dist > 3) {
        final angle = math.atan2(dy, dx);
        // Ease into the target instead of stopping dead on it.
        final approachSpeed =
            decision.speed * (dist < 60 ? (dist / 60).clamp(0.25, 1.0) : 1.0);
        final step = math.min(approachSpeed * dt, dist);
        pet.velocityX = math.cos(angle) * approachSpeed;
        pet.velocityY = math.sin(angle) * approachSpeed;
        pet.posX += math.cos(angle) * step;
        pet.posY += math.sin(angle) * step;
      } else {
        pet.velocityX = 0;
        pet.velocityY = 0;
      }
    } else if (decision.speed > 0) {
      if (pet.velocityX == 0 && pet.velocityY == 0) {
        final angle = math.Random().nextDouble() * 2 * math.pi;
        pet.velocityX = math.cos(angle) * decision.speed;
        pet.velocityY = math.sin(angle) * decision.speed;
      }
      pet.posX += pet.velocityX * dt;
      pet.posY += pet.velocityY * dt;
    } else {
      pet.velocityX = 0;
      pet.velocityY = 0;
    }
    if (pet.posX < 0 || pet.posX > maxX) {
      pet.velocityX = -pet.velocityX;
      pet.posX = pet.posX.clamp(0.0, maxX);
    }
    if (pet.posY < 0 || pet.posY > maxY) {
      pet.velocityY = -pet.velocityY;
      pet.posY = pet.posY.clamp(0.0, maxY);
    }
    // Position changes are deliberately not published to watchers: the
    // viewport repaints from its own ticker reading the live instance.
  }

  /// Runs one interaction through cooldown, simulation, diminishing returns
  /// and learning. Returns null when it was swallowed by the cooldown.
  InteractionOutcome? _interact(
    String action,
    InteractionOutcome Function(PetState pet) apply, {
    Duration cooldown = actionCooldown,
  }) {
    final pet = state;
    if (pet == null) return null;
    final now = DateTime.now();
    final history = _recent.putIfAbsent(action, () => <DateTime>[]);
    if (history.isNotEmpty && now.difference(history.last) < cooldown) {
      return null;
    }
    history.removeWhere(
      (t) => now.difference(t) > const Duration(minutes: 10),
    );

    final xpBefore = pet.experiencePoints;
    var outcome = apply(pet);
    if (outcome.accepted && outcome.xp > 0) {
      // Doing the same thing over and over is worth less each time.
      final earned = (outcome.xp / (1 + history.length * 0.6)).round();
      pet.experiencePoints = xpBefore + earned;
      outcome = InteractionOutcome(
        action: outcome.action,
        accepted: true,
        reward: outcome.reward,
        xp: earned,
      );
    }
    history.add(now);
    _ai.recordInteractionSync(
      pet: pet,
      action: action,
      reward: outcome.reward,
    );
    _checkEvolution(pet);
    state = pet.clone();
    _lastSave = now;
    unawaited(_persist(pet));
    _events.add(PetEvent.interaction(outcome));
    return outcome;
  }

  Future<InteractionOutcome?> feed() async =>
      _interact('feed', (p) => NeedsSystem.feed(p));
  Future<InteractionOutcome?> play() async =>
      _interact('play', NeedsSystem.play);
  Future<InteractionOutcome?> petPet() async =>
      _interact('pet', (p) => NeedsSystem.pet(p));
  Future<InteractionOutcome?> clean() async =>
      _interact('clean', NeedsSystem.clean);
  Future<InteractionOutcome?> drink() async =>
      _interact('drink', (p) => NeedsSystem.drink(p));
  Future<InteractionOutcome?> sleep() async =>
      _interact('sleep', NeedsSystem.sleep);

  /// A stroke with the finger on the pet itself.
  Future<InteractionOutcome?> stroke() async => _interact(
        'stroke',
        (p) => NeedsSystem.pet(p, action: 'stroke'),
        cooldown: strokeCooldown,
      );

  /// Wakes the pet without counting an interaction (e.g. a tap on a sleeper).
  void wake() {
    final pet = state;
    if (pet == null || !pet.asleep) return;
    NeedsSystem.wake(pet);
    NeedsSystem.refreshMood(pet);
    state = pet.clone();
  }

  /// A habit the user and the pet share (drinking water together, finishing
  /// a focus session): the pet benefits and the home screen animates it.
  void shareHabit(
    String action, {
    required int xp,
    required void Function(PetState pet) change,
  }) {
    final pet = state;
    if (pet == null) return;
    NeedsSystem.wake(pet);
    change(pet);
    pet.experiencePoints += xp;
    _ai.recordInteractionSync(pet: pet, action: action, reward: 0.7);
    NeedsSystem.refreshMood(pet);
    _checkEvolution(pet);
    state = pet.clone();
    unawaited(_persist(pet));
    _events.add(PetEvent.interaction(InteractionOutcome(
      action: action,
      accepted: true,
      reward: 0.7,
      xp: xp,
    )));
  }

  /// Applies a real-life habit to the pet (the user drank water, walked...).
  /// Kept here so the shared habits always go through the same save path.
  void applyHabit(void Function(PetState pet) change) {
    final pet = state;
    if (pet == null) return;
    change(pet);
    NeedsSystem.refreshMood(pet);
    _checkEvolution(pet);
    state = pet.clone();
    unawaited(_persist(pet));
  }

  Future<void> _persist(PetState pet) async {
    try {
      await Database.savePet(pet);
    } catch (error) {
      debugPrint('Pet save failed: $error');
    }
    // The floating companion reads this file instead of opening Isar.
    await PetSnapshot.write(pet, languageMode: _languageMode());
  }

  String _languageMode() {
    try {
      return _ref.read(appLanguageModeProvider);
    } catch (_) {
      return 'system';
    }
  }

  /// The current pet as the floating companion's JSON, sent with each
  /// refresh so the stamp never waits on a file write.
  String? overlaySnapshot() {
    final pet = state;
    if (pet == null) return null;
    return jsonEncode(PetSnapshot.encode(
      pet,
      languageMode: _languageMode(),
      screen: PetSnapshot.currentScreen(),
    ));
  }

  /// The reaction line for an interaction outcome (or a plain context).
  Future<String?> react(String context, {InteractionOutcome? outcome}) async {
    final pet = state;
    if (pet == null) return null;
    final key = outcome == null
        ? context
        : outcome.accepted
            ? outcome.action
            : 'refuse_${outcome.reason}';
    return _ai.generateReaction(
      pet: pet,
      context: key,
      l10n: await localizations(),
    );
  }

  Future<String?> chat(String text) async {
    final pet = state;
    if (pet == null || text.trim().isEmpty) return null;
    return _ai.chat(
      pet: pet,
      text: text.trim(),
      preferGpu: pet.preferGpuChat,
    );
  }

  /// Persists the GPU-inference preference (CPU default is the stable
  /// path; GPU is an explicit opt-in for drivers that cope with it).
  Future<void> setPreferGpuChat(bool value) async {
    final pet = state;
    if (pet == null) return;
    pet.preferGpuChat = value;
    state = pet.clone();
    await _persist(pet);
  }

  Future<void> rename(String name) async {
    final pet = state;
    final trimmed = name.trim();
    if (pet == null || trimmed.isEmpty) return;
    pet.name = trimmed.length > 20 ? trimmed.substring(0, 20) : trimmed;
    state = pet.clone();
    await _persist(pet);
  }

  /// Asks the home screen's behaviour engine to show [behavior] for a few
  /// seconds, so a spoken "sit!" or "play!" is something the pet *does*.
  ///
  /// The engine lives on the home screen, not here, so this is a request the
  /// screen picks up rather than a direct call. An unknown name is ignored:
  /// the action layer validates before it gets here, and this is the second
  /// gate.
  void forceBehavior(String behavior) {
    if (!PetAction.knownBehaviors.contains(behavior)) return;
    _behaviorRequest.value = behavior;
  }

  /// The last behaviour the chat asked for, consumed by the home screen.
  final ValueNotifier<String?> _behaviorRequest = ValueNotifier<String?>(null);
  ValueListenable<String?> get behaviorRequest => _behaviorRequest;

  Future<void> cancelChat() => _ai.cancelChat();

  bool _creating = false;

  /// Personality traits a new pet can be born with.
  static const List<String> personalities = [
    'playful',
    'shy',
    'lazy',
    'curious',
    'cheeky',
  ];

  /// Changes how the dog looks (wardrobe): coat/marks/ears JSON and outfit.
  void setLook({String? lookJson, String? outfitJson}) {
    final pet = state;
    if (pet == null) return;
    if (lookJson != null) pet.lookJson = lookJson;
    if (outfitJson != null) pet.outfitJson = outfitJson;
    state = pet.clone();
    unawaited(_persist(pet));
  }

  Future<void> createPet(
    String name,
    String species, {
    String gender = 'm',
    int? lookSeed,
    String? personality,
  }) async {
    // A double tap on "Start" must not create two pets.
    if (_creating || state != null) return;
    _creating = true;
    try {
      final now = DateTime.now();
      final trimmed = name.trim();
      final pet = PetState()
        ..name = trimmed.length > 20 ? trimmed.substring(0, 20) : trimmed
        ..species = species
        ..gender = gender
        ..birthDate = now
        ..lastInteraction = now
        ..lastFed = now
        ..lastPlayed = now
        ..lastUpdated = now
        ..posX = BehaviorEngine.worldWidth / 2
        ..posY = BehaviorEngine.worldHeight * 0.6;
      // Every new dog is one of a kind: its own coat, marks, ears and
      // character.
      final rng = math.Random();
      pet
        ..lookSeed = lookSeed ?? 1 + rng.nextInt(1 << 30)
        ..personality =
            personality ?? personalities[rng.nextInt(personalities.length)];

      if (PurchaseService.isPremium) {
        pet.isPremium = true;
        pet.premiumSince = now;
      }
      // Align with the other call sites: ads follow `hasAccess` (premium or
      // 21-day trial), not just the store. The store stream would fix this up
      // moments later, but the frame in between should not show an ad offer to
      // a trial pet.
      AdService.setPremium(PurchaseService.hasAccess);

      await _persist(pet);
      state = pet;
      _lastUpdate = now;
      _setStatus(PetLoadStatus.ready);
      _startLoop();
    } finally {
      _creating = false;
    }
  }

  /// Stops the simulation and removes all persisted pet data so the
  /// deletion requested from settings is not undone by the next tick.
  Future<void> deleteAllData() async {
    _tickTimer?.cancel();
    _tickTimer = null;
    _recent.clear();
    try {
      // The full wipe, not `deleteAll`: this is the settings button, and it
      // promises the language, the PIN and the sensory profile are gone too.
      await Database.deleteEverything();
    } catch (error) {
      debugPrint('Delete all data failed: $error');
    }
    try {
      await NotificationService.cancelAll();
    } catch (_) {}
    await PetSnapshot.delete();
    // A wiping user must not leave a cached grant behind for the next install
    // to inherit. The store's answer is re-asked on the next init anyway, so
    // this only removes a lie, never a right.
    await EntitlementStore.clear();
    state = null;
    // `hasAccess`, not `isPremium`: the next pet starts a fresh trial if this
    // install has one left, and the listing says that trial has no ads.
    AdService.setPremium(PurchaseService.hasAccess);
    _setStatus(PetLoadStatus.empty);
  }

  @override
  void dispose() {
    _tickTimer?.cancel();
    _premiumSub?.cancel();
    _lifecycle?.dispose();
    final pet = state;
    if (pet != null && Database.isReady) unawaited(_persist(pet));
    unawaited(_events.close());
    _ai.dispose();
    super.dispose();
  }
}
