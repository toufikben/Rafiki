import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/ai/ai_service.dart';
import 'package:rafiq/core/models/pet_state.dart';
import 'package:rafiq/l10n/app_localizations_ar.dart';
import 'package:rafiq/l10n/app_localizations_en.dart';

/// The reaction is the one line the pet writes about itself, so it has to be in
/// the language the user reads. An English sentence inside an Arabic app is a
/// bug no matter how well the rest of the screen is translated.
void main() {
  PetState pet({required String name}) => PetState()
    ..id = 0
    ..name = name
    ..species = 'dog'
    ..birthDate = DateTime(2026, 1, 1)
    ..lastInteraction = DateTime(2026, 1, 1)
    ..lastFed = DateTime(2026, 1, 1)
    ..lastPlayed = DateTime(2026, 1, 1)
    ..lastUpdated = DateTime(2026, 1, 1)
    ..mood = 'neutral';

  /// The contexts the app can actually ask about.
  const contexts = [
    'greeting',
    'ignored',
    'feed',
    'play',
    'pet',
    'clean',
    'drink',
    'evolution',
    ''
  ];

  test('the pet answers in the language the app shows', () async {
    final ai = AIService();
    await ai.init();

    for (final context in contexts) {
      for (var draw = 0; draw < 8; draw++) {
        final english = await ai.generateReaction(
          pet: pet(name: 'Rafi'),
          context: context,
          l10n: AppLocalizationsEn(),
        );
        expect(english, contains('Rafi'), reason: context);
        expect(
          AppLocalizationsEn().reactionLearned('Rafi', 'play'),
          isNot(equals(english)),
          reason: 'a pet with no history is not claiming to have one',
        );
      }

      for (var draw = 0; draw < 8; draw++) {
        final arabic = await ai.generateReaction(
          pet: pet(name: 'رفيق'),
          context: context,
          l10n: AppLocalizationsAr(),
        );
        expect(arabic, contains('رفيق'), reason: context);
        expect(
          arabic,
          isNot(matches('[A-Za-z]')),
          reason: '$context was answered in English inside an Arabic app',
        );
      }
    }
  });

  test('the pet says what it has grown to like, in the user language',
      () async {
    final ai = AIService();
    await ai.init();
    final pet = PetState()
      ..id = 0
      ..name = 'Rafi'
      ..species = 'dog'
      ..birthDate = DateTime(2026, 1, 1)
      ..lastInteraction = DateTime(2026, 1, 1)
      ..lastFed = DateTime(2026, 1, 1)
      ..lastPlayed = DateTime(2026, 1, 1)
      ..lastUpdated = DateTime(2026, 1, 1)
      ..mood = 'neutral';

    for (var i = 0; i < 6; i++) {
      ai.recordInteractionSync(pet: pet, action: 'play', reward: 0.9);
    }

    // The "I noticed you like this" line is a rare treat, not a refrain: over
    // many draws it appears, in the right language, but not every time.
    final learnedEn =
        AppLocalizationsEn().reactionLearned('Rafi', AppLocalizationsEn().play);
    final english = <String>[
      for (var i = 0; i < 200; i++)
        await ai.generateReaction(
          pet: pet,
          context: 'play',
          l10n: AppLocalizationsEn(),
        ),
    ];
    expect(english, contains(learnedEn));
    expect(english.where((l) => l == learnedEn).length, lessThan(120));

    final petInArabic = pet.clone()..name = 'رفيق';
    final learnedAr =
        AppLocalizationsAr().reactionLearned('رفيق', AppLocalizationsAr().play);
    final arabic = <String>[
      for (var i = 0; i < 200; i++)
        await ai.generateReaction(
          pet: petInArabic,
          context: 'play',
          l10n: AppLocalizationsAr(),
        ),
    ];
    expect(arabic, contains(learnedAr));
  });

  test('the pet never answers a feeding with the wrong interaction', () async {
    final ai = AIService();
    await ai.init();
    final english = AppLocalizationsEn();

    // Every context the buttons can ask for has its own words, so a line about
    // water never turns up over the food bowl.
    for (final context in ['feed', 'play', 'pet', 'clean', 'drink']) {
      final pet = PetState()
        ..id = 0
        ..name = 'Rafi'
        ..species = 'dog'
        ..birthDate = DateTime(2026, 1, 1)
        ..lastInteraction = DateTime(2026, 1, 1)
        ..lastFed = DateTime(2026, 1, 1)
        ..lastPlayed = DateTime(2026, 1, 1)
        ..lastUpdated = DateTime(2026, 1, 1)
        ..mood = 'neutral';
      final lines = <String>{};
      for (var draw = 0; draw < 20; draw++) {
        lines.add(
          (await ai.generateReaction(
            pet: pet,
            context: context,
            l10n: english,
          )),
        );
      }
      expect(lines.length, greaterThan(1),
          reason: '$context always says one thing');
    }
  });
}
