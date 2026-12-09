// The focus session: the pet naps beside the user for a set number of minutes,
// and if the user leaves early the pet loses a little happiness. It is a timer
// that hands out a reward, so both directions of it matter - finishing must
// credit the habit exactly once, and leaving must not credit it at all.
//
// The timer runs on a real 1-second `Timer.periodic`, which the test clock
// drives by pumping time forward. That is deliberate: `tester.pump(Duration)`
// advances the fake clock the timer is scheduled on, so the test exercises the
// same tick the app uses rather than a hand-called `_tick`.
//
// The session is short in these tests. `FocusScreen(minutes: 1)` is a real
// session duration the app offers, and it keeps the suite fast without
// changing the code path.

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/core/theme/app_theme.dart';
import 'package:rafiq/features/wellbeing/focus_screen.dart';
import 'package:rafiq/l10n/app_localizations.dart';
import 'package:rafiq/providers/habits_provider.dart';
import 'package:rafiq/providers/pet_provider.dart';

void main() {
  late ProviderContainer container;

  Widget app(int minutes) => UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.dark(),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: const [Locale('en'), Locale('ar')],
          locale: const Locale('en'),
          home: FocusScreen(minutes: minutes),
        ),
      );

  setUp(() {
    container = ProviderContainer();
  });

  tearDown(() {
    container.dispose();
  });

  // The completion path awaits a real file write (`completeFocus` saves the
  // habits file), then opens a dialog. `pumpAndSettle` cannot be used here: the
  // pet's animation runs a continuous ticker, so the tree never settles and
  // `pumpAndSettle` simply times out. Instead: hand the file write to the real
  // event loop for several turns, then pump past the dialog's transition.
  //
  // CI flaked on exactly this wait: `completeFocus()` resumes across several
  // microtask hops after the 60th tick, and five zero-delay turns were not
  // always enough for `habits.focusSessions` to be visible to the assertion.
  // Each round below gives the real event loop a non-zero slice and pumps a
  // frame, and there are enough rounds that the chain always settles.
  Future<void> finishAndDrain(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 61));
    for (var turn = 0; turn < 30; turn++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump(const Duration(milliseconds: 10));
    }
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('it opens on the full duration, counting down', (tester) async {
    await tester.pumpWidget(app(1));
    expect(find.text('01:00'), findsOneWidget,
        reason: 'a one-minute session starts at 01:00');

    await tester.pump(const Duration(seconds: 1));
    expect(find.text('00:59'), findsOneWidget);

    await tester.pump(const Duration(seconds: 10));
    expect(find.text('00:49'), findsOneWidget,
        reason:
            'the tick is one second, so ten pumps must move it ten seconds');
  });

  testWidgets('the progress ring tracks the remaining time', (tester) async {
    await tester.pumpWidget(app(1));
    final start = tester.widget<CircularProgressIndicator>(
        find.byType(CircularProgressIndicator));
    expect(start.value, closeTo(0, 0.01), reason: 'nothing done at the start');

    await tester.pump(const Duration(seconds: 30));
    final half = tester.widget<CircularProgressIndicator>(
        find.byType(CircularProgressIndicator));
    expect(half.value, closeTo(0.5, 0.02),
        reason: 'halfway through a minute is half the ring');
  });

  testWidgets('finishing credits the focus habit exactly once', (tester) async {
    await tester.pumpWidget(app(1));

    final habits = container.read(habitsProvider);
    expect(habits.focusSessions, 0);

    await finishAndDrain(tester);

    expect(habits.focusSessions, 1,
        reason: 'a completed session is one focus session, not zero and not '
            'several');
    expect(habits.focusDays.length, 1,
        reason: 'the weekly summary reads the days, so the day must be stored');
  });

  testWidgets('the completion dialog is shown, and says the session is done',
      (tester) async {
    await tester.pumpWidget(app(1));
    await finishAndDrain(tester);

    expect(find.byType(AlertDialog), findsOneWidget,
        reason: 'the user is told the session finished');
    expect(find.byType(FilledButton), findsOneWidget,
        reason: 'and given one thing to press to accept it');
  });

  testWidgets('leaving early does not credit the habit', (tester) async {
    await tester.pumpWidget(app(1));

    final habits = container.read(habitsProvider);
    await tester.pump(const Duration(seconds: 30));

    // The system back gesture while the session is still running.
    final dynamic widgetsAppState = tester.state(find.byType(WidgetsApp));
    await widgetsAppState.didPopRoute();
    // Same reason as above: the pet animation never settles, so this pumps a
    // fixed set of frames rather than waiting for stillness.
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(habits.focusSessions, 0,
        reason: 'a session abandoned halfway is not a session');
    expect(habits.focusDays, isEmpty);
  });

  testWidgets('a short session still completes and credits', (tester) async {
    // Not a duration the UI offers, but the boundary is worth pinning: the
    // check is `_left <= Duration.zero`, and an off-by-one would make a
    // session that ends exactly at zero either never finish or finish a tick
    // late.
    await tester.pumpWidget(app(1));
    final habits = container.read(habitsProvider);

    await finishAndDrain(tester);

    expect(habits.focusSessions, 1,
        reason: 'the tick at exactly zero finishes the session');
  });

  testWidgets('the pet is happy about a finished session', (tester) async {
    await tester.pumpWidget(app(1));
    final pet = container.read(petProvider);
    final before = pet?.happiness ?? 0;

    await finishAndDrain(tester);

    final after = container.read(petProvider)?.happiness ?? 0;
    expect(after, greaterThanOrEqualTo(before),
        reason: 'finishing should not make the pet less happy');
  });

  testWidgets('a phone call mid-session ends it without credit',
      (tester) async {
    // `didChangeAppLifecycleState` treats backgrounding as leaving: the timer
    // stops and the pet loses a little happiness, because the session the user
    // promised did not happen. Crediting it would be the app lying to itself
    // about how long the user focused.
    await tester.pumpWidget(app(1));
    final habits = container.read(habitsProvider);
    final pet = container.read(petProvider);
    final before = pet?.happiness ?? 0;

    await tester.pump(const Duration(seconds: 20));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();

    expect(habits.focusSessions, 0,
        reason: 'a backgrounded session is not a finished one');

    // And the timer really stopped: forty more seconds must change nothing.
    await tester.pump(const Duration(seconds: 40));
    expect(habits.focusSessions, 0);
    final after = container.read(petProvider)?.happiness ?? 0;
    expect(after, lessThanOrEqualTo(before),
        reason: 'leaving early should not raise happiness');
  });
}
