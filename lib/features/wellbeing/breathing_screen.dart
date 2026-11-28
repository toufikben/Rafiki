import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/pet_species.dart';
import '../../core/models/behavior_type.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/habits_provider.dart';
import '../../providers/pet_provider.dart';
import '../../render/dog/dog_brain.dart';
import '../../render/dog/dog_rig.dart';
import '../../render/dog/dog_look.dart';
import '../../render/dog/dog_stage.dart';
import '../../render/dog/pet_look.dart';
import '../../render/pet_2d/pet_emotion.dart';
import '../../services/haptics.dart';

enum BreathPhase { inhale, holdIn, exhale, holdOut }

/// A breathing rhythm: seconds per phase (0 skips the phase).
class BreathPattern {
  const BreathPattern(
      this.id, this.inhale, this.holdIn, this.exhale, this.holdOut);
  final String id;
  final double inhale;
  final double holdIn;
  final double exhale;
  final double holdOut;

  double get cycle => inhale + holdIn + exhale + holdOut;

  static const calm = BreathPattern('calm', 4, 0, 6, 0);
  static const box = BreathPattern('box', 4, 4, 4, 4);
  static const sleep = BreathPattern('478', 4, 7, 8, 0);
  static const all = [calm, box, sleep];

  /// Where in the rhythm [t] seconds fall: the phase, how far through it
  /// (0..1), and how full the lungs are (0..1) for the drawing.
  ({BreathPhase phase, double progress, double fill}) at(double t) {
    var x = t % cycle;
    if (x < inhale) {
      final p = x / inhale;
      return (phase: BreathPhase.inhale, progress: p, fill: _ease(p));
    }
    x -= inhale;
    if (x < holdIn) {
      return (phase: BreathPhase.holdIn, progress: x / holdIn, fill: 1);
    }
    x -= holdIn;
    if (x < exhale) {
      final p = x / exhale;
      return (phase: BreathPhase.exhale, progress: p, fill: 1 - _ease(p));
    }
    x -= exhale;
    return (
      phase: BreathPhase.holdOut,
      progress: holdOut == 0 ? 1 : x / holdOut,
      fill: 0,
    );
  }

  static double _ease(double p) => 0.5 - 0.5 * math.cos(math.pi * p);
}

/// Breathe with the pet: it lies down beside you and its whole body rises
/// and falls with the rhythm, a circle grows and shrinks, and the phone
/// gives a soft tick at every change.
class BreathingScreen extends ConsumerStatefulWidget {
  const BreathingScreen({super.key});

  @override
  ConsumerState<BreathingScreen> createState() => _BreathingScreenState();
}

