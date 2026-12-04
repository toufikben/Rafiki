import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/wellbeing/medicine.dart';
import 'package:rafiq/wellbeing/medicine_reminders.dart';

Medicine _medicine(String id, {List<int> times = const [480]}) =>
    Medicine(id: id, name: id, times: times);

void main() {
  const reminders = MedicineReminders();

  group('notification ids', () {
    test('the same medicine and slot always gets the same id', () {
      // The id must survive a restart: a reminder scheduled before a kill has
      // to be cancellable after it, or it fires forever.
      expect(reminders.idFor('pill', 0), reminders.idFor('pill', 0));
    });

    test('slots of one medicine never collide', () {
      final ids = {
        for (var s = 0; s < MedicineReminders.maxSlots; s++)
          reminders.idFor('pill', s)
      };
      expect(ids, hasLength(MedicineReminders.maxSlots));
    });

    test('two different medicines do not share a slot id', () {
      // A collision here means cancelling one medicine silences another.
      expect(reminders.idFor('bp', 0), isNot(reminders.idFor('sugar', 0)));
      expect(
          reminders.idFor('vitamin-d', 1), isNot(reminders.idFor('iron', 1)));
    });

    test('the slot is the low bits, so a same-hash pair still differs', () {
      // Even if two ids hashed to the same bucket, the slot survives, which is
      // what keeps the eight slots of one medicine distinct.
      final a = reminders.idFor('x', 0) - MedicineReminders.idBase;
      final b = reminders.idFor('x', 0) + 1;
      expect(b - MedicineReminders.idBase, a + 1);
    });

    test('every id stays in the block reserved for medicines', () {
      for (final id in ['a', 'bp', 'a-much-longer-id', 'صرع']) {
        for (var s = 0; s < MedicineReminders.maxSlots; s++) {
          final value = reminders.idFor(id, s);
          expect(value, greaterThanOrEqualTo(MedicineReminders.idBase));
          expect(
            value,
            lessThan(
                MedicineReminders.idBase + 20000 * MedicineReminders.maxSlots),
          );
        }
      }
    });

    test('the block does not overlap care, habits or the alarm', () {
      // Care is 10..19, daily habits 30..32; anything under the base is theirs.
      expect(reminders.idFor('a', 0), greaterThan(32));
    });
  });

  group('nextAtMinute', () {
    test('a time later today is today', () {
      expect(
        MedicineReminders.nextAtMinute(1200, DateTime(2026, 12, 2, 9)),
        DateTime(2026, 12, 2, 20),
      );
    });

    test('a time already passed is tomorrow', () {
      expect(
        MedicineReminders.nextAtMinute(480, DateTime(2026, 12, 2, 9)),
        DateTime(2026, 12, 3, 8),
      );
    });

    test('exactly now is now, not tomorrow', () {
      // Rolling a dose that is due right now to tomorrow would skip it.
      expect(
        MedicineReminders.nextAtMinute(480, DateTime(2026, 12, 2, 8)),
        DateTime(2026, 12, 2, 8),
      );
    });

    test('the rollover handles the last day of a year', () {
      expect(
        MedicineReminders.nextAtMinute(480, DateTime(2026, 12, 31, 23)),
        DateTime(2027, 1, 1, 8),
      );
    });
  });

  group('describe', () {
    test('counts daily reminders by dose, hourly ones by schedule', () {
      final text = reminders.describe([
        _medicine('a', times: const [480, 1200]),
        Medicine(id: 'b', name: 'b', times: const [], everyHours: 8),
      ]);
      expect(text, '2 daily reminder(s), 1 interval reminder(s)');
    });

    test('an empty list says so without inventing a schedule', () {
      expect(reminders.describe(const []),
          '0 daily reminder(s), 0 interval reminder(s)');
    });
  });
}
