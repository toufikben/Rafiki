/// A plain countdown that does not need a `Ticker`, a `BuildContext`, or a
/// running app.
///
/// ## What this is for
///
/// The waiting timer is the first item of the companion plan: "how long until
/// it is over" is the question a person who cannot estimate time asks most, and
/// answering it is arithmetic, not intelligence. Keeping that arithmetic here
/// rather than inside a `State` object is what makes it testable — a screen
/// that counts seconds with `Timer.periodic` and holds the remaining time in a
/// `setState` can only be checked by pumping frames.
///
/// ## Why the clock is injected
///
/// [now] is a function, not `DateTime.now()`. A countdown that reads the wall
/// clock directly cannot be tested past its first tick, and — more importantly
/// — drifts: `Timer.periodic` does not fire while the device sleeps, so a
/// fifteen-minute wait with the screen off would still read "fifteen minutes"
/// when it came back. Reading the clock instead of counting ticks makes sleep
/// irrelevant.
library;

/// A countdown to a known moment.
///
/// Not a stopwatch: this never counts up, and it does not "pause" by holding a
/// stored number. Pausing records how much time was left and when the pause
/// began; resuming moves the target forward by the length of the pause. That
/// way the remaining time is still derived from the clock, so a pause that
/// outlasts the app's lifetime is still correct on the next launch.
class WaitTimer {
  WaitTimer({
    required this.total,
    DateTime Function()? now,
  })  : _now = now ?? DateTime.now,
        _endsAt = (now ?? DateTime.now).call().add(total);

  /// The full length, kept so the screen can show a proportion.
  final Duration total;

  final DateTime Function() _now;

  DateTime _endsAt;

  /// When the timer was paused, or null when it is running or finished.
  DateTime? _pausedAt;

  /// How much was left when the pause began.
  Duration? _pausedRemaining;

  bool get isPaused => _pausedAt != null;

  /// The time left, never negative.
  ///
  /// Derived from the clock every time it is asked, so a device that slept for
  /// ten minutes comes back with ten minutes gone.
  Duration get remaining {
    final paused = _pausedRemaining;
    if (paused != null) return paused.isNegative ? Duration.zero : paused;
    final left = _endsAt.difference(_now());
    return left.isNegative ? Duration.zero : left;
  }

  bool get isFinished => remaining == Duration.zero;

  /// 0 at the start, 1 at the end. Clamped, so a paused timer and a finished
  /// one both report a usable fraction rather than a negative one.
  double get progress {
    if (total <= Duration.zero) return 1;
    final done = total - remaining;
    final fraction = done.inMilliseconds / total.inMilliseconds;
    return fraction.clamp(0.0, 1.0);
  }

  /// Stops the clock. Calling it twice is harmless.
  ///
  /// A finished timer cannot be paused: there is nothing left to hold, and
  /// moving its target forward on resume would make it start counting again.
  void pause() {
    if (isPaused || isFinished) return;
    _pausedRemaining = remaining;
    _pausedAt = _now();
  }

  /// Restarts the clock with the time that was left, shifted so the pause does
  /// not count against the person waiting.
  void resume() {
    final at = _pausedAt;
    final left = _pausedRemaining;
    if (at == null || left == null) return;
    _endsAt = _now().add(left);
    _pausedAt = null;
    _pausedRemaining = null;
  }

  /// Extends the wait by [extra], which is what "+5 minutes" means.
  ///
  /// A paused timer extends its held time; a running one moves its target. Both
  /// keep the invariant that the remaining time is the truth.
  void extend(Duration extra) {
    if (extra <= Duration.zero) return;
    final paused = _pausedRemaining;
    if (paused != null) {
      _pausedRemaining = paused + extra;
      return;
    }
    _endsAt = _endsAt.add(extra);
  }

  /// `mm:ss`, or `h:mm:ss` past an hour.
  ///
  /// Rounded **up**, not down: a timer with 400 ms left reads `00:01`. Reading
  /// `00:00` while it is still running is the thing that makes people think the
  /// app has frozen, and rounding down produces exactly that for the last
  /// second of every countdown.
  String get label {
    final left = remaining;
    final seconds = left.inMilliseconds == 0
        ? 0
        : (left.inMilliseconds / 1000).ceil();
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    final secs = seconds % 60;
    String two(int value) => value.toString().padLeft(2, '0');
    return hours > 0
        ? '$hours:${two(minutes)}:${two(secs)}'
        : '${two(minutes)}:${two(secs)}';
  }
}
