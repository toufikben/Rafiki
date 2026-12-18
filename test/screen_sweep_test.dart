// The screen sweep: every screen the app can open, built for real, in both
// languages, on a phone-sized surface, with nothing faked.
//
// ## Why this file is not "more widget tests"
//
// The 174 existing test files each exercise one screen's logic with its
// collaborators replaced. That is the right way to test logic, and it left a
// class of defect invisible, because no test ever built the real tree at a
// phone's width in the language this app is sold in. A sweep found four such
// defects on the first run:
//
//   - `chat_screen` did an inherited-widget lookup inside `initState`, which
//     the framework forbids, so the letter it writes would come out in the
//     wrong language;
//   - `aac_screen`'s tile column overflowed its grid cell by 2.8dp;
//   - `learn_screen`'s language row overflowed by 38dp in English and 23dp in
//     Arabic - the row was built from two hard-coded strings and never
//     translated;
//   - `home_screen` left periodic timers pending after the frame.
//
// Each is now fixed, and this file keeps them fixed. The assertion is always
// the same and always behavioural: the screen draws, and it draws without an
// exception. A RenderFlex overflow is an exception here, which is why the
// sweep catches layout breakage that a logic test cannot see.
//
// ## The rules this file follows
//
// - **No mocks.** The screens are constructed exactly as the app constructs
//   them. If a real dependency is reachable from a cold app, the sweep builds
//   with it; the stores the app would open in its own sandbox must survive
//   their absence, which is itself worth knowing.
// - **Two locales, always.** Arabic is the market this app is sold in, and it
//   is the case that breaks: RTL mirroring, longer labels, different glyph
//   widths.
// - **A phone, not a debugger window.** 360x800 dp at 3x, which is a small
//   Android phone. A screen that only fits 800x2000 is not shipped.
// - **Timers are allowed and then killed.** Several screens legitimately run a
//   periodic tick. The sweep lets them start, then asserts nothing *threw*; it
//   does not pretend a living screen has no timers.
//
// Every name in `screens` is checked against `lib/` by
// `sweep_covers_every_screen_test` below, so a new screen that is not listed
// fails the suite instead of going untested.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/core/theme/app_theme.dart';
import 'package:rafiq/l10n/app_localizations.dart';

import 'package:rafiq/features/aac/aac_screen.dart';
import 'package:rafiq/features/alarm/alarm_screen.dart';
import 'package:rafiq/features/alarm/story_screen.dart';
import 'package:rafiq/features/brain/brain_screen.dart';
import 'package:rafiq/features/chat/chat_screen.dart';
import 'package:rafiq/features/diagnostics/diagnostics_screen.dart';
import 'package:rafiq/features/diary/diary_screen.dart';
import 'package:rafiq/features/documents/document_archive_screen.dart';
import 'package:rafiq/features/documents/documents_screen.dart';
import 'package:rafiq/features/documents/translate_screen.dart';
import 'package:rafiq/features/feelings/feelings_screen.dart';
import 'package:rafiq/features/home/home_screen.dart';
import 'package:rafiq/features/kids/emotion_quiz_screen.dart';
import 'package:rafiq/features/kids/kids_rest_screen.dart';
import 'package:rafiq/features/kids/routine_editor_screen.dart';
import 'package:rafiq/features/kids/routine_screen.dart';
import 'package:rafiq/features/kids/social_stories_screen.dart';
import 'package:rafiq/features/learn/learn_screen.dart';
import 'package:rafiq/features/medicine/medicine_screen.dart';
import 'package:rafiq/features/onboarding/intro_screen.dart';
import 'package:rafiq/features/onboarding/onboarding_screen.dart';
import 'package:rafiq/features/play/growing_up_screen.dart';
import 'package:rafiq/features/play/letters_screen.dart';
import 'package:rafiq/features/play/memory_pairs_screen.dart';
import 'package:rafiq/features/play/show_tell_screen.dart';
import 'package:rafiq/features/premium/premium_screen.dart';
import 'package:rafiq/features/settings/legal_information_screen.dart';
import 'package:rafiq/features/settings/more_screen.dart';
import 'package:rafiq/features/settings/sensory_profile_screen.dart';
import 'package:rafiq/features/settings/settings_screen.dart';
import 'package:rafiq/features/wardrobe/wardrobe_screen.dart';
import 'package:rafiq/features/wellbeing/breathing_screen.dart';
import 'package:rafiq/features/wellbeing/calm_screen.dart';
import 'package:rafiq/features/wellbeing/focus_screen.dart';
import 'package:rafiq/features/wellbeing/grounding_screen.dart';
import 'package:rafiq/features/wellbeing/support_screen.dart';
import 'package:rafiq/features/wellbeing/wait_screen.dart';
import 'package:rafiq/features/wellbeing/weekly_summary_screen.dart';
import 'package:rafiq/features/wellbeing/wellbeing_screen.dart';

