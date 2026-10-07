/// Counts how long the phone has been in use without a break, from regular
/// ticks while the floating pet is on screen. A gap between ticks (screen
/// off, phone asleep) is a break and starts a new session.
///
/// The pet nudges after [firstNudge] of continuous use, then every
/// [nudgeEvery], gently — never more often.
class ScreenSession {
  ScreenSession({
    this.firstNudge = const Duration(minutes: 40),
    this.nudgeEvery = const Duration(minutes: 30),
    this.breakGap = const Duration(minutes: 3),
  });

  final Duration firstNudge;
  final Duration nudgeEvery;

  /// A pause between ticks at least this long counts as a rest.
  final Duration breakGap;

  DateTime? _start;
  DateTime? _last;
  DateTime? _lastNudge;

  /// Minutes of continuous use so far.
  int minutesAt(DateTime now) =>
      _start == null ? 0 : now.difference(_start!).inMinutes;

  /// Records a tick at [now]; true when the pet should suggest a break.
  bool tick(DateTime now) {
    final last = _last;
    if (_start == null || last == null || now.difference(last) >= breakGap) {
      _start = now;
      _lastNudge = null;
    }
    _last = now;
    final used = now.difference(_start!);
    if (used < firstNudge) return false;
    final lastNudge = _lastNudge;
    if (lastNudge == null || now.difference(lastNudge) >= nudgeEvery) {
      _lastNudge = now;
      return true;
    }
    return false;
  }
}
