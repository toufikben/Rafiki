import '../../ai/pet_remarks.dart';
import '../../core/models/pet_state.dart';
import '../../engine/needs_system.dart';
import '../../l10n/app_localizations.dart';
import '../../services/notification_service.dart';

/// When the pet will next need its person, predicted from the same decay
/// rates the simulation uses. Scheduled as the app goes to the background and
/// replaced every time, so reminders always reflect the latest care.
List<CareReminder> careRemindersFor(
  PetState pet,
  AppLocalizations l10n,
  DateTime now,
) {
  final reminders = <CareReminder>[];
  Duration hoursUntil(double value, double threshold, double perHour) {
    if (value <= threshold) return const Duration(minutes: 30);
    final hours = (value - threshold) / perHour;
    return Duration(minutes: (hours * 60).round());
  }

  final hungerAt =
      now.add(hoursUntil(pet.hunger, 0.3, NeedsSystem.hungerDecayPerHour));
  reminders.add(CareReminder(
    id: 0,
    at: hungerAt,
    title: l10n.notifHungryTitle(pet.name),
    body: petRemarkText(l10n, PetRemark.hungry, pet.name),
  ));

  final thirstAt = now
      .add(hoursUntil(pet.hydration, 0.3, NeedsSystem.hydrationDecayPerHour));
  if (thirstAt.difference(hungerAt).abs() > const Duration(hours: 1)) {
    reminders.add(CareReminder(
      id: 1,
      at: thirstAt,
      title: l10n.notifThirstyTitle(pet.name),
      body: petRemarkText(l10n, PetRemark.thirsty, pet.name),
    ));
  }

  // A day without a visit: the pet misses its person.
  reminders.add(CareReminder(
    id: 2,
    at: now.add(const Duration(hours: 24)),
    title: l10n.missesYou(pet.name),
    body: l10n.comeBackSoon,
  ));
  return reminders;
}
