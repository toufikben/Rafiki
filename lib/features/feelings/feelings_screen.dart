import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../providers/habits_provider.dart';
import '../../providers/pet_settle_provider.dart';
import 'feeling_response.dart';
import 'feeling_vocabulary.dart';
import '../../services/haptics.dart';

/// Naming a feeling, then optionally doing one small thing about it.
///
/// Two steps, never more, and the second is skippable. The value is the naming:
/// a person who has said "overwhelmed" out loud has already done the hard part,
/// and pushing them through a breathing exercise they did not ask for turns a
/// useful minute into a chore.
class FeelingsScreen extends ConsumerStatefulWidget {
  const FeelingsScreen({super.key});

  @override
  ConsumerState<FeelingsScreen> createState() => _FeelingsScreenState();
}

class _FeelingsScreenState extends ConsumerState<FeelingsScreen> {
  FeelingWord? _chosen;

  Future<void> _choose(FeelingWord word) async {
    Sense.selectionClick();
    setState(() => _chosen = word);

    // The diary's own number, recorded here rather than on a second screen:
    // asking the same question twice is how the two answers end up disagreeing.
    final note = FeelingNote(wordKey: word.key, at: DateTime.now());
    await ref.read(habitsProvider).logMood(note.moodValue);

    // `AT-13`: the animal responds to the child's state, not to the choice.
    // A tense child gets the animal lying down beside them rather than one
    // asking to play — the difference between co-regulation and a command with
    // a reward attached. A feeling with no response ("okay") asks for nothing.
    ref.read(petSettleRequestProvider.notifier).request(
          responseForWord(word),
        );
  }

  void _reset() {
    Sense.selectionClick();
    setState(() => _chosen = null);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final chosen = _chosen;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.feelingsTitle),
        leading: chosen == null
            ? null
            : IconButton(
                icon: const Icon(Icons.arrow_back_rounded),
                tooltip: l10n.feelingsAgain,
                onPressed: _reset,
              ),
      ),
      body: SafeArea(
        child: chosen == null
            ? _FamilyList(onChoose: _choose)
            : _AfterNaming(word: chosen, onAgain: _reset),
      ),
    );
  }
}

/// The families, and the words inside each.
///
/// One scrolling list rather than one screen per family: a person looking for
/// the right word needs to be able to scan the others, and a hierarchy of five
/// screens makes comparing impossible.
class _FamilyList extends StatelessWidget {
  const _FamilyList({required this.onChoose});

  final ValueChanged<FeelingWord> onChoose;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 12),
          child: Text(
            l10n.feelingsPrompt,
            style: theme.textTheme.titleMedium,
          ),
        ),
        for (final family in FeelingVocabulary.families) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
            child: Row(
              children: [
                Container(
                  width: 4,
                  height: 18,
                  decoration: BoxDecoration(
                    color: Color(family.colour),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  _familyLabel(l10n, family),
                  style: theme.textTheme.labelLarge
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
          for (final word in family.words)
            _WordRow(
              word: word,
              label: _wordLabel(l10n, word),
              colour: family.colour,
              onTap: () => onChoose(word),
            ),
        ],
      ],
    );
  }
}

/// One word, as a full-width row.
///
/// A row rather than a grid tile here, unlike the AAC board: these are read,
/// not hit in a hurry, and a full row gives the word room to be long. "overwhelmed"
/// does not fit a quarter-width tile in English or in Arabic.
class _WordRow extends StatelessWidget {
  const _WordRow({
    required this.word,
    required this.label,
    required this.colour,
    required this.onTap,
  });

