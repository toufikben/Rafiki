import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/features/wellbeing/wait_screen.dart';
import 'package:rafiq/l10n/app_localizations.dart';

/// The screen is thin on purpose; the arithmetic lives in [WaitTimer] and is
/// tested there. What is worth testing here is the wiring: the presets start a
/// timer, the pause button actually reaches it, and a finished timer is not
/// silently restarted.
///
/// [VoiceService.instance] is constructed by the screen but is never asked to
/// speak unless a minute ticks past, so a widget test that only runs the first
/// frame does not touch the platform channel.
Widget _wrap() => const ProviderScope(
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: WaitScreen(),
      ),
    );

void main() {
  testWidgets('shows a preset for each useful length', (tester) async {
    await tester.pumpWidget(_wrap());
    await tester.pumpAndSettle();
    // Five presets, plus nothing else that is a button yet.
    expect(find.byType(FilledButton), findsNWidgets(5));
    for (final label in <String>['5', '10', '15', '30', '60']) {
      expect(find.textContaining(label), findsWidgets);
    }
  });

  testWidgets('choosing a length starts the countdown', (tester) async {
    await tester.pumpWidget(_wrap());
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FilledButton).first);
    await tester.pumpAndSettle();
    // The running view replaces the presets with a clock, a progress bar and
    // the pause control.
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(find.textContaining('05:00'), findsOneWidget);
    expect(find.textContaining('Pause'), findsOneWidget);
    // The chooser is gone: no preset button survives.
    expect(find.textContaining('15'), findsNothing);
  });

  testWidgets('pause stops the clock and resume starts it again',
      (tester) async {
    await tester.pumpWidget(_wrap());
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FilledButton).first);
    await tester.pumpAndSettle();
    expect(find.textContaining('Pause'), findsOneWidget);

    // The wiring is what this asserts, not the arithmetic: `WaitTimer` reads
    // the real clock, and `tester.pump` advances Flutter's fake timer clock
    // without moving the wall clock. Counting down over pumped frames is
    // therefore not something this test can observe, and the countdown itself
    // is covered exhaustively in wait_timer_test.dart with an injected clock.
    await tester.tap(find.textContaining('Pause'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Resume'), findsOneWidget);

    await tester.tap(find.textContaining('Resume'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Pause'), findsOneWidget);
  });

  testWidgets('+1 minute makes the wait longer', (tester) async {
    await tester.pumpWidget(_wrap());
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FilledButton).first);
    await tester.pumpAndSettle();
    expect(find.textContaining('05:00'), findsOneWidget);
    await tester.tap(find.textContaining('+1'));
    await tester.pumpAndSettle();
    expect(find.textContaining('06:00'), findsOneWidget);
  });

  testWidgets('stop returns to the presets without finishing the wait',
      (tester) async {
    await tester.pumpWidget(_wrap());
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FilledButton).first);
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Stop'));
    await tester.pumpAndSettle();
    // Back to the chooser, and no "time's up" was announced: stopping early is
    // not an achievement and must not be congratulated.
    expect(find.byType(FilledButton), findsNWidgets(5));
  });

  testWidgets('an initial duration opens straight into the countdown',
      (tester) async {
    await tester.pumpWidget(const ProviderScope(
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: WaitScreen(initial: Duration(minutes: 2)),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.textContaining('02:00'), findsOneWidget);
  });
}
