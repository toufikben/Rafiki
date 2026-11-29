import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/core/theme/app_theme.dart';
import 'package:rafiq/features/play/memory_pairs.dart';
import 'package:rafiq/features/play/memory_pairs_screen.dart';
import 'package:rafiq/l10n/app_localizations.dart';

/// The screen is where the "no timer, no score, nothing to lose" promise is
/// either kept or broken, so these assert on what a person actually sees.
void main() {
  Widget wrap(Widget child) => MaterialApp(
        theme: AppTheme.dark(),
        locale: const Locale('en'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: const [Locale('en'), Locale('ar')],
        home: child,
      );

  testWidgets('draws twelve cards and no clock or score', (tester) async {
    await tester.pumpWidget(
      wrap(MemoryPairsScreen(game: MemoryPairs(random: math.Random(1)))),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('pair-card-0')), findsOneWidget);
    expect(find.byKey(const ValueKey('pair-card-11')), findsOneWidget);
    // The only number on screen is the pair count.
    expect(find.textContaining('0 of 6'), findsOneWidget);
    // A timer would be a countdown; a score would be a number to lose.
    expect(find.textContaining('00:'), findsNothing);
    expect(find.textContaining('Score'), findsNothing);
  });

  testWidgets('tapping a pair shows both faces and counts it', (tester) async {
    final game = MemoryPairs(random: math.Random(3));
    final first = game.cards.indexWhere((c) => c.pairId == 0);
    final second =
        game.cards.indexWhere((c) => c.pairId == 0 && c != game.cards[first]);

    await tester.pumpWidget(wrap(MemoryPairsScreen(game: game)));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(ValueKey('pair-card-$first')));
    await tester.pump();
    await tester.tap(find.byKey(ValueKey('pair-card-$second')));
    await tester.pumpAndSettle();

    expect(find.textContaining('1 of 6'), findsOneWidget);
    // Both faces are visible as emoji.
    expect(find.text(game.cards[first].emoji), findsWidgets);
  });

  testWidgets('a wrong pair turns back and nothing is lost', (tester) async {
    final game = MemoryPairs(random: math.Random(5));
    final a = game.cards.indexWhere((c) => c.pairId == 0);
    final b = game.cards.indexWhere((c) => c.pairId == 1);

    await tester.pumpWidget(wrap(MemoryPairsScreen(game: game)));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(ValueKey('pair-card-$a')));
    await tester.pump();
    await tester.tap(find.byKey(ValueKey('pair-card-$b')));
    await tester.pump();
    // Both faces are shown during the reveal window: the first pick must not
    // flip back in the same frame the second is revealed.
    expect(find.text(game.cards[a].emoji), findsWidgets);
    expect(find.text(game.cards[b].emoji), findsWidgets);

    // Let the reveal timer fire, then the turn is over.
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pumpAndSettle();
    // After the reveal they turn back over; the count is still zero.
    expect(find.textContaining('0 of 6'), findsOneWidget);
  });

  testWidgets('finishing shows the completion line and a play again button',
      (tester) async {
    final game = MemoryPairs(random: math.Random(2));
    // Solve the whole board before pumping, so the test is about the ending.
    for (var id = 0; id < 6; id++) {
      final indices = <int>[
        for (var i = 0; i < game.cards.length; i++)
          if (game.cards[i].pairId == id) i,
      ];
      game.tap(indices[0]);
      game.tap(indices[1]);
    }
    expect(game.isComplete, isTrue);

    await tester.pumpWidget(wrap(MemoryPairsScreen(game: game)));
    await tester.pumpAndSettle();

    expect(find.text('All six pairs found!'), findsOneWidget);
    expect(find.text('Play again'), findsOneWidget);
  });

  testWidgets('play again clears the board', (tester) async {
    final game = MemoryPairs(random: math.Random(2));
    for (var id = 0; id < 6; id++) {
      final indices = <int>[
        for (var i = 0; i < game.cards.length; i++)
          if (game.cards[i].pairId == id) i,
      ];
      game.tap(indices[0]);
      game.tap(indices[1]);
    }

    await tester.pumpWidget(wrap(MemoryPairsScreen(game: game)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Play again'));
    await tester.pumpAndSettle();

    expect(find.textContaining('0 of 6'), findsOneWidget);
    expect(find.text('Play again'), findsNothing);
  });
}
