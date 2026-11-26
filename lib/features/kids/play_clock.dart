/// The daily play limit, as something a child can see.
///
/// ## The problem this solves
///
/// `KidsMode` already counts minutes and already stops the pet at the limit.
/// The count was invisible: a child played, and then without warning the app
/// was a sleeping animal and a wall with one button. Time blindness is close to
/// universal in the children this mode is for, and a limit that arrives without
/// warning is not a limit — it is a punishment that the app administers.
///
/// `AUTISM.md` `AT-06` and `AT-07` are the two halves: a ring that is always
/// visible, and two warnings before the wall. This file is the arithmetic
/// behind both, kept out of the widget so it can be tested against a fake clock
/// rather than by pumping frames and hoping.
///
/// ## What it deliberately is not
///
/// No score. No streak. No "you did well today". The ring shows time left
/// because time is the one thing that needs showing; it does not congratulate
/// and it does not scold, because a child who used their minutes is not a child
/// who failed at anything.
library;

import 'dart:math' as math;

/// Where the play limit stands right now.
class PlayClock {
  const PlayClock({
    required this.limitMinutes,
    required this.usedMinutes,
  });

  /// The daily limit. `0` means no limit, which is the default.
  final int limitMinutes;

  /// Minutes already played today.
  final int usedMinutes;

  /// Whether there is a limit at all.
  bool get hasLimit => limitMinutes > 0;

  /// Minutes left, never negative.
  ///
  /// Clamped rather than allowed to go below zero: a negative "time left" is
  /// not a number anyone should have to read, and `extendToday` can already
  /// take `usedMinutes` past the limit before the next tick corrects it.
  int get minutesLeft => hasLimit ? math.max(0, limitMinutes - usedMinutes) : 0;

  /// The fraction of the limit still available, 1.0 down to 0.0.
  ///
  /// This is what the ring draws. A limit of zero returns 1.0 rather than
  /// dividing by zero, and it means "full" because there is nothing to spend.
  double get fractionLeft {
    if (!hasLimit) return 1;
    return (minutesLeft / limitMinutes).clamp(0.0, 1.0);
  }

  /// Whether the time is used up.
  bool get isOver => hasLimit && usedMinutes >= limitMinutes;

  /// The warning to show, or null when there is nothing to say.
  ///
  /// Two warnings, at five minutes and at one. Not a countdown every minute:
  /// a number that changes constantly becomes wallpaper, and the whole point is
  /// that the last warning is noticed. The thresholds are inclusive on the way
  /// down, so a tick that skips a minute (the timer fires while the app was
  /// briefly backgrounded) still produces the warning rather than stepping over
  /// it.
  PlayWarning? get warning {
    if (!hasLimit || isOver) return null;
    if (minutesLeft <= 1) return PlayWarning.oneMinute;
    if (minutesLeft <= 5) return PlayWarning.fiveMinutes;
    return null;
  }
}

/// Which warning, if any.
enum PlayWarning {
  /// Five minutes left. The pet says it is getting sleepy and lies down.
  fiveMinutes,

  /// One minute left. The same, closer.
  oneMinute,
}
