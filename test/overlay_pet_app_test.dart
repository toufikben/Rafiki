import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/core/models/pet_state.dart';
import 'package:rafiq/features/floating/overlay_pet_app.dart';
import 'package:rafiq/l10n/app_localizations_ar.dart';
import 'package:rafiq/l10n/app_localizations_en.dart';
import 'package:rafiq/render/pet_2d/floating_pet_view.dart';
import 'package:rafiq/render/pet_2d/pet_speech_bubble.dart';

/// The stamp the user carries around is the one place the companion really
/// lives, so it has to be able to speak there — in the language the user
/// picked, and without a screen of its own to hold the words.
void main() {
  PetState pet({required String name, required String language}) => PetState()
    ..name = name
    ..species = 'dog'
    ..hunger = 0.2
    ..birthDate = DateTime(2026, 1, 1)
    ..lastInteraction = DateTime(2026, 1, 1)
    ..lastFed = DateTime(2026, 1, 1)
    ..lastPlayed = DateTime(2026, 1, 1)
    ..lastUpdated = DateTime(2026, 1, 1)
    ..mood = 'neutral';

  /// The pet decides for itself when to talk, and some of those moments it
  /// has nothing to say. So a test waits through its schedule rather than
  /// forcing a line out of it.
  Future<String?> waitForALine(WidgetTester tester) async {
    for (var tick = 0; tick < 12; tick++) {
      await tester.pump(const Duration(seconds: 20));
      final bubbles = find.byType(PetSpeechBubble);
      if (bubbles.evaluate().isNotEmpty) {
        final words = find.descendant(
          of: bubbles,
          matching: find.byType(Text),
        );
        return tester.widget<Text>(words).data;
      }
    }
    return null;
  }

  testWidgets('the floating pet mentions an empty bowl in Arabic',
      (tester) async {
    await tester.pumpWidget(
      OverlayPetApp(
        loadPet: () async => pet(name: 'رفيق', language: 'ar'),
        languageMode: 'ar',
      ),
    );
    await tester.pump();

    expect(
      find.byType(PetSpeechBubble),
      findsNothing,
      reason: 'it has not had a reason to speak yet',
    );

    expect(
      await waitForALine(tester),
      AppLocalizationsAr().remarkHungry('رفيق'),
    );
  });

  testWidgets('the floating pet speaks the language the user picked',
      (tester) async {
    await tester.pumpWidget(
      OverlayPetApp(
        loadPet: () async => pet(name: 'Rafi', language: 'en'),
        languageMode: 'en',
      ),
    );
    await tester.pump();

    expect(
      await waitForALine(tester),
      AppLocalizationsEn().remarkHungry('Rafi'),
    );
  });

  /// The overlay isolate used to await the store opening before runApp, so the
  /// stamp's first painted frame waited on Isar. The language now arrives the
  /// same way the pet does: after the window exists.
  testWidgets('the stamp paints before the store answers the language',
      (tester) async {
    final answered = Completer<String>();
    await tester.pumpWidget(
      OverlayPetApp(
        loadPet: () async => pet(name: 'رفيق', language: 'ar'),
        loadLanguageMode: () => answered.future,
      ),
    );
    await tester.pump();

    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).locale,
      isNull,
      reason: 'the window is up while the language is still on its way',
    );

    answered.complete('ar');
    await tester.pump();

    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).locale,
      const Locale('ar'),
    );
  });

  /// A stamp left on the home screen for a whole day is the same window, so
  /// the companion it shows has to be the one on disk now — not the one that
  /// happened to be there when the window opened.
  testWidgets('the stamp re-reads the companion while the window is up',
      (tester) async {
    var reads = 0;
    await tester.pumpWidget(
      OverlayPetApp(
        loadPet: () async {
          reads++;
          return pet(
            name: reads == 1 ? 'Before' : 'After',
            language: 'en',
          );
        },
        refreshInterval: const Duration(seconds: 60),
      ),
    );
    await tester.pump();

    expect(
      tester.widget<FloatingPetView>(find.byType(FloatingPetView)).pet.name,
      'Before',
    );

    await tester.pump(const Duration(seconds: 60));
    await tester.pump();

    expect(reads, greaterThan(1));
    expect(
      tester.widget<FloatingPetView>(find.byType(FloatingPetView)).pet.name,
      'After',
    );
  });
}
