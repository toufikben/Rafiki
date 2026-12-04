import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import 'premium_screen.dart';

/// The one dialog a person sees when they reach something AnimAi+ holds.
///
/// Deliberately not a modal sheet with a price grid, not a countdown, and not a
/// "limited offer". Someone who taps a limit has already been told what the app
/// does; the only useful thing left is to name the limit once and get out of the
/// way. "Not now" is the first button, not the second, because it is the answer
/// most people will give and it should not look like the wrong one.
///
/// Returns true if the person chose to look at the plans, so the caller can push
/// [PremiumScreen] itself rather than this file growing a second paywall.
Future<bool> showPremiumLimitSheet(
  BuildContext context, {
  required String feature,
}) async {
  final l10n = AppLocalizations.of(context)!;
  final answer = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(l10n.premiumLimitSheetTitle),
      content: Text(l10n.premiumLimitSheetBody(feature)),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(l10n.premiumNotNow),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(l10n.premiumSeePlans),
        ),
      ],
    ),
  );
  return answer ?? false;
}

/// Opens the paywall if the person asked for it, and does nothing otherwise.
///
/// Every gate in the app calls this instead of building its own dialog, so the
/// wording and the tone cannot drift apart screen by screen.
Future<void> offerPremium(
  BuildContext context, {
  required String feature,
}) async {
  final wantsPlans = await showPremiumLimitSheet(context, feature: feature);
  if (!wantsPlans || !context.mounted) return;
  await Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => const PremiumScreen()),
  );
}
