import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/features/kids/routine_screen.dart';
import 'package:rafiq/features/kids/visual_routine.dart';
import 'package:rafiq/l10n/app_localizations.dart';

/// The screen against a clock that cannot move.
///
/// Every test injects both the routine and the clock: this file is about what
/// gets drawn for a given minute, and a test that reads the real clock passes or
/// fails depending on when it runs.
///
/// The timer is started by [RoutineScreen] and never fires here — a one-minute
/// period is longer than any of these tests, which is exactly why the screen
/// takes a clock at all.
final _routine = Routine.from(const [
  RoutineStep(id: 'wake', symbol: '🌅', minutes: 600, length: 10),
  RoutineStep(id: 'wash', symbol: '🚿', minutes: 610, length: 20),
  RoutineStep(id: 'dinner', symbol: '🍽️', minutes: 630, length: 30),
]);

Widget _wrap(int minute) => ProviderScope(
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: RoutineScreen(routine: _routine, clock: () => minute),
      ),
    );

Future<void> _pump(WidgetTester tester, int minute) async {
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(_wrap(minute));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('the step happening now is the big one', (tester) async {
    await _pump(tester, 615);

    final l10n = AppLocalizations.of(
      tester.element(find.byType(RoutineScreen)),
    )!;
    // `wash` covers 610..630, so it is the current step and its picture is the
    // largest thing on screen.
    expect(find.text(l10n.routineWash), findsWidgets);
    // The clock is stated rather than implied.
    expect(find.text('10:15'), findsOneWidget);
  });

  testWidgets('a step with a length shows what is left of it', (tester) async {
    await _pump(tester, 615);

    final l10n = AppLocalizations.of(
      tester.element(find.byType(RoutineScreen)),
    )!;
    // 615 is half way from 610 to 630.
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(find.text(l10n.routineMinutesLeft(25)), findsNothing,
        reason: 'the bar is at the half way point, so 15 is left, not 25');
    expect(find.text(l10n.routineMinutesLeft(15)), findsOneWidget);
  });

  testWidgets('the bar is at the right fraction, not just present',
      (tester) async {
    await _pump(tester, 620);

    final bar = tester.widget<LinearProgressIndicator>(
      find.byType(LinearProgressIndicator),
    );
    // 620 of 610..630 is exactly half.
    expect(bar.value, closeTo(0.5, 0.001));
  });

  testWidgets('the next step is named so waiting has a shape', (tester) async {
    await _pump(tester, 615);

    final l10n = AppLocalizations.of(
      tester.element(find.byType(RoutineScreen)),
    )!;
    expect(find.text(l10n.routineThen(l10n.routineDinner)), findsOneWidget);
  });

  testWidgets('a gap says so instead of pretending something happens',
      (tester) async {
    // 610 is the end of `wake` and the start of `wash`; use a routine with a
    // real gap instead so the state is the one under test.
    final gapped = Routine.from(const [
      RoutineStep(id: 'wake', symbol: '🌅', minutes: 600, length: 10),
      RoutineStep(id: 'dinner', symbol: '🍽️', minutes: 640, length: 30),
    ]);
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: RoutineScreen(routine: gapped, clock: () => 620),
      ),
    ));
    await tester.pumpAndSettle();

    final l10n = AppLocalizations.of(
      tester.element(find.byType(RoutineScreen)),
    )!;
    expect(find.text(l10n.routineGap), findsOneWidget);
    // And the next thing is still named, so the gap is not a dead end.
    expect(find.text(l10n.routineDinner), findsWidgets);
  });

  testWidgets('the strip shows three pictures and marks the current one',
      (tester) async {
    await _pump(tester, 615);

    // Previous, current, next — the strip's whole job.
    expect(find.text('🌅'), findsWidgets);
    expect(find.text('🚿'), findsWidgets);
    expect(find.text('🍽️'), findsWidgets);
    // The current tile is the only one with a border; the strip marks it
    // rather than relying on position alone.
    final bordered = tester
        .widgetList<Container>(find.byType(Container))
        .where((c) {
      final decoration = c.decoration;
      return decoration is BoxDecoration && decoration.border != null;
    });
    expect(bordered, hasLength(1));
  });

  testWidgets('after the last step the day is declared done', (tester) async {
    await _pump(tester, 900);

    final l10n = AppLocalizations.of(
      tester.element(find.byType(RoutineScreen)),
    )!;
    expect(find.text(l10n.routineDone), findsOneWidget);
    // Nothing to do, and said as such rather than with a checklist.
    expect(find.text(l10n.routineNoScore), findsOneWidget);
  });

  testWidgets('before the first step, the first one is named as next',
      (tester) async {
    await _pump(tester, 500);

    final l10n = AppLocalizations.of(
      tester.element(find.byType(RoutineScreen)),
    )!;
    expect(find.text(l10n.routineGap), findsOneWidget);
    expect(find.text(l10n.routineWake), findsWidgets);
  });

  testWidgets('the screen never asks for a score', (tester) async {
    await _pump(tester, 615);

    final l10n = AppLocalizations.of(
      tester.element(find.byType(RoutineScreen)),
    )!;

    // Asserted against what a counter would look like, not against the word
    // "score": the disclaimer itself says "no score, no streak", so searching
    // for that word finds the promise and fails on it. A percentage, a badge, a
    // progress ring or a checklist tile are the things that would actually
    // turn a map into a game.
    expect(find.textContaining('%'), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byType(Badge), findsNothing);
    expect(find.byType(Checkbox), findsNothing);

    // And the promise is on screen, so the absence above is stated rather than
    // merely true.
    expect(find.text(l10n.routineNoScore), findsOneWidget);
  });

  testWidgets('nothing overflows on a small screen', (tester) async {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_wrap(615));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('the minute timer is cancelled when the screen goes',
      (tester) async {
    // With an injected clock there is no timer to leak — this test exists to
    // hold that decision in place. A `Timer.periodic` beside an injected clock
    // makes `pumpAndSettle` spin forever under the fake clock, which turns a
    // hanging test into a hanging suite.
    await _pump(tester, 615);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
