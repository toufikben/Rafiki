import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/pet_state.dart';
import '../../core/theme/app_theme.dart';
import '../../engine/evolution_system.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/pet_provider.dart';
import '../home/pet_vitals_header.dart';

/// `N-07`: the months, made visible.
///
/// The XP stages existed, but a child could only see the current one in the
/// pet's title bar. A stage you reach after 180 days is not a feature if the
/// only sign of it is a word that changes once every six months. This screen
/// shows the whole ladder, where the pet is, and exactly how many days until
/// the next rung - so the time is real and countable, not a progress bar that
/// fills from taps alone.
class GrowingUpScreen extends ConsumerWidget {
  const GrowingUpScreen({super.key, this.pet});

  /// Test seam: a pinned pet, so the timeline can be checked without a
  /// database or a clock. Production leaves this null and watches the
  /// real provider.
  final PetState? pet;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final pet = this.pet ?? ref.watch(petProvider);
    final now = DateTime.now();
    final age = pet == null ? 0 : EvolutionSystem.ageDays(pet, now);
    final current = pet?.evolutionStage ?? 0;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.growingTitle)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            Text(
              pet == null ? l10n.growingNoPet : l10n.growingAge(age),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              l10n.growingIntro,
              style: TextStyle(
                height: 1.5,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            for (var i = 0; i < EvolutionSystem.stages.length; i++)
              _StageRow(
                stage: EvolutionSystem.stages[i],
                name: stageName(l10n, i),
                state: i < current
                    ? _StageState.past
                    : i == current
                        ? _StageState.now
                        : _StageState.future,
                daysLeft: pet == null
                    ? null
                    // A date alone would over-promise: the stage needs the age
                    // *and* the experience, so "about 20 more days" shown while
                    // the pet is 6,000 XP short is simply wrong. When the
                    // experience is the thing still missing, the row says that
                    // instead of going quiet — a stage that explains nothing is
                    // a stage the person cannot tell how to reach.
                    : pet.experiencePoints >=
                            EvolutionSystem.stages[i].requiredXP
                        ? EvolutionSystem.daysUntil(pet, i, now)
                        : null,
                xpLeft: pet == null ||
                        pet.experiencePoints >=
                            EvolutionSystem.stages[i].requiredXP
                    ? null
                    : EvolutionSystem.stages[i].requiredXP -
                        pet.experiencePoints,
                l10n: l10n,
              ),
          ],
        ),
      ),
    );
  }
}

enum _StageState { past, now, future }

class _StageRow extends StatelessWidget {
  const _StageRow({
    required this.stage,
    required this.name,
    required this.state,
    required this.daysLeft,
    this.xpLeft,
    required this.l10n,
  });

  final EvolutionStage stage;
  final String name;
  final _StageState state;
  final int? daysLeft;

  /// Experience still missing for this stage, when that is what blocks it.
  final int? xpLeft;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final current = state == _StageState.now;
    final color = state == _StageState.future
        ? theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.6)
        : theme.colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // A dot and a line, not a checkmark: a stage not reached yet is not
          // a failure, and a tick would imply the earlier ones were a task.
          Column(
            children: [
              Container(
                width: current ? 16 : 12,
                height: current ? 16 : 12,
                margin: EdgeInsets.only(top: current ? 2 : 4),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color:
                      state == _StageState.future ? Colors.transparent : color,
                  border: Border.all(color: color, width: 2),
                ),
              ),
              if (stage.index < EvolutionSystem.stages.length - 1)
                Container(
                  width: 2,
                  height: 44,
                  color:
                      theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.2),
                ),
            ],
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: TextStyle(
                    fontWeight: current ? FontWeight.w800 : FontWeight.w500,
                    color: color,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  stage.description,
                  style: TextStyle(
                    height: 1.35,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                if (state == _StageState.future &&
                    daysLeft != null &&
                    daysLeft! > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      l10n.growingInDays(daysLeft!),
                      style: TextStyle(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontSize: 12,
                      ),
                    ),
                  ),
                if (state == _StageState.future && xpLeft != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      l10n.growingXpLeft(xpLeft!),
                      style: TextStyle(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontSize: 12,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