  final FeelingWord word;
  final String label;
  final int colour;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      label: label,
      child: ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Material(
            color: theme.colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: onTap,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Color(colour).withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(word.symbol,
                          style: const TextStyle(fontSize: 22)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(label, style: theme.textTheme.bodyLarge),
                    ),
                    Icon(Icons.chevron_right_rounded,
                        color: theme.colorScheme.onSurfaceVariant),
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

/// What comes after naming it.
///
/// The suggestions are buttons, never instructions, and a family with no honest
/// suggestion shows none rather than inventing one. Someone who said "calm"
/// does not need to be handed a glass of water.
class _AfterNaming extends StatelessWidget {
  const _AfterNaming({required this.word, required this.onAgain});

  final FeelingWord word;
  final VoidCallback onAgain;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      children: [
        Center(
          child: Text(word.symbol, style: const TextStyle(fontSize: 64)),
        ),
        const SizedBox(height: 12),
        Center(
          child: Text(
            _wordLabel(l10n, word),
            style: theme.textTheme.headlineSmall,
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: 8),
        Center(
          child: Text(
            l10n.feelingsRecorded,
            style: theme.textTheme.bodyMedium
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            textAlign: TextAlign.center,
          ),
        ),
        if (word.needs.isNotEmpty) ...[
          const SizedBox(height: 28),
          Text(l10n.feelingsMightHelp, style: theme.textTheme.titleSmall),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final need in word.needs)
                ActionChip(
                  avatar: Text(_needSymbol(need)),
                  label: Text(_needLabel(l10n, need)),
                  onPressed: () {
                    // Nothing is wired yet on purpose: this stage is the
                    // vocabulary and the recording, and a button that opened
                    // half-built screens would be worse than a suggestion the
                    // person can act on themselves.
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(_needLabel(l10n, need))),
                    );
                  },
                ),
            ],
          ),
        ],
        const SizedBox(height: 28),
        Center(
          child: TextButton.icon(
            onPressed: onAgain,
            icon: const Icon(Icons.refresh_rounded),
            label: Text(l10n.feelingsAgain),
          ),
        ),
      ],
    );
  }
}

String _familyLabel(AppLocalizations l10n, FeelingFamily family) =>
    switch (family.id) {
      'heavy' => l10n.feelingHeavy,
      'tense' => l10n.feelingTense,
      'tired' => l10n.feelingTired,
      'hungry' => l10n.feelingBody,
      'okay' => l10n.feelingOkay,
      _ => l10n.feelingsTitle,
    };

String _wordLabel(AppLocalizations l10n, FeelingWord word) =>
    switch (word.key) {
      'feelingSad' => l10n.feelingSad,
      'feelingLonely' => l10n.feelingLonely,
      'feelingEmpty' => l10n.feelingEmpty,
      'feelingHurt' => l10n.feelingHurt,
      'feelingAnxious' => l10n.feelingAnxious,
      'feelingAngry' => l10n.feelingAngry,
      'feelingOverwhelmed' => l10n.feelingOverwhelmed,
      'feelingScared' => l10n.feelingScared,
      'feelingExhausted' => l10n.feelingExhausted,
      'feelingSleepy' => l10n.feelingSleepy,
      'feelingNumb' => l10n.feelingNumb,
      'feelingRestless' => l10n.feelingRestless,
      'feelingHungry' => l10n.feelingHungry,
      'feelingThirsty' => l10n.feelingThirsty,
      'feelingHot' => l10n.feelingHot,
      'feelingCold' => l10n.feelingCold,
      'feelingCalm' => l10n.feelingCalm,
      'feelingOkay' => l10n.feelingOkayWord,
      'feelingGrateful' => l10n.feelingGrateful,
      'feelingHopeful' => l10n.feelingHopeful,
      _ => word.key,
    };

String _needLabel(AppLocalizations l10n, FeelingNeed need) => switch (need) {
      FeelingNeed.water => l10n.needWater,
      FeelingNeed.rest => l10n.needRest,
      FeelingNeed.quiet => l10n.needQuiet,
      FeelingNeed.company => l10n.needCompany,
      FeelingNeed.air => l10n.needAir,
      FeelingNeed.food => l10n.needFood,
      FeelingNeed.talk => l10n.needTalk,
      FeelingNeed.move => l10n.needMove,
    };

String _needSymbol(FeelingNeed need) => switch (need) {
      FeelingNeed.water => '💧',
      FeelingNeed.rest => '🛏️',
      FeelingNeed.quiet => '🤫',
      FeelingNeed.company => '🫂',
      FeelingNeed.air => '🌬️',
      FeelingNeed.food => '🍽️',
      FeelingNeed.talk => '💬',
      FeelingNeed.move => '🚶',
    };
