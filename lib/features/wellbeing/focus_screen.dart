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

/// A focus session: the pet naps beside the user until the timer ends.
/// Leaving the app ends the session early, and the pet notices.
class FocusScreen extends ConsumerStatefulWidget {
  const FocusScreen({super.key, required this.minutes});

  final int minutes;

  @override
  ConsumerState<FocusScreen> createState() => _FocusScreenState();
}

class _FocusScreenState extends ConsumerState<FocusScreen>
    with WidgetsBindingObserver {
  late final DogBrain _brain = DogBrain(
    seed: 21,
    kind: PetKind.of(ref.read(petProvider)?.species ?? 'dog'),
  );
  final ValueNotifier<Rect> _hit = ValueNotifier<Rect>(Rect.zero);
  late final Duration _total = Duration(minutes: widget.minutes);
  Duration _left = Duration.zero;
  Timer? _timer;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _left = _total;
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _hit.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && !_finished) _breakSession();
  }

  void _tick() {
    if (_finished) return;
    setState(() => _left -= const Duration(seconds: 1));
    if (_left <= Duration.zero) _complete();
  }

  Future<void> _complete() async {
    _finished = true;
    _timer?.cancel();
    final l10n = AppLocalizations.of(context)!;
    final name = ref.read(petProvider)?.name ?? '';
    await ref.read(habitsProvider).completeFocus();
    ref.read(petProvider.notifier).shareHabit(
      'play',
      xp: 10 + widget.minutes ~/ 5,
      change: (p) {
        p.happiness = math.min(1.0, p.happiness + 0.15);
        p.affection = math.min(1.0, p.affection + 0.1);
      },
    );
    _brain.react('evolved');
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.emoji_events_rounded,
            color: Colors.amber, size: 48),
        content: Text(l10n.focusDone(name), textAlign: TextAlign.center),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.close),
          ),
        ],
      ),
    );
    if (mounted) Navigator.of(context).pop();
  }

  void _breakSession() {
    _finished = true;
    _timer?.cancel();
    ref.read(petProvider.notifier).applyHabit((p) {
      p.happiness = math.max(0.0, p.happiness - 0.05);
    });
  }

  Future<void> _giveUp() async {
    final l10n = AppLocalizations.of(context)!;
    final name = ref.read(petProvider)?.name ?? '';
    _breakSession();
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(l10n.focusBroken(name))));
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final progress = 1 - _left.inSeconds / _total.inSeconds;
    final mm = _left.inMinutes.remainder(60).toString().padLeft(2, '0');
    final ss = _left.inSeconds.remainder(60).toString().padLeft(2, '0');
    return PopScope(
      canPop: _finished,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _giveUp();
      },
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.focusTitle)),
        body: SafeArea(
          child: Column(
            children: [
              const SizedBox(height: 24),
              SizedBox(
                width: 200,
                height: 200,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox.expand(
                      child: CircularProgressIndicator(
                        value: progress,
                        strokeWidth: 10,
                        backgroundColor: Colors.white12,
                        color: const Color(0xFF9BE15D),
                      ),
                    ),
                    Text('$mm:$ss',
                        style: const TextStyle(
                            fontSize: 44, fontWeight: FontWeight.w300)),
                  ],
                ),
              ),
              Expanded(
                child: IgnorePointer(
                  child: DogStage(
                    brain: _brain,
                    look: ref.read(petProvider)?.look ?? DogLook.classic,
                    world: () => const Offset(0.5, 0.2),
                    velocity: () => Offset.zero,
                    behavior: () => _finished
                        ? BehaviorType.celebrating
                        : BehaviorType.sleeping,
                    hitRegion: _hit,
                    scale: 0.5,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: TextButton(
                  onPressed: _finished ? null : _giveUp,
                  child: Text(l10n.focusStop),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
