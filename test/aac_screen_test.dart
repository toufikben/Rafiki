import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/features/aac/aac_screen.dart';
import 'package:rafiq/features/aac/aac_vocabulary.dart';
import 'package:rafiq/l10n/app_localizations.dart';

/// The board's wiring: a tap adds a word, the folder tile actually changes the
/// board, and neither backspace nor speak does anything on an empty sentence.
///
/// The arithmetic lives in [AacSentence] and is tested there. What is worth
/// testing here is that the screen reaches it — a board whose tiles are drawn
/// correctly but whose taps change nothing looks finished in a screenshot.
///
/// Every finder is scoped to the [GridView]. The sentence bar above it holds
/// three InkWells of its own (backspace, clear, speak), and an unscoped
/// `find.byType(InkWell).first` is the backspace button — which is how the
/// first version of this file tested nothing and passed for the wrong reason.
///
/// Speaking is never reached: a tap on a word tile only edits the sentence, and
/// the speak button is disabled while the sentence is empty, so the platform
/// channel is not touched.
Widget _wrap() => const ProviderScope(
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: AacScreen(),
      ),
    );

/// A phone, not the 800x600 default.
///
/// The default test surface is wider than a phone and much shorter, so a board
/// of twelve tiles has its last row outside the window. A tap there misses,
/// nothing changes, and the test then fails describing the wrong thing.
Future<void> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(_wrap());
  await tester.pumpAndSettle();
}

/// The word tiles, in grid order, and nothing from the sentence bar.
Finder _tiles() => find.descendant(
      of: find.byType(GridView),
      matching: find.byType(InkWell),
    );

