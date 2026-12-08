import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../services/voice_service.dart';
import 'aac_vocabulary.dart';
import '../../services/haptics.dart';

/// A board of pictures that speaks.
///
/// Sized for the hand, not for the eye: a tile is a quarter of the width and a
/// third of the height because the people this exists for often cannot hit a
/// small target, and a board that needs precision is a board that produces the
/// wrong sentence and teaches the person not to use it.
class AacScreen extends ConsumerStatefulWidget {
  const AacScreen({super.key});

  @override
  ConsumerState<AacScreen> createState() => _AacScreenState();
}

class _AacScreenState extends ConsumerState<AacScreen> {
  final AacSentence _sentence = AacSentence();
  String _boardId = AacVocabulary.home;

  AacBoard get _board =>
      AacVocabulary.boardById(_boardId) ?? AacVocabulary.boards.first;

  bool get _arabic => Localizations.localeOf(context).languageCode == 'ar';

  @override
  void dispose() {
    // The screen going away must stop the voice: a person who leaves the board
    // while it is reading has not asked it to keep reading to an empty room.
    VoiceService.instance.stopSpeaking();
    super.dispose();
  }

  Future<void> _speak() async {
    final line = _sentence.speakable;
    if (line == null) return;
    // Speaking is the one action with a consequence outside the app; the
    // sentence stays on screen afterwards so it can be repeated or corrected
    // without retyping.
    Sense.mediumImpact();
    await VoiceService.instance.speak(line, arabic: _arabic);
  }

