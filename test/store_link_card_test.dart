import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/features/settings/store_link_card.dart';
import 'package:rafiq/l10n/app_localizations.dart';

/// The store link must be visible as text and as a code from the same string:
/// a QR of one URL and a link to another would send a friend to the wrong app.
void main() {
  testWidgets('it shows the QR, the URL and both actions', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        locale: Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: SingleChildScrollView(child: StoreLinkCard())),
      ),
    );
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    expect(find.text(l10n.storeLinkTitle), findsOneWidget);
    expect(find.byType(SelectableText), findsOneWidget);
    expect(find.text(l10n.storeLinkCopy), findsOneWidget);
    expect(find.text(l10n.storeLinkOpen), findsOneWidget);
    expect(find.byType(CustomPaint), findsWidgets);
  });
}
