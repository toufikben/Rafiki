import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../services/haptics.dart';
import 'social_stories.dart';

/// One story, one card at a time.
///
/// Deliberately the plainest screen in the app. There is no carousel, no
/// parallax, no bouncing arrow, and no animation between cards: a transition is
/// motion, and motion is the thing a reader who needs this screen is least able
/// to ignore. The card changes; the frame around it does not.
///
/// Navigation is two taps and never more:
///
/// - One tap anywhere on the card goes forward.
/// - One tap on the close button leaves, from any card, including the first.
///
/// There is no "next" button to aim at, because aiming is a separate task from
/// reading. There is also no back: a story is short, and going back to re-read a
/// card is what the child does by starting it again — a control that steps
/// backwards through a fixed sequence mostly gets pressed by accident.
///
/// The last card says the story is over rather than showing a button, so nobody
/// has to find out by tapping.
class SocialStoryScreen extends StatefulWidget {
  const SocialStoryScreen({super.key, required this.story});

  final SocialStory story;

  /// Turns an l10n key into the sentence.
  ///
  /// The switch is spelled out rather than reflected: `AppLocalizations` is
  /// generated and has no lookup by name, and a story card that silently fell
  /// back to its own key would print `storyBloodTest1` on screen. The fallback
  /// below prints nothing rather than the key, and a test asserts that every
  /// key in [SocialStories.all] is handled here — so a new story added to the
  /// list without a case here fails in CI instead of on a child's phone.
  static String _resolve(AppLocalizations l10n, String key) => switch (key) {
        'storyBloodTest' => l10n.storyBloodTest,
        'storyBloodTest1' => l10n.storyBloodTest1,
        'storyBloodTest2' => l10n.storyBloodTest2,
        'storyBloodTest3' => l10n.storyBloodTest3,
        'storyBloodTest4' => l10n.storyBloodTest4,
        'storyPlanChanged' => l10n.storyPlanChanged,
        'storyPlanChanged1' => l10n.storyPlanChanged1,
        'storyPlanChanged2' => l10n.storyPlanChanged2,
        'storyPlanChanged3' => l10n.storyPlanChanged3,
        'storyPlanChanged4' => l10n.storyPlanChanged4,
        'storyPlanChanged5' => l10n.storyPlanChanged5,
        'storyNewPlace' => l10n.storyNewPlace,
        'storyNewPlace1' => l10n.storyNewPlace1,
        'storyNewPlace2' => l10n.storyNewPlace2,
        'storyNewPlace3' => l10n.storyNewPlace3,
        'storyNewPlace4' => l10n.storyNewPlace4,
        'storyNewPlace5' => l10n.storyNewPlace5,
        'storyMyTurn' => l10n.storyMyTurn,
        'storyMyTurn1' => l10n.storyMyTurn1,
        'storyMyTurn2' => l10n.storyMyTurn2,
        'storyMyTurn3' => l10n.storyMyTurn3,
        'storyMyTurn4' => l10n.storyMyTurn4,
        _ => '',
      };

  /// Exposed for the key-coverage test.
  @visibleForTesting
  static String resolveForTest(AppLocalizations l10n, String key) =>
      _resolve(l10n, key);

  @override
  State<SocialStoryScreen> createState() => _SocialStoryScreenState();
}

class _SocialStoryScreenState extends State<SocialStoryScreen> {
  int _index = 0;

  bool get _atEnd => _index >= widget.story.cards.length - 1;

  void _advance() {
    if (_atEnd) return;
    Sense.selectionClick();
    setState(() => _index++);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final cards = widget.story.cards;
    // A story with no cards would crash on the first read. It cannot happen
    // through the list above, but a screen that throws is worse than a screen
    // that says nothing, and the check costs one line.
    if (cards.isEmpty) {
      return Scaffold(
        appBar: AppBar(),
        body: const SizedBox.shrink(),
      );
    }
    final card = cards[_index];

    return Scaffold(
      appBar: AppBar(
        // The close button is in the bar rather than floating over the card,
        // so it is never under the same finger that turns the page.
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          tooltip: l10n.storyClose,
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: Text(SocialStoryScreen._resolve(l10n, widget.story.title)),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Semantics(
                // One label for the whole card, read as a sentence: a screen
                // reader announcing the emoji first ("waving hand") and then
                // the sentence makes the story harder to follow than the
                // picture alone.
                label: SocialStoryScreen._resolve(l10n, card.text),
                button: true,
                onTap: _advance,
                excludeSemantics: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _advance,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        // Sized in one fixed step, not responsive: the picture
                        // is the same size on every card so the page does not
                        // appear to jump when it turns.
                        Text(
                          card.symbol,
                          style: const TextStyle(fontSize: 112),
                        ),
                        const SizedBox(height: 32),
                        Text(
                          SocialStoryScreen._resolve(l10n, card.text),
                          textAlign: TextAlign.center,
                          style: theme.textTheme.headlineSmall?.copyWith(
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (!_atEnd)
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
                child: Text(
                  l10n.storyTapToTurn,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      l10n.storyEnd,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: 8),
                    TextButton(
                      onPressed: () => Navigator.of(context).maybePop(),
                      child: Text(l10n.storyClose),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

}

/// The list of stories.
///
/// A plain list, not a grid of covers: there are four, each title is a full
/// sentence, and a picture would be a second thing to choose between.
class SocialStoriesScreen extends StatelessWidget {
  const SocialStoriesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.storiesTitle)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 4, 12),
              child: Text(
                l10n.storiesIntro,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            for (final story in SocialStories.all)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  // The first card's picture, so the list is recognisable
                  // without reading — the same reason the AAC board uses
                  // symbols.
                  leading: Text(
                    story.cards.isEmpty ? '' : story.cards.first.symbol,
                    style: const TextStyle(fontSize: 28),
                  ),
                  title: Text(
                    SocialStoryScreen.resolveForTest(l10n, story.title),
                  ),
                  subtitle: Text(
                    l10n.storyCardCount(story.cards.length),
                    style: theme.textTheme.bodySmall,
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () {
                    Sense.selectionClick();
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => SocialStoryScreen(story: story),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
