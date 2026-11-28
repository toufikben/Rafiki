import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/core/utils/app_locale.dart';
import 'package:rafiq/l10n/app_localizations.dart';

/// Reads an ARB file and returns its translatable message keys.
Future<Set<String>> _arbKeys(String path) async {
  final raw = await File(path).readAsString();
  final json = jsonDecode(raw) as Map<String, dynamic>;
  return json.keys.where((key) => !key.startsWith('@')).toSet();
}

Widget _probe(
  Widget Function(BuildContext) builder, {
  Locale? locale,
}) {
  return MaterialApp(
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: const [Locale('en'), Locale('ar')],
    locale: locale ?? const Locale('ar'),
    home: Builder(builder: builder),
  );
}

void main() {
  group('translation catalogue', () {
    test('every English key has an Arabic translation', () async {
      final en = await _arbKeys('lib/l10n/app_en.arb');
      final ar = await _arbKeys('lib/l10n/app_ar.arb');
      expect(ar.difference(en), isEmpty, reason: 'keys only present in Arabic');
      expect(en.difference(ar), isEmpty,
          reason: 'keys missing an Arabic value');
    });

    test('no Arabic value is left empty', () async {
      final raw = await File('lib/l10n/app_ar.arb').readAsString();
      final json = jsonDecode(raw) as Map<String, dynamic>;
      final empty = json.entries
          .where((entry) =>
              !entry.key.startsWith('@') &&
              (entry.value is! String ||
                  (entry.value as String).trim().isEmpty))
          .map((entry) => entry.key);
      expect(empty, isEmpty);
    });
  });

  group('resolveAppLocale', () {
    test('system and unknown values defer to the platform locale', () {
      expect(resolveAppLocale('system'), isNull);
      expect(resolveAppLocale('klingon'), isNull);
    });

    test('explicit modes win over the platform', () {
      expect(resolveAppLocale('ar'), const Locale('ar'));
      expect(resolveAppLocale('en'), const Locale('en'));
    });
  });

  testWidgets('Arabic locale surfaces Arabic UI text and RTL', (tester) async {
    late BuildContext captured;
    await tester.pumpWidget(_probe((context) {
      captured = context;
      return Text(AppLocalizations.of(context)!.feed);
    }));

    expect(find.text('إطعام'), findsOneWidget);
    expect(Directionality.of(captured), TextDirection.rtl);
  });

  testWidgets('the feed label is the same key in both catalogues',
      (tester) async {
    await tester.pumpWidget(_probe(
      (context) => Text(AppLocalizations.of(context)!.deleteAllData),
    ));
    expect(find.text('حذف جميع البيانات'), findsOneWidget);
  });

  testWidgets('a stored language mode drives the MaterialApp locale',
      (tester) async {
    for (final entry in [
      (kLanguageArabic, 'إطعام', TextDirection.rtl),
      (kLanguageEnglish, 'Feed', TextDirection.ltr),
    ]) {
      late BuildContext captured;
      await tester.pumpWidget(_probe(
        (context) {
          captured = context;
          return Text(AppLocalizations.of(context)!.feed);
        },
        locale: resolveAppLocale(entry.$1),
      ));

      expect(find.text(entry.$2), findsOneWidget, reason: entry.$1);
      expect(Directionality.of(captured), entry.$3, reason: entry.$1);
    }
  });
}
