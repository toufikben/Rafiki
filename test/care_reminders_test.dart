import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/core/models/pet_state.dart';
import 'package:rafiq/engine/needs_system.dart';
import 'package:rafiq/features/home/care_reminders.dart';
import 'package:rafiq/l10n/app_localizations_ar.dart';
import 'package:rafiq/l10n/app_localizations_en.dart';
import 'package:rafiq/services/notification_service.dart';

void main() {
  PetState pet({double hunger = 0.9, double hydration = 0.9}) => PetState()
    ..name = 'Rafi'
    ..species = 'dog'
    ..hunger = hunger
    ..hydration = hydration;

  final now = DateTime(2026, 10, 4, 10);

  test('the hunger reminder lands when food will reach 30%', () {
    final reminders =
        careRemindersFor(pet(hunger: 0.9), AppLocalizationsEn(), now);
    final hunger = reminders.firstWhere((r) => r.id == 0);
    final expectedHours = (0.9 - 0.3) / NeedsSystem.hungerDecayPerHour;
    expect(
      hunger.at.difference(now).inMinutes,
      closeTo(expectedHours * 60, 1),
    );
    expect(hunger.title, contains('Rafi'));
  });

  test('an already hungry pet asks soon, not in the past', () {
    final reminders =
        careRemindersFor(pet(hunger: 0.1), AppLocalizationsEn(), now);
    final hunger = reminders.firstWhere((r) => r.id == 0);
    expect(hunger.at.isAfter(now), isTrue);
    expect(hunger.at.difference(now).inMinutes, lessThanOrEqualTo(30));
  });

  test('thirst gets its own reminder only when it is not at the same time', () {
    final same = careRemindersFor(
        pet(hunger: 0.9, hydration: 0.84), AppLocalizationsEn(), now);
    expect(same.where((r) => r.id == 1), isEmpty);
    final apart = careRemindersFor(
        pet(hunger: 0.95, hydration: 0.4), AppLocalizationsEn(), now);
    expect(apart.where((r) => r.id == 1), isNotEmpty);
  });

  test('a missing-you reminder is always one day out', () {
    final reminders = careRemindersFor(pet(), AppLocalizationsEn(), now);
    final missing = reminders.firstWhere((r) => r.id == 2);
    expect(missing.at, now.add(const Duration(hours: 24)));
  });

  test('reminders are written in the language the user reads', () {
    final reminders = careRemindersFor(pet(), AppLocalizationsAr(), now);
    for (final r in reminders) {
      expect(RegExp(r'[؀-ۿ]').hasMatch(r.title + r.body), isTrue);
    }
  });

  group('quiet hours', () {
    test('late evening moves to the next morning', () {
      expect(
        NotificationService.outOfQuietHours(DateTime(2026, 10, 4, 23, 15)),
        DateTime(2026, 10, 5, NotificationService.quietEndHour),
      );
    });

    test('early morning waits until the quiet hours end', () {
      expect(
        NotificationService.outOfQuietHours(DateTime(2026, 10, 5, 3)),
        DateTime(2026, 10, 5, NotificationService.quietEndHour),
      );
    });

    test('daytime is left alone', () {
      final noon = DateTime(2026, 10, 4, 12, 30);
      expect(NotificationService.outOfQuietHours(noon), noon);
    });
  });
}
