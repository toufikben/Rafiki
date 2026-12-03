import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../services/haptics.dart';
import 'routine_store.dart';
import 'visual_routine.dart';

/// The parent's editor for the day.
///
/// `AUTISM.md` `AT-09`. The row always said "editable by the parent"; the strip
/// shipped without it, so a routine was a fixed timetable the app happened to
/// have rather than the child's actual day.
///
/// ## What this screen deliberately cannot do
///
/// - **It cannot add a step the app has no word for.** The seven ids in
///   [RoutineStore.knownIds] are the whole vocabulary, because `_stepLabel`
///   resolves a word per id and anything else would draw a raw machine string in
///   front of a child. A parent who needs "school" needs a new id in code, with
///   a picture and a word in both languages — not a text field here.
/// - **It cannot reorder by dragging.** Dragging is an operation whose meaning
///   nobody wants to explain when it goes wrong, and the order is the times; a
///   step moved earlier than the one above it is re-sorted on save, which is the
///   only order `Routine.around` understands.
/// - **It cannot save a day with nothing in it.** An empty routine is a valid
///   [Routine] and a cruel one: the strip would say "the day is done" at eight
///   in the morning. Reset to the default exists instead.
///
/// ## Why the times are picked and not typed
///
/// A `TextField` for minutes-from-midnight is a form that asks a parent to do
/// arithmetic. `showTimePicker` gives the platform's own clock in the platform's
/// own conventions, including the locale's idea of AM/PM, and returns exactly
/// the two numbers this needs.
class RoutineEditorScreen extends StatefulWidget {
  const RoutineEditorScreen({super.key});

  @override
  State<RoutineEditorScreen> createState() => _RoutineEditorScreenState();
}

class _RoutineEditorScreenState extends State<RoutineEditorScreen> {
  /// Ids the parent has switched on, in time order.
  ///
  /// A `Set` of what is scheduled, not a list of rows: the row order is the
  /// clock's, and holding rows in their own order would be the second source of
  /// truth for the same question.
  final Set<String> _enabled = <String>{};

  /// The time picked for each id, in minutes from midnight.
  final Map<String, int> _times = <String, int>{};

  /// Length per id. Carried so a step the parent never touched keeps the
  /// default's length instead of collapsing to zero.
  final Map<String, int> _lengths = <String, int>{};

  /// True once the parent has changed something.
  ///
  /// The stored day is read asynchronously. If that read lands *after* the
  /// parent has already flipped a switch, applying it would silently undo their
  /// tap — so a late load is discarded instead. The window is one local Isar
  /// read, but a discarded tap here is the app disagreeing with a parent about
  /// their own child's day.
  bool _touched = false;

  @override
  void initState() {
    super.initState();
    // Start from the default day rather than from a spinner.
    //
    // This is a deliberate correction to the first version, which blocked the
    // first frame on `Database.getSettings()`. That read never completes when
    // there is no database — a fresh install's very first frame, and every test
    // — so the screen sat on a spinner forever. The list is seven rows either
    // way and the stored value arrives in the same frame or the next, so
    // showing the default immediately is both correct and what a parent expects
    // to see.
    _seed(DefaultRoutine.day.steps);
    _load();
  }

  /// Fills the switches and times from [steps].
  void _seed(Iterable<RoutineStep> steps) {
    _enabled
      ..clear()
      ..addAll(steps.map((s) => s.id));
    for (final step in steps) {
      _times[step.id] = step.minutes;
      _lengths[step.id] = step.length;
    }
    // A step the parent has switched off still needs a starting time for when
    // they switch it back on: the default's, so the row does not open at 00:00.
    for (final step in DefaultRoutine.day.steps) {
      _times.putIfAbsent(step.id, () => step.minutes);
      _lengths.putIfAbsent(step.id, () => step.length);
    }
  }

  Future<void> _load() async {
    final stored = await RoutineStore.load();
    // A late read must not undo a tap the parent already made. See [_touched].
    if (!mounted || _touched) return;
    setState(() => _seed(stored.steps));
  }

  String _label(AppLocalizations l10n, String id) => switch (id) {
        'wake' => l10n.routineWake,
        'wash' => l10n.routineWash,
        'breakfast' => l10n.routineBreakfast,
        'teeth' => l10n.routineTeeth,
        'outside' => l10n.routineOutside,
        'dinner' => l10n.routineDinner,
        'bed' => l10n.routineBed,
        _ => id,
      };

