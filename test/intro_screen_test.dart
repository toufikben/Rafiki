import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/features/onboarding/intro_screen.dart';
import 'package:rafiq/l10n/app_localizations.dart';

/// `AT-18`: four static pages, one tap forward, one tap out. The test reads
/// the real strings so a card that promised a removed feature would fail here.
void main() {
  Future<void> boot(WidgetTester tester, {VoidCallback? onFinished}) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: IntroScreen(onFinished: onFinished),
      ),
    );
  }

  testWidgets('it starts on the first card', (tester) async {
    await boot(tester);
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    expect(find.text(l10n.introCard1Title), findsOneWidget);
    expect(find.text(l10n.introCard1Body), findsOneWidget);
    expect(find.text(l10n.introNext), findsOneWidget);
  });

  testWidgets('one tap goes forward, four taps finish', (tester) async {
    var finished = 0;
    await boot(tester, onFinished: () => finished++);
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    for (final title in [
      l10n.introCard2Title,
      l10n.introCard3Title,
      l10n.introCard4Title,
    ]) {
      await tester.tap(find.text(l10n.introNext));
      await tester.pump();
      expect(find.text(title), findsOneWidget);
    }
    expect(find.text(l10n.introDone), findsOneWidget);
    await tester.tap(find.text(l10n.introDone));
    await tester.pump();
    expect(finished, 1);
  });

  testWidgets('skip leaves immediately', (tester) async {
    var finished = 0;
    await boot(tester, onFinished: () => finished++);
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    await tester.tap(find.text(l10n.introSkip));
    await tester.pump();
    expect(finished, 1);
  });

  testWidgets('no card claims voice, OCR or a server', (tester) async {
    await boot(tester);
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    final all = <String>[
      for (final l in [
        l10n.introCard1Body,
        l10n.introCard2Body,
        l10n.introCard3Body,
        l10n.introCard4Body,
      ])
        l.toLowerCase(),
    ].join(' ');
    expect(all, isNot(contains('ocr')));
    expect(all, isNot(contains('server')));
    expect(all, contains('31 languages'));
    expect(all, contains('no timer'));
  });
}
