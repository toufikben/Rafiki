import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../config/release_config.dart';
import '../../l10n/app_localizations.dart';
import '../../services/system_service.dart';
import '../../social/qr_view.dart';

/// The app's own Play listing, as text someone can copy and a code someone
/// can scan from a second phone.
///
/// ## Why it is in Settings and not in a share sheet
///
/// A share sheet opens, then disappears; there is no way to show the QR code
/// to a person standing next to you. This card is deliberately always visible:
/// the link is selectable text, the QR is drawn from the same string, and both
/// actions do one thing each. Nothing here opens the Play Store on tap — a
/// person who wants that can use the explicit button.
class StoreLinkCard extends StatefulWidget {
  const StoreLinkCard({super.key});

  @override
  State<StoreLinkCard> createState() => _StoreLinkCardState();
}

class _StoreLinkCardState extends State<StoreLinkCard> {
  bool _copied = false;

  Future<void> _copy(String url) async {
    await Clipboard.setData(ClipboardData(text: url));
    if (!mounted) return;
    setState(() => _copied = true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final url = ReleaseConfig.storeUrl;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.storefront_outlined),
              title: Text(l10n.storeLinkTitle),
              subtitle: Text(l10n.storeLinkBody),
            ),
            if (url.trim().isEmpty)
              Text(l10n.storeLinkUnavailable,
                  textAlign: TextAlign.center, style: theme.textTheme.bodySmall)
            else ...[
              QrView(data: url, size: 180),
              const SizedBox(height: 12),
              // Selectable, not a button: a person may want only part of it,
              // or may want to paste it into a note rather than a chat.
              SelectableText(
                url,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => _copy(url),
                    icon: const Icon(Icons.copy_all_outlined),
                    label: Text(
                        _copied ? l10n.storeLinkCopied : l10n.storeLinkCopy),
                  ),
                  const SizedBox(width: 10),
                  FilledButton.icon(
                    onPressed: () => SystemService.openUrl(url),
                    icon: const Icon(Icons.open_in_new),
                    label: Text(l10n.storeLinkOpen),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
