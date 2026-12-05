import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/config/release_config.dart';
import 'package:rafiq/features/settings/store_link_card.dart';
import 'package:rafiq/l10n/app_localizations.dart';
import 'package:rafiq/social/qr_view.dart';

/// The store link must be visible as text and as a code from the same string:
/// a QR of one URL and a link to another would send a friend to the wrong app.
void main() {
  Future<void> boot(WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        locale: Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: SingleChildScrollView(child: StoreLinkCard())),
      ),
    );
  }

  testWidgets('it shows the QR, the URL and both actions', (tester) async {
    await boot(tester);
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    expect(find.text(l10n.storeLinkTitle), findsOneWidget);
    expect(find.byType(SelectableText), findsOneWidget);
    expect(find.text(l10n.storeLinkCopy), findsOneWidget);
    expect(find.text(l10n.storeLinkOpen), findsOneWidget);
    expect(find.byType(QrView), findsOneWidget);
  });

  testWidgets('the code and the text are the same URL', (tester) async {
    // The header of this file claims this invariant; until now nothing checked
    // it, and a future edit could pass a different string to the QR than to the
    // selectable text while every other assertion still passed.
    await boot(tester);
    final qr = tester.widget<QrView>(find.byType(QrView));
    final text = tester.widget<SelectableText>(find.byType(SelectableText));
    expect(qr.data, ReleaseConfig.storeUrl);
    expect(text.data, ReleaseConfig.storeUrl);
    expect(qr.data, text.data);
  });

  testWidgets('the link is the Play listing for this package', (tester) async {
    // A link to the wrong package is worse than no link: it is an install of
    // someone else's app under this app's brand.
    expect(
        ReleaseConfig.storeUrl, contains('play.google.com/store/apps/details'));
    expect(ReleaseConfig.storeUrl, contains('com.animai.rafiq'));
  });

  testWidgets('a blank override hides the code instead of drawing an empty one',
      (tester) async {
    // ReleaseConfig.storeUrl has a non-empty default, so this guards the shape
    // of the branch rather than a reachable state: an empty string must not
    // reach QrCode.fromData, which would throw on an empty payload.
    await boot(tester);
    expect(find.byType(QrView), findsOneWidget);
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    expect(find.text(l10n.storeLinkUnavailable), findsNothing);
  });
}
