/// The day, as pictures in a row.
///
/// A visual routine for someone who cannot read a timetable. The idea is not
/// new — a strip of pictures left to right, what is happening now in the
/// middle, what comes next — but the details are what make it usable:
///
/// - The current step is the largest thing on screen, because "where am I" is
///   the question the strip exists to answer.
/// - Each step has a *length*, and the strip shows how much is left, so waiting
///   is a shrinking bar rather than nothing at all.
/// - Nothing is ever "wrong". There is no streak, no completion score, and no
///   reward for getting through the day. A routine used on a bad day has to
///   still work on a bad day.
///
/// The times are minutes from midnight rather than [DateTime], so a routine can
/// be described without pretending to know which day it is.
library;

/// One thing that happens at a point in the day.
class RoutineStep {
  const RoutineStep({
    required this.id,
    required this.symbol,
    required this.minutes,
    this.length = 0,
    this.optional = false,
  });

  /// Stable id, used for the stored key and never shown.
  final String id;

  /// The picture. An emoji for the same reason as the AAC board: legible at any
  /// size, already localised by the platform, and free.
  final String symbol;

  /// Minutes from midnight, when it starts.
  final int minutes;

  /// How long it lasts, in minutes. Zero means "a moment", not "unknown" — a
  /// tooth-brushing is two minutes and a goodbye is none, and drawing a bar for
  /// the second would be a lie about its length.
  final int length;

  /// True when skipping this step is allowed without the day falling apart.
  ///
  /// Marked rather than implied: a person should be able to look at the strip
  /// and know which parts are the ones they may let go of today.
  final bool optional;

  int get endsAt => minutes + length;

  /// True when [nowMinutes] is inside this step.
  ///
  /// A zero-length step counts as current for its whole minute, because a step
  /// that is never current is a picture that never lights up — and a routine
  /// where one box is permanently dead looks broken.
  bool isCurrentAt(int nowMinutes) {
    if (length <= 0) return nowMinutes >= minutes && nowMinutes < minutes + 1;
    return nowMinutes >= minutes && nowMinutes < endsAt;
  }

  /// How far through this step [nowMinutes] is, clamped to 0..1.
  double progressAt(int nowMinutes) {
    if (length <= 0) return isCurrentAt(nowMinutes) ? 1 : 0;
    if (nowMinutes <= minutes) return 0;
    if (nowMinutes >= endsAt) return 1;
    return (nowMinutes - minutes) / length;
  }
}

/// What the strip says about right now.
class RoutineMoment {
  const RoutineMoment({
    required this.now,
    this.current,
    this.next,
    this.untilNext,
  });

  /// The step happening now, if any.
  final RoutineStep? current;

  /// The next step that has not started yet, if any.
  final RoutineStep? next;

  /// Minutes until [next], when there is one.
  final int? untilNext;

  /// The local time this was computed for, so the screen can say it.
  final int now;

  /// True when the day has no more steps: evening, or a routine that is over.
  bool get isFinished => current == null && next == null;
}

/// A whole day.
///
/// Kept as a plain list with helper methods rather than a stateful object: the
/// routine is the same every day, and the only thing that changes is the clock.
class Routine {
  const Routine(this.steps);

  /// Sorted by start time. Enforced by [Routine.from] rather than assumed, so a
  /// hand-written list with a step out of order still produces a correct strip.
  final List<RoutineStep> steps;

  factory Routine.from(List<RoutineStep> steps) {
    final sorted = [...steps]..sort((a, b) => a.minutes.compareTo(b.minutes));
    return Routine(sorted);
  }

