import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../providers/pet_provider.dart';
import '../../services/system_service.dart';
import '../../wellbeing/crisis_guard.dart';
import 'breathing_screen.dart';
import 'grounding_screen.dart';

/// "You are not alone": real people to reach first, then the calm tools.
///
/// Opened from the chat when a message sounds like danger, and from the
/// calm corner. Nothing here is decided by the model.
class SupportScreen extends ConsumerWidget {
  const SupportScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final name = ref.watch(petProvider.select((p) => p?.name)) ?? '';
    final country = SystemService.country;
    final emergency = HelpLines.emergencyFor(country);
    final lines = HelpLines.supportFor(country);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.supportTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            l10n.supportIntro(name),
            style: const TextStyle(fontSize: 16, height: 1.45),
          ),
          const SizedBox(height: 16),
          Card(
            color: const Color(0xFF5B2E3A),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    l10n.supportEmergency(emergency),
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 16),
                  ),
                  const SizedBox(height: 10),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFFF6B6B),
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.call),
                    label: Text(l10n.supportCall(emergency)),
                    onPressed: () => SystemService.dial(emergency),
                  ),
                ],
              ),
            ),
          ),
          for (final line in lines)
            Card(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18)),
              child: ListTile(
                leading: const Icon(Icons.support_agent_rounded),
                title: Text(line.label),
                subtitle: Text(line.number),
                trailing: const Icon(Icons.call_outlined),
                onTap: () => SystemService.dial(line.number),
              ),
            ),
          Card(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            child: ListTile(
              leading: const Icon(Icons.public_rounded),
              title: Text(l10n.supportDirectory),
              subtitle: const Text(HelpLines.directoryUrl),
              trailing: const Icon(Icons.open_in_new),
              onTap: () => SystemService.openUrl(HelpLines.directoryUrl),
            ),
          ),
          const SizedBox(height: 4),
          Text(l10n.supportTrusted,
              style: const TextStyle(color: Colors.white70)),
          const Divider(height: 32),
          Text(
            l10n.calmTitle,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.air_rounded, color: Color(0xFF6EC6FF)),
            title: Text(l10n.breathTitle(name)),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const BreathingScreen()),
            ),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.spa_rounded, color: Color(0xFF9BE15D)),
            title: Text(l10n.groundTitle),
            subtitle: Text(l10n.groundSubtitle),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const GroundingScreen()),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            l10n.supportDisclaimer(name),
            style: const TextStyle(color: Colors.white54, fontSize: 12),
          ),
        ],
      ),
    );
  }
}
