import 'package:flutter/material.dart';

import '../../core/models/pet_state.dart';
import '../../engine/evolution_system.dart';
import '../../l10n/app_localizations.dart';

/// The pet's stage as a word.
///
/// Lives here rather than in the screen because the wardrobe also names the
/// stage a costume unlocks at, and it should not have to import a 2,400-line
/// screen to do it.
String stageName(AppLocalizations l10n, int stage) => switch (stage) {
      0 => l10n.stageBaby,
      1 => l10n.stageChild,
      2 => l10n.stageTeen,
      3 => l10n.stageAdult,
      _ => l10n.stageElder,
    };

/// Name, level and the bar towards the next stage.
///
/// The level sits on its own line under the name: on a 360 dp phone the care
/// bar used to squeeze it into the same row and the number was the first thing
/// cut off.
class PetTitleWithLevel extends StatelessWidget {
  const PetTitleWithLevel({super.key, required this.pet, required this.l10n});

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

/// The six vitals as rings, one row.
class PetStatsRow extends StatelessWidget {
  const PetStatsRow({super.key, required this.pet, required this.l10n});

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
            PetStatRing(
              label: label,
              value: value,
              icon: icon,
              color: color,
              l10n: l10n,
            ),
        ],
      ),
    );
  }
}

class PetStatRing extends StatelessWidget {
  const PetStatRing({
    super.key,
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