  /// What the strip shows at [nowMinutes].
  ///
  /// An overlap is resolved in favour of the earlier step, because two steps
  /// claiming the same minute is a data error and the earlier one has already
  /// started — showing the one that has not begun would make the current box
  /// jump backwards.
  RoutineMoment momentAt(int nowMinutes) {
    RoutineStep? current;
    for (final step in steps) {
      if (step.isCurrentAt(nowMinutes)) {
        current = step;
        break;
      }
    }

    RoutineStep? next;
    for (final step in steps) {
      if (step.minutes > nowMinutes) {
        next = step;
        break;
      }
    }

    return RoutineMoment(
      now: nowMinutes,
      current: current,
      next: next,
      untilNext: next == null ? null : next.minutes - nowMinutes,
    );
  }

  /// The steps around [nowMinutes]: the current one, the one before it, and the
  /// next one.
  ///
  /// Three, not all of them. A strip of nine pictures is scrolled past; three
  /// answers "what now, what next, what was that" in one look, which is the
  /// whole of what the strip is for.
  List<RoutineStep> around(int nowMinutes) {
    final currentIndex = steps.indexWhere((s) => s.isCurrentAt(nowMinutes));
    if (currentIndex < 0) {
      // Between two steps: show the one just gone and the one coming, so the
      // strip is never empty during a gap.
      final nextIndex = steps.indexWhere((s) => s.minutes > nowMinutes);
      if (nextIndex < 0) {
        // The day is over. The strip still has to show something: a blank row
        // after the last step reads as a screen that failed to load, at the
        // moment a person is checking that the day is really over.
        return steps.length <= 3 ? steps : steps.sublist(steps.length - 3);
      }
      final from = (nextIndex - 1).clamp(0, steps.length - 1);
      return steps.sublist(from, (nextIndex + 1).clamp(0, steps.length));
    }
    final from = (currentIndex - 1).clamp(0, steps.length - 1);
    final to = (currentIndex + 2).clamp(0, steps.length);
    return steps.sublist(from, to);
  }

  /// True when every step is behind [nowMinutes] and none is running.
  ///
  /// Written from the last step's end rather than from [momentAt] alone: a step
  /// of zero length is never `endsAt > now` after its minute, so the two
  /// questions ("is one running" and "is one still to come") are asked
  /// separately and both have to say no.
  bool isOverAt(int nowMinutes) {
    if (steps.isEmpty) return false;
    final moment = momentAt(nowMinutes);
    return moment.current == null &&
        moment.next == null &&
        steps.last.endsAt <= nowMinutes;
  }
}

/// The default day.
///
/// Deliberately short. Seven steps that actually happen beat fifteen that are
/// aspirational: a routine nobody follows is a routine that teaches a person
/// their day is a failure. The optional ones are marked, and the morning is the
/// part that is not.
class DefaultRoutine {
  const DefaultRoutine._();

  static final Routine day = Routine.from(const [
    RoutineStep(
      id: 'wake',
      symbol: '🌅',
      minutes: 6 * 60 + 30,
      length: 15,
    ),
    RoutineStep(
      id: 'wash',
      symbol: '🚿',
      minutes: 6 * 60 + 45,
      length: 20,
    ),
    RoutineStep(
      id: 'breakfast',
      symbol: '🍳',
      minutes: 7 * 60 + 10,
      length: 25,
    ),
    RoutineStep(
      id: 'teeth',
      symbol: '🪥',
      minutes: 7 * 60 + 40,
      length: 5,
    ),
    RoutineStep(
      id: 'outside',
      symbol: '🌳',
      minutes: 16 * 60,
      length: 45,
      optional: true,
    ),
    RoutineStep(
      id: 'dinner',
      symbol: '🍽️',
      minutes: 19 * 60,
      length: 30,
    ),
    RoutineStep(
      id: 'bed',
      symbol: '🌙',
      minutes: 20 * 60 + 30,
      length: 20,
    ),
  ]);

  /// The picture for a step, resolved by id so a stored routine survives a
  /// translation change: the id is stable, the symbol is decoration.
  static String symbolFor(String id) {
    for (final step in day.steps) {
      if (step.id == id) return step.symbol;
    }
    return '•';
  }
}
