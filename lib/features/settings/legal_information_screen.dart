import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';

/// Plain-language privacy and terms, in the user's language, describing what
/// the app actually does (including what the ads SDK collects).
class LegalInformationScreen extends StatelessWidget {
  const LegalInformationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final sections = <(IconData, String, String)>[
      (Icons.phone_android, l10n.legalOnDeviceTitle, l10n.legalOnDeviceBody),
      (Icons.mic_none, l10n.legalVoiceTitle, l10n.legalVoiceBody),
      (
        Icons.record_voice_over_rounded,
        l10n.legalSpeechTitle,
        l10n.legalSpeechBody
      ),
      (Icons.campaign_outlined, l10n.legalAdsTitle, l10n.legalAdsBody),
      (Icons.psychology_outlined, l10n.legalModelsTitle, l10n.legalModelsBody),
      (Icons.delete_outline, l10n.legalDeleteTitle, l10n.legalDeleteBody),
      (Icons.gavel_outlined, l10n.legalTermsTitle, l10n.legalTermsBody),
    ];
    return Scaffold(
      appBar: AppBar(title: Text(l10n.legalTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          for (final (icon, title, body) in sections)
            Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(icon, color: const Color(0xFFFFB870)),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            title,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(body, style: const TextStyle(height: 1.45)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
