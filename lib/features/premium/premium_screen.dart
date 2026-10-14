import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/kids_mode.dart';
import '../../l10n/app_localizations.dart';
import '../../render/dog/pet_bed.dart';
import '../../services/purchase_service.dart';
import '../kids/parent_pin.dart';

/// Opens the AnimAi+ screen. In kids mode a parent PIN comes first: a child
/// never lands on a purchase screen alone. [reason] names what the user was
/// reaching for ("Royal velvet bed"), shown at the top.
Future<void> openPremium(BuildContext context, WidgetRef ref, {String? reason}) async {
  final kids = ref.read(kidsModeProvider);
  if (kids.enabled) {
    final l10n = AppLocalizations.of(context)!;
    final pin = await askParentPin(context, title: l10n.premiumParentPin);
    if (pin == null || !kids.verify(pin) || !context.mounted) return;
  }
  await Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => PremiumScreen(reason: reason)),
  );
}

/// AnimAi+ paywall: what you get (real, drawn), two plans, restore, honest
/// errors.
class PremiumScreen extends StatefulWidget {
  const PremiumScreen({super.key, this.reason});

  /// The locked thing that brought the user here, if any.
  final String? reason;

  @override
  State<PremiumScreen> createState() => _PremiumScreenState();
}

class _PremiumScreenState extends State<PremiumScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _clock =
      AnimationController(vsync: this, duration: const Duration(seconds: 60))..repeat();

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final lifetime = PurchaseService.productFor(PurchaseService.premiumId);
    final monthly = PurchaseService.productFor(PurchaseService.monthlyId);
    const gold = Color(0xFFFFC94A);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.premiumTitle)),
      body: StreamBuilder<bool>(
        stream: PurchaseService.entitlementChanges,
        initialData: PurchaseService.isPremium,
        builder: (context, snapshot) {
          final premium = snapshot.data ?? false;
          return ListView(
            // Clear of the system navigation bar.
            padding: EdgeInsets.fromLTRB(20, 20, 20, 28 + MediaQuery.paddingOf(context).bottom),
            children: [
              if (widget.reason != null && !premium)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    l10n.premiumUnlockReason(widget.reason!),
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: gold, fontWeight: FontWeight.w700, fontSize: 16),
                  ),
                ),
              // The royal bed and its sparkle: the kind of thing AnimAi+ adds.
              SizedBox(
                height: 110,
                child: CustomPaint(painter: _HeroPainter(_clock)),
              ),
              const SizedBox(height: 8),
              Text(
                l10n.premiumSubtitle,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 16),
              for (final (icon, text) in [
                (Icons.block_rounded, l10n.premiumPerkNoAds),
                (Icons.auto_awesome, l10n.premiumPerkTreats),
                (Icons.bed_rounded, l10n.premiumPerkBeds),
                (Icons.workspace_premium_rounded, l10n.premiumPerkOutfits),
                (Icons.favorite_rounded, l10n.premiumPerkSupport),
              ])
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    children: [
                      Icon(icon, color: gold, size: 22),
                      const SizedBox(width: 12),
                      Expanded(child: Text(text, style: const TextStyle(fontSize: 15))),
                    ],
                  ),
                ),
              const SizedBox(height: 20),
              if (premium)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.check_circle, color: Colors.greenAccent),
                    title: Text(l10n.premiumActive),
                  ),
                )
              else if (!PurchaseService.isAvailable)
                Text(l10n.premiumUnavailable, textAlign: TextAlign.center)
              else ...[
                if (lifetime != null)
                  _PlanTile(
                    title: l10n.premiumLifetime,
                    subtitle: l10n.premiumLifetimeNote,
                    badge: l10n.premiumBestValue,
                    price: lifetime.price,
                    highlighted: true,
                    onTap: () => PurchaseService.buy(lifetime.id),
                  ),
                if (monthly != null)
                  _PlanTile(
                    title: l10n.premiumMonthly,
                    subtitle: l10n.premiumMonthlyNote,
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
              if (!premium)
                Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: Text(
                    l10n.devBachelorFooter,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white60, fontStyle: FontStyle.italic, height: 1.4),
                  ),
                ),
              const SizedBox(height: 16),
              TextButton.icon(
                onPressed: () async {
                  final messenger = ScaffoldMessenger.of(context);
                  final restored = await PurchaseService.restore();
                  if (!mounted) return;
                  setState(() {});
                  messenger.showSnackBar(SnackBar(
                    duration: const Duration(seconds: 6),
                    content: Text(restored ? l10n.premiumRestored : l10n.premiumNothingToRestore),
                  ));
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

class _HeroPainter extends CustomPainter {
  _HeroPainter(this.clock) : super(repaint: clock);
  final AnimationController clock;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(size.width / 2, size.height * 0.7);
    canvas.scale(0.7);
    final time = clock.value * 60;
    BedPainter.paint(canvas, DogBed.royal, halfWidth: 120, time: time);
    BedPainter.paint(canvas, DogBed.royal, halfWidth: 120, time: time, front: true);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_HeroPainter old) => false;
}

class _PlanTile extends StatelessWidget {
  const _PlanTile({
    required this.title,
    required this.price,
    required this.onTap,
    this.subtitle,
    this.badge,
    this.highlighted = false,
  });
  final String title;
  final String? subtitle;
  final String? badge;
  final String price;
  final VoidCallback onTap;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    const gold = Color(0xFFFFC94A);
    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: highlighted ? const BorderSide(color: gold, width: 2) : BorderSide.none,
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        title: Row(
          children: [
            Flexible(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w700))),
            if (badge != null) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(color: gold, borderRadius: BorderRadius.circular(6)),
                child: Text(badge!,
                    style: const TextStyle(fontSize: 11, color: Colors.black, fontWeight: FontWeight.w800)),
              ),
            ],
          ],
        ),
        subtitle: subtitle == null ? null : Text(subtitle!),
        trailing: Text(price, style: const TextStyle(fontSize: 18)),
        onTap: onTap,
      ),
    );
  }
}
