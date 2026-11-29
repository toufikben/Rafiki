import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/ai/letter_store.dart';
import 'package:rafiq/ai/letter_writer.dart';
import 'package:rafiq/core/theme/app_theme.dart';
import 'package:rafiq/features/play/letters_screen.dart';
import 'package:rafiq/l10n/app_localizations.dart';

Widget _app(LetterStore store) => MaterialApp(
      theme: AppTheme.dark(),
      locale: const Locale('en'),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('en'), Locale('ar')],
      home: LettersScreen(store: store),
    );

LetterStore _storeWith(String body, {required DateTime written}) =>
    LetterStore.inMemory([
      PetLetter(
        id: LetterWriter.idFor(written),
        writtenAt: written,
        opensAt: written.add(LetterWriter.sealFor),
        body: body,
      ),
    ]);

void main() {
  testWidgets('a letter written today is sealed and shows no text',
      (tester) async {
    await tester.pumpWidget(_app(_storeWith('You told me your name is Toufik.',
        written: DateTime.now())));
    await tester.pumpAndSettle();

    expect(find.textContaining('Sealed for'), findsOneWidget);
    expect(find.textContaining('your name is Toufik'), findsNothing);
  });

  testWidgets('a month-old letter is open and shows the exact words',
      (tester) async {
    await tester.pumpWidget(_app(_storeWith('You told me your name is Toufik.',
        written: DateTime.now().subtract(const Duration(days: 31)))));
    await tester.pumpAndSettle();

    expect(find.text('You told me your name is Toufik.'), findsOneWidget);
    expect(find.textContaining('Sealed for'), findsNothing);
  });

  testWidgets('an empty store says so without inventing a letter',
      (tester) async {
    await tester.pumpWidget(_app(LetterStore.inMemory(const [])));
    await tester.pumpAndSettle();

    expect(find.textContaining('No letters yet'), findsOneWidget);
  });
}
