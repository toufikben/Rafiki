import 'dart:convert';

/// A medicine the person takes on a schedule, and the record of whether they
/// actually took it.
///
/// ## Why this is not a reminder
///
/// `AssistantParser` already understands "remind me at 8 to take my pill", and
/// that produces a one-shot notification. A medicine is not one reminder: it is
/// a dose that repeats, a count of how many are left, and — the part that
/// matters — a record of whether the person took it. A missed dose that nobody
/// notices is the whole risk this feature exists to reduce, so the app has to
/// know the difference between "notified" and "taken".
///
/// ## Why the arithmetic lives here
///
/// Every question this answers is deterministic: when is the next dose, how many
/// were missed since the last one, is the supply about to run out. A model
/// cannot be asked any of them — a wrong "next dose" is a real harm — so all of
/// it is plain arithmetic over stored times, testable without a phone.
///
/// ## What it deliberately does not do
///
/// It does not suggest a dose, does not know what the medicine is for, does not
/// adjust for what the person ate, and never says a schedule is safe. It repeats
/// what the person entered, and it is explicit in the UI that the prescription
/// is the authority.
class Medicine {
  Medicine({
    required this.id,
    required this.name,
    required this.times,
    this.everyHours,
    this.remaining,
    this.dosesPerDay,
    List<String>? takenLog,
  }) : takenLog = takenLog ?? <String>[];

  /// Stable id, used as the notification-id base and the storage key.
  final String id;

  /// What the person calls it. Free text, never interpreted.
  final String name;

  /// Fixed daily times, in the phone's own clock, as minutes past midnight.
  ///
  /// Sorted and de-duplicated by [Medicine.fromJson] so two entries cannot
  /// produce the same next dose.
  final List<int> times;

  /// For "every N hours" schedules instead of fixed times. Null when [times] is
  /// used. Kept as a separate field rather than a special time value, because
  /// "every 8 hours" is anchored to the last dose and "at 08:00 and 20:00" is
  /// anchored to the clock, and mixing them silently is how a dose gets missed.
  final int? everyHours;

  /// Pills left, when the person tracks it. Null means "not tracked".
  final int? remaining;

  /// How many doses a day the schedule implies, for the supply estimate.
  final int? dosesPerDay;

  /// Dose keys already taken: `yyyy-MM-dd@minutes`.
  final List<String> takenLog;

  /// A dose slot: which day, and which minute of that day.
  static String doseKey(DateTime day, int minuteOfDay) =>
      '${day.year.toString().padLeft(4, '0')}-'
      '${day.month.toString().padLeft(2, '0')}-'
      '${day.day.toString().padLeft(2, '0')}'
      '@$minuteOfDay';

  /// The key for a concrete moment, using that moment's own day and minute.
  static String keyForMoment(DateTime at) =>
      doseKey(at, at.hour * 60 + at.minute);

  bool takenAt(DateTime at) => takenLog.contains(keyForMoment(at));

  /// Records a dose as taken at [at]. Returns a new list, so a stored medicine
  /// is replaced rather than mutated behind the UI's back.
  Medicine markTaken(DateTime at) {
    final key = keyForMoment(at);
    final next = <String>[...takenLog];
    if (!next.contains(key)) next.add(key);
    // Keep a bounded history: a year of doses is enough to show a pattern and
    // small enough that the settings file never grows without limit.
    final trimmed = next.length > 400 ? next.sublist(next.length - 400) : next;
    return _copyWith(takenLog: trimmed);
  }

  /// Undoes a dose marked by mistake. A log a person cannot correct is a log
  /// they stop trusting.
  Medicine markNotTaken(DateTime at) {
    final key = keyForMoment(at);
    return _copyWith(takenLog: takenLog.where((k) => k != key).toList());
  }

  Medicine _copyWith({List<String>? takenLog}) => Medicine(
        id: id,
        name: name,
        times: times,
        everyHours: everyHours,
        remaining: remaining,
        dosesPerDay: dosesPerDay,
        takenLog: takenLog ?? this.takenLog,
      );

  /// The next dose at or after [now], or null when the schedule is empty.
  ///
  /// For a fixed-time schedule this is the next time today, or tomorrow's
  /// first. For an hourly schedule the anchor is the last taken dose, falling
  /// back to [now] when nothing has been taken — a schedule with no anchor has
  /// no honest answer, so it starts counting from now rather than inventing a
  /// time in the past.
  DateTime? nextDose(DateTime now) {
    final hourly = everyHours;
    if (hourly != null && hourly > 0) {
      if (takenLog.isEmpty) return now;
      DateTime? lastTaken;
      for (final key in takenLog) {
        final parsed = _parseKey(key);
        if (parsed == null) continue;
        if (lastTaken == null || parsed.isAfter(lastTaken)) lastTaken = parsed;
      }
      if (lastTaken == null) return now;
      final next = lastTaken.add(Duration(hours: hourly));
      return next.isBefore(now) ? now : next;
    }
    if (times.isEmpty) return null;
    final startOfToday = DateTime(now.year, now.month, now.day);
    for (final minute in times) {
      final candidate = startOfToday.add(Duration(minutes: minute));
      if (!candidate.isBefore(now)) return candidate;
    }
    return startOfToday.add(Duration(days: 1, minutes: times.first));
  }

