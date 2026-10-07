import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/core/models/pet_state.dart';
import 'package:rafiq/features/floating/overlay_pet_app.dart';
import 'package:rafiq/l10n/app_localizations_ar.dart';
import 'package:rafiq/l10n/app_localizations_en.dart';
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
    for (var tick = 0; tick < 40; tick++) {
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
        loadLanguage: () async => 'ar',
        listenToHost: false,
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
        loadLanguage: () async => 'en',
        listenToHost: false,
      ),
    );
    await tester.pump();

    expect(
      await waitForALine(tester),
      AppLocalizationsEn().remarkHungry('Rafi'),
    );
  });
}
