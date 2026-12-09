import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/kids_mode.dart';
import '../../core/models/behavior_type.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/pet_provider.dart';
import '../../render/dog/dog_brain.dart';
import '../../render/dog/dog_rig.dart';
import '../../render/dog/dog_look.dart';
import '../../render/dog/dog_stage.dart';
import '../../render/dog/pet_look.dart';
import '../wellbeing/breathing_screen.dart';
import 'parent_pin.dart';

/// Shown in kids mode once today's play time is used up: the pet is asleep
/// and will play again tomorrow. A parent can add 15 minutes with the PIN.
class KidsRestScreen extends ConsumerStatefulWidget {
  const KidsRestScreen({super.key});

  @override
  ConsumerState<KidsRestScreen> createState() => _KidsRestScreenState();
}

class _KidsRestScreenState extends ConsumerState<KidsRestScreen> {
  late final DogBrain _brain = DogBrain(
    seed: 19,
    kind: PetKind.of(ref.read(petProvider)?.species ?? 'dog'),
  );
  final ValueNotifier<Rect> _hit = ValueNotifier<Rect>(Rect.zero);

  @override
  void dispose() {
    _hit.dispose();
    super.dispose();
  }

  Future<void> _moreTime() async {
    final l10n = AppLocalizations.of(context)!;
    final pin = await askParentPin(context, title: l10n.kidsMoreTime);
    if (pin == null) return;
    final ok = await ref.read(kidsModeProvider).extendToday(pin);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.pinWrong)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final pet = ref.watch(petProvider);
    return Scaffold(
      backgroundColor: const Color(0xFF141A30),
      body: SafeArea(
        // Scrollable and without `Spacer`s: at the largest accessibility font
        // the resting line and the two buttons are taller than a 360x800 phone
        // (measured 192dp of overflow), and a `Spacer` in a scroll view throws
        // because the height is unbounded. The breathing room is now padding,
        // which scrolls with the content instead of competing with it.
        child: SingleChildScrollView(
          child: Column(
            children: [
              const SizedBox(height: 32),
              SizedBox(
                height: 220,
                child: DogStage(
                  brain: _brain,
                  look: pet?.look ?? DogLook.classic,
                  world: () => const Offset(0.5, 0),
                  velocity: () => Offset.zero,
                  behavior: () => BehaviorType.sleeping,
                  hitRegion: _hit,
                  scale: 0.55,
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  l10n.kidsResting(pet?.name ?? ''),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 20, height: 1.4),
                ),
              ),
              const SizedBox(height: 24),
              // `AT-08`: the wall is the worst possible moment to offer nothing.
              //
              // The child has just been told the thing they were enjoying is
              // over. A screen with one parent-gated button leaves them with a
              // feeling and no action, which is the shape of the incident this
              // screen exists to end. Breathing with the sleeping animal is
              // something they can do *now*, alone, without a parent and without
              // a decision — and it uses the screen that already exists rather
              // than a second implementation of the same idea.
              TextButton.icon(
                icon: const Icon(Icons.air_rounded),
                label: Text(l10n.kidsBreatheTogether),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const BreathingScreen(),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              TextButton.icon(
                icon: const Icon(Icons.lock_clock_rounded),
                label: Text(l10n.kidsMoreTime),
                onPressed: _moreTime,
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}