class _BreathingScreenState extends ConsumerState<BreathingScreen>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_onTick);
  final ValueNotifier<double> _clock = ValueNotifier<double>(0);
  final ValueNotifier<Rect> _hit = ValueNotifier<Rect>(Rect.zero);
  late final DogBrain _brain = DogBrain(
    seed: 7,
    kind: PetKind.of(ref.read(petProvider)?.species ?? 'dog'),
  )
    ..quiet = true
    ..feel(PetEmotion.calm)
    ..settle(DogPosture.lie, seconds: 1e6);

  BreathPattern _pattern = BreathPattern.calm;
  bool _running = false;
  bool _done = false;
  BreathPhase? _lastPhase;
  Duration _start = Duration.zero;

  /// About a minute and a half, never fewer than five breaths.
  int get _targetCycles => math.max(5, (90 / _pattern.cycle).round());

  @override
  void dispose() {
    _ticker.dispose();
    _clock.dispose();
    _hit.dispose();
    super.dispose();
  }

  void _onTick(Duration elapsed) {
    if (_start == Duration.zero) _start = elapsed;
    final t = (elapsed - _start).inMicroseconds / 1e6;
    _clock.value = t;
    final now = _pattern.at(t);
    if (now.phase != _lastPhase) {
      _lastPhase = now.phase;
      Sense.selectionClick();
    }
    if (t >= _targetCycles * _pattern.cycle) unawaited(_finish());
  }

  void _toggle() {
    if (_running) {
      _ticker.stop();
      setState(() => _running = false);
      return;
    }
    _start = Duration.zero;
    _lastPhase = null;
    _clock.value = 0;
    setState(() {
      _running = true;
      _done = false;
    });
    _ticker.start();
  }

  Future<void> _finish() async {
    if (!_running) return;
    _ticker.stop();
    setState(() {
      _running = false;
      _done = true;
    });
    Sense.mediumImpact();
    _brain.react('pet');
    // Everything from `ref` before the await: the user may leave meanwhile.
    final habits = ref.read(habitsProvider);
    unawaited(ref.read(diaryProvider).count('breathe'));
    ref.read(petProvider.notifier).shareHabit(
      'pet',
      xp: 4,
      change: (p) {
        p.stress = math.max(0.0, p.stress - 0.15);
        p.affection = math.min(1.0, p.affection + 0.04);
      },
    );
    await habits.completeBreathing();
  }

  String _phaseLabel(AppLocalizations l10n, BreathPhase phase) =>
      switch (phase) {
        BreathPhase.inhale => l10n.breathIn,
        BreathPhase.holdIn || BreathPhase.holdOut => l10n.breathHold,
        BreathPhase.exhale => l10n.breathOut,
      };

  String _patternLabel(AppLocalizations l10n, BreathPattern p) =>
      switch (p.id) {
        'box' => l10n.breathBox,
        '478' => l10n.breath478,
        _ => l10n.breathCalm,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final pet = ref.watch(petProvider.select((p) => (p?.name, p?.species)));
    final name = pet.$1 ?? '';
    final isDog = PetSpecies.all.contains(pet.$2 ?? PetSpecies.dog);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.breathTitle(name))),
      body: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (final p in BreathPattern.all)
                  ChoiceChip(
                    label: Text(_patternLabel(l10n, p)),
                    selected: _pattern == p,
                    onSelected: _running
                        ? null
                        : (_) => setState(() {
                              _pattern = p;
                              _done = false;
                            }),
                  ),
              ],
            ),
            Expanded(
              child: ValueListenableBuilder<double>(
                valueListenable: _clock,
                builder: (context, t, _) {
                  final now = _pattern.at(t);
                  final fill = _running ? now.fill : (_done ? 0.0 : 0.35);
                  final secondsLeft = switch (now.phase) {
                        BreathPhase.inhale => _pattern.inhale,
                        BreathPhase.holdIn => _pattern.holdIn,
                        BreathPhase.exhale => _pattern.exhale,
                        BreathPhase.holdOut => _pattern.holdOut,
                      } *
                      (1 - now.progress);
                  final cycle = (t / _pattern.cycle).floor() + 1;
                  return LayoutBuilder(
                    builder: (context, c) {
                      final maxR = math.min(c.maxWidth, c.maxHeight) * 0.42;
                      final r = maxR * (0.45 + 0.55 * fill);
                      return Stack(
                        alignment: Alignment.center,
                        children: [
                          Container(
                            width: r * 2,
                            height: r * 2,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: RadialGradient(colors: [
                                const Color(0xFF6EC6FF).withValues(alpha: 0.35),
                                const Color(0xFF8C9EFF).withValues(alpha: 0.08),
                              ]),
                              border: Border.all(
                                color: const Color(0xFF6EC6FF)
                                    .withValues(alpha: 0.5),
                                width: 2,
                              ),
                            ),
                          ),
                          if (isDog)
                            // The dog lies inside the circle, its back on the
                            // lower half, and swells a little as it breathes in.
                            SizedBox(
                              width: maxR * 2,
                              height: maxR * 1.45,
                              child: Transform.scale(
                                scale: 1 + 0.06 * fill,
                                alignment: Alignment.bottomCenter,
                                child: DogStage(
                                  brain: _brain,
                                  look: ref.read(petProvider)?.look ??
                                      DogLook.classic,
                                  world: () => const Offset(0.5, 0),
                                  velocity: () => Offset.zero,
                                  behavior: () => BehaviorType.idle,
                                  hitRegion: _hit,
                                  scale: 0.85,
                                  onTapPet: () => _brain.react('pet'),
                                ),
                              ),
                            )
                          else
                            const Text('🐾', style: TextStyle(fontSize: 72)),
                          Positioned(
                            top: 12,
                            child: Column(
                              children: [
                                Text(
                                  _running
                                      ? _phaseLabel(l10n, now.phase)
                                      : _done
                                          ? l10n.breathDone(name)
                                          : l10n.breathReady,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 26,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                if (_running)
                                  Text(
                                    '${secondsLeft.ceil()} · ${l10n.breathCycle(math.min(cycle, _targetCycles), _targetCycles)}',
                                    style:
                                        const TextStyle(color: Colors.white70),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      );
                    },
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  icon: Icon(
                      _running ? Icons.stop_rounded : Icons.play_arrow_rounded),
                  label: Text(_running ? l10n.breathStop : l10n.breathStart),
                  onPressed: _toggle,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
