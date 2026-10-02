import 'package:flutter/widgets.dart';

/// A state that stops its own clocks while the app is out of sight.
///
/// Flutter already drops frames when nothing is visible, but a `Timer.periodic`
/// does not: the behaviour tick kept decoding the learning profile and waking
/// providers ten times a second against a screen nobody could see, and the
/// remark ticker kept finding words for an empty room. Mixing this in and
/// answering the two hooks is what puts the pet to sleep instead of running it
/// against a black screen until the battery says otherwise.
mixin PauseInBackground<T extends StatefulWidget> on State<T> {
  _BackgroundListener? _listener;

  @override
  void initState() {
    super.initState();
    _listener = _BackgroundListener(pauseWork, resumeWork)..attach();
  }

  @override
  void dispose() {
    _listener?.detach();
    _listener = null;
    super.dispose();
  }

  /// The app is no longer something the user can watch: stop what runs on a
  /// clock, leaving anything that has to keep counting time.
  void pauseWork();

  /// The app is on screen again: start the same clocks back up.
  void resumeWork();
}

/// The observer half, kept apart so the state that mixes in
/// [PauseInBackground] does not have to become a `WidgetsBindingObserver` too.
class _BackgroundListener with WidgetsBindingObserver {
  _BackgroundListener(this.onPause, this.onResume);

  final VoidCallback onPause;
  final VoidCallback onResume;

  void attach() => WidgetsBinding.instance.addObserver(this);

  /// The screen is gone: telling the binding to forget this listener is the
  /// cleanup, and the state nulls its own reference beside it.
  void detach() => WidgetsBinding.instance.removeObserver(this);

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
      case AppLifecycleState.detached:
        onPause();
      // Coming back is the only state that restarts anything. Android reports
      // inactive on the way out as well as on the way in, and a screen that is
      // merely covered by a dialog or a notification shade still shows a pet
      // that should keep breathing.
      case AppLifecycleState.inactive:
        break;
      case AppLifecycleState.resumed:
        onResume();
    }
  }
}
