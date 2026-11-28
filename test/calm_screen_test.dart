import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/core/theme/app_theme.dart';
import 'package:rafiq/features/wellbeing/calm_screen.dart';
import 'package:rafiq/l10n/app_localizations.dart';

Widget _app() {
  return MaterialApp(
    theme: AppTheme.dark(),
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: const [Locale('en'), Locale('ar')],
    locale: const Locale('en'),
    home: const CalmScreen(),
  );
}

void main() {
  group('calm screen', () {
    testWidgets('every calm tool is a labelled row on one screen',
        (tester) async {
      // A tall surface so the whole list is built at once. On a phone the
      // screen scrolls; the point of this test is that every row exists and
      // is labelled, not that a 360x800 window can show them all together.
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();

      // The four groups, in the order a person needs them.
      expect(find.text('Right now'), findsOneWidget);
      expect(find.text('Help me say it'), findsOneWidget);
      expect(find.text('Help me understand'), findsOneWidget);
      expect(find.text('My senses'), findsOneWidget);

      // The rows that used to be inside a modal sheet taller than the phone.
      for (final row in [
        'Breathe',
        'Here and now',
        'Waiting timer',
        'You are not alone',
        'Talk with pictures',
        'Name how I feel',
        'What happens next',
        'Sensory comfort',
      ]) {
        expect(find.text(row), findsOneWidget, reason: 'missing row: $row');
      }
    });

    testWidgets('a row is a full-size target, not a line of text',
        (tester) async {
      await tester.pumpWidget(_app());

      final row = find.ancestor(
        of: find.text('Breathe'),
        matching: find.byType(InkWell),
      );
      expect(row, findsWidgets);
      expect(tester.getSize(row.first).height, greaterThanOrEqualTo(68));
    });

    testWidgets('nothing on the screen animates or asks for an answer',
        (tester) async {
      await tester.pumpWidget(_app());
      // A static screen settles: no carousel, no pulsing hint, no timer.
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsNothing);
      expect(find.byType(Switch), findsNothing);
    });
  });
}
