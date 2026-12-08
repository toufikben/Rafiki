import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';

/// Four static pages shown before the pet is created.
///
/// ## Why it is a separate screen, not a carousel on the pet picker
///
/// The first version of onboarding went straight to "choose a companion". A
/// person who had never seen the app was asked to name an animal before being
/// told what the animal does. These pages answer that question with literal
/// sentences and no promises: every line here names a feature that already
/// exists in this build and is reachable in two taps.
///
/// ## The discipline
///
/// - Four pages, one sentence each, no animation, no parallax, no bouncing
///   arrow (`AT-18`).
/// - One tap forward, one tap to skip. Back is the system back arrow; there is
///   no gesture-only path.
/// - No permissions, no sign-up, no purchase, no "personalise your experience"
///   quiz.
/// - Re-openable from Settings through [IntroScreen], so nothing here is the
///   only place a fact is written down.
class IntroScreen extends StatefulWidget {
  const IntroScreen({super.key, this.onFinished});

  /// Called when the person skips or finishes. When null the screen pops
  /// itself, which is what Settings wants; first-run supplies a callback that
  /// replaces it with the pet picker.
  final VoidCallback? onFinished;

  @override
  State<IntroScreen> createState() => _IntroScreenState();
}

class _IntroPage {
  const _IntroPage(this.titleKey, this.bodyKey, this.icon);

  final String titleKey;
  final String Function(AppLocalizations l10n) bodyKey;
  final IconData icon;
}

class _IntroScreenState extends State<IntroScreen> {
  int _page = 0;

  /// Bodies are resolved through getters so the localised strings stay in the
  /// ARB files where the encoding guard can see them.
  List<_IntroPage> _pages(AppLocalizations l10n) => <_IntroPage>[
        _IntroPage(l10n.introCard1Title, (l) => l.introCard1Body, Icons.chat),
        _IntroPage(
            l10n.introCard2Title, (l) => l.introCard2Body, Icons.history),
        _IntroPage(l10n.introCard3Title, (l) => l.introCard3Body, Icons.casino),
        _IntroPage(
            l10n.introCard4Title, (l) => l.introCard4Body, Icons.lock_outline),
      ];

  void _finish() {
    final onFinished = widget.onFinished;
    if (onFinished != null) {
      onFinished();
    } else if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  void _next(int count) {
    final l10n = AppLocalizations.of(context)!;
    final last = _pages(l10n).length - 1;
    if (_page + count > last) {
      _finish();
      return;
    }
    setState(() => _page += count);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final pages = _pages(l10n);
    final page = pages[_page];
    final last = _page == pages.length - 1;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.introTitle),
        automaticallyImplyLeading: widget.onFinished == null,
        actions: [
          TextButton(
            onPressed: _finish,
            child: Text(l10n.introSkip),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          // Scrollable, and the two `Spacer`s are gone: at the largest
          // accessibility font the title and body push this column past a
          // 360x800 phone (measured 327dp of overflow), and `Spacer` throws
          // inside a scroll view because the height is unbounded.
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const SizedBox(height: 24),
                Text(l10n.introSubtitle,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium),
                const SizedBox(height: 40),
                Icon(page.icon, size: 84, color: theme.colorScheme.primary),
                const SizedBox(height: 28),
                Text(page.titleKey,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall),
                const SizedBox(height: 16),
                Text(page.bodyKey(l10n),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyLarge),
                const SizedBox(height: 40),
                // The page dots used to sit in a Row that grew with the page
                // count; at 2x the icons are wider and the row overflowed by
                // 37dp. A Wrap drops to a second line instead of clipping.
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    for (var i = 0; i < pages.length; i++)
                      Icon(
                        i == _page ? Icons.circle : Icons.circle_outlined,
                        size: 10,
                        color: i == _page
                            ? theme.colorScheme.primary
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                  ],
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => _next(1),
                    child: Text(last ? l10n.introDone : l10n.introNext),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
