import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import '../aac/aac_screen.dart';
import '../feelings/feelings_screen.dart';
import '../kids/emotion_quiz_screen.dart';
import '../kids/routine_screen.dart';
import '../kids/social_stories_screen.dart';
import '../settings/sensory_profile_screen.dart';
import 'breathing_screen.dart';
import 'grounding_screen.dart';
import 'support_screen.dart';
import 'wait_screen.dart';

/// One place for the tools a person reaches for when the day is too much.
///
/// This screen exists because the same tools used to be three taps away: home
/// -> "My day" -> a modal sheet that had grown past the height of the phone.
/// A breathing exercise you cannot find is not a feature. Here it is one tap,
/// in a fixed order that does not change between visits.
///
/// The order is deliberate and literal:
/// 1. regulate the body,
/// 2. say what is happening,
/// 3. understand what comes next,
/// 4. adjust the senses.
///
/// Nothing here animates on its own, nothing is behind a carousel, and no row
/// is hidden behind an icon without a label.
class CalmScreen extends StatelessWidget {
  const CalmScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.calmTitle)),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.lg,
          AppSpacing.xl + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          Text(
            l10n.calmIntro,
            style: text.bodyMedium?.copyWith(
              color: AppColors.textSecondary,
              height: 1.45,
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          _Section(
            title: l10n.calmNowSection,
            items: [
              _CalmItem(
                icon: Icons.air_rounded,
                color: const Color(0xFF6EC6FF),
                title: l10n.breathShort,
                subtitle: l10n.breathSubtitle,
                build: (_) => const BreathingScreen(),
              ),
              _CalmItem(
                icon: Icons.spa_rounded,
                color: const Color(0xFF9BE15D),
                title: l10n.groundTitle,
                subtitle: l10n.groundSubtitle,
                build: (_) => const GroundingScreen(),
              ),
              _CalmItem(
                icon: Icons.hourglass_bottom_rounded,
                color: const Color(0xFFFFC46B),
                title: l10n.waitTitle,
                subtitle: l10n.waitNothing,
                build: (_) => const WaitScreen(),
              ),
              _CalmItem(
                icon: Icons.support_agent_rounded,
                color: const Color(0xFFFF8FA3),
                title: l10n.supportTitle,
                subtitle: l10n.supportSubtitle,
                build: (_) => const SupportScreen(),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          _Section(
            title: l10n.helpTitle,
            items: [
              _CalmItem(
                icon: Icons.grid_view_rounded,
                color: const Color(0xFF8FB8FF),
                title: l10n.aacTitle,
                subtitle: l10n.aacSentenceHint,
                build: (_) => const AacScreen(),
              ),
              _CalmItem(
                icon: Icons.self_improvement_rounded,
                color: const Color(0xFF9BE15D),
                title: l10n.feelingsTitle,
                subtitle: l10n.feelingsPrompt,
                build: (_) => const FeelingsScreen(),
              ),
              _CalmItem(
                icon: Icons.psychology_alt_rounded,
                color: const Color(0xFF9BE15D),
                title: l10n.emotionQuizTitle,
                subtitle: l10n.emotionQuizAsk,
                build: (_) => const EmotionQuizScreen(),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          _Section(
            title: l10n.helpUnderstandTitle,
            items: [
              _CalmItem(
                icon: Icons.view_day_rounded,
                color: const Color(0xFFFFC46B),
                title: l10n.routineTitle,
                subtitle: l10n.routineNoScore,
                build: (_) => const RoutineScreen(),
              ),
              _CalmItem(
                icon: Icons.auto_stories_rounded,
                color: const Color(0xFFFFC46B),
                title: l10n.storiesTitle,
                subtitle: l10n.storiesIntro,
                build: (_) => const SocialStoriesScreen(),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          _Section(
            title: l10n.calmSensesSection,
            items: [
              _CalmItem(
                icon: Icons.tune_rounded,
                color: const Color(0xFFB8A8D8),
                title: l10n.sensorySettings,
                subtitle: l10n.sensorySettingsDesc,
                build: (_) => const SensoryProfileScreen(),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CalmItem {
  const _CalmItem({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.build,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final WidgetBuilder build;
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.items});

  final String title;
  final List<_CalmItem> items;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(
            left: AppSpacing.xs,
            right: AppSpacing.xs,
            bottom: AppSpacing.sm,
          ),
          child: Text(
            title,
            style: text.labelLarge?.copyWith(
              color: AppColors.textSecondary,
              letterSpacing: 0.2,
            ),
          ),
        ),
        Card(
          child: Column(
            children: [
              for (var i = 0; i < items.length; i++) ...[
                if (i > 0)
                  const Divider(
                      height: 1, indent: 72, endIndent: AppSpacing.lg),
                _CalmRow(item: items[i]),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _CalmRow extends StatelessWidget {
  const _CalmRow({required this.item});

  final _CalmItem item;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return InkWell(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: item.build),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 68),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.md,
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: item.color.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Icon(item.icon, color: item.color, size: 24),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(item.title, style: text.titleMedium),
                    const SizedBox(height: 2),
                    Text(
                      item.subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodyMedium?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
