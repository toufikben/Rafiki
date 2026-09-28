import 'package:flutter/material.dart';

import '../../core/models/pet_state.dart';
import '../../l10n/app_localizations.dart';
import '../../render/dog_scene_view.dart';

class PetStatusHud extends StatelessWidget {
  const PetStatusHud({
    super.key,
    required this.pet,
    required this.animationClip,
    required this.sceneStatus,
  });

  final PetState pet;
  final String animationClip;
  final DogSceneStatus sceneStatus;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final moodLabel = _moodLabel(l10n, pet.mood);
    // Animation clip names identify GLB assets, so they stay as-is.
    final motionLabel = _titleCase(animationClip);
    final sceneLabel = _sceneLabel(l10n, sceneStatus);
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
                icon: Icons.directions_run,
                label: l10n.hudMotion(motionLabel),
                color: Colors.lightBlueAccent,
              ),
            ),
            Semantics(
              label: sceneLabel,
              child: _StatusChip(
                icon: _sceneIcon(sceneStatus),
                label: l10n.hud3d(sceneLabel),
                color: _sceneColor(sceneStatus),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _titleCase(String value) {
    if (value.isEmpty) return 'Unknown';
    return value[0].toUpperCase() + value.substring(1).toLowerCase();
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

  static IconData _sceneIcon(DogSceneStatus status) => switch (status) {
        DogSceneStatus.loading => Icons.hourglass_top,
        DogSceneStatus.ready => Icons.view_in_ar,
        DogSceneStatus.error => Icons.warning_amber,
        DogSceneStatus.notApplicable => Icons.auto_awesome,
      };

  static Color _sceneColor(DogSceneStatus status) => switch (status) {
        DogSceneStatus.loading => Colors.orangeAccent,
        DogSceneStatus.ready => Colors.greenAccent,
        DogSceneStatus.error => Colors.redAccent,
        DogSceneStatus.notApplicable => Colors.white70,
      };

  static String _sceneLabel(AppLocalizations l10n, DogSceneStatus status) =>
      switch (status) {
        DogSceneStatus.loading => l10n.hudLoading,
        DogSceneStatus.ready => l10n.hudPrototypeReady,
        DogSceneStatus.error => l10n.hudFallbackActive,
        DogSceneStatus.notApplicable => l10n.renderer2d,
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
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              shadows: [Shadow(blurRadius: 4)],
            ),
          ),
        ],
      ),
    );
  }
}
