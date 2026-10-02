import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/ai/pet_remarks.dart';
import 'package:rafiq/core/models/pet_state.dart';
import 'package:rafiq/l10n/app_localizations.dart';

/// The companion decides for itself when to speak: it mentions the need that
/// hurts most, and when nothing hurts it tries to keep the user company.
void main() {
  final now = DateTime(2026, 1, 1, 12, 30);

  PetState pet({
    double hunger = 0.8,
    double hydration = 0.85,
    double energy = 1.0,
    double happiness = 0.7,
    DateTime? lastInteraction,
  }) {
    return PetState()
      ..name = 'رفيق'
      ..hunger = hunger
      ..hydration = hydration
      ..energy = energy
      ..happiness = happiness
      ..lastInteraction = lastInteraction ?? DateTime(2026, 1, 1, 12);
  }

  Future<AppLocalizations> words(WidgetTester tester, Locale locale) async {
    AppLocalizations? captured;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: const [Locale('en'), Locale('ar')],
        locale: locale,
        home: Builder(
          builder: (context) {
            captured = AppLocalizations.of(context);
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    return captured!;
  }

  group('choosing a line', () {
    PetRemark say({
      double hunger = 0.8,
      double hydration = 0.85,
      double energy = 1.0,
      double happiness = 0.7,
      Duration sinceInteraction = Duration.zero,
      double roll = 0,
    }) {
      return pickRemark(
        hunger: hunger,
        hydration: hydration,
        energy: energy,
        happiness: happiness,
        sinceInteraction: sinceInteraction,
        roll: roll,
      );
    }

    test('an empty belly is the first thing the pet mentions', () {
      expect(
        say(hunger: 0.1, hydration: 0.1, energy: 0.1, roll: 0.9),
        PetRemark.hungry,
      );
    });

    test('thirst comes after hunger', () {
      expect(
        say(hunger: 0.9, hydration: 0.2, energy: 0.1, roll: 0.9),
        PetRemark.thirsty,
      );
    });

    test('an exhausted pet talks about sleep', () {
      expect(
        say(
          hunger: 0.9,
          hydration: 0.9,
          energy: 0.1,
          sinceInteraction: const Duration(minutes: 30),
          roll: 0.9,
        ),
        PetRemark.tired,
      );
    });

    test('a pet nobody has touched for a while asks for company', () {
      expect(
        say(sinceInteraction: const Duration(minutes: 6), roll: 0.1),
        PetRemark.lonely,
      );
    });

    test('a pet that was just touched does not complain of loneliness', () {
      expect(say(roll: 0.1), isNot(PetRemark.lonely));
    });

    test('a happy pet with nothing to complain about invites play', () {
      expect(say(happiness: 0.9, roll: 0.1), PetRemark.playful);
    });

    test('nothing hurts, so the pet only ever jokes or settles in', () {
      for (var step = 0; step <= 20; step++) {
        expect(
          [
            PetRemark.content,
            PetRemark.jokeOne,
            PetRemark.jokeTwo,
            PetRemark.jokeThree,
            PetRemark.jokeFour,
          ],
          contains(say(happiness: 0.5, roll: step / 20)),
        );
      }
    });

    test('the jokes rotate instead of repeating one line', () {
      final told = <PetRemark>{};
      for (var step = 0; step < 40; step++) {
        told.add(say(happiness: 0.5, roll: step / 40));
      }
      expect(
        told.where((remark) => remark.name.startsWith('joke')),
        hasLength(4),
      );
    });

    test('the same roll gives the pet the same line', () {
      final waiting = const Duration(minutes: 20);
      expect(
        say(sinceInteraction: waiting, roll: 0.5),
        say(sinceInteraction: waiting, roll: 0.5),
      );
    });
  });

  group('speaking on its own', () {
    testWidgets('an empty belly is what the pet says out loud', (
      tester,
    ) async {
      final l10n = await words(tester, const Locale('ar'));

      final line = spontaneousRemark(
        pet: pet(hunger: 0.1),
        l10n: l10n,
        now: now,
        roll: 0.05,
      );

      expect(line, petRemarkText(l10n, PetRemark.hungry, 'رفيق'));
    });

    testWidgets('the hour spent alone is what the pet says out loud', (
      tester,
    ) async {
      final l10n = await words(tester, const Locale('ar'));

      final line = spontaneousRemark(
        pet: pet(lastInteraction: now.subtract(const Duration(hours: 3))),
        l10n: l10n,
        now: now,
        roll: 0.05,
      );

      expect(line, petRemarkText(l10n, PetRemark.lonely, 'رفيق'));
    });

    testWidgets('the pet is not always in the mood to talk', (tester) async {
      final l10n = await words(tester, const Locale('ar'));

      expect(
        spontaneousRemark(pet: pet(), l10n: l10n, now: now, roll: 0.95),
        isNull,
      );
      expect(
        spontaneousRemark(pet: pet(), l10n: l10n, now: now, roll: 0.05),
        isNotNull,
      );
    });
  });

  group('the words', () {
    testWidgets('every remark has a line in both languages', (tester) async {
      final english = await words(tester, const Locale('en'));
      final arabic = await words(tester, const Locale('ar'));

      for (final remark in PetRemark.values) {
        expect(petRemarkText(english, remark, 'Rafi'), isNotEmpty);
        final arabicLine = petRemarkText(arabic, remark, 'رفيق');
        expect(arabicLine, isNotEmpty);
        expect(
          arabicLine,
          isNot(petRemarkText(english, remark, 'Rafi')),
          reason: '$remark was never translated',
        );
        expect(
          arabicLine,
          contains('رفيق'),
          reason: '$remark should come from the pet it names',
        );
      }
    });
  });
}
