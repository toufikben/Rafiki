import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/core/models/pet_state.dart';
import 'package:rafiq/core/theme/app_theme.dart';
import 'package:rafiq/features/play/growing_up_screen.dart';
import 'package:rafiq/l10n/app_localizations.dart';

Widget _app(PetState pet) => ProviderScope(
      child: MaterialApp(
        theme: AppTheme.dark(),
        locale: const Locale('en'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: const [Locale('en'), Locale('ar')],
        home: GrowingUpScreen(pet: pet),
      ),
    );

PetState _pet(int stage, {int days = 46, int xp = 3000}) => PetState()
  ..name = 'Rafiq'
  ..evolutionStage = stage
  ..birthDate = DateTime.now().subtract(Duration(days: days))
  // Enough experience for the next stage, so the countdown this test is
  // about is actually reachable. A pet short of the XP is covered on its own
  // below: the screen reports the missing experience instead of a date.
  ..experiencePoints = xp;

void main() {
  testWidgets('shows all five stages by name', (tester) async {
    await tester.pumpWidget(_app(_pet(2)));
    await tester.pumpAndSettle();

    expect(find.text('Baby'), findsOneWidget);
    expect(find.text('Puppy'), findsOneWidget);
    expect(find.text('Teen'), findsOneWidget);
    expect(find.text('Adult'), findsOneWidget);
    expect(find.text('Elder'), findsOneWidget);
  });

  testWidgets('shows real days, not a streak or a target', (tester) async {
    // Experience already enough for every stage: the only thing left is the
    // real days, which is exactly what this test is about.
    await tester.pumpWidget(_app(_pet(2, days: 46, xp: 20000)));
    await tester.pumpAndSettle();

    expect(find.textContaining('46 days together'), findsOneWidget);
    expect(find.textContaining('about 134 more days'), findsOneWidget);
    // No score, no streak, no percentage.
    expect(find.textContaining('streak'), findsNothing);
    expect(find.textContaining('%'), findsNothing);
  });

  testWidgets('an elder pet sees no days-left countdown', (tester) async {
    await tester.pumpWidget(_app(_pet(4, days: 200, xp: 20000)));
    await tester.pumpAndSettle();

    expect(find.text('Elder'), findsOneWidget);
    expect(find.textContaining('more days'), findsNothing);
    expect(find.textContaining('200 days together'), findsOneWidget);
  });

  testWidgets(
      'a stage short of its experience names the experience, '
      'not a date', (tester) async {
    // The date is real but it is not what blocks the stage. Saying "about 40
    // more days" to a pet 5,000 XP short would be true and useless; the row
    // reports the gap instead, and never both.
    await tester.pumpWidget(_app(_pet(2, days: 46, xp: 3000)));
    await tester.pumpAndSettle();

    expect(find.textContaining('5000 XP still to go'), findsOneWidget);
    expect(find.textContaining('more days'), findsNothing);
  });
}
