import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/core/services/offline_translator.dart';
import 'package:rafiq/features/documents/translate_screen.dart';
import 'package:rafiq/l10n/app_localizations.dart';

/// A backend that never touches the platform.
class _FakeBackend implements TranslateBackend {
  _FakeBackend({
    Set<String> installed = const {'ar', 'en'},
    this.output = 'bonjour',
    this.stallDownload = false,
    this.downloadSucceeds = true,
    this.link = LinkKind.unmetered,
  }) : installed = {...installed};

  final Set<String> installed;
  final String output;

  /// When true, [downloadPack] never completes: what a phone with no connection
  /// does. ML Kit has no timeout of its own, so the screen has to speak during
  /// the wait instead of relying on the download to end.
  final bool stallDownload;

  /// Whether the pack download reports success. False with [LinkKind.metered] is
  /// the photographed case: Android queued the request for Wi-Fi.
  final bool downloadSucceeds;

  /// What the fake phone is connected through.
  final LinkKind link;

  final List<String> downloadCalls = [];

  @override
  Future<PackState> packState(String code) async =>
      installed.contains(code) ? PackState.installed : PackState.missing;

  @override
  Future<bool> downloadPack(String code, {required bool wifiOnly}) async {
    downloadCalls.add(code);
    if (stallDownload) return Completer<bool>().future;
    if (!downloadSucceeds) return false;
    installed.add(code);
    return true;
  }

  @override
  Future<LinkKind> linkKind() async => link;

  @override
  Future<String> translate({
    required String text,
    required String from,
    required String to,
  }) async =>
      output;

  @override
  Future<void> dispose() async {}
}

