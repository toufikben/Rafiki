import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/wait_timer.dart';
import '../../l10n/app_localizations.dart';
import '../../services/voice_service.dart';

/// "How long until it is over?"
///
/// The first companion feature, and the only one that needs no model, no
/// network and no new package. A person who cannot estimate time reliably asks
/// this constantly — before an appointment, during a wait they cannot control,
/// in the last ten minutes of something unpleasant — and a phone that answers
/// it in plain words removes a real source of distress.
///
/// ## Why the pet speaks instead of a bare clock
///
/// The number is the same either way; the tone is not. "14 minutes left" is a
/// deadline. "There's about a quarter of an hour to go, and I'll stay with
/// you" is company. The plan is explicit that the companion speaks in the
/// pet's voice, and that nothing here rewards the person for waiting longer.
///
/// ## What it deliberately does not do
///
/// It never counts how many times the person checked. It keeps no streak,
/// sends no reminder that they are waiting, and does not "earn" anything for
/// finishing. A timer that turns a hard ten minutes into a scored event is the
/// opposite of help.
class WaitScreen extends ConsumerStatefulWidget {
  const WaitScreen({super.key, this.initial});

  /// A starting length, so a shortcut can open the screen pre-set.
  final Duration? initial;

  @override
  ConsumerState<WaitScreen> createState() => _WaitScreenState();
}

class _WaitScreenState extends ConsumerState<WaitScreen>
    with WidgetsBindingObserver {
  /// Longer than this and the people this is for cannot hold it in mind, so
  /// the presets stop at an hour.
  static const _presets = <Duration>[
    Duration(minutes: 5),
    Duration(minutes: 10),
    Duration(minutes: 15),
    Duration(minutes: 30),
    Duration(hours: 1),
  ];

  /// A minute, for "+1". Five is the other offer because a wait that is
  /// extended is usually extended by a little.
  static const _extendStep = Duration(minutes: 1);

  final VoiceService _voice = VoiceService.instance;

  WaitTimer? _timer;
  Timer? _ticker;

  /// The last minute the pet announced, so it speaks once per whole minute
  /// rather than every second.
  int? _announcedMinute;

  /// Set the first time the finished line is spoken, so a resume from the
  /// background does not say it again.
  bool _finishedAnnounced = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final initial = widget.initial;
    if (initial != null && initial > Duration.zero) _start(initial);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.cancel();
    _voice.stopSpeaking();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // The clock, not the tick count, is the truth: a timer that was
      // backgrounded for ten minutes must come back ten minutes shorter.
      _refresh();
    }
  }

  bool get _arabic => Localizations.localeOf(context).languageCode == 'ar';

  void _start(Duration total) {
    _ticker?.cancel();
    _announcedMinute = null;
    _finishedAnnounced = false;
    setState(() {
      _timer = WaitTimer(total: total);
    });
    // One second is enough for a display that only shows minutes and seconds,
    // and it is cheap: a tick that does nothing but rebuild a label.
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _refresh());
  }

  void _refresh() {
    final timer = _timer;
    if (timer == null || !mounted) return;
    if (timer.isFinished) {
      _ticker?.cancel();
      // The lifecycle observer calls `_refresh` on every resume, and a wait that
      // has already ended stays ended: without this latch the pet announced
      // "time is up" again each time the person came back to the screen.
      if (!_finishedAnnounced) {
        _finishedAnnounced = true;
        _announce(_SpeakKind.finished);
      }
      setState(() {});
      return;
    }
    // Speak at each whole minute, but at most once for each one: the tick fires
    // sixty times a minute and the pet must not say the same thing sixty times.
    final minutes = (timer.remaining.inSeconds / 60).ceil();
    if (minutes != _announcedMinute && minutes <= 5) {
      // Only the last five minutes get a voice. Announcing a fifteen-minute
      // wait every minute for fifteen minutes is the noise this is meant to
      // reduce, and the plan's rule for the pet's notices applies here too:
      // silence is the default.
      _announcedMinute = minutes;
      _announce(_SpeakKind.counting, minutes: minutes);
    }
    setState(() {});
  }

  Future<void> _announce(_SpeakKind kind, {int minutes = 0}) async {
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    if (l10n == null) return;
    final line = switch (kind) {
      _SpeakKind.counting => l10n.waitMinutesLeft(minutes),
      _SpeakKind.finished => l10n.waitFinished,
    };
    await _voice.speak(line, arabic: _arabic);
  }

  void _pauseOrResume() {
    final timer = _timer;
    if (timer == null) return;
    setState(() {
      if (timer.isPaused) {
        timer.resume();
      } else {
        timer.pause();
      }
    });
  }

  void _extend([Duration extra = _extendStep]) {
    final timer = _timer;
    if (timer == null) return;
    setState(() => timer.extend(extra));
    _refresh();
  }

  void _stop() {
    _ticker?.cancel();
    _voice.stopSpeaking();
    setState(() {
      _timer = null;
      _announcedMinute = null;
      _finishedAnnounced = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final timer = _timer;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.waitTitle)),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: timer == null
              ? _Setup(onStart: _start)
              : _Running(
                  timer: timer,
                  label: timer.label,
                  paused: timer.isPaused,
                  finished: timer.isFinished,
                  onPause: _pauseOrResume,
                  onExtend: _extend,
                  onStop: _stop,
                  onRestart: () => _start(timer.total),
                ),
        ),
      ),
    );
  }
}

