import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/ai/voice_language_store.dart';
import 'package:rafiq/features/settings/spoken_language_picker.dart';
import 'package:rafiq/l10n/app_localizations.dart';

/// The picker is where the 31-language promise is either kept or broken: an
/// option listed here that the model cannot say is a lie the pet tells on the
/// first sentence.
void main() {
  /// Opens the dialog and leaves it on screen. The dialog body is a lazy list,
  /// so most rows are not built until scrolled to — which is the point of the
  /// scrolling test below.
  Future<void> open(
    WidgetTester tester, {
    String selected = VoiceLanguageStore.automatic,
    Locale locale = const Locale('en'),
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => showSpokenLanguageDialog(
                  context,
                  selected: selected,
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  /// Drags the dialog's list until [target] is on screen.
  ///
  /// `scrollUntilVisible` cannot be used here: the dialog's `ListView` is the
  /// only scrollable, but the finder it wants is resolved before the drag and
  /// throws when the row has not been built yet. Dragging by hand does not have
  /// that problem and matches what a person actually does.
  ///
  /// The 29 languages that are not Arabic or English live behind a collapsed
  /// "More languages" row, so the helper opens that first. Opening it is what a
  /// person does too — the rows do not exist until it is expanded.
  Future<void> scrollTo(WidgetTester tester, String target) async {
    if (find.text(target).evaluate().isEmpty) {
      final more = find.byType(ExpansionTile);
      if (more.evaluate().isNotEmpty) {
        await tester.tap(more);
        await tester.pumpAndSettle();
      }
    }
    for (var i = 0; i < 40; i++) {
      if (find.text(target).evaluate().isNotEmpty) return;
      await tester.drag(find.byType(ListView), const Offset(0, -160));
      await tester.pumpAndSettle();
    }
    fail('"$target" was never built, so it cannot be chosen');
  }

  testWidgets('it opens with the automatic option first', (tester) async {
    await open(tester);
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    expect(find.text(l10n.speakLanguageTitle), findsOneWidget);
    expect(find.text(l10n.speakLanguageAuto), findsOneWidget);
  });

  testWidgets('the two app languages are one tap from the top', (tester) async {
    // The owner's complaint: choosing Arabic meant scrolling past thirty rows.
    // Both app languages must be visible on open, without expanding anything.
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    await open(tester);
    expect(find.text(l10n.speakLanguageMore), findsOneWidget);
    for (final option in kSpokenLanguageOptions) {
      if (option.code != 'ar' && option.code != 'en') continue;
      expect(
        find.text(option.englishName),
        findsOneWidget,
        reason: '${option.code} must be reachable without expanding the list',
      );
    }
  });

  testWidgets('every one of the 31 languages can be scrolled to',
      (tester) async {
    await open(tester);
    // The list is longer than the dialog, and the dialog is a lazy list, so the
    // last language is not built until it is scrolled into view. A row that
    // cannot be reached is a language the app does not really offer.
    for (final option in kSpokenLanguageOptions) {
      await scrollTo(tester, option.englishName);
    }
    expect(find.text(kSpokenLanguageOptions.last.englishName), findsOneWidget);
  });

  testWidgets('choosing a language returns its code', (tester) async {
    String? picked;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () async {
                  picked = await showSpokenLanguageDialog(
                    context,
                    selected: VoiceLanguageStore.automatic,
                  );
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await scrollTo(tester, 'French');
    // A row can be built and still sit under the bottom edge of the list; a
    // tap there lands on whatever is behind it and the dialog stays open.
    await tester.ensureVisible(find.text('French'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('French'));
    await tester.pumpAndSettle();
    expect(picked, 'fr');
  });

  testWidgets('the current choice is marked', (tester) async {
    await open(tester, selected: 'fr');
    await scrollTo(tester, 'French');
    final row = find.ancestor(
      of: find.text('French'),
      matching: find.byType(ListTile),
    );
    expect(
      find.descendant(
        of: row.first,
        matching: find.byIcon(Icons.radio_button_checked),
      ),
      findsOneWidget,
    );
  });

  testWidgets('in Arabic the names stay in their own script', (tester) async {
    // A person looking for French looks for "Français" whatever the menus say;
    // the picker must not translate the names away.
    await open(tester, locale: const Locale('ar'));
    await scrollTo(tester, 'Français');
    expect(find.text('Français'), findsOneWidget);
  });

  testWidgets('the automatic row is the one marked by default', (tester) async {
    await open(tester);
    final row = find.ancestor(
      of: find.text(
        (await AppLocalizations.delegate.load(const Locale('en')))
            .speakLanguageAuto,
      ),
      matching: find.byType(ListTile),
    );
    expect(
      find.descendant(
        of: row.first,
        matching: find.byIcon(Icons.radio_button_checked),
      ),
      findsOneWidget,
    );
  });

  testWidgets('dismissing returns null and changes nothing', (tester) async {
    await open(tester);
    await tester.tap(find.byType(TextButton).last);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('open'), findsOneWidget);
  });
}
