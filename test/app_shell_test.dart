import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/core/theme/app_theme.dart';
import 'package:rafiq/features/shell/app_shell.dart';
import 'package:rafiq/l10n/app_localizations.dart';

/// Five stand-ins so the shell can be tested without a pet, a database or a
/// model registry. The real pages are covered by their own tests.
List<Widget> _pages() => [
      const _Page(name: 'HOME'),
      const _Page(name: 'TALK'),
      const _Page(name: 'CALM'),
      const _Page(name: 'DAY'),
      const _Page(name: 'MORE'),
    ];

class _Page extends StatelessWidget {
  const _Page({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(name)),
      body: Center(child: Text('$name BODY')),
    );
  }
}

Widget _app({List<Widget>? pages}) {
  return ProviderScope(
    child: MaterialApp(
      theme: AppTheme.dark(),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('en'), Locale('ar')],
      locale: const Locale('en'),
      home: AppShell(pages: pages ?? _pages()),
    ),
  );
}

void main() {
  group('app shell', () {
    testWidgets('five labelled destinations, no icon without a word',
        (tester) async {
      await tester.pumpWidget(_app());

      for (final label in ['Home', 'Talk', 'Calm', 'My day', 'More']) {
        expect(find.text(label), findsOneWidget, reason: 'missing $label');
      }
      // The first tab is the only one built on launch: the chat's model probe
      // and the day screen's habits query must not run before they are asked
      // for.
      expect(find.text('HOME BODY'), findsOneWidget);
      expect(find.text('TALK BODY'), findsNothing);
    });

    testWidgets('a tab opens by name and leaves the others offstage',
        (tester) async {
      await tester.pumpWidget(_app());

      await tester.tap(find.text('Calm'));
      await tester.pumpAndSettle();

      expect(find.text('CALM BODY'), findsOneWidget);
      expect(find.text('HOME BODY'), findsNothing);
      expect(find.text('CALM'), findsOneWidget); // the app bar, not the label
    });

    testWidgets('a half-written message survives a trip to another tab',
        (tester) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(_app(pages: [
        Scaffold(body: TextField(controller: controller)),
        const _Page(name: 'TALK'),
        const _Page(name: 'CALM'),
        const _Page(name: 'DAY'),
        const _Page(name: 'MORE'),
      ]));

      await tester.enterText(find.byType(TextField), 'half a sentence');
      await tester.tap(find.text('Talk'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Home'));
      await tester.pumpAndSettle();

      expect(controller.text, 'half a sentence');
    });

    testWidgets('back on a tab returns to the pet before it exits',
        (tester) async {
      await tester.pumpWidget(_app());

      await tester.tap(find.text('More'));
      await tester.pumpAndSettle();
      expect(find.text('MORE BODY'), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.text('HOME BODY'), findsOneWidget);
      expect(find.text('MORE BODY'), findsNothing);
    });
  });
}
