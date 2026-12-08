import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import 'routine_editor_screen.dart';
import 'routine_store.dart';
import 'visual_routine.dart';

/// The day as a strip of pictures.
///
/// The current step is the largest thing on screen; the previous and next are
/// smaller, on either side, so "where am I" is answered before the eye moves.
/// The bar under the current step is what is left of it, because waiting is
/// easier when it is something shrinking rather than nothing at all.
///
/// Redraws once a minute, not once a frame: the routine's resolution is a
/// minute, and a ticking clock in a calm screen is its own source of stress.
class RoutineScreen extends ConsumerStatefulWidget {
  const RoutineScreen({super.key, this.routine, this.clock});

  /// Injected for tests; the default day otherwise.
  final Routine? routine;

  /// Injected for tests. Returns minutes from midnight.
  final int Function()? clock;

  @override
  ConsumerState<RoutineScreen> createState() => _RoutineScreenState();
}

class _RoutineScreenState extends ConsumerState<RoutineScreen> {
  Timer? _ticker;
  int _nowMinutes = 0;

  /// The parent's day, once loaded; null before the first read finishes.
  ///
  /// Null is not a loading state here: [_routine] falls through to
  /// [DefaultRoutine.day], so the first frame draws a schedule instead of a
  /// spinner. The strip's whole point is that it is always there, and a routine
  /// that arrives 200 ms late is a routine that flickered.
  Routine? _stored;

  Routine get _routine => widget.routine ?? _stored ?? DefaultRoutine.day;

  int _readClock() {
    final injected = widget.clock;
    if (injected != null) return injected();
    final now = DateTime.now();
    return now.hour * 60 + now.minute;
  }

  @override
  void initState() {
    super.initState();
    _nowMinutes = _readClock();

    // Only read the stored day when the caller did not supply one. A test that
    // injects a routine is testing what gets drawn for a minute, and reaching
    // for the database underneath it would make that test depend on a store it
    // never set up.
    if (widget.routine == null) _loadStored();
    // Only start a real timer when time is real.
    //
    // An injected clock is driven by the caller — in tests, by the test — and a
    // periodic timer beside it is a second source for the same number. Under
    // `testWidgets` it is worse than redundant: the fake clock advances on every
    // pump, the timer fires, `pumpAndSettle` never finds a quiet frame, and the
    // test hangs rather than failing.
    if (widget.clock == null) {
      _ticker = Timer.periodic(const Duration(minutes: 1), (_) {
        if (!mounted) return;
        final next = _readClock();
        if (next == _nowMinutes) return;
        setState(() => _nowMinutes = next);
      });
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  /// Reads the parent's edited day.
  ///
  /// Called on mount and again after the editor pops. **Not** a
  /// [Database.settingsRevision] listener: this screen pushes the editor itself,
  /// so it always knows when the day may have changed, and a listener would also
  /// fire for the sensory switches and the PIN, none of which the strip draws.
  Future<void> _loadStored() async {
    final stored = await RoutineStore.load();
    if (!mounted) return;
    setState(() => _stored = stored);
  }

  /// Opens the editor, then re-reads whatever it saved.
  Future<void> _edit() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const RoutineEditorScreen()),
    );
    if (!mounted) return;
    await _loadStored();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final moment = _routine.momentAt(_nowMinutes);
    final strip = _routine.around(_nowMinutes);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.routineTitle),
        actions: [
          // `AT-09`: the half of the row that was missing. The strip was
          // readable and not changeable, so a family whose morning starts at
          // nine was looking at somebody else's.
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            tooltip: l10n.routineEdit,
            onPressed: _edit,
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          // Scrollable: the clock line, the current step, the strip and the
          // "no score" note are taller than a 360x800 phone at the largest
          // accessibility font (measured 118dp of overflow), and `Spacer` is
          // illegal inside a scroll view. The gap before the note is padding
          // now, so it scrolls instead of fighting for the leftover space.
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _ClockLine(minutes: _nowMinutes, l10n: l10n),
                const SizedBox(height: 20),
                if (moment.isFinished)
                  _FinishedView(l10n: l10n, theme: theme)
                else ...[
                  _CurrentStep(
                    step: moment.current,
                    next: moment.next,
                    untilNext: moment.untilNext,
                    progress: moment.current?.progressAt(_nowMinutes) ?? 0,
                    now: _nowMinutes,
                    l10n: l10n,
                    theme: theme,
                  ),
                  const SizedBox(height: 24),
                  _Strip(steps: strip, now: _nowMinutes, l10n: l10n),
                ],
                const SizedBox(height: 24),
                Text(
                  l10n.routineNoScore,
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The time, stated plainly, because a routine without a clock is a guess.
class _ClockLine extends StatelessWidget {
  const _ClockLine({required this.minutes, required this.l10n});

  final int minutes;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hour = (minutes ~/ 60) % 24;
    final minute = minutes % 60;
    final text =
        '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
    return Text(
      text,
      style: theme.textTheme.titleMedium
          ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
      textAlign: TextAlign.center,
    );
  }
}

/// The step happening now, large.
class _CurrentStep extends StatelessWidget {
  const _CurrentStep({
    required this.step,
    required this.next,
    required this.untilNext,
    required this.progress,
    required this.now,
    required this.l10n,
    required this.theme,
  });

  final RoutineStep? step;
  final RoutineStep? next;
  final int? untilNext;
  final double progress;

  /// The clock the caller already read.
  ///
  /// Passed in rather than re-derived from `progress`: recovering a minute by
  /// multiplying a rounded ratio is how the bar and the number end up a minute
  /// apart while the person watches them.
  final int now;
  final AppLocalizations l10n;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    final current = step;

    if (current == null) {
      // A gap. Said plainly, with the next thing named: the honest answer is
      // better than a box that pretends something is happening.
      return Column(
        children: [
          const Text('⏳', style: TextStyle(fontSize: 72)),
          const SizedBox(height: 12),
          Text(l10n.routineGap,
              style: theme.textTheme.headlineSmall,
              textAlign: TextAlign.center),
          if (next != null && untilNext != null) ...[
            const SizedBox(height: 8),
            Text(
              l10n.routineInMinutes(untilNext!, _stepLabel(l10n, next!)),
              style: theme.textTheme.bodyLarge
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              textAlign: TextAlign.center,
            ),
          ],
        ],
      );
    }

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: theme.colorScheme.primaryContainer,
            borderRadius: BorderRadius.circular(28),
          ),
          child: Column(
            children: [
              Text(current.symbol, style: const TextStyle(fontSize: 88)),
              const SizedBox(height: 10),
              Text(
                _stepLabel(l10n, current),
                style: theme.textTheme.headlineMedium,
                textAlign: TextAlign.center,
              ),
              if (current.optional) ...[
                const SizedBox(height: 6),
                Text(
                  l10n.routineOptional,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.onPrimaryContainer
                        .withValues(alpha: 0.7),
                  ),
                ),
              ],
            ],
          ),
        ),
        if (current.length > 0) ...[
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 10,
              backgroundColor: theme.colorScheme.surfaceContainerHighest,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            l10n.routineMinutesLeft(
              current.endsAt - now,
            ),
            style: theme.textTheme.bodyMedium
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        ],
        if (next != null && untilNext != null) ...[
          const SizedBox(height: 18),
          Text(
            l10n.routineThen(_stepLabel(l10n, next!)),
            style: theme.textTheme.bodyLarge
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            textAlign: TextAlign.center,
          ),
        ],
      ],
    );
  }
}