  /// Doses that were due in [windowStart]..[now] and were not marked taken.
  ///
  /// Only fixed-time schedules are counted: an hourly schedule has no finite set
  /// of missed slots without knowing when the person slept, and reporting a
  /// guessed number of missed doses is worse than reporting none.
  List<DateTime> missedSince(DateTime windowStart, DateTime now) {
    if (everyHours != null || times.isEmpty) return const <DateTime>[];
    final out = <DateTime>[];
    var day = DateTime(windowStart.year, windowStart.month, windowStart.day);
    // Walk forward one day at a time; the window is a few days at most in
    // practice, and this is exact rather than an estimate.
    while (!day.isAfter(now)) {
      for (final minute in times) {
        final slot = day.add(Duration(minutes: minute));
        if (slot.isBefore(windowStart)) continue;
        if (slot.isAfter(now)) continue;
        if (!takenAt(slot)) out.add(slot);
      }
      day = DateTime(day.year, day.month, day.day + 1);
    }
    return out;
  }

  /// True when the tracked supply runs out within [withinDays].
  bool supplyLow({required DateTime now, int withinDays = 3}) {
    final left = remaining;
    final perDay = dosesPerDay ?? (times.isEmpty ? null : times.length);
    if (left == null || perDay == null || perDay <= 0) return false;
    final days = left / perDay;
    return days <= withinDays;
  }

  /// The day the supply runs out, or null when it is not tracked.
  DateTime? runsOutOn(DateTime now) {
    final left = remaining;
    final perDay = dosesPerDay ?? (times.isEmpty ? null : times.length);
    if (left == null || perDay == null || perDay <= 0) return null;
    return DateTime(now.year, now.month, now.day + (left / perDay).floor());
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'times': times,
        if (everyHours != null) 'every': everyHours,
        if (remaining != null) 'left': remaining,
        if (dosesPerDay != null) 'perDay': dosesPerDay,
        'taken': takenLog,
      };

  /// Reads one stored medicine, or null when the entry cannot be trusted.
  ///
  /// A malformed entry is dropped rather than repaired: a medicine with an
  /// invented schedule is a dose at the wrong time, which is the failure this
  /// whole class is meant to prevent.
  static Medicine? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final name = raw['name'];
    if (id is! String || id.isEmpty) return null;
    if (name is! String || name.trim().isEmpty) return null;

    final times = <int>[];
    final rawTimes = raw['times'];
    if (rawTimes is List) {
      for (final t in rawTimes) {
        if (t is! int) continue;
        if (t < 0 || t >= 24 * 60) continue;
        if (!times.contains(t)) times.add(t);
      }
    }
    times.sort();

    final every = raw['every'];
    final everyHours =
        (every is int && every > 0 && every <= 48) ? every : null;

    if (times.isEmpty && everyHours == null) return null;

    final taken = <String>[];
    final rawTaken = raw['taken'];
    if (rawTaken is List) {
      for (final k in rawTaken) {
        if (k is String && _parseKey(k) != null) taken.add(k);
      }
    }

    return Medicine(
      id: id,
      name: name,
      times: times,
      everyHours: everyHours,
      remaining: raw['left'] is int ? raw['left'] as int : null,
      dosesPerDay: raw['perDay'] is int ? raw['perDay'] as int : null,
      takenLog: taken,
    );
  }

  /// `yyyy-MM-dd@minutes` to a local moment, or null when the key is unreadable.
  static DateTime? _parseKey(String key) {
    final at = key.indexOf('@');
    if (at <= 0) return null;
    final day = DateTime.tryParse(key.substring(0, at));
    final minute = int.tryParse(key.substring(at + 1));
    if (day == null || minute == null) return null;
    if (minute < 0 || minute >= 24 * 60) return null;
    return DateTime(day.year, day.month, day.day)
        .add(Duration(minutes: minute));
  }

  /// Reads and writes the whole list, dropping anything unreadable.
  static List<Medicine> decodeList(String raw) {
    if (raw.trim().isEmpty) return <Medicine>[];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return <Medicine>[];
      final out = <Medicine>[];
      for (final entry in decoded) {
        final medicine = fromJson(entry);
        if (medicine != null) out.add(medicine);
      }
      return out;
    } catch (_) {
      return <Medicine>[];
    }
  }

  static String encodeList(List<Medicine> medicines) =>
      jsonEncode([for (final m in medicines) m.toJson()]);
}

/// How the medicine card should read, in words, for one moment.
///
/// Kept out of the widget so the sentence can be tested. The tone matters: a
/// missed dose is stated plainly and without alarm, because the app is a
/// reminder and not a clinician, and because a person who is scolded stops
/// opening the app.
class MedicineStatus {
  const MedicineStatus({
    required this.nextDose,
    required this.missedCount,
    required this.supplyLow,
    required this.runsOutOn,
  });

  final DateTime? nextDose;
  final int missedCount;
  final bool supplyLow;
  final DateTime? runsOutOn;

  static MedicineStatus of(Medicine medicine, DateTime now) {
    // Look back 24 hours for missed doses: long enough to catch yesterday
    // evening, short enough that an old schedule does not accuse the person of
    // fifty missed doses when they first open the app.
    final since = now.subtract(const Duration(hours: 24));
    return MedicineStatus(
      nextDose: medicine.nextDose(now),
      missedCount: medicine.missedSince(since, now).length,
      supplyLow: medicine.supplyLow(now: now),
      runsOutOn: medicine.runsOutOn(now),
    );
  }
}
