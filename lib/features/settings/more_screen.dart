import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_colors.dart';
import '../../core/kids_mode.dart';
import '../../core/services/offline_translator.dart';
import '../../core/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/pet_provider.dart';
import '../../services/purchase_service.dart';
import '../brain/brain_screen.dart';
import '../diagnostics/diagnostics_screen.dart';
import '../documents/translate_screen.dart';
import '../kids/parent_pin.dart';
import '../medicine/medicine_screen.dart';
import '../play/growing_up_screen.dart';
import '../play/letters_screen.dart';
import '../play/show_tell_screen.dart';
import '../play/memory_pairs_screen.dart';
import '../premium/premium_screen.dart';
import '../settings/legal_information_screen.dart';
import '../settings/settings_screen.dart';
import '../wardrobe/wardrobe_screen.dart';
import '../wellbeing/weekly_summary_screen.dart';

/// Everything that is not the pet, the conversation, calm or the day.
///
/// These rows used to be icons in the home app bar or a long scroll inside
/// settings. They are not frequent, but they are not hidden: each one is a
/// labelled row with a sentence saying what it is for.
class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  Future<void> _openSettings(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context)!;
    final kids = ref.read(kidsModeProvider);
    if (kids.enabled) {
      final pin = await askParentPin(context, title: l10n.pinForParents);
      if (pin == null || !context.mounted) return;
      if (!kids.verify(pin)) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l10n.pinWrong)));
        return;
      }
    }
    if (!context.mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
    );
  }

  void _push(BuildContext context, Widget screen) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => screen),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final pet = ref.watch(petProvider);
    final name = pet?.name ?? '';
    final premium = PurchaseService.isPremium;
    // A child may open "More", but buying and downloading multi-gigabyte
    // models are not a child's decisions. Both rows disappear in kids mode;
    // settings stays, behind the parent PIN.
    final kidsMode = ref.watch(kidsModeProvider).enabled;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.moreTitle)),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.lg,
          AppSpacing.xl + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          _Group(
            title: l10n.moreAppSection,
            rows: [
              _MoreRow(
                icon: Icons.settings_rounded,
                color: AppColors.secondary,
                title: l10n.settings,
                subtitle: l10n.settingsSubtitle,
                onTap: () => _openSettings(context, ref),
              ),
              if (!kidsMode)
                _MoreRow(
                  icon: Icons.smart_toy_outlined,
                  color: const Color(0xFF9BE15D),
                  title: l10n.brainTitle,
                  subtitle: l10n.brainSubtitle,
                  onTap: () => _push(context, const BrainScreen()),
                ),
              _MoreRow(
                icon: Icons.checkroom_rounded,
                color: const Color(0xFFFFC46B),
                title: l10n.wardrobeTitle(name),
                subtitle: l10n.moreWardrobeDesc,
                onTap: () => _push(context, const WardrobeScreen()),
              ),
              if (!kidsMode)
                _MoreRow(
                  icon: Icons.workspace_premium_rounded,
                  color: const Color(0xFFFFD45E),
                  title: l10n.premiumTitle,
                  subtitle: premium ? l10n.premiumActive : l10n.premiumSubtitle,
                  onTap: () => _push(context, const PremiumScreen()),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          // N-11: the third game. In kids mode too - a child should be able to
          // reach the game without a parent, and the game itself has no
          // purchase, no model download and no external link.
          _Group(
            title: l10n.morePlaySection,
            rows: [
              _MoreRow(
                icon: Icons.grid_view_rounded,
                color: const Color(0xFF9BE15D),
                title: l10n.memoryTitle,
                subtitle: l10n.moreMemoryDesc,
                onTap: () => _push(context, const MemoryPairsScreen()),
              ),
              _MoreRow(
                icon: Icons.translate_rounded,
                color: const Color(0xFF6EC6FF),
                title: l10n.translateRowAction,
                subtitle: l10n.translateRowDesc(kTranslationLanguages.length),
                onTap: () => _push(context, const TranslateScreen()),
              ),
              _MoreRow(
                icon: Icons.photo_camera_outlined,
                color: const Color(0xFF6EC6FF),
                title: l10n.showTellTitle,
                subtitle: l10n.moreShowTellDesc,
                onTap: () => _push(context, const ShowTellScreen()),
              ),
              _MoreRow(
                icon: Icons.mail_outline_rounded,
                color: const Color(0xFFB39DFF),
                title: l10n.lettersTitle,
                subtitle: l10n.moreLettersDesc,
                onTap: () => _push(context, const LettersScreen()),
              ),
              _MoreRow(
                icon: Icons.timeline_rounded,
                color: AppColors.secondary,
                title: l10n.growingTitle,
                subtitle: l10n.growingIntro,
                onTap: () => _push(context, const GrowingUpScreen()),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          _Group(
            title: l10n.moreInfoSection,
            rows: [
              if (!kidsMode)
                _MoreRow(
                  icon: Icons.medication_outlined,
                  color: const Color(0xFF8FD3B6),
                  title: l10n.medicineTitle,
                  subtitle: l10n.moreMedicineDesc,
                  onTap: () => _push(context, const MedicineScreen()),
                ),
              _MoreRow(
                icon: Icons.insights_rounded,
                color: const Color(0xFF6EC6FF),
                title: l10n.weeklyTitle,
                subtitle: l10n.moreWeeklyDesc,
                onTap: () => _push(context, const WeeklySummaryScreen()),
              ),
              _MoreRow(
                icon: Icons.privacy_tip_outlined,
                color: AppColors.secondary,
                title: l10n.legalTitle,
                subtitle: l10n.legalOnDeviceTitle,
                onTap: () => _push(context, const LegalInformationScreen()),
              ),
              _MoreRow(
                icon: Icons.bug_report_outlined,
                color: AppColors.textSecondary,
                title: l10n.diagnostics,
                subtitle: l10n.diagnosticsDesc,
                onTap: () => _push(context, const DiagnosticsScreen()),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.title, required this.rows});

  final String title;
  final List<_MoreRow> rows;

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
            style: text.labelLarge?.copyWith(color: AppColors.textSecondary),
          ),
        ),
        Card(
          child: Column(
            children: [
              for (var i = 0; i < rows.length; i++) ...[
                if (i > 0)
                  const Divider(
                      height: 1, indent: 72, endIndent: AppSpacing.lg),
                rows[i],
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _MoreRow extends StatelessWidget {
  const _MoreRow({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return InkWell(
      onTap: onTap,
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
                  color: color.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Icon(icon, color: color, size: 24),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(title, style: text.titleMedium),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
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