  String _clock(int minutes) {
    final h = (minutes ~/ 60) % 24;
    final m = minutes % 60;
    return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';
  }

  Future<void> _pickTime(String id) async {
    final current = _times[id] ?? 0;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: (current ~/ 60) % 24, minute: current % 60),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _touched = true;
      _times[id] = picked.hour * 60 + picked.minute;
    });
  }

  /// Builds what will be saved, from the switches and the times.
  Routine _compose() {
    final steps = <RoutineStep>[];
    for (final entry in _times.entries) {
      if (!_enabled.contains(entry.key)) continue;
      if (!RoutineStore.knownIds.contains(entry.key)) continue;
      steps.add(RoutineStep(
        id: entry.key,
        symbol: DefaultRoutine.symbolFor(entry.key),
        minutes: entry.value,
        length: _lengths[entry.key] ?? 0,
      ));
    }
    return Routine.from(steps);
  }

  Future<void> _save() async {
    final routine = _compose();
    if (routine.steps.isEmpty) {
      // Refused rather than saved. An empty day is not "no schedule", it is the
      // strip saying the day is over at breakfast. See the class comment.
      final l10n = AppLocalizations.of(context)!;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.routineNeedsOneStep)));
      return;
    }
    final ok = await RoutineStore.save(routine);
    if (!mounted) return;
    if (ok) Sense.selectionClick();
    Navigator.of(context).pop();
  }

  Future<void> _reset() async {
    await RoutineStore.reset();
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.routineEdit),
        actions: [
          TextButton(
            onPressed: _save,
            child: Text(l10n.save),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                children: [
                  Text(
                    l10n.routineEditExplain,
                    style: const TextStyle(height: 1.5),
                  ),
                  const SizedBox(height: 16),
                  // One row per id the app knows, in time order, switched on or
                  // off. Showing the switched-off ones is the point: a parent
                  // should be able to see the whole vocabulary rather than guess
                  // what the app is able to say.
                  for (final id in _orderedIds())
                    _StepRow(
                      id: id,
                      label: _label(l10n, id),
                      symbol: DefaultRoutine.symbolFor(id),
                      enabled: _enabled.contains(id),
                      time: _clock(_times[id] ?? 0),
                      onToggle: (on) => setState(() {
                        _touched = true;
                        if (on) {
                          _enabled.add(id);
                        } else {
                          _enabled.remove(id);
                        }
                      }),
                      onPickTime: () => _pickTime(id),
                    ),
                  const SizedBox(height: 20),
                  OutlinedButton.icon(
                    onPressed: _reset,
                    icon: const Icon(Icons.restart_alt_rounded),
                    label: Text(l10n.routineResetDefault),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l10n.routineResetExplain,
                    style: TextStyle(
                      height: 1.4,
                      color: Theme.of(context)
                          .colorScheme
                          .onSurface
                          .withValues(alpha: 0.66),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  /// The ids to draw, sorted by their picked time.
  ///
  /// Sorted here rather than relying on [_times] insertion order, because the
  /// parent changes times on a screen that is already built and the list must
  /// re-order under them — otherwise saving would silently reorder the strip and
  /// the screen that set it would have shown a different day.
  List<String> _orderedIds() {
    final ids = RoutineStore.knownIds.toList();
    ids.sort((a, b) => (_times[a] ?? 0).compareTo(_times[b] ?? 0));
    return ids;
  }
}

/// One step: its picture, its word, a switch, and its time.
class _StepRow extends StatelessWidget {
  const _StepRow({
    required this.id,
    required this.label,
    required this.symbol,
    required this.enabled,
    required this.time,
    required this.onToggle,
    required this.onPickTime,
  });

  final String id;
  final String label;
  final String symbol;
  final bool enabled;
  final String time;
  final ValueChanged<bool> onToggle;
  final VoidCallback onPickTime;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Text(symbol, style: const TextStyle(fontSize: 26)),
        title: Text(label),
        // The time is a button, not a subtitle: it is the thing being changed,
        // and a row where the only tappable part is the switch would hide that.
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextButton(
              onPressed: enabled ? onPickTime : null,
              child: Text(
                time,
                style: TextStyle(
                  fontFeatures: const [FontFeature.tabularFigures()],
                  color: enabled ? scheme.primary : scheme.onSurfaceVariant,
                ),
              ),
            ),
            Switch(value: enabled, onChanged: onToggle),
          ],
        ),
      ),
    );
  }
}
