/// The three sensory channels, applied once and read everywhere.
///
/// ## Why this file exists
///
/// `app_settings.dart` already stores `haptics`, `dimFlashing` and
/// `touchDelayMs`. Three settings screens toggle them. **Nothing read them.**
/// A person who turned vibration off was still vibrated at; a person who asked
/// for no flashing still got the celebration bursts. The switch wrote a row to
/// the database and changed nothing on the screen, which is worse than not
/// offering the switch: it teaches that the app does not do what it says.
///
/// This is the same shape as `AudioService`: a static holder, set once from
/// `main.dart` after the settings load, read at the point of use. Static
/// rather than injected because the call sites are `HapticFeedback` one-liners
/// scattered across twenty files and a `BuildContext` is not always in scope
/// at the moment the buzz should happen.
///
/// ## What each channel is, and is not
///
/// - **Vibration** is a separate sense from sound. A parent turning off the
///   purr to escape the noise should not also lose the buzz they wanted, and
///   vice versa. `AudioService` already keeps them apart; this keeps the other
///   half apart too.
/// - **Flashing** is separate from **motion**. A person can want the animal to
///   walk around and still need no strobing. The two are folded together in no
///   plan that has been thought through, and folding them here would force a
///   choice nobody should have to make.
/// - **Touch delay** is not latency: it is a filter. An instant reaction to
///   every accidental brush is noise, and noise is what makes an app unusable
///   to someone who is already overwhelmed.
library;

/// The sensory preferences, read at the point of use.
class SensoryService {
  SensoryService._();

  static bool _haptics = true;
  static bool _flashing = true;
  static int _touchDelayMs = 0;

  /// Apply the persisted preferences.
  ///
  /// Called from `main.dart` before the first frame and again from the
  /// settings screen on every change, so the two can never disagree.
  static void apply({
    required bool haptics,
    required bool dimFlashing,
    required int touchDelayMs,
  }) {
    _haptics = haptics;
    _flashing = !dimFlashing;
    // Clamped rather than trusted: a stored value from a future build, or a
    // corrupted row, must not make the app ignore every tap for a minute.
    _touchDelayMs = touchDelayMs.clamp(0, 2000);
  }

  /// Whether the phone may vibrate for the pet's reactions.
  static bool get hapticsEnabled => _haptics;

  /// Whether flashes, quick colour changes and celebration bursts may run.
  static bool get flashingEnabled => _flashing;

  /// The filter applied to a tap before the pet reacts, in milliseconds.
  static int get touchDelayMs => _touchDelayMs;

  /// Whether a tap should be answered at all right now.
  ///
  /// A zero delay means "react immediately", which is what the app did before
  /// this setting existed, so the fast path is the common one.
  static bool get delaysTaps => _touchDelayMs > 0;
}
