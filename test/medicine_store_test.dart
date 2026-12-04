import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/wellbeing/medicine.dart';

Medicine _medicine({
  List<int> times = const [480, 1200], // 08:00 and 20:00
  int? everyHours,
  int? remaining,
  int? dosesPerDay,
  List<String> taken = const [],
}) =>
    Medicine(
      id: 'm1',
      name: 'Pill',
      times: times,
      everyHours: everyHours,
      remaining: remaining,
      dosesPerDay: dosesPerDay,
      takenLog: taken,
    );

void main() {
  group('nextDose with fixed times', () {
    test('before the first dose, the first dose is next', () {
      final next = _medicine().nextDose(DateTime(2026, 12, 2, 7));
      expect(next, DateTime(2026, 12, 2, 8));
    });

    test('between doses, the later one is next', () {
      final next = _medicine().nextDose(DateTime(2026, 12, 2, 12));
      expect(next, DateTime(2026, 12, 2, 20));
    });

    test('after the last dose, tomorrow morning is next', () {
      final next = _medicine().nextDose(DateTime(2026, 12, 2, 21));
      expect(next, DateTime(2026, 12, 3, 8));
    });

    test('exactly at a dose time, that dose is next, not the one after', () {
      // Off-by-one here would let a person take a dose twice in a row.
      final next = _medicine().nextDose(DateTime(2026, 12, 2, 8));
      expect(next, DateTime(2026, 12, 2, 8));
    });

    test('an empty schedule has no next dose', () {
      expect(
          _medicine(times: const []).nextDose(DateTime(2026, 12, 2)), isNull);
    });

    test('the last day of a month rolls over correctly', () {
      final next = _medicine().nextDose(DateTime(2026, 12, 31, 21));
      expect(next, DateTime(2027, 1, 1, 8));
    });
  });

  group('nextDose with an hourly schedule', () {
    test('counts from the last taken dose', () {
      final now = DateTime(2026, 12, 2, 9);
      final taken = [Medicine.keyForMoment(DateTime(2026, 12, 2, 8))];
      final next =
          _medicine(times: const [], everyHours: 8, taken: taken).nextDose(now);
      expect(next, DateTime(2026, 12, 2, 16));
    });

    test('an overdue hourly dose is due now, not in the past', () {
      // Reporting a time in the past would show "due 3 hours ago" forever.
      final now = DateTime(2026, 12, 2, 20);
      final taken = [Medicine.keyForMoment(DateTime(2026, 12, 2, 8))];
      final next =
          _medicine(times: const [], everyHours: 8, taken: taken).nextDose(now);
      expect(next, now);
    });

    test('with nothing taken, the schedule starts now', () {
      final now = DateTime(2026, 12, 2, 9);
      expect(
        _medicine(times: const [], everyHours: 6).nextDose(now),
        now,
      );
    });
  });

  group('taking a dose', () {
    test('marking taken records the exact slot', () {
      final at = DateTime(2026, 12, 2, 8);
      final marked = _medicine().markTaken(at);
      expect(marked.takenAt(at), isTrue);
      expect(marked.takenLog, hasLength(1));
    });

    test('marking the same dose twice records it once', () {
      final at = DateTime(2026, 12, 2, 8);
      final marked = _medicine().markTaken(at).markTaken(at);
      expect(marked.takenLog, hasLength(1));
    });

    test('a taken dose is not reported as missed', () {
      final now = DateTime(2026, 12, 2, 9);
      final taken = _medicine().markTaken(DateTime(2026, 12, 2, 8));
      expect(taken.missedSince(DateTime(2026, 12, 2, 7), now), isEmpty);
    });

    test('an untaken dose is reported as missed', () {
      final now = DateTime(2026, 12, 2, 9);
      final missed = _medicine().missedSince(DateTime(2026, 12, 2, 7), now);
      expect(missed, [DateTime(2026, 12, 2, 8)]);
    });

    test('a mistake can be undone', () {
      final at = DateTime(2026, 12, 2, 8);
      final undone = _medicine().markTaken(at).markNotTaken(at);
      expect(undone.takenAt(at), isFalse);
    });

    test('the log is bounded so the file cannot grow forever', () {
      var medicine = _medicine(times: const []);
      for (var i = 0; i < 500; i++) {
        medicine = medicine.markTaken(
            DateTime(2026, 1, 1, 0, i % 60).add(Duration(days: i ~/ 60)));
      }
      expect(medicine.takenLog.length, lessThanOrEqualTo(400));
    });
  });

  group('missed doses', () {
    test('an hourly schedule reports no missed doses instead of guessing', () {
      // Without knowing when the person slept there is no honest count.
      final now = DateTime(2026, 12, 2, 12);
      final missed = _medicine(times: const [], everyHours: 8)
          .missedSince(DateTime(2026, 12, 2), now);
      expect(missed, isEmpty);
    });

    test('a window before the first dose finds nothing', () {
      final missed = _medicine()
          .missedSince(DateTime(2026, 12, 2, 6), DateTime(2026, 12, 2, 7));
      expect(missed, isEmpty);
    });

    test('two missed doses in one day are both listed', () {
      final missed = _medicine()
          .missedSince(DateTime(2026, 12, 2, 7), DateTime(2026, 12, 2, 21));
      expect(missed, [
        DateTime(2026, 12, 2, 8),
        DateTime(2026, 12, 2, 20),
      ]);
    });

    test('the window spans midnight without double counting', () {
      final missed = _medicine()
          .missedSince(DateTime(2026, 12, 1, 21), DateTime(2026, 12, 2, 9));
      expect(missed, [DateTime(2026, 12, 2, 8)]);
    });
  });

  group('supply', () {
    test('three days left is low', () {
      final now = DateTime(2026, 12, 2, 9);
      // 6 pills at 2 a day = 3 days.
      expect(_medicine(remaining: 6).supplyLow(now: now), isTrue);
    });

    test('ten days left is not low', () {
      final now = DateTime(2026, 12, 2, 9);
      expect(_medicine(remaining: 20).supplyLow(now: now), isFalse);
    });

    test('an untracked supply is never low', () {
      expect(_medicine().supplyLow(now: DateTime(2026, 12, 2)), isFalse);
    });

    test('the run-out day is arithmetic, not a guess', () {
      final now = DateTime(2026, 12, 2, 9);
      // 5 pills at 2 a day = 2 days.
      expect(_medicine(remaining: 5).runsOutOn(now), DateTime(2026, 12, 4));
    });

    test('a per-day override beats the time count', () {
      final now = DateTime(2026, 12, 2, 9);
      // Two times in the schedule, but the person takes one a day. Five pills
      // is five days, which is not low; counting by times.length would give
      // 2.5 days and say it was.
      expect(
        _medicine(remaining: 5, dosesPerDay: 1).supplyLow(now: now),
        isFalse,
      );
      // The same supply without the override is low, which is the proof that
      // the override is what changed the answer.
      expect(_medicine(remaining: 5).supplyLow(now: now), isTrue);
    });
  });

  group('storage round trip', () {
    test('a medicine survives encode and decode', () {
      final original = _medicine(remaining: 12, taken: [
        Medicine.keyForMoment(DateTime(2026, 12, 2, 8)),
      ]);
      final decoded = Medicine.fromJson(original.toJson());
      expect(decoded, isNotNull);
      expect(decoded!.name, 'Pill');
      expect(decoded.times, [480, 1200]);
      expect(decoded.remaining, 12);
      expect(decoded.takenLog, hasLength(1));
    });

    test('a list survives encode and decode', () {
      final raw = Medicine.encodeList([_medicine(), _medicine()]);
      expect(Medicine.decodeList(raw), hasLength(2));
    });

    test('an entry with no times and no interval is rejected', () {
      expect(
        Medicine.fromJson({'id': 'x', 'name': 'y', 'times': <int>[]}),
        isNull,
      );
    });

    test('an entry with no name is rejected', () {
      expect(
        Medicine.fromJson({
          'id': 'x',
          'name': '  ',
          'times': [480]
        }),
        isNull,
      );
    });

    test('an impossible minute is dropped, not clamped', () {
      // Clamping 2000 to 1439 would silently move a dose to the wrong time.
      final decoded = Medicine.fromJson({
        'id': 'x',
        'name': 'y',
        'times': [2000, 480],
      });
      expect(decoded!.times, [480]);
    });

    test('garbage in the file is an empty list, not a crash', () {
      expect(Medicine.decodeList('not json'), isEmpty);
      expect(Medicine.decodeList(''), isEmpty);
      expect(Medicine.decodeList('{}'), isEmpty);
    });

    test('one bad entry does not lose the good ones', () {
      final raw = jsonEncode([
        {
          'id': 'a',
          'name': 'Good',
          'times': [480]
        },
        {
          'id': '',
          'name': 'Bad',
          'times': [480]
        },
      ]);
      final decoded = Medicine.decodeList(raw);
      expect(decoded, hasLength(1));
      expect(decoded.first.name, 'Good');
    });
  });

  group('MedicineStatus', () {
    test('reports the next dose and the missed count together', () {
      final now = DateTime(2026, 12, 2, 9);
      final status = MedicineStatus.of(_medicine(), now);
      expect(status.nextDose, DateTime(2026, 12, 2, 20));
      // A 24-hour look-back from 09:00 covers yesterday 20:00 and today's
      // 08:00, both untaken, so two is the honest count.
      expect(status.missedCount, 2);
    });

    test('a taken dose drops out of the count', () {
      final now = DateTime(2026, 12, 2, 9);
      final taken = _medicine().markTaken(DateTime(2026, 12, 2, 8));
      expect(MedicineStatus.of(taken, now).missedCount, 1);
    });
  });
}
