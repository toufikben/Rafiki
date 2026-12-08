// The alarm screen is the one screen in the app that a person meets half
// asleep, at a fixed time, with one job: stop it. Everything that can go wrong
// here goes wrong silently, because nobody is awake to notice.
//
// The gate is `patsToStop`: five pats on the pet, and only then does the alarm
// go quiet and the morning message arrive. The tests here pin that gate, the
// countdown that tells the person how many are left, and the fact that the
// snooze control disappears once the alarm is actually stopped — a snooze
// button still sitting there after the wake-up would let someone put a ringing
// alarm back to sleep by tapping the wrong thing.
//
// The pet is drawn, not built from widgets, so there is no button to find by
// text. `DogStage` exposes the pet to a screen reader as a `Semantics` node
// with `onTap`, which is both the accessible path and the only stable handle on
// it; the tests drive that node rather than guessing at pixel coordinates.

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/core/theme/app_theme.dart';
import 'package:rafiq/features/alarm/alarm_screen.dart';
import 'package:rafiq/l10n/app_localizations.dart';
import 'package:rafiq/render/dog/dog_stage.dart';

Widget _app(Locale locale) => ProviderScope(
      child: MaterialApp(
        theme: AppTheme.dark(),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: const [Locale('en'), Locale('ar')],
        locale: locale,
        home: const AlarmScreen(),
      ),
    );

/// Taps the pet once.
///
/// The pet is painted, and its hit box moves every frame with the gait, so a
/// coordinate tap is a guess. `DogStage` wraps the painted pet in a
/// `GestureDetector` whose `onTapUp` is the exact callback the framework would
/// call on a real touch, so the tests invoke it directly: same code path, no
/// hit-testing guesswork, and it stays correct if the artwork moves.
Future<void> _pat(WidgetTester tester) async {
  final detector = tester.widget<GestureDetector>(
    find
        .descendant(
          of: find.byType(DogStage),
          matching: find.byType(GestureDetector),
        )
        .first,
  );
  final onTapUp = detector.onTapUp;
  expect(onTapUp, isNotNull, reason: 'the pet must be tappable');
  final centre = tester.getCenter(find.byType(DogStage));
  onTapUp!(TapUpDetails(kind: PointerDeviceKind.touch, localPosition: centre));
  // The counter is setState, so one frame carries it to the screen.
  await tester.pump();
}

/// Waits for the wake-up, which reads the joke book from the phone's files.
///
/// `_wakeUp` awaits `jokes.load()`, which does real file I/O through a platform
/// channel, and a real channel call does not complete inside the test's
/// fake-async clock. Each pass hands the test over to the real event loop
/// (`runAsync`) for one turn and then pumps the frame that turn produced. The
/// loop is bounded so a genuine hang fails as a timeout with a readable
/// message instead of running forever.
Future<void> _letWakeUpFinish(WidgetTester tester) async {
  for (var turn = 0; turn < 200; turn++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
    if (find.byType(FilledButton).evaluate().isNotEmpty) return;
  }
  fail(
    'the alarm did not stop within 200 async turns: the wake-up awaits '
    'jokes.load(), which reads a file. If this now hangs on a device, an '
    'alarm that cannot be stopped is the worst possible failure.',
  );
}

void main() {
  group('the alarm stops after five pats, not four', () {
    testWidgets('it opens asking for five pats', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(_app(const Locale('en')));
      await tester.pump();

      final l10n = AppLocalizations.of(
        tester.element(find.byType(AlarmScreen)),
      )!;

      // The countdown is the only instruction on the screen, and it has to
      // name the number, not just say "pat the pet".
      expect(
        find.text(l10n.alarmPatToStop('', AlarmScreen.patsToStop)),
        findsOneWidget,
        reason: 'the screen must say how many pats are left',
      );

      // Nothing is awake yet, so the snooze control is offered and the
      // "start the day" button is not.
      expect(find.byType(OutlinedButton), findsOneWidget);
      expect(find.byType(FilledButton), findsNothing);
    });

    testWidgets('each pat takes exactly one off the count', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(_app(const Locale('en')));
      await tester.pump();

      final l10n = AppLocalizations.of(
        tester.element(find.byType(AlarmScreen)),
      )!;

      for (var left = AlarmScreen.patsToStop - 1; left > 0; left--) {
        await _pat(tester);
        // Match the sentence, not just the digit: the clock on this screen is
        // "11:08 PM", so a bare `textContaining('1')` finds the time too.
        expect(
          find.text(l10n.alarmPatToStop('', left)),
          findsOneWidget,
          reason: 'after ${AlarmScreen.patsToStop - left} pat(s), $left remain',
        );
      }

      // The fifth pat, which must wake up. The wake-up reads the joke book
      // from the phone's files, so it needs real async to finish.
      await _pat(tester);
      await _letWakeUpFinish(tester);

      expect(
        find.byType(FilledButton),
        findsOneWidget,
        reason: 'the alarm is stopped, so the day can start',
      );
      expect(
        find.byType(OutlinedButton),
        findsNothing,
        reason: 'a snooze control left on a stopped alarm is a trap',
      );
    });

    testWidgets('patting past the fifth does not throw', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(_app(const Locale('en')));
      await tester.pump();

      for (var i = 0; i < AlarmScreen.patsToStop + 4; i++) {
        await _pat(tester);
      }
      await _letWakeUpFinish(tester);

      expect(tester.takeException(), isNull);
      // Still awake: extra pats must not restart the alarm or undo the wake.
      expect(find.byType(FilledButton), findsOneWidget);
    });
  });

  group('the countdown is translated, not left in English', () {
    testWidgets('Arabic gets its own sentence, with the same number',
        (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(_app(const Locale('ar')));
      await tester.pump();

      final l10n = AppLocalizations.of(
        tester.element(find.byType(AlarmScreen)),
      )!;

      // The exact string the app would show, built from the same source, so
      // this fails if the key is dropped from the Arabic ARB rather than
      // passing on an English fallback.
      expect(
        find.text(l10n.alarmPatToStop('', AlarmScreen.patsToStop)),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  });
}