/// The three pictures around now.
class _Strip extends StatelessWidget {
  const _Strip({
    required this.steps,
    required this.now,
    required this.l10n,
  });

  final List<RoutineStep> steps;
  final int now;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final step in steps)
          _StripTile(
            step: step,
            isNow: step.isCurrentAt(now),
            label: _stepLabel(l10n, step),
            theme: theme,
          ),
      ],
    );
  }
}

class _StripTile extends StatelessWidget {
  const _StripTile({
    required this.step,
    required this.isNow,
    required this.label,
    required this.theme,
  });

  final RoutineStep step;
  final bool isNow;
  final String label;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    final colour = isNow
        ? theme.colorScheme.primaryContainer
        : theme.colorScheme.surfaceContainerHighest;
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
          decoration: BoxDecoration(
            color: colour,
            borderRadius: BorderRadius.circular(16),
            border: isNow
                ? Border.all(color: theme.colorScheme.primary, width: 2)
                : null,
          ),
          child: Column(
            children: [
              Text(step.symbol, style: const TextStyle(fontSize: 30)),
              const SizedBox(height: 4),
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FinishedView extends StatelessWidget {
  const _FinishedView({required this.l10n, required this.theme});

  final AppLocalizations l10n;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const Text('🌙', style: TextStyle(fontSize: 72)),
        const SizedBox(height: 12),
        Text(l10n.routineDone,
            style: theme.textTheme.headlineSmall, textAlign: TextAlign.center),
        const SizedBox(height: 8),
        Text(
          l10n.routineDoneBody,
          style: theme.textTheme.bodyLarge
              ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

/// A step's word, resolved from its id.
///
/// Keys rather than stored text: a routine is the same routine in both
/// languages, and the picture plus the word is what makes it readable.
String _stepLabel(AppLocalizations l10n, RoutineStep step) => switch (step.id) {
      'wake' => l10n.routineWake,
      'wash' => l10n.routineWash,
      'breakfast' => l10n.routineBreakfast,
      'teeth' => l10n.routineTeeth,
      'outside' => l10n.routineOutside,
      'dinner' => l10n.routineDinner,
      'bed' => l10n.routineBed,
      _ => step.id,
    };
