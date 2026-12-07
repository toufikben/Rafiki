import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../providers/shell_tab.dart';
import '../chat/chat_screen.dart';
import '../home/home_screen.dart';
import '../settings/more_screen.dart';
import '../wellbeing/calm_screen.dart';
import '../wellbeing/wellbeing_screen.dart';

/// The five places the app has.
///
/// The old home screen carried five icons in its app bar - sun, wardrobe,
/// chat, settings - and buried every calm tool behind "My day" and a modal
/// sheet. On a phone that is a title narrowed to nothing and a breathing
/// exercise three taps away. Here each destination is a place, the labels are
/// always visible, and nothing is hidden behind an unlabelled icon.
///
/// The tabs are deliberately five and not six: a sixth destination on a 360 dp
/// phone leaves 60 dp per label, and Arabic labels are longer than English
/// ones. Settings, the brain, the wardrobe and premium live under "More",
/// which is one more tap but never a guess.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key, this.pages});

  /// Test seam: lets a widget test replace the five real screens without
  /// building the pet, the database or the model registry. Production always
  /// passes null and gets the real pages.
  final List<Widget>? pages;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  int _index = 0;

  /// A tab is built the first time it is opened, then kept alive. Building all
  /// five on launch would run the chat's model probe and the day screen's
  /// habits query before the person has asked for either. Disposing them on
  /// leave would throw away a half-written chat message.
  final Set<int> _visited = {0};

  late final List<Widget> _pages = widget.pages ??
      const [
        HomeScreen(),
        ChatScreen(),
        CalmScreen(),
        WellbeingScreen(),
        MoreScreen(),
      ];

  void _select(int index) {
    if (index == _index) return;
    // onPopInvokedWithResult can fire while the shell is already being
    // torn down (kids-mode switch swaps `home`). Reading the container then
    // either throws or writes state nobody will see.
    if (!mounted) return;
    setState(() {
      _index = index;
      _visited.add(index);
    });
    ref.read(shellTabProvider.notifier).state = index;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return PopScope(
      // Back returns to the pet before it leaves the app. The system back
      // gesture on a tab that is not Home used to close the whole app, which
      // on a phone with gesture navigation is one careless swipe.
      canPop: _index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _index != 0) _select(0);
      },
      child: Scaffold(
        // The tab screens are Scaffolds too, and each one already lifts its
        // own input above the keyboard. Resizing here as well would shrink the
        // body twice and leave the chat input floating over the nav bar.
        resizeToAvoidBottomInset: false,
        body: Stack(
          children: [
            for (var i = 0; i < _pages.length; i++)
              if (_visited.contains(i))
                Offstage(
                  offstage: i != _index,
                  child: TickerMode(
                    enabled: i == _index,
                    child: _pages[i],
                  ),
                ),
          ],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: _select,
          destinations: [
            NavigationDestination(
              icon: const Icon(Icons.pets_outlined),
              selectedIcon: const Icon(Icons.pets_rounded),
              label: l10n.navHome,
            ),
            NavigationDestination(
              icon: const Icon(Icons.chat_bubble_outline_rounded),
              selectedIcon: const Icon(Icons.chat_bubble_rounded),
              label: l10n.navTalk,
            ),
            NavigationDestination(
              icon: const Icon(Icons.self_improvement_outlined),
              selectedIcon: const Icon(Icons.self_improvement_rounded),
              label: l10n.navCalm,
            ),
            NavigationDestination(
              icon: const Icon(Icons.wb_sunny_outlined),
              selectedIcon: const Icon(Icons.wb_sunny_rounded),
              label: l10n.navDay,
            ),
            NavigationDestination(
              icon: const Icon(Icons.more_horiz_rounded),
              selectedIcon: const Icon(Icons.more_horiz_rounded),
              label: l10n.navMore,
            ),
          ],
        ),
      ),
    );
  }
}