  void _tapTile(AacTile tile) {
    Sense.selectionClick();
    switch (tile.kind) {
      case AacTileKind.word:
        setState(() => _sentence.add(tile.spoken));
      case AacTileKind.folder:
        final target = tile.target;
        if (target != null && AacVocabulary.boardById(target) != null) {
          setState(() => _boardId = target);
        }
      case AacTileKind.backspace:
        setState(() => _sentence.backspace());
      case AacTileKind.clear:
        setState(_sentence.clear);
      case AacTileKind.speak:
        _speak();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.aacTitle),
        leading: _boardId == AacVocabulary.home
            ? null
            // The only navigation is back to the first board, because that is
            // the only place a person needs to return from. A full tree would
            // need a map of itself, and nobody can navigate a map mid-sentence.
            : IconButton(
                icon: const Icon(Icons.arrow_back_rounded),
                tooltip: l10n.aacBack,
                onPressed: () => setState(() => _boardId = AacVocabulary.home),
              ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            _SentenceBar(
              sentence: _sentence,
              onSpeak: _speak,
              onBackspace: () => setState(() => _sentence.backspace()),
              onClear: () => setState(_sentence.clear),
            ),
            Expanded(
              child: GridView.count(
                crossAxisCount: AacVocabulary.columns,
                padding: const EdgeInsets.all(8),
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 0.95,
                children: [
                  for (final tile in _board.tiles)
                    _TileButton(
                      tile: tile,
                      label: _label(l10n, tile),
                      onTap: () => _tapTile(tile),
                    ),
                ],
              ),
            ),
            if (_boardId != AacVocabulary.home)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  _boardTitle(l10n, _board),
                  style: theme.textTheme.labelSmall,
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// A tile's visible label.
  ///
  /// The vocabulary stores English keys so the board is data, and the label is
  /// resolved here so an Arabic board shows Arabic words. The emoji is not
  /// translated — it means the same thing everywhere, which is why it is the
  /// primary symbol and the word is secondary.
  String _label(AppLocalizations l10n, AacTile tile) {
    final key = tile.label.toLowerCase();
    final map = <String, String>{
      'i': l10n.aacI,
      'want': l10n.aacWant,
      'more': l10n.aacMore,
      'stop': l10n.aacStop,
      'help': l10n.aacHelp,
      'yes': l10n.aacYes,
      'no': l10n.aacNo,
      'finished': l10n.aacFinished,
      'food': l10n.aacFood,
      'feel': l10n.aacFeel,
      'please': l10n.aacPlease,
      'thank you': l10n.aacThanks,
      'water': l10n.aacWater,
      'milk': l10n.aacMilk,
      'bread': l10n.aacBread,
      'rice': l10n.aacRice,
      'fruit': l10n.aacFruit,
      'juice': l10n.aacJuice,
      'hot': l10n.aacHot,
      'cold': l10n.aacCold,
      'happy': l10n.aacHappy,
      'sad': l10n.aacSad,
      'tired': l10n.aacTired,
      'scared': l10n.aacScared,
      'angry': l10n.aacAngry,
      'hurt': l10n.aacHurt,
      'loud': l10n.aacLoud,
      'quiet': l10n.aacQuiet,
    };
    return map[key] ?? tile.label;
  }

  String _boardTitle(AppLocalizations l10n, AacBoard board) =>
      switch (board.id) {
        'food' => l10n.aacFood,
        'feel' => l10n.aacFeel,
        _ => l10n.aacTitle,
      };
}

class _SentenceBar extends StatelessWidget {
  const _SentenceBar({
    required this.sentence,
    required this.onSpeak,
    required this.onBackspace,
    required this.onClear,
  });

  final AacSentence sentence;
  final VoidCallback onSpeak;
  final VoidCallback onBackspace;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surfaceContainerHighest,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              constraints: const BoxConstraints(minHeight: 52),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  sentence.isEmpty ? l10n.aacSentenceHint : sentence.text,
                  // Bounded on purpose. In one row with the buttons, a large
                  // accessibility font squeezed this text into a ~50dp column
                  // and it wrapped to almost the height of the screen, which
                  // pushed the tile board off the bottom edge (measured: 314dp
                  // of overflow at 2x). The buttons get their own row below, so
                  // the sentence has the full width and a known number of lines.
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: sentence.isEmpty
                      ? theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant)
                      : theme.textTheme.titleMedium,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                IconButton.filledTonal(
                  onPressed: sentence.isEmpty ? null : onBackspace,
                  icon: const Icon(Icons.backspace_outlined),
                  tooltip: l10n.aacBackspace,
                ),
                IconButton.filledTonal(
                  onPressed: sentence.isEmpty ? null : onClear,
                  icon: const Icon(Icons.clear_rounded),
                  tooltip: l10n.aacClear,
                ),
                const SizedBox(width: 4),
                // The label is long ("Speak", and longer in Arabic). Flexible
                // lets it shrink with an ellipsis instead of overflowing the
                // row by 10dp at the largest font.
                Flexible(
                  child: FilledButton.icon(
                    onPressed: sentence.isEmpty ? null : onSpeak,
                    icon: const Icon(Icons.volume_up_rounded),
                    label: Text(l10n.aacSpeak,
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _TileButton extends StatelessWidget {
  const _TileButton({
    required this.tile,
    required this.label,
    required this.onTap,
  });

  final AacTile tile;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colour = tile.colour == null
        ? theme.colorScheme.surfaceContainerHighest
        : Color(tile.colour!);
    // A dark label on a light tile: every one of these colours is a pastel, and
    // white on pastel is unreadable in daylight.
    final ink = ThemeData.estimateBrightnessForColor(colour) == Brightness.dark
        ? Colors.white
        : Colors.black87;

    return Semantics(
      button: true,
      label: label,
      // The emoji is decoration to a screen reader: it would be read out as
      // its Unicode name, which is noise next to the word it illustrates.
      child: ExcludeSemantics(
        child: Material(
          color: colour,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            // Vertical scroll, and the text scales: at a large accessibility
            // font a label of two lines plus a 30px glyph does not fit the
            // grid cell (measured: 84.2dp cell, 2.8dp overflow). The column
            // scales down instead of clipping, so the word stays readable.
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(tile.symbol, style: const TextStyle(fontSize: 30)),
                    const SizedBox(height: 6),
                    Text(
                      label,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelLarge?.copyWith(color: ink),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
