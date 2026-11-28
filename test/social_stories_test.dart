import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:rafiq/l10n/app_localizations.dart';
import 'package:rafiq/features/kids/social_stories.dart';
import 'package:rafiq/features/kids/social_stories_screen.dart';

/// A story that rewords itself is not a story.
///
/// These tests are almost entirely about *sameness*: the same cards, the same
/// order, the same words on every reading. Everything else in this app that
/// produces text goes through a model, so the temptation to put a model here is
/// strong and has to be structurally impossible rather than merely discouraged.
/// The first test reads the source and proves there is no model, no network and
/// no randomness in the path; the rest check the shape that sameness depends on.
void main() {
  group('the story data is fixed', () {
    test('every story is four or five cards', () {
      for (final story in SocialStories.all) {
        expect(
          story.isWellFormed,
          isTrue,
          reason: '${story.id} has ${story.cards.length} cards',
        );
      }
    });

    test('ids are unique', () {
      final ids = SocialStories.all.map((s) => s.id).toList();
      expect(ids.toSet().length, ids.length);
    });

    test('byId finds every story and returns null for an unknown one', () {
      for (final story in SocialStories.all) {
        expect(SocialStories.byId(story.id)?.id, story.id);
      }
      expect(SocialStories.byId('doesNotExist'), isNull);
    });

    test('no card repeats another card within its own story', () {
      // A repeated card in a five-card story is a copy-paste error that reads
      // as a page failing to turn.
      for (final story in SocialStories.all) {
        final texts = story.cards.map((c) => c.text).toList();
        expect(texts.toSet().length, texts.length, reason: story.id);
      }
    });

    test('every card has a symbol and a text key', () {
      for (final story in SocialStories.all) {
        for (final card in story.cards) {
          expect(card.symbol.trim(), isNotEmpty, reason: story.id);
          expect(card.text.trim(), isNotEmpty, reason: story.id);
        }
      }
    });

    test('the story data file cannot reach a model, the network or the clock',
        () {
      // The strongest form of "no model in the path": the file imports nothing
      // at all, so there is no name in it that could resolve to the engine.
      final source =
          File('lib/features/kids/social_stories.dart').readAsStringSync();
      expect(source.contains('import '), isFalse);
      expect(source.contains('Random'), isFalse);
      expect(source.contains('DateTime.now'), isFalse);
      // And it does not name the model layer, so nothing here can be routed to
      // it later without the test noticing.
      expect(source.toLowerCase().contains('chat'), isFalse);
    });
  });

  group('every key resolves to a real sentence', () {
    test('every key in the list is handled by the screen', () async {
      // The failure this catches: a story added to the list with no case in
      // `_resolve`, which would print an empty card on a child's phone.
      final l10n = await AppLocalizations.delegate.load(const Locale('en'));
      for (final story in SocialStories.all) {
        expect(
          SocialStoryScreen.resolveForTest(l10n, story.title).trim(),
          isNotEmpty,
          reason: 'title key ${story.title} is not handled',
        );
        for (final card in story.cards) {
          expect(
            SocialStoryScreen.resolveForTest(l10n, card.text).trim(),
            isNotEmpty,
            reason: 'card key ${card.text} is not handled',
          );
        }
      }
    });

    test('an unknown key resolves to nothing, not to the key itself', () async {
      // Printing `storyBloodTest1` on screen is worse than printing nothing:
      // the child cannot read it and the adult does not notice.
      final l10n = await AppLocalizations.delegate.load(const Locale('en'));
      expect(SocialStoryScreen.resolveForTest(l10n, 'notAKey'), '');
    });

    test('the Arabic story says the same number of things', () async {
      final en = await AppLocalizations.delegate.load(const Locale('en'));
      final ar = await AppLocalizations.delegate.load(const Locale('ar'));
      for (final story in SocialStories.all) {
        expect(
          SocialStoryScreen.resolveForTest(ar, story.title).trim(),
          isNotEmpty,
          reason: '${story.id} has no Arabic title',
        );
        for (final card in story.cards) {
          final english = SocialStoryScreen.resolveForTest(en, card.text);
          final arabic = SocialStoryScreen.resolveForTest(ar, card.text);
          expect(arabic.trim(), isNotEmpty,
              reason: '${card.text} untranslated');
          // Not a length comparison — a translation is allowed to be longer or
          // shorter. What it may not be is the English string, which is what an
          // ARB file that was copied and never translated produces.
          expect(arabic, isNot(english),
              reason: '${card.text} is still English');
        }
      }
    });
  });

  group('the screen', () {
    testWidgets('opens on the first card and shows one at a time', (t) async {
      final story = SocialStories.all.first;
      final l10n = await AppLocalizations.delegate.load(const Locale('en'));
      await t.pumpWidget(_wrap(SocialStoryScreen(story: story)));
      await t.pumpAndSettle();

      expect(find.text(story.cards.first.symbol), findsOneWidget);
      expect(
        find.text(
            SocialStoryScreen.resolveForTest(l10n, story.cards.first.text)),
        findsOneWidget,
      );
      // The second card is not on screen: a story that shows two cards at once
      // is a paragraph.
      expect(find.text(story.cards[1].symbol), findsNothing);
    });

    testWidgets('one tap moves forward exactly one card', (t) async {
      final story = SocialStories.all.first;
      await t.pumpWidget(_wrap(SocialStoryScreen(story: story)));
      await t.pumpAndSettle();

      await t.tap(find.text(story.cards.first.symbol));
      await t.pumpAndSettle();

      expect(find.text(story.cards[1].symbol), findsOneWidget);
      expect(find.text(story.cards.first.symbol), findsNothing);
    });

    testWidgets('tapping past the last card does nothing', (t) async {
      final story = SocialStories.all.first;
      final l10n = await AppLocalizations.delegate.load(const Locale('en'));
      await t.pumpWidget(_wrap(SocialStoryScreen(story: story)));
      await t.pumpAndSettle();

      // Walk to the last card the way a reader does, then keep tapping. The
      // first version of this test tapped the last card's symbol from the
      // first card, where that symbol is not on screen at all — it was
      // asserting the absence of a widget it had never reached.
      for (var i = 0; i < story.cards.length - 1; i++) {
        await t.tap(find.text(story.cards[i].symbol));
        await t.pumpAndSettle();
      }
      expect(find.text(story.cards.last.symbol), findsOneWidget);

      for (var i = 0; i < 3; i++) {
        await t.tap(find.text(story.cards.last.symbol));
        await t.pumpAndSettle();
      }

      // Still on the last card, and still saying so: tapping cannot run past
      // the end into a blank screen.
      expect(find.text(story.cards.last.symbol), findsOneWidget);
      expect(find.text(l10n.storyEnd), findsOneWidget);
    });

    testWidgets('the end of the story is stated, not left to be discovered',
        (t) async {
      final story = SocialStories.all.first;
      final l10n = await AppLocalizations.delegate.load(const Locale('en'));
      await t.pumpWidget(_wrap(SocialStoryScreen(story: story)));
      await t.pumpAndSettle();

      expect(find.text(l10n.storyEnd), findsNothing);
      for (var i = 0; i < story.cards.length - 1; i++) {
        await t.tap(find.text(story.cards[i].symbol));
        await t.pumpAndSettle();
      }
      expect(find.text(l10n.storyEnd), findsOneWidget);
    });

    testWidgets('the close button is present on the first card', (t) async {
      // "One tap to leave" has to be true from the first card, not only at the
      // end: a person who opened the wrong story should not have to read it.
      final story = SocialStories.all.first;
      final l10n = await AppLocalizations.delegate.load(const Locale('en'));
      await t.pumpWidget(_wrap(SocialStoryScreen(story: story)));
      await t.pumpAndSettle();

      expect(find.byTooltip(l10n.storyClose), findsOneWidget);
    });

    testWidgets('the list shows every story', (t) async {
      final l10n = await AppLocalizations.delegate.load(const Locale('en'));
      await t.pumpWidget(_wrap(const SocialStoriesScreen()));
      await t.pumpAndSettle();

      for (final story in SocialStories.all) {
        expect(
          find.text(SocialStoryScreen.resolveForTest(l10n, story.title)),
          findsOneWidget,
        );
      }
    });

    testWidgets('the list says how long each story is', (t) async {
      final l10n = await AppLocalizations.delegate.load(const Locale('en'));
      await t.pumpWidget(_wrap(const SocialStoriesScreen()));
      await t.pumpAndSettle();

      for (final story in SocialStories.all) {
        expect(
            find.text(l10n.storyCardCount(story.cards.length)), findsWidgets);
      }
    });
  });
}

Widget _wrap(Widget child) => MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('en'),
      home: child,
    );
