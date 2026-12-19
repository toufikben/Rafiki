import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../wellbeing/medicine.dart';
import '../../wellbeing/medicine_reminders.dart';
import '../../wellbeing/medicine_store.dart';

/// The medicines the person entered, and whether they took them.
///
/// ## Why this screen exists at all
///
/// The app already understood "remind me at 8 to take my pill" and produced a
/// one-shot notification. That is not a medicine: a dose repeats, and the thing
/// that matters is the record of whether it was taken. This screen is the
/// record, and the notification is only the nudge that brings a person here.
///
/// ## The tone
///
/// Every string is neutral. A missed dose is stated as a number, not as a
/// scolding: an app that scolds a person about their health is an app they stop
/// opening, and then it cannot remind them at all. The disclosure at the bottom
/// is permanent, because this app is not a medical device and must never read
/// as one.
class MedicineScreen extends StatefulWidget {
  const MedicineScreen({super.key, this.store, this.clock, this.reminders});

  /// Test seams: a pinned store, a fixed clock, and reminders that do not touch
  /// the platform notification plugin.
  final MedicineStore? store;
  final DateTime Function()? clock;
  final MedicineReminders? reminders;

  @override
  State<MedicineScreen> createState() => _MedicineScreenState();
}

class _MedicineScreenState extends State<MedicineScreen> {
  late final MedicineStore _store = widget.store ?? MedicineStore();
  late final DateTime Function() _clock = widget.clock ?? DateTime.now;
  late final MedicineReminders _reminders =
      widget.reminders ?? const MedicineReminders();
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _store.addListener(_onChanged);
    // A store that has already loaded draws immediately; there is no reason to
    // flash a spinner over data the screen already holds.
    if (_store.isLoaded) {
      _loading = false;
    } else {
      _load();
    }
  }

  @override
  void dispose() {
    _store.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _load() async {
    await _store.load();
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final now = _clock();
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.medicineTitle),
        actions: [
          IconButton(
            tooltip: l10n.medicineAdd,
            icon: const Icon(Icons.add),
            onPressed: _loading ? null : () => _add(context),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  l10n.medicineIntro,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 16),
                if (_store.isEmpty)
                  Text(l10n.medicineEmpty)
                else
                  ..._store.medicines.map(
                    (medicine) => _MedicineCard(
                      medicine: medicine,
                      now: now,
                      onTaken: () => _markTaken(medicine, now),
                      onUndo: () => _markNotTaken(medicine, now),
                      onDelete: () => _delete(medicine),
                    ),
                  ),
                const SizedBox(height: 24),
                Text(
                  l10n.medicineDisclosure,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.outline,
                      ),
                ),
              ],
            ),
      floatingActionButton: _loading
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _add(context),
              icon: const Icon(Icons.add),
              label: Text(l10n.medicineAdd),
            ),
    );
  }

  Future<void> _markTaken(Medicine medicine, DateTime now) async {
    // The dose that was just due is the one the person is answering about. If
    // none is due, the nearest slot is still the honest answer: they pressed
    // "took it" on the card for this medicine.
    final slot = _slotFor(medicine, now);
    await _store.markTaken(medicine.id, slot);
    await _syncReminders();
  }

  Future<void> _markNotTaken(Medicine medicine, DateTime now) async {
    await _store.markNotTaken(medicine.id, _slotFor(medicine, now));
    await _syncReminders();
  }

  /// The slot a "took it" press refers to: the most recent dose at or before
  /// [now], else the nearest upcoming one today.
  ///
  /// Falling back to [now] itself was wrong: pressing "took it" at 07:00 for an
  /// 08:00 dose logged a dose that was never scheduled, so the real 08:00 slot
  /// then read as missed.
  DateTime _slotFor(Medicine medicine, DateTime now) {
    if (medicine.times.isEmpty) return now;
    final startOfDay = DateTime(now.year, now.month, now.day);
    DateTime? past;
    DateTime? next;
    for (final minute in medicine.times) {
      final candidate = startOfDay.add(Duration(minutes: minute));
      if (candidate.isAfter(now)) {
        if (next == null || candidate.isBefore(next)) next = candidate;
        continue;
      }
      if (past == null || candidate.isAfter(past)) past = candidate;
    }
    if (past != null) return past;
    if (next != null) return next;
    return now;
  }

  Future<void> _syncReminders() async {
    if (!mounted) return;
    final l10n = AppLocalizations.of(context)!;
    await _reminders.apply(
      _store.medicines,
      now: _clock(),
      title: l10n.medicineNotifTitle,
      body: l10n.medicineNotifBody,
    );
  }

  Future<void> _delete(Medicine medicine) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.medicineDelete),
        content: Text(l10n.medicineDeleteConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.medicineCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.medicineDelete),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _store.remove(medicine.id);
    // A removed medicine is no longer in the list, so apply() cannot cancel its
    // reminders: they would keep firing for a dose the person deleted.
    await _reminders.cancelFor(medicine.id);
    // The awaits above can outlive the screen; nothing else is needed here,
    // the list is rebuilt from the store it just changed.
    if (!mounted) return;
  }

  Future<void> _add(BuildContext context) async {
    final result = await showDialog<Medicine>(
      context: context,
      builder: (context) => _MedicineEditor(
        onId: _store.newId,
        clock: _clock,
      ),
    );
    if (result == null) return;
    await _store.save(result);
    await _syncReminders();
  }
}