enum _SpeakKind { counting, finished }

class _Setup extends StatelessWidget {
  const _Setup({required this.onStart});

  final void Function(Duration total) onStart;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          l10n.waitHowLong,
          style: Theme.of(context).textTheme.titleMedium,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 24),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          alignment: WrapAlignment.center,
          children: [
            for (final preset in _WaitScreenState._presets)
              FilledButton.tonal(
                onPressed: () => onStart(preset),
                child: Text(l10n.waitMinutes(_labelFor(preset))),
              ),
          ],
        ),
      ],
    );
  }

  /// The number of minutes as the button shows it, in whole minutes.
  ///
  /// A function rather than a `const` map keyed by `Duration`: `Duration`
  /// overrides `==`, so it cannot be a constant map key, and a `final` map here
  /// would be rebuilt on every frame for no reason.
  static String _labelFor(Duration preset) => preset.inMinutes.toString();
}

class _Running extends StatelessWidget {
  const _Running({
    required this.timer,
    required this.label,
    required this.paused,
    required this.finished,
    required this.onPause,
    required this.onExtend,
    required this.onStop,
    required this.onRestart,
  });

  final WaitTimer timer;
  final String label;
  final bool paused;
  final bool finished;
  final VoidCallback onPause;
  final void Function(Duration extra) onExtend;
  final VoidCallback onStop;
  final VoidCallback onRestart;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Semantics(
          // A screen reader must not read the changing digits as a live region
          // that interrupts everything else once a second.
          liveRegion: false,
          label: l10n.waitRemainingLabel(label),
          child: ExcludeSemantics(
            child: Text(
              label,
              style: theme.textTheme.displayLarge?.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
                color: finished ? theme.colorScheme.primary : null,
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        LinearProgressIndicator(
          value: timer.progress,
          semanticsLabel: l10n.waitProgressLabel,
        ),
        const SizedBox(height: 32),
        if (finished) ...[
          Text(l10n.waitFinished, textAlign: TextAlign.center),
          const SizedBox(height: 24),
          FilledButton(onPressed: onRestart, child: Text(l10n.waitAgain)),
        ] else ...[
          Wrap(
            spacing: 12,
            runSpacing: 12,
            alignment: WrapAlignment.center,
            children: [
              FilledButton.tonal(
                onPressed: onPause,
                child: Text(paused ? l10n.waitResume : l10n.waitPause),
              ),
              OutlinedButton(
                onPressed: () => onExtend(const Duration(minutes: 1)),
                child: Text(l10n.waitPlusOne),
              ),
              OutlinedButton(
                onPressed: () => onExtend(const Duration(minutes: 5)),
                child: Text(l10n.waitPlusFive),
              ),
            ],
          ),
          const SizedBox(height: 16),
          TextButton(onPressed: onStop, child: Text(l10n.waitStop)),
        ],
      ],
    );
  }
}