void main() {
  testWidgets('the first board is on screen with its words', (tester) async {
    await _pump(tester);

    final home = AacVocabulary.boardById(AacVocabulary.home)!;
    // Every tile of the first board is built. A board that silently drops the
    // last row is the failure this catches.
    expect(_tiles(), findsNWidgets(home.tiles.length));
  });

  testWidgets('tapping a word puts it in the sentence', (tester) async {
    await _pump(tester);

    final l10n =
        AppLocalizations.of(tester.element(find.byType(AacScreen)))!;
    final home = AacVocabulary.boardById(AacVocabulary.home)!;

    // A word tile, not a folder: the first tile is "I".
    expect(home.tiles.first.kind, AacTileKind.word);
    await tester.tap(_tiles().first);
    await tester.pumpAndSettle();

    // The hint is gone, which means the bar is showing the sentence.
    expect(find.text(l10n.aacSentenceHint), findsNothing);
    // The bar also shows what the tile said, so the board never shows one word
    // and stores another.
    expect(find.text(l10n.aacI), findsWidgets);
  });

  testWidgets('two words are joined by a space, not concatenated',
      (tester) async {
    await _pump(tester);

    final l10n =
        AppLocalizations.of(tester.element(find.byType(AacScreen)))!;
    await tester.tap(_tiles().at(0));
    await tester.pump();
    await tester.tap(_tiles().at(1));
    await tester.pumpAndSettle();

    // "I want" is two words; "Iwant" is a bug that only appears in the bar.
    expect(find.text('${l10n.aacI} ${l10n.aacWant}'), findsOneWidget);
  });

  testWidgets('speaking is refused while the sentence is empty',
      (tester) async {
    await _pump(tester);

    final speak = tester.widget<FilledButton>(
      find.ancestor(
        of: find.byIcon(Icons.volume_up_rounded),
        matching: find.byType(FilledButton),
      ),
    );
    // Disabled rather than a tap that produces the engine's own silence, which
    // is indistinguishable from a broken button.
    expect(speak.onPressed, isNull);
  });

  testWidgets('backspace is refused while the sentence is empty',
      (tester) async {
    await _pump(tester);

    final backspace = tester.widget<IconButton>(
      find.ancestor(
        of: find.byIcon(Icons.backspace_outlined),
        matching: find.byType(IconButton),
      ),
    );
    expect(backspace.onPressed, isNull);
  });

  testWidgets('both correction buttons wake up once there is a word',
      (tester) async {
    await _pump(tester);

    await tester.tap(_tiles().first);
    await tester.pumpAndSettle();

    final speak = tester.widget<FilledButton>(
      find.ancestor(
        of: find.byIcon(Icons.volume_up_rounded),
        matching: find.byType(FilledButton),
      ),
    );
    final backspace = tester.widget<IconButton>(
      find.ancestor(
        of: find.byIcon(Icons.backspace_outlined),
        matching: find.byType(IconButton),
      ),
    );
    expect(speak.onPressed, isNotNull);
    expect(backspace.onPressed, isNotNull);
  });

  testWidgets('backspace after a tap restores the hint', (tester) async {
    await _pump(tester);

    final l10n =
        AppLocalizations.of(tester.element(find.byType(AacScreen)))!;
    await tester.tap(_tiles().first);
    await tester.pumpAndSettle();
    expect(find.text(l10n.aacSentenceHint), findsNothing);

    await tester.tap(find.ancestor(
      of: find.byIcon(Icons.backspace_outlined),
      matching: find.byType(IconButton),
    ));
    await tester.pumpAndSettle();

    // The sentence is empty again, so the bar shows its prompt rather than a
    // blank box that looks like a rendering failure.
    expect(find.text(l10n.aacSentenceHint), findsOneWidget);
  });

  testWidgets('a folder tile opens its board and back returns', (tester) async {
    await _pump(tester);

    final home = AacVocabulary.boardById(AacVocabulary.home)!;
    final folderIndex = home.tiles.indexWhere(
      (t) => t.kind == AacTileKind.folder,
    );
    expect(folderIndex, greaterThanOrEqualTo(0));

    // Nothing else is on screen to go back from yet.
    expect(find.byIcon(Icons.arrow_back_rounded), findsNothing);

    await tester.tap(_tiles().at(folderIndex));
    await tester.pumpAndSettle();

    final opened = home.tiles[folderIndex].target!;
    final board = AacVocabulary.boardById(opened)!;
    // The board changed rather than the tile being a decoration.
    expect(_tiles(), findsNWidgets(board.tiles.length));

    // The back control only exists away from the first board.
    expect(find.byIcon(Icons.arrow_back_rounded), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pumpAndSettle();

    expect(_tiles(), findsNWidgets(home.tiles.length));
    expect(find.byIcon(Icons.arrow_back_rounded), findsNothing);
  });

  testWidgets('a word typed on a board survives the trip back',
      (tester) async {
    // The sentence is the screen's state, not the board's: navigating is not
    // the same as starting over.
    await _pump(tester);

    final home = AacVocabulary.boardById(AacVocabulary.home)!;
    final folderIndex =
        home.tiles.indexWhere((t) => t.kind == AacTileKind.folder);

    await tester.tap(_tiles().at(0));
    await tester.pumpAndSettle();
    await tester.tap(_tiles().at(folderIndex));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pumpAndSettle();

    final l10n =
        AppLocalizations.of(tester.element(find.byType(AacScreen)))!;
    expect(find.text(l10n.aacSentenceHint), findsNothing);
  });

  testWidgets('a tile is announced by its word, not by its emoji',
      (tester) async {
    await _pump(tester);

    final handle = tester.ensureSemantics();
    final semantics = tester.getSemantics(_tiles().first);
    expect(semantics.label, isNotEmpty);
    // The emoji is inside ExcludeSemantics: a screen reader reads the word,
    // not the Unicode name of the picture next to it.
    expect(semantics.label, isNot(contains('🙋')));
    handle.dispose();
  });

  testWidgets('a sentence longer than the bar does not overflow',
      (tester) async {
    await _pump(tester);

    // Filling past the limit must not throw a layout error at the person using
    // it; the word limit and the ellipsis both have to hold.
    for (var i = 0; i < 15; i++) {
      await tester.tap(_tiles().first);
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
