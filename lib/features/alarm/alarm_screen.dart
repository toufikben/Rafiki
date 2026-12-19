import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/behavior_type.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/habits_provider.dart';
import '../../providers/pet_provider.dart';
import '../../render/dog/dog_brain.dart';
import '../../render/dog/dog_rig.dart';
import '../../render/dog/dog_look.dart';
import '../../render/dog/dog_stage.dart';
import '../../render/dog/pet_look.dart';
import '../../services/audio_service.dart';
import '../../services/notification_service.dart';
import '../../services/haptics.dart';
import '../../services/system_service.dart';

/// The pet wakes you up: it jumps and barks until you pat it five times.
/// Then it says good morning, tells you what is on today, and a joke.
class AlarmScreen extends ConsumerStatefulWidget {
  const AlarmScreen({super.key});

  /// Pats needed to stop the alarm: enough to really wake up.
  static const int patsToStop = 5;

  @override
  ConsumerState<AlarmScreen> createState() => _AlarmScreenState();
}

class _AlarmScreenState extends ConsumerState<AlarmScreen> {
  late final DogBrain _brain = DogBrain(
    seed: 9,
    kind: PetKind.of(ref.read(petProvider)?.species ?? 'dog'),
  );
  final ValueNotifier<Rect> _hit = ValueNotifier<Rect>(Rect.zero);
  Timer? _bark;
  Timer? _clock;
  int _pats = 0;
  String? _morning;

  @override
  void initState() {
    super.initState();
    // The alarm is the one screen that must appear on a phone asleep on the
    // nightstand. The flags are taken here and put back in dispose, so the
    // rest of the app never lights the lock screen.
    unawaited(SystemService.wakeScreen(true));
    _bark = Timer.periodic(const Duration(milliseconds: 2400), (_) {
      _brain.perform(DogAction.jump);
      unawaited(AudioService.playCue(DogCue.bark));
      Sense.heavyImpact();
    });
    _clock = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _bark?.cancel();
    _clock?.cancel();
    _hit.dispose();
    unawaited(SystemService.wakeScreen(false));
    super.dispose();
  }

  void _pat() {
    if (_morning != null || _waking) {
      _brain.react('pet');
      return;
    }
    Sense.selectionClick();
    _brain.react('pet');
    setState(() => _pats++);
    if (_pats >= AlarmScreen.patsToStop) unawaited(_wakeUp());
  }

  /// True from the first pat that reaches the threshold until the greeting is
  /// on screen. Patting faster than `_wakeUp` finishes used to start several
  /// runs at once, each awarding XP and each rebuilding `_morning`.
  bool _waking = false;

  Future<void> _wakeUp() async {
    if (_waking) return;
    _waking = true;
    _bark?.cancel();
    final l10n = AppLocalizations.of(context)!;
    final pet = ref.read(petProvider);
    final planner = ref.read(plannerProvider);
    final ai = ref.read(petProvider.notifier).ai;
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    final open = planner.tasks.where((t) => !t.done).length;
    if (pet != null) {
      ref.read(petProvider.notifier).shareHabit('pet', xp: 5, change: (p) {
        p.happiness = math.min(1.0, p.happiness + 0.05);
      });
    }
    await ai.jokes.load();
    final joke = ai.jokes.nextFromBank(arabic: arabic);
    unawaited(ai.jokes.remember(joke));
    _brain.perform(DogAction.wiggle);
    if (!mounted) {
      _waking = false;
      return;
    }
    setState(() {
      _waking = false;
      _morning = [
        l10n.alarmGoodMorning(pet?.name ?? ''),
        if (open > 0) l10n.alarmTasksToday(open),
        joke,
      ].join('\n\n');
    });
  }

  Future<void> _snooze() async {
    final l10n = AppLocalizations.of(context)!;
    final name = ref.read(petProvider)?.name ?? '';
    await NotificationService.scheduleAlarm(
      at: DateTime.now().add(const Duration(minutes: 9)),
      title: l10n.alarmTitle(name),
      body: l10n.alarmBody,
      snooze: true,
    );
    if (mounted) Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final pet = ref.watch(petProvider);
    final now = TimeOfDay.now().format(context);
    final morning = _morning;
    return Scaffold(
      backgroundColor: const Color(0xFF1E2A4A),
      body: SafeArea(
        // Scrollable, because this screen has no list and no scrollable child
        // of its own: at the largest accessibility font the clock, the line
        // under it and the buttons are taller than a 360x800 phone (measured
        // 39dp of overflow) and there was nowhere to scroll to.
        child: SingleChildScrollView(
          child: Column(
            children: [
              const SizedBox(height: 24),
              Text(now,
                  style: const TextStyle(
                      fontSize: 64, fontWeight: FontWeight.w300)),
              Text(
                morning == null
                    ? l10n.alarmPatToStop(
                        pet?.name ?? '', AlarmScreen.patsToStop - _pats)
                    : l10n.alarmTitle(pet?.name ?? ''),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 18, color: Colors.white70),
              ),
              // A fixed height, not `Expanded`: this column now lives inside a
              // scroll view, which gives its child unbounded height and makes
              // `Expanded` throw. 300dp is the same space the pet had when the
              // screen was a plain column.
              SizedBox(
                height: 300,
                child: DogStage(
                  brain: _brain,
                  look: pet?.look ?? DogLook.classic,
                  world: () => const Offset(0.5, 0.1),
                  velocity: () => Offset.zero,
                  behavior: () => morning == null
                      ? BehaviorType.celebrating
                      : BehaviorType.idle,
                  hitRegion: _hit,
                  scale: 0.6,
                  onTapPet: _pat,
                  onStroke: _pat,
                ),
              ),
              if (morning != null)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Text(
                    morning,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 17, height: 1.4),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.all(24),
                child: morning == null
                    // The paw row and the snooze button used to share one Row; at
                    // the largest font the button's label alone is wider than what
                    // is left after five expanding paws (measured: 84dp overflow).
                    // Wrap puts the button on its own line instead of clipping it.
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              for (var i = 0; i < AlarmScreen.patsToStop; i++)
                                Expanded(
                                  child: Icon(
                                    Icons.pets,
                                    color: i < _pats
                                        ? const Color(0xFFFFC94A)
                                        : Colors.white24,
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton(
                              onPressed: _snooze,
                              child: Text(l10n.alarmSnooze)),
                        ],
                      )
                    : SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: () => Navigator.of(context).maybePop(),
                          child: Text(l10n.alarmStartDay),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
