import 'package:flutter/material.dart';

import '../../core/models/behavior_type.dart';
import '../../core/models/pet_state.dart';
import '../../l10n/app_localizations.dart';

class PetStatusHud extends StatelessWidget {
  const PetStatusHud({
    super.key,
    required this.pet,
    required this.behavior,
  });

  final PetState pet;
  final BehaviorType behavior;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final moodLabel = _moodLabel(l10n, pet.mood);
    final motionLabel = _behaviorLabel(l10n, behavior);
    return Card(
      margin: EdgeInsets.zero,
      color: Colors.black.withValues(alpha: 0.68),
      elevation: 6,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [
            Semantics(
              label: moodLabel,
              child: _StatusChip(
                icon: _moodIcon(pet.mood),
                label: l10n.hudMood(moodLabel),
                color: _moodColor(pet.mood),
              ),
            ),
            Semantics(
              label: motionLabel,
              child: _StatusChip(
                icon: _behaviorIcon(behavior),
                label: l10n.hudMotion(motionLabel),
                color: _behaviorColor(behavior),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _moodLabel(AppLocalizations l10n, String mood) =>
      switch (mood.toLowerCase()) {
        'neutral' => l10n.moodNeutral,
        'happy' || 'joyful' => l10n.moodHappy,
        'excited' => l10n.moodExcited,
        'sad' => l10n.moodSad,
        'sleepy' || 'tired' => l10n.moodSleepy,
        'hungry' => l10n.moodHungry,
        'lonely' => l10n.moodLonely,
        'stressed' => l10n.moodStressed,
        _ => l10n.hudUnknown,
      };

  static IconData _moodIcon(String mood) => switch (mood.toLowerCase()) {
        'happy' || 'joyful' || 'excited' => Icons.sentiment_very_satisfied,
        'sad' || 'stressed' => Icons.sentiment_dissatisfied,
        'sleepy' || 'tired' => Icons.bedtime,
        _ => Icons.sentiment_neutral,
      };

  static Color _moodColor(String mood) => switch (mood.toLowerCase()) {
        'happy' || 'joyful' || 'excited' => Colors.amberAccent,
        'sad' || 'stressed' => Colors.blueAccent,
        'sleepy' || 'tired' => Colors.deepPurpleAccent,
        _ => Colors.white70,
      };

  static String _behaviorLabel(AppLocalizations l10n, BehaviorType type) =>
      switch (type) {
        BehaviorType.idle => l10n.behaviorIdle,
        BehaviorType.walking => l10n.behaviorWalking,
        BehaviorType.running => l10n.behaviorRunning,
        BehaviorType.sleeping => l10n.behaviorSleeping,
        BehaviorType.eating => l10n.behaviorEating,
        BehaviorType.playing => l10n.behaviorPlaying,
        BehaviorType.followingCursor => l10n.behaviorFollowingCursor,
        BehaviorType.hiding => l10n.behaviorHiding,
        BehaviorType.begging => l10n.behaviorBegging,
        BehaviorType.celebrating => l10n.behaviorCelebrating,
      };

  static IconData _behaviorIcon(BehaviorType type) => switch (type) {
        BehaviorType.sleeping => Icons.bedtime,
        BehaviorType.eating || BehaviorType.begging => Icons.restaurant,
        BehaviorType.playing ||
        BehaviorType.celebrating =>
          Icons.sports_esports,
        BehaviorType.running => Icons.directions_run,
        BehaviorType.followingCursor => Icons.touch_app,
        BehaviorType.hiding => Icons.visibility_off,
        _ => Icons.wb_sunny,
      };

  static Color _behaviorColor(BehaviorType type) => switch (type) {
        BehaviorType.sleeping => Colors.deepPurpleAccent,
        BehaviorType.eating || BehaviorType.begging => Colors.orangeAccent,
        BehaviorType.playing || BehaviorType.celebrating => Colors.amberAccent,
        BehaviorType.hiding => Colors.blueGrey,
        _ => Colors.lightBlueAccent,
      };
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.48)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 5),
          // Long labels ("Following your finger") shrink to one line
          // instead of wrapping over the scene.
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              softWrap: false,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w600,
                shadows: [Shadow(blurRadius: 4)],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