/// One medicine, as a card: next dose, missed count, supply, and the two
/// buttons that are the whole point of the feature.
class _MedicineCard extends StatelessWidget {
  const _MedicineCard({
    required this.medicine,
    required this.now,
    required this.onTaken,
    required this.onUndo,
    required this.onDelete,
  });

  final Medicine medicine;
  final DateTime now;
  final VoidCallback onTaken;
  final VoidCallback onUndo;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final status = MedicineStatus.of(medicine, now);
    final takenNow = medicine.takenAt(_slotFor(now));

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    medicine.name,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  tooltip: l10n.medicineDelete,
                  icon: const Icon(Icons.delete_outline),
                  onPressed: onDelete,
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${l10n.medicineNextDose}: '
              '${status.nextDose == null ? l10n.medicineNoDose : _clockLabel(context, status.nextDose!)}',
              style: theme.textTheme.bodyMedium,
            ),
            if (status.missedCount > 0)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  '${l10n.medicineMissed}: ${status.missedCount}',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  l10n.medicineNoneMissed,
                  style: theme.textTheme.bodySmall,
                ),
              ),
            if (status.runsOutOn != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  '${status.supplyLow ? l10n.medicineSupplyLow : l10n.medicineRunsOut}: '
                  '${_dateLabel(context, status.runsOutOn!)}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: status.supplyLow
                        ? theme.colorScheme.error
                        : theme.colorScheme.outline,
                  ),
                ),
              ),
            const SizedBox(height: 10),
            Row(
              children: [
                if (takenNow)
                  OutlinedButton.icon(
                    onPressed: onUndo,
                    icon: const Icon(Icons.undo),
                    label: Text(l10n.medicineUndo),
                  )
                else
                  FilledButton.icon(
                    onPressed: onTaken,
                    icon: const Icon(Icons.check),
                    label: Text(l10n.medicineTaken),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  DateTime _slotFor(DateTime now) {
    if (medicine.times.isEmpty) return now;
    var best = now;
    for (final minute in medicine.times) {
      final candidate =
          DateTime(now.year, now.month, now.day).add(Duration(minutes: minute));
      if (candidate.isAfter(now)) continue;
      if (best == now || candidate.isAfter(best)) best = candidate;
    }
    return best;
  }
}

/// Adds one medicine: a name, either fixed times or an interval, and an
/// optional supply count.
class _MedicineEditor extends StatefulWidget {
  const _MedicineEditor({required this.onId, required this.clock});

  final String Function(String name) onId;
  final DateTime Function() clock;

  @override
  State<_MedicineEditor> createState() => _MedicineEditorState();
}

class _MedicineEditorState extends State<_MedicineEditor> {
  final TextEditingController _name = TextEditingController();
  final TextEditingController _every = TextEditingController();
  final TextEditingController _left = TextEditingController();
  final List<int> _times = <int>[480]; // 08:00 to start
  bool _hourly = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _every.dispose();
    _left.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AlertDialog(
      title: Text(l10n.medicineAdd),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _name,
              decoration: InputDecoration(
                labelText: l10n.medicineName,
                hintText: l10n.medicineNameHint,
              ),
            ),
            const SizedBox(height: 12),
            SegmentedButton<bool>(
              segments: [
                ButtonSegment(
                    value: false, label: Text(l10n.medicineScheduleDaily)),
                ButtonSegment(
                    value: true, label: Text(l10n.medicineScheduleHourly)),
              ],
              selected: {_hourly},
              onSelectionChanged: (set) => setState(() => _hourly = set.first),
            ),
            const SizedBox(height: 12),
            if (_hourly)
              TextField(
                controller: _every,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: l10n.medicineEveryHours,
                  hintText: '8',
                ),
              )
            else ...[
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final minute in _times)
                    InputChip(
                      label: Text(_clockLabel(context, _timeOf(minute))),
                      onPressed: () => _pickTime(minute),
                      onDeleted: _times.length > 1
                          ? () => setState(() => _times.remove(minute))
                          : null,
                    ),
                  ActionChip(
                    avatar: const Icon(Icons.add, size: 18),
                    label: Text(l10n.medicineAddTime),
                    onPressed: () => _pickTime(null),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            TextField(
              controller: _left,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: l10n.medicineRemaining,
                hintText: l10n.medicineRemainingHint,
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.medicineCancel),
        ),
        FilledButton(
          onPressed: _save,
          child: Text(l10n.medicineSave),
        ),
      ],
    );
  }

  DateTime _timeOf(int minute) {
    final now = widget.clock();
    return DateTime(now.year, now.month, now.day)
        .add(Duration(minutes: minute));
  }

  Future<void> _pickTime(int? existing) async {
    final initial = existing == null
        ? const TimeOfDay(hour: 8, minute: 0)
        : TimeOfDay(hour: existing ~/ 60, minute: existing % 60);
    final picked = await showTimePicker(context: context, initialTime: initial);
    if (picked == null) return;
    final minute = picked.hour * 60 + picked.minute;
    setState(() {
      if (existing != null) {
        final at = _times.indexOf(existing);
        if (at != -1) _times[at] = minute;
      } else if (!_times.contains(minute)) {
        _times.add(minute);
      }
      _times.sort();
    });
  }

  void _save() {
    final l10n = AppLocalizations.of(context)!;
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = l10n.medicineNeedsName);
      return;
    }
    final everyHours = _hourly ? int.tryParse(_every.text.trim()) : null;
    if (_hourly && (everyHours == null || everyHours <= 0 || everyHours > 48)) {
      setState(() => _error = l10n.medicineNeedsTime);
      return;
    }
    if (!_hourly && _times.isEmpty) {
      setState(() => _error = l10n.medicineNeedsTime);
      return;
    }
    final left = int.tryParse(_left.text.trim());
    Navigator.of(context).pop(
      Medicine(
        id: widget.onId(name),
        name: name,
        times: _hourly ? const <int>[] : List<int>.from(_times),
        everyHours: everyHours,
        remaining: (left != null && left >= 0) ? left : null,
        dosesPerDay: _hourly ? null : _times.length,
      ),
    );
  }
}

/// A clock label in the app's own language and 12/24-hour convention.
String _clockLabel(BuildContext context, DateTime at) {
  final localizations = MaterialLocalizations.of(context);
  return localizations.formatTimeOfDay(
    TimeOfDay(hour: at.hour, minute: at.minute),
    alwaysUse24HourFormat: MediaQuery.of(context).alwaysUse24HourFormat,
  );
}

/// A date label in the app's own language.
String _dateLabel(BuildContext context, DateTime at) {
  final localizations = MaterialLocalizations.of(context);
  return localizations.formatShortMonthDay(at);
}
