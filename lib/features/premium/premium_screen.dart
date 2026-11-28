import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../services/purchase_service.dart';

/// AnimAi+ paywall: two plans, restore, honest errors.
class PremiumScreen extends StatefulWidget {
  const PremiumScreen({super.key});

  @override
  State<PremiumScreen> createState() => _PremiumScreenState();
}

class _PremiumScreenState extends State<PremiumScreen> {
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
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
                style: Theme.of(context).textTheme.titleMedium,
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
    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: highlighted
            ? const BorderSide(color: Color(0xFFFFC94A), width: 2)
            : BorderSide.none,
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        trailing: Text(price, style: const TextStyle(fontSize: 18)),
        onTap: onTap,
      ),
    );
  }
}