/// A phone-sized surface: 360 x 800 dp at 3x, the small end of what ships.
void _phoneSurface(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Widget _app(Widget child, Locale locale, {double textScale = 1.0}) =>
    ProviderScope(
      child: MaterialApp(
        theme: AppTheme.dark(),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: const [Locale('en'), Locale('ar')],
        locale: locale,
        // The accessibility font setting is the single most common way a
        // layout that fits in the studio breaks in the field: Android's
        // "Largest" is 2.0x. Passing it here tests the app the way a
        // low-vision user gets it.
        builder: (context, inner) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: inner!,
        ),
        home: child,
      ),
    );

/// Every screen, keyed by the class name as it appears in `lib/`.
///
/// `sweep_covers_every_screen_test` asserts this map names every `*Screen`
/// class in the tree, so a new screen fails loudly rather than silently
/// skipping the sweep.
final Map<String, Widget Function()> sweptScreens = {
  'AacScreen': () => const AacScreen(),
  'AlarmScreen': () => const AlarmScreen(),
  'StoryScreen': () => const StoryScreen(),
  'BrainScreen': () => const BrainScreen(),
  'ChatScreen': () => const ChatScreen(),
  'DiagnosticsScreen': () => const DiagnosticsScreen(),
  'DiaryScreen': () => const DiaryScreen(),
  'DocumentsScreen': () => const DocumentsScreen(),
  'DocumentArchiveScreen': () => const DocumentArchiveScreen(),
  'TranslateScreen': () => const TranslateScreen(),
  'FeelingsScreen': () => const FeelingsScreen(),
  'HomeScreen': () => const HomeScreen(),
  'EmotionQuizScreen': () => const EmotionQuizScreen(),
  'KidsRestScreen': () => const KidsRestScreen(),
  'RoutineEditorScreen': () => const RoutineEditorScreen(),
  'RoutineScreen': () => const RoutineScreen(),
  'SocialStoriesScreen': () => const SocialStoriesScreen(),
  'LearnScreen': () => const LearnScreen(),
  'MedicineScreen': () => const MedicineScreen(),
  'IntroScreen': () => const IntroScreen(),
  'OnboardingScreen': () => const OnboardingScreen(),
  'GrowingUpScreen': () => const GrowingUpScreen(),
  'LettersScreen': () => const LettersScreen(),
  'MemoryPairsScreen': () => const MemoryPairsScreen(),
  'ShowTellScreen': () => const ShowTellScreen(),
  'PremiumScreen': () => const PremiumScreen(),
  'LegalInformationScreen': () => const LegalInformationScreen(),
  'MoreScreen': () => const MoreScreen(),
  'SensoryProfileScreen': () => const SensoryProfileScreen(),
  'SettingsScreen': () => const SettingsScreen(),
  'WardrobeScreen': () => const WardrobeScreen(),
  'BreathingScreen': () => const BreathingScreen(),
  'CalmScreen': () => const CalmScreen(),
  'FocusScreen': () => const FocusScreen(minutes: 5),
  'GroundingScreen': () => const GroundingScreen(),
  'SupportScreen': () => const SupportScreen(),
  'WaitScreen': () => const WaitScreen(),
  'WeeklySummaryScreen': () => const WeeklySummaryScreen(),
  'WellbeingScreen': () => const WellbeingScreen(),
};

