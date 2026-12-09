// The grounding screen walks a person through 5-4-3-2-1: five things you can
// see, four you can touch, three you can hear, two you can smell, one you can
// taste. It is the screen a panicking person is sent to, and the only thing it
// has to do is keep count honestly - tap the dots in order, and after the right
// number it moves on by itself.
//
// Two failure modes matter more than the rest, and neither is visible in a
// screenshot:
//
//   - Finishing before the person is actually done. A tool that declares them
//     finished at step three has dropped them while they are still panicking.
//   - Advancing on the wrong tap. The dots must be tapped in order, and an
//     out-of-order tap must not be counted.
//
// The taps go through the real widgets, found by type and tapped at their own
// position, so the test exercises the `onTap` a finger reaches rather than
// calling `_tap` directly.
//
// The dots are counted inside the `Wrap` rather than by bare `GestureDetector`:
// `OutlinedButton` builds its own `GestureDetector` internally, so the done
// state would otherwise be counted as still having a dot.

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/core/theme/app_theme.dart';
import 'package:rafiq/features/wellbeing/grounding_screen.dart';
import 'package:rafiq/l10n/app_localizations.dart';

void main() {
  Widget app() => ProviderScope(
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
          home: const GroundingScreen(),
        ),
      );

  // The dots, and only the dots: the `GestureDetector`s whose parent is the
  // tap `Wrap`. The done-state button is outside it.
  Finder dots() => find.descendant(
        of: find.byType(Wrap),
        matching: find.byType(GestureDetector),
      );

  int dotCount(WidgetTester tester) => dots().evaluate().length;

  Future<void> tapDot(WidgetTester tester, int index) async {
    expect(dots().evaluate().length, greaterThan(index),
        reason: 'there is no dot $index to tap');
    await tester.tap(dots().at(index));
    await tester.pump();
  }

  // Each completed step advances after a short delay so the last tap is
  // visible before the screen changes. 600 ms covers the screen's 550 ms.
  Future<void> settleStep(WidgetTester tester) async {
    await tester.pump(const Duration(milliseconds: 600));
  }

  Future<void> finishStep(WidgetTester tester, int count) async {
    for (var i = 0; i < count; i++) {
      await tapDot(tester, i);
    }
    await settleStep(tester);
  }

  testWidgets('the screen opens on five things to see', (tester) async {
    await tester.pumpWidget(app());
    expect(dotCount(tester), 5, reason: '5-4-3-2-1 starts at five');
    expect(find.byType(OutlinedButton), findsNothing,
        reason: 'the done state has not been reached');
  });

  testWidgets('each step asks for one fewer, and advances only when full',
      (tester) async {
    await tester.pumpWidget(app());

    for (final expected in [5, 4, 3, 2]) {
      expect(dotCount(tester), expected,
          reason: 'the step that asks for $expected showed a different count');

      // One short of the count: still on this step.
      for (var i = 0; i < expected - 1; i++) {
        await tapDot(tester, i);
      }
      await settleStep(tester);
      expect(dotCount(tester), expected,
          reason: 'finishing only ${expected - 1} of $expected advanced early');

      // The final tap: now it moves on.
      await tapDot(tester, expected - 1);
      await settleStep(tester);
      expect(dotCount(tester), expected - 1,
          reason: 'finishing $expected did not move to the next step');
    }
  });

  testWidgets('tapping out of order is refused', (tester) async {
    await tester.pumpWidget(app());

    await finishStep(tester, 5);
    expect(dotCount(tester), 4);

    // The next dot to tap is index 0. Tapping a later one must not count.
    await tapDot(tester, 1);
    await settleStep(tester);
    expect(dotCount(tester), 4,
        reason: 'an out-of-order tap advanced the step');
  });

  testWidgets('it does not finish before the last step is done',
      (tester) async {
    await tester.pumpWidget(app());

    for (final count in [5, 4, 3, 2]) {
      await finishStep(tester, count);
    }
    // One thing left to taste, and the screen is still asking.
    expect(dotCount(tester), 1, reason: 'one thing left to taste');
    expect(find.byType(OutlinedButton), findsNothing,
        reason: 'the screen declared itself done with one step remaining');
  });

  testWidgets('finishing the fifth step leaves the counting behind',
      (tester) async {
    await tester.pumpWidget(app());

    for (final count in [5, 4, 3, 2, 1]) {
      await finishStep(tester, count);
    }

    expect(dotCount(tester), 0,
        reason: 'the done state should not still be asking for taps');
    expect(find.byType(Wrap), findsNothing,
        reason: 'the tap row is gone once there is nothing left to count');
    expect(find.byType(OutlinedButton), findsOneWidget,
        reason: 'the done state offers the way onward');
    // And pumping again must not throw: completion touches the pet provider.
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('leaving and returning starts the sequence over', (tester) async {
    await tester.pumpWidget(app());

    await finishStep(tester, 5);
    expect(dotCount(tester), 4);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(app());
    expect(dotCount(tester), 5,
        reason: 'a new visit starts at five, not where the last one stopped');
  });
}
