import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../services/haptics.dart';
import '../../l10n/app_localizations.dart';
import 'memory_pairs.dart';

/// `N-11`: the third small game - a board of six pairs to find.
///
/// ## What it refuses
///
/// - No clock, no moves counter, no score. The only number on screen is how
///   many pairs are found, and it only goes up.
/// - No losing state. Every board ends with all six found; the person can leave
///   whenever they want and nothing is marked against them.
/// - No streaks, no "best time", nothing stored. A record to beat is pressure,
///   and this app is for a child that pressure hurts.
///
/// The board is a fixed grid so it never scrolls at large text sizes: the
/// cards are pictures, and the only text is the title, the pair count and the
/// buttons.
class MemoryPairsScreen extends StatefulWidget {
  const MemoryPairsScreen({super.key, this.game});

  /// Test seam: a seeded game, so a widget test can pin the board.
  final MemoryPairs? game;

  @override
  State<MemoryPairsScreen> createState() => _MemoryPairsScreenState();
}

class _MemoryPairsScreenState extends State<MemoryPairsScreen> {
  late final MemoryPairs _game = widget.game ?? MemoryPairs();

  /// The two cards of a miss, held face up for a moment before both turn back.
  ///
  /// Both, not just the second: [MemoryPairs.tap] clears the pending first
  /// pick on a miss, so without holding the pair here the first card would flip
  /// back in the same frame as the second was revealed and the person would see
  /// one card, not a pair. A widget test caught exactly that.
  Set<int> _revealedMiss = const <int>{};

  @override
  void dispose() {
    super.dispose();
  }

  void _tap(int index) {
    if (_revealedMiss.isNotEmpty) return; // a turn is finishing
    // Capture the first pick before the game clears it, so a miss can hold both
    // faces on screen instead of one.
    final pending = _game.pendingIndex;
    final result = _game.tap(index);
    switch (result) {
      case TapResult.ignored:
        return;
      case TapResult.firstPick:
      case TapResult.matched:
        unawaited(Sense.selectionClick());
        setState(() {});
      case TapResult.miss:
        // Show both faces, then turn them back over.
        setState(() {
          _revealedMiss = <int>{if (pending != null) pending, index};
        });
        Timer(const Duration(milliseconds: 750), () {
          if (!mounted) return;
          setState(() => _revealedMiss = const <int>{});
        });
    }
  }

  void _again() {
    setState(() {
      _revealedMiss = const <int>{};
      _game.again();
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final complete = _game.isComplete;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.memoryTitle)),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            children: [
              Text(
                complete
                    ? l10n.memoryDone
                    : l10n.memoryProgress(_game.found, _game.cards.length ~/ 2),
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.md),
              Expanded(
                child: Center(
                  // A Wrap, not a GridView: a lazy grid builds only the cards
                  // that fit, so on a short screen the last row would never
                  // exist and a widget test could not reach it. Twelve cards
                  // is a fixed, tiny board; building all of them is free.
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      const gap = AppSpacing.sm;
                      // Fit by BOTH axes. Twelve cards in three columns is
                      // four rows, so a width-only calculation overflows any
                      // screen shorter than 4/3 of its width - which is a
                      // landscape phone and the 800x600 test surface.
                      final widthSide =
                          (constraints.maxWidth.clamp(0.0, 480.0) - gap * 2) /
                              3;
                      final heightSide = (constraints.maxHeight - gap * 3) / 4;
                      final cardSide =
                          widthSide < heightSide ? widthSide : heightSide;
                      final side = cardSide * 3 + gap * 2;
                      return SizedBox(
                        width: side,
                        child: Wrap(
                          spacing: gap,
                          runSpacing: gap,
                          alignment: WrapAlignment.center,
                          children: [
                            for (var index = 0;
                                index < _game.cards.length;
                                index++)
                              SizedBox(
                                width: cardSide,
                                height: cardSide,
                                child: _Card(
                                  key: ValueKey('pair-card-$index'),
                                  emoji: _game.cards[index].emoji,
                                  faceUp: _game.isFaceUp(index) ||
                                      _revealedMiss.contains(index),
                                  matched: _game.cards[index].matched,
                                  onTap: () => _tap(index),
                                ),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              if (complete)
                FilledButton.icon(
                  onPressed: _again,
                  icon: const Icon(Icons.refresh_rounded),
                  label: Text(l10n.memoryAgain),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({
    super.key,
    required this.emoji,
    required this.faceUp,
    required this.matched,
    required this.onTap,
  });

  final String emoji;
  final bool faceUp;
  final bool matched;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // A matched card stays visible but dims, so the board shows progress
    // without the cards disappearing and making the grid look broken.
    final background = matched
        ? theme.colorScheme.primary.withValues(alpha: 0.12)
        : faceUp
            ? theme.colorScheme.surfaceContainerHighest
            : theme.colorScheme.surfaceContainerHigh;

    return Semantics(
      button: true,
      // Never announces the picture while it is face down: a screen reader
      // that reads the emoji turns the game into a list of answers.
      label: faceUp ? emoji : '?',
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(
              color: matched
                  ? theme.colorScheme.primary.withValues(alpha: 0.5)
                  : Colors.white10,
            ),
          ),
          alignment: Alignment.center,
          child: faceUp
              ? Text(emoji, style: const TextStyle(fontSize: 34))
              : Icon(
                  Icons.help_outline_rounded,
                  size: 26,
                  color:
                      theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.6),
                ),
        ),
      ),
    );
  }
}