Widget _app({
  required OfflineTranslator translator,
  String initialText = 'hello',
  String from = 'en',
  String to = 'fr',
}) {
  return MaterialApp(
    locale: const Locale('en'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: TranslateScreen(
      translator: translator,
      initialText: initialText,
      initialFrom: from,
      initialTo: to,
    ),
  );
}

/// Pumps the screen on a tall surface.
///
/// The result card sits below the fold on the default 800x600 test view, and a
/// `ListView` child that was never laid out is never built, so `find.text` on it
/// finds nothing. Growing the view is the difference between testing the screen
/// and testing the first screenful of it.
Future<void> _pumpScreen(WidgetTester tester, Widget app) async {
  tester.view.physicalSize = const Size(1080, 3000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(app);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('translates and shows the result', (tester) async {
    final backend = _FakeBackend(installed: {'en', 'fr'});
    await _pumpScreen(
        tester, _app(translator: OfflineTranslator(backend: backend)));

    await tester.tap(find.widgetWithText(FilledButton, 'Translate'));
    await tester.pumpAndSettle();

    expect(find.text('bonjour'), findsOneWidget);
  });

  testWidgets('the disclosure is on the screen before anything is translated',
      (tester) async {
    final backend = _FakeBackend();
    await _pumpScreen(
        tester, _app(translator: OfflineTranslator(backend: backend)));

    // The one sentence that must be true even on first use: words stay on the
    // phone, the pack is a download.
    expect(find.textContaining('never sent anywhere'), findsOneWidget);
    expect(find.textContaining('30 MB'), findsWidgets);
  });

  testWidgets('a missing pack asks before downloading, and says no to a cancel',
      (tester) async {
    final backend = _FakeBackend(installed: {'en'});
    await _pumpScreen(
        tester, _app(translator: OfflineTranslator(backend: backend)));

    await tester.tap(find.widgetWithText(FilledButton, 'Translate'));
    // A spinner runs while the dialog is open, so pumpAndSettle never settles.
    // Bounded pumps are what a person's tap actually looks like anyway.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Download the language pack?'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(backend.downloadCalls, isEmpty);
    // The failure sentence is shown, and no translation is presented.
    expect(find.text('bonjour'), findsNothing);
    // A cancel is "still to be downloaded", not "the download failed": the
    // person has not tried yet, and telling them it failed is a lie.
    expect(
      find.textContaining('still has to be downloaded'),
      findsOneWidget,
    );
  });

  testWidgets('agreeing to the dialog downloads and then translates',
      (tester) async {
    final backend = _FakeBackend(installed: {'en'});
    await _pumpScreen(
        tester, _app(translator: OfflineTranslator(backend: backend)));

    await tester.tap(find.widgetWithText(FilledButton, 'Translate'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.text('Download'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(backend.downloadCalls, ['fr']);
    expect(find.text('bonjour'), findsOneWidget);
  });

  testWidgets('an unchanged result is not presented as a translation',
      (tester) async {
    final backend = _FakeBackend(installed: {'en', 'fr'}, output: 'hello');
    await _pumpScreen(
        tester, _app(translator: OfflineTranslator(backend: backend)));

    await tester.tap(find.widgetWithText(FilledButton, 'Translate'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('returned the text unchanged'),
      findsOneWidget,
    );
  });

  testWidgets('empty input is refused without a model', (tester) async {
    final backend = _FakeBackend();
    await _pumpScreen(
      tester,
      _app(
        translator: OfflineTranslator(backend: backend),
        initialText: '   ',
      ),
    );

    await tester.tap(find.widgetWithText(FilledButton, 'Translate'));
    await tester.pumpAndSettle();

    expect(find.text('There is nothing to translate yet.'), findsOneWidget);
  });

  testWidgets('the target picker cannot be set to the source language',
      (tester) async {
    final backend = _FakeBackend();
    await _pumpScreen(
        tester, _app(translator: OfflineTranslator(backend: backend)));

    await tester.tap(find.byType(DropdownButtonFormField<String>).last);
    await tester.pumpAndSettle();

    // "English" appears as the source label and is absent from the target
    // menu, so the excluded entry never appears twice.
    expect(find.text('English'), findsOneWidget);
  });

  testWidgets('a stalling pack download says what it is waiting for',
      (tester) async {
    // No connection, which is the case the spinner used to cover silently: the
    // download never finished, nothing was written, and the only feedback was a
    // circle that never stopped turning.
    final backend = _FakeBackend(installed: {'en'}, stallDownload: true);
    await _pumpScreen(
      tester,
      _app(translator: OfflineTranslator(backend: backend)),
    );

    await tester.tap(find.widgetWithText(FilledButton, 'Translate'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.text('Download'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Waiting for a connection'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('on mobile data the screen offers the pack over data', (
    tester,
  ) async {
    // The photographed defect: on cellular, a Wi-Fi-only pack download queues in
    // DownloadManager instead of failing, so the person on mobile data was told
    // "the download failed, check your connection" - which was false and sent
    // them to fix something that worked.
    final backend = _FakeBackend(
      installed: {'en'},
      downloadSucceeds: false,
      link: LinkKind.metered,
    );
    await _pumpScreen(
      tester,
      _app(translator: OfflineTranslator(backend: backend)),
    );

    await tester.tap(find.widgetWithText(FilledButton, 'Translate'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.text('Download'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // The wait is named, and the way out is a choice rather than a dead end.
    expect(find.text('Download on mobile data?'), findsOneWidget);
    expect(find.textContaining('waiting for Wi-Fi'), findsOneWidget);
    expect(find.text('Use mobile data'), findsOneWidget);
  });

  testWidgets('declining mobile data leaves the pack for later, not failed', (
    tester,
  ) async {
    final backend = _FakeBackend(
      installed: {'en'},
      downloadSucceeds: false,
      link: LinkKind.metered,
    );
    await _pumpScreen(
      tester,
      _app(translator: OfflineTranslator(backend: backend)),
    );

    await tester.tap(find.widgetWithText(FilledButton, 'Translate'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.text('Download'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.text('Cancel'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Saying no to data is a decision, not a fault: the sentence points at the
    // Wi-Fi wait, and no translation is invented.
    expect(find.textContaining('waiting for Wi-Fi'), findsOneWidget);
    expect(find.textContaining('Check your connection'), findsNothing);
  });

  testWidgets('with no connection at all the data option is not offered', (
    tester,
  ) async {
    // There is no mobile data to spend when the phone is offline, so offering it
    // would promise the impossible.
    final backend = _FakeBackend(
      installed: {'en'},
      downloadSucceeds: false,
      link: LinkKind.offline,
    );
    await _pumpScreen(
      tester,
      _app(translator: OfflineTranslator(backend: backend)),
    );

    await tester.tap(find.widgetWithText(FilledButton, 'Translate'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.text('Download'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Download on mobile data?'), findsNothing);
    expect(find.textContaining('Check your connection'), findsOneWidget);
  });
}
