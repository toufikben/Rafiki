import '../services/notification_service.dart';
import 'medicine.dart';

/// Turns the stored schedules into the notifications that bring a person back.
///
/// ## Why the ids are derived, not positional
///
/// The obvious implementation numbers medicines by their position in the list.
/// That breaks the moment one is deleted: every id after it shifts, so the
/// cancel that was meant for the deleted medicine silences a different one, and
/// tomorrow's reminder for a medicine the person still takes never arrives.
/// Deriving the id from the medicine's own id and the dose slot makes a cancel
/// target exactly what it names, and it survives reordering, renaming and
/// restoring from a backup.
///
/// ## Why the whole range is cancelled first
///
/// A schedule can shrink (two doses a day becomes one), move (08:00 becomes
/// 09:00), or disappear. A notification already handed to Android cannot be
/// edited, only replaced or cancelled, so the only correct sequence is: cancel
/// everything this medicine could own, then schedule what is true now. The
/// alternative — scheduling over the top — leaves a dose the person already
/// removed still firing, which is the one failure a medicine reminder must not
/// have.
class MedicineReminders {
  const MedicineReminders();

  /// Notification ids this class may use. Distinct from the care scheduler
  /// (10..19), the daily habits (30..32) and the alarm, so nothing here can
  /// silence something else.
  static const int idBase = 10000;

  /// How many dose slots one medicine may have scheduled. More than a handful
  /// of doses a day is not a schedule a person enters by hand.
  static const int maxSlots = 8;

  /// A stable id for one dose slot of one medicine.
  ///
  /// FNV-1a over the medicine id, folded into the reserved block. Collisions are
  /// possible in principle, so the block is wide (20000 ids × 8 slots) and the
  /// slot is added in the low bits rather than mixed into the hash: two
  /// medicines colliding would have to collide on all eight slots to swap
  /// reminders, and the same medicine's slots never collide with each other.
  int idFor(String medicineId, int slot) {
    var hash = 0x811c9dc5;
    for (final unit in medicineId.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0x7fffffff;
    }
    return idBase + (hash % 20000) * maxSlots + (slot % maxSlots);
  }

  /// The next occurrence of a wall-clock minute, today or tomorrow.
  static DateTime nextAtMinute(int minute, DateTime now) {
    final today =
        DateTime(now.year, now.month, now.day).add(Duration(minutes: minute));
    if (!today.isBefore(now)) return today;
    return DateTime(now.year, now.month, now.day + 1)
        .add(Duration(minutes: minute));
  }

  /// Replaces every medicine notification with the schedules that are current.
  ///
  /// Fixed times repeat daily, so they are scheduled as daily reminders. An
  /// hourly schedule is anchored to the last dose the person actually took,
  /// which moves with every "took it" press, so only the next dose is
  /// scheduled and it is re-scheduled each time the record changes.
  Future<void> apply(
    List<Medicine> medicines, {
    required DateTime now,
    required String Function(String name) title,
    required String body,
  }) async {
    for (final medicine in medicines) {
      for (var slot = 0; slot < maxSlots; slot++) {
        await NotificationService.cancel(idFor(medicine.id, slot));
      }
    }

    for (final medicine in medicines) {
      final heading = title(medicine.name);
      final hourly = medicine.everyHours;
      if (hourly != null && hourly > 0) {
        final next = medicine.nextDose(now);
        if (next == null) continue;
        // A dose that repeats cannot rely on the app being opened again: the
        // old code scheduled exactly one reminder and re-scheduled the next
        // one only when the person pressed "took it", so a user who did not
        // open the app was never reminded a second time. A bounded series of
        // one-shots covers a day (or the slot budget, whichever is smaller)
        // and is rebuilt from scratch on every change.
        final perDay = (24 / hourly).ceil();
        final count = perDay < maxSlots ? perDay : maxSlots;
        for (var slot = 0; slot < count; slot++) {
          await NotificationService.scheduleOnce(
            id: idFor(medicine.id, slot),
            at: next.add(Duration(hours: hourly * slot)),
            title: heading,
            body: body,
          );
        }
        continue;
      }
      for (var slot = 0; slot < medicine.times.length; slot++) {
        if (slot >= maxSlots) break;
        await NotificationService.scheduleDaily(
          id: idFor(medicine.id, slot),
          at: nextAtMinute(medicine.times[slot], now),
          title: heading,
          body: body,
        );
      }
    }
  }

  /// Cancels every notification one medicine could own.
  ///
  /// Separate from [apply] because a deleted medicine is no longer in the list,
  /// so nothing would cancel its reminders: the dose the person removed would
  /// keep firing every day, which is the worst possible leftover.
  Future<void> cancelFor(String medicineId) async {
    for (var slot = 0; slot < maxSlots; slot++) {
      await NotificationService.cancel(idFor(medicineId, slot));
    }
  }

  /// What a diagnostics report can say without naming a medicine.
  String describe(List<Medicine> medicines) {
    var daily = 0;
    var hourly = 0;
    for (final medicine in medicines) {
      if (medicine.everyHours != null) {
        hourly++;
      } else {
        daily += medicine.times.length;
      }
    }
    return '$daily daily reminder(s), $hourly interval reminder(s)';
  }
}
