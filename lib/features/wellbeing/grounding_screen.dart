import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../providers/pet_provider.dart';
import 'breathing_screen.dart';
import '../../services/haptics.dart';

/// The 5-4-3-2-1 grounding exercise, walked through with the pet: name five
/// things you see, four you can touch, three you hear, two you smell and one
/// you taste, tapping a paw for each. It brings attention back to the room
/// when worry runs ahead.
class GroundingScreen extends ConsumerStatefulWidget {
  const GroundingScreen({super.key});

  @override
  ConsumerState<GroundingScreen> createState() => _GroundingScreenState();
}

class _GroundingScreenState extends ConsumerState<GroundingScreen> {
  static const _counts = [5, 4, 3, 2, 1];
  static const _icons = [
    Icons.visibility_rounded,
    Icons.back_hand_rounded,
    Icons.hearing_rounded,
    Icons.local_florist_rounded,
    Icons.restaurant_rounded,
  ];

  int _step = 0;
  int _tapped = 0;
  bool _done = false;

  String _prompt(AppLocalizations l10n, int step) => switch (step) {
        0 => l10n.groundSee,
        1 => l10n.groundTouch,
        2 => l10n.groundHear,
        3 => l10n.groundSmell,
        _ => l10n.groundTaste,
      };

  void _tap(int index) {
    if (_done || index != _tapped) return;
    Sense.selectionClick();
    setState(() => _tapped++);
    if (_tapped < _counts[_step]) return;
    Timer(const Duration(milliseconds: 550), () {
      if (!mounted) return;
      if (_step == _counts.length - 1) {
        setState(() => _done = true);
        Sense.mediumImpact();
        ref.read(petProvider.notifier).shareHabit(
              'pet',
              xp: 4,
              change: (p) => p.stress = math.max(0.0, p.stress - 0.1),
            );
      } else {
        setState(() {
          _step++;
          _tapped = 0;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final name = ref.watch(petProvider.select((p) => p?.name)) ?? '';
    final count = _counts[_step];

    return Scaffold(
      appBar: AppBar(title: Text(l10n.groundTitle)),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          // Scrollable: the progress bar, the prompt, the hint and the tap
          // circles are taller than a 360x800 phone at the largest
          // accessibility font (measured 207dp of overflow) and nothing here
          // scrolls on its own.
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LinearProgressIndicator(
                  value: _done ? 1 : (_step + _tapped / count) / _counts.length,
                  minHeight: 6,
                  borderRadius: BorderRadius.circular(4),
                ),
                const SizedBox(height: 28),
                if (_done) ...[
                  const Icon(Icons.favorite_rounded,
                      size: 72, color: Color(0xFFFF8FA3)),
                  const SizedBox(height: 16),
                  Text(
                    l10n.groundDone(name),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 20, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 24),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.air_rounded),
                    label: Text(l10n.breathTitle(name)),
                    onPressed: () => Navigator.of(context).pushReplacement(
                      MaterialPageRoute<void>(
                          builder: (_) => const BreathingScreen()),
                    ),
                  ),
                ] else ...[
                  Icon(_icons[_step], size: 56, color: const Color(0xFF9BE15D)),
                  const SizedBox(height: 16),
                  Text(
                    _prompt(l10n, _step),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 22, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l10n.groundTapHint(name),
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white70),
                  ),
                  const SizedBox(height: 32),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 14,
                    runSpacing: 14,
                    children: [
                      for (var i = 0; i < count; i++)
                        GestureDetector(
                          onTap: () => _tap(i),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            width: 64,
                            height: 64,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: i < _tapped
                                  ? const Color(0xFF9BE15D)
                                  : Colors.white.withValues(
                                      alpha: i == _tapped ? 0.16 : 0.06),
                              border: Border.all(
                                color: i == _tapped
                                    ? const Color(0xFF9BE15D)
                                    : Colors.white24,
                                width: 2,
                              ),
                            ),
                            child: Center(
                              child: Text('🐾',
                                  style: TextStyle(
                                      fontSize: i < _tapped ? 30 : 24)),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 24),
                Text(
                  l10n.supportDisclaimer(name),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white38, fontSize: 12),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