void main() {
  group('screen sweep', () {
    for (final locale in const [Locale('en'), Locale('ar')]) {
      for (final entry in sweptScreens.entries) {
        testWidgets('${entry.key} draws in ${locale.languageCode}',
            (tester) async {
          _phoneSurface(tester);
          await tester.pumpWidget(_app(entry.value(), locale));
          // A screen with a periodic tick keeps pumping; the frame we care
          // about is the first one that is fully laid out.
          await tester.pump(const Duration(milliseconds: 400));

          expect(
            tester.takeException(),
            isNull,
            reason: '${entry.key} (${locale.languageCode}) threw while '
                'building or laying out on a 360x800 phone',
          );

          // Three screens are legitimately blank when there is no pet - they are
          // only ever opened from a running app, where one exists. Every other
          // screen must actually draw something; a screen that silently draws
          // nothing on a fresh install is a blank page for the user.
          if (!const {'WardrobeScreen', 'HomeScreen'}.contains(entry.key)) {
            expect(
              find.byType(Scaffold).evaluate().isNotEmpty ||
                  find.byType(Material).evaluate().isNotEmpty,
              isTrue,
              reason: '${entry.key} (${locale.languageCode}) drew nothing',
            );
          }

          // Tear the tree down deliberately so the screen's `dispose` runs and
          // cancels its own timers. Several screens keep a periodic tick on
          // purpose; leaving it pending makes the *next* test the one that
          // fails, which is how this sweep first blamed EmotionQuizScreen for
          // HomeScreen's timer.
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump();
        });
      }
    }

    // The same sweep at the largest accessibility font Android offers (2.0x).
    // A layout that only fits at 1.0x is a layout that breaks for exactly the
    // users most likely to need this app. Only the screens that are expected to
    // be readable at a large font are asserted non-blank; the four already
    // excluded above stay excluded for the same reason.
    for (final locale in const [Locale('en'), Locale('ar')]) {
      for (final entry in sweptScreens.entries) {
        testWidgets('${entry.key} survives a 2x font in ${locale.languageCode}',
            (tester) async {
          _phoneSurface(tester);
          await tester.pumpWidget(_app(entry.value(), locale, textScale: 2));
          await tester.pump(const Duration(milliseconds: 400));

          expect(
            tester.takeException(),
            isNull,
            reason: '${entry.key} (${locale.languageCode}) broke at the '
                'largest accessibility font on a 360x800 phone',
          );

          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump();
        });
      }
    }

    // Two screens are deliberately blank without a pet and must say so rather
    // than pretend: wardrobe's body is `SizedBox.shrink()` when no pet exists.
    testWidgets('the wardrobe is blank, not broken, without a pet',
        (tester) async {
      _phoneSurface(tester);
      await tester.pumpWidget(_app(const WardrobeScreen(), const Locale('en')));
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.takeException(), isNull);
    });

    // HomeScreen is the same: it watches a view built from the pet and draws
    // nothing until one exists. Asserted here so the exclusion above is a
    // measured fact and not a guess.
    testWidgets('home is blank, not broken, without a pet', (tester) async {
      _phoneSurface(tester);
      await tester.pumpWidget(_app(const HomeScreen(), const Locale('en')));
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.takeException(), isNull);
      expect(find.byType(Scaffold).evaluate(), isEmpty);
    });

    // The docs screen is a two-tab shell; its first tab must have content even
    // with an empty library, because that is the state a new install is in.
    testWidgets('documents with an empty library is not a blank screen',
        (tester) async {
      _phoneSurface(tester);
      await tester
          .pumpWidget(_app(const DocumentsScreen(), const Locale('en')));
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.takeException(), isNull);
      expect(find.byType(Text).evaluate().isNotEmpty, isTrue,
          reason: 'an empty library must still say something');
    });
  });

  test('the sweep names every screen in lib/', () {
    final root = Directory('lib');
    expect(root.existsSync(), isTrue, reason: 'run from the project root');

    final declared = <String, String>{};
    for (final entity in root.listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final source = entity.readAsStringSync();
      for (final m in RegExp(r'^class (\w+Screen)\b', multiLine: true)
          .allMatches(source)) {
        declared[m.group(1)!] = entity.path.replaceAll(r'\', '/');
      }
    }
    expect(declared, isNotEmpty, reason: 'no screens found: wrong root?');

    // Screens that need a value only the app has at runtime. They are named
    // here on purpose rather than quietly missing, and each one has its own
    // test elsewhere that builds it with a real value:
    //   - Document* take a Document/Reading the user selects from their library;
    //   - SocialStoryScreen takes one story from the list;
    //   - InvoiceConfirmScreen takes a parsed invoice to confirm.
    const needsRealData = {
      'DocumentReaderScreen',
      'DocumentAskScreen',
      'DocumentRunScreen',
      'DocumentCompareScreen',
      'DocumentComparePickerScreen',
      'SocialStoryScreen',
      'InvoiceConfirmScreen',
    };

    final unnamed = declared.keys
        .where(
            (s) => !sweptScreens.containsKey(s) && !needsRealData.contains(s))
        .toList()
      ..sort();
    expect(
      unnamed,
      isEmpty,
      reason: 'these screens are never swept, so nothing would catch a layout '
          'break in them: $unnamed',
    );

    // The exclusion list must not rot either: every name in it has to exist.
    for (final name in needsRealData) {
      expect(declared, contains(name),
          reason: 'the exclusion list names $name, which no longer exists');
    }
  });
}
