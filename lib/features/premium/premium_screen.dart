import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../services/premium_limits.dart';
import '../../services/purchase_service.dart';

/// AnimAi+ paywall: what the tier adds, two plans, restore, honest errors.
///
/// The list is *quantities* of things the free app already has, never access to
/// something that was working before. `PremiumLimits` holds the numbers; this
/// screen only reads them, so the page and the gate cannot disagree about what a
/// limit is.
///
/// The list is three lines, not six. An earlier version also sold "more than one
/// companion" and "unlimited letters"; neither exists as a limit in the code,
/// and a paywall that sells something free is worse than one that sells less.
/// The absences are recorded as named nulls in `PremiumLimits` and asserted by
/// `test/premium_limits_test.dart`.
///
/// No countdown, no struck-through price, no glowing locked row. Someone who
/// does not pay should not be reminded of it on every screen they open, and
/// someone who does pay should not have been frightened into it.
class PremiumScreen extends StatefulWidget {
  const PremiumScreen({super.key});

  @override
  State<PremiumScreen> createState() => _PremiumScreenState();
}

class _PremiumScreenState extends State<PremiumScreen> {
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final lifetime = PurchaseService.productFor(PurchaseService.premiumId);
    final monthly = PurchaseService.productFor(PurchaseService.monthlyId);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.premiumTitle)),
      body: StreamBuilder<bool>(
        stream: PurchaseService.entitlementChanges,
        initialData: PurchaseService.isPremium,
        builder: (context, snapshot) {
          final premium = snapshot.data ?? false;
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const Icon(Icons.workspace_premium_rounded,
                  size: 72, color: Color(0xFFFFC94A)),
              const SizedBox(height: 12),
              Text(
                l10n.premiumSubtitle,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 12),
              if (!premium && PurchaseService.trialDaysLeft > 0)
                Card(
                  color: const Color(0xFFFFC94A).withValues(alpha: 0.15),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        Text(
                          l10n.trialTitle,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: 8),
                        Text(l10n.trialBody, textAlign: TextAlign.center),
                        const SizedBox(height: 8),
                        Chip(
                          label: Text(l10n
                              .trialRemaining(PurchaseService.trialDaysLeft)),
                        ),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 20),
              Text(
                l10n.premiumLimitsTitle,
                style: theme.textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
              // Four lines, each one a quantity that exists. The free column is
              // stated in the same sentence as the paid one, because "unlimited"
              // alone tells a reader nothing about what they have now.
              _LimitLine(
                icon: Icons.smart_toy_outlined,
                text: l10n.premiumLimitBrain,
              ),
              _LimitLine(
                icon: Icons.checkroom_rounded,
                text: l10n.premiumLimitWardrobe,
                free: PremiumLimits.freeWardrobeItems,
              ),
              _LimitLine(
                icon: Icons.block,
                text: l10n.premiumLimitAds,
              ),
              const SizedBox(height: 16),
              // The sentence that has to be here, not in a footnote: what is
              // never behind this tier. A paywall that only lists what it sells
              // leaves the reader to assume the worst about everything else.
              Card(
                color: theme.colorScheme.primaryContainer.withValues(
                  alpha: 0.35,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.lock_open_outlined, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          l10n.premiumNeverLocked,
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              if (premium)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.check_circle,
                        color: Colors.greenAccent),
                    title: Text(l10n.premiumActive),
                  ),
                )
              else if (!PurchaseService.isAvailable)
                Text(l10n.premiumUnavailable, textAlign: TextAlign.center)
              // The store answered, but neither plan came back: the billing
              // product ids are not selling on this version's track yet. Left
              // to the branches above, the paywall renders an empty gap where
              // the prices should be, which reads as a broken screen. Say what
              // is actually true instead, and say that nothing is charged.
              else if (lifetime == null && monthly == null)
                Text(l10n.premiumNoProducts, textAlign: TextAlign.center)
              else ...[
                if (lifetime != null)
                  _PlanTile(
                    title: l10n.premiumLifetime,
                    price: lifetime.price,
                    highlighted: true,
                    onTap: () => PurchaseService.buy(lifetime.id),
                  ),
                if (monthly != null)
                  _PlanTile(
                    title: l10n.premiumMonthly,
                    price: monthly.price,
                    onTap: () => PurchaseService.buy(monthly.id),
                  ),
              ],
              ValueListenableBuilder<bool>(
                valueListenable: PurchaseService.busy,
                builder: (context, busy, _) => busy
                    ? const Padding(
                        padding: EdgeInsets.all(12),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    : const SizedBox.shrink(),
              ),
              ValueListenableBuilder<String?>(
                valueListenable: PurchaseService.lastError,
                builder: (context, error, _) => error == null
                    ? const SizedBox.shrink()
                    : Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(error,
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.redAccent)),
                      ),
              ),
              const SizedBox(height: 16),
              TextButton.icon(
                onPressed: () async {
                  await PurchaseService.restore();
                  if (mounted) setState(() {});
                },
                icon: const Icon(Icons.restore),
                label: Text(l10n.premiumRestore),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// One line of "what the tier adds", with the free allowance beside it.
///
/// [free] is read from `PremiumLimits` rather than typed here, so changing a
/// number changes the paywall and the gate in the same commit.
class _LimitLine extends StatelessWidget {
  const _LimitLine({required this.icon, required this.text, this.free});

  final IconData icon;
  final String text;

  /// How many the free app gives, when the limit is a count. Null for the two
  /// lines that are on/off rather than counted.
  final int? free;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: theme.colorScheme.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: theme.textTheme.bodyMedium),
          ),
          if (free != null)
            Text(
              '$free',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
        ],
      ),
    );
  }
}

class _PlanTile extends StatelessWidget {
  const _PlanTile({
    required this.title,
    required this.price,
    required this.onTap,
    this.highlighted = false,
  });

  final String title;
  final String price;
  final VoidCallback onTap;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      color: highlighted
          ? theme.colorScheme.primaryContainer.withValues(alpha: 0.5)
          : null,
      child: ListTile(
        title: Text(title),
        trailing: Text(
          price,
          style: theme.textTheme.titleMedium,
        ),
        onTap: onTap,
      ),
    );
  }
}
