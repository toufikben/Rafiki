import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/features/kids/routine_editor_screen.dart';
import 'package:rafiq/features/kids/routine_store.dart';
import 'package:rafiq/l10n/app_localizations.dart';

/// `AUTISM.md` `AT-09`, the editor.
///
/// These tests are about what the screen *offers* and what it *refuses*, not
/// about layout: the row that mattered was "editable by the parent", so the
/// interesting cases are the vocabulary being closed and the empty day being
/// rejected.
///
/// Every test injects nothing but pumps the screen; the store falls back to the
/// default day when there is no database, which is exactly the behaviour a fresh
/// install needs and is safe to exercise here.
void main() {
  Future<AppLocalizations> boot(WidgetTester tester) async {
    // Tall enough that all seven rows are built. A `ListView` child below the
    // fold is never constructed, so `find.text` would fail on a correct screen.
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const MaterialApp(
        locale: Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: RoutineEditorScreen(),
      ),
    );
    // The screen loads the stored day in `initState`; two plain pumps settle
    // the future without `pumpAndSettle`, which never returns over real file
    // I/O with a fake clock.
    await tester.pump();
    await tester.pump();
    return AppLocalizations.delegate.load(const Locale('en'));
  }

  testWidgets('it offers exactly the seven steps the app can name', (
    tester,
  ) async {
    final l10n = await boot(tester);
    // The vocabulary is closed on purpose: `_stepLabel` resolves a word per id,
    // so an eighth row would draw a raw machine string at a child.
    for (final label in [
      l10n.routineWake,
      l10n.routineWash,
      l10n.routineBreakfast,
      l10n.routineTeeth,
      l10n.routineOutside,
      l10n.routineDinner,
      l10n.routineBed,
    ]) {
      expect(find.text(label), findsOneWidget, reason: 'missing row: $label');
    }
    expect(RoutineStore.knownIds, hasLength(7));
  });

  testWidgets('the default day opens with every step switched on', (
    tester,
  ) async {
    await boot(tester);
    final switches = tester.widgetList<Switch>(find.byType(Switch));
    expect(switches, hasLength(7));
    expect(switches.every((s) => s.value), isTrue);
  });

  testWidgets('turning a step off keeps its time for later', (tester) async {
    // The behaviour `routineEditExplain` promises: hiding a step is not
    // forgetting it, so switching it back on returns the time you picked.
    await boot(tester);
    final first = find.byType(Switch).first;
    final before = tester.widget<Switch>(first).value;
    expect(before, isTrue);

    await tester.tap(first);
    await tester.pump();
    expect(tester.widget<Switch>(find.byType(Switch).first).value, isFalse);

    // The row is still there, and its time button is disabled rather than gone.
    final buttons = tester.widgetList<TextButton>(find.byType(TextButton));
    expect(buttons.any((b) => b.onPressed == null), isTrue);

    await tester.tap(find.byType(Switch).first);
    await tester.pump();
    expect(tester.widget<Switch>(find.byType(Switch).first).value, isTrue);
  });

  testWidgets('it refuses to save a day with nothing in it', (tester) async {
    // An empty routine is a valid `Routine` and a cruel one: the strip would
    // say the day is over at breakfast. The screen refuses rather than saves.
    final l10n = await boot(tester);

    // Indexed, not `.first`: the rows are ordered by time, so turning one off
    // does not move it and `.first` would be the *same* switch every iteration —
    // toggling `wake` on and off seven times and leaving the other six on.
    final count = tester.widgetList<Switch>(find.byType(Switch)).length;
    expect(count, 7);
    for (var i = 0; i < count; i++) {
      final target = find.byType(Switch).at(i);
      if (tester.widget<Switch>(target).value) {
        await tester.tap(target);
        await tester.pump();
      }
    }
    expect(
      tester.widgetList<Switch>(find.byType(Switch)).every((s) => !s.value),
      isTrue,
      reason: 'all seven must be off before save is a real test of the refusal',
    );

    await tester.tap(find.widgetWithText(TextButton, l10n.save));
    await tester.pump();

    // Still on the screen, with the reason shown.
    expect(find.byType(RoutineEditorScreen), findsOneWidget);
    expect(find.text(l10n.routineNeedsOneStep), findsOneWidget);
  });

  testWidgets('a reset is offered, and it is described as a suggestion', (
    tester,
  ) async {
    // "Back to the suggested day" rather than "delete", because the default is
    // not the right answer — it is the starting one.
    final l10n = await boot(tester);
    expect(find.text(l10n.routineResetDefault), findsOneWidget);
    expect(find.text(l10n.routineResetExplain), findsOneWidget);
  });

  testWidgets('rows are ordered by their time, not by the id list', (
    tester,
  ) async {
    // The parent changes times on a screen that is already built, so the order
    // must follow the clock. `wake` (06:30) is above `bed` (20:30) in the
    // default, and that is the assertion.
    final l10n = await boot(tester);
    final wake = tester.getTopLeft(find.text(l10n.routineWake)).dy;
    final bed = tester.getTopLeft(find.text(l10n.routineBed)).dy;
    expect(wake, lessThan(bed));
  });
}
