import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../providers/habits_provider.dart';
import 'weekly_summary.dart';

/// `AT-15`: the week, as numbers, with nothing added.
///
/// ## What this screen does not do
///
/// It does not congratulate, warn, advise or diagnose. It shows what was
/// recorded and stops. The reason is in `AUTISM.md` and it is not squeamishness:
/// a parent brings numbers to a clinician, and an app that has already
/// interpreted those numbers for them has changed what they bring.
///
/// It is also not a streak. There is no target, no "7 of 7", no badge. A week
/// with three calm sessions is not a failing week, and a screen that implies
/// otherwise is a screen that makes a hard week harder.
class WeeklySummaryScreen extends ConsumerStatefulWidget {
  const WeeklySummaryScreen({super.key});

  @override
  ConsumerState<WeeklySummaryScreen> createState() =>
      _WeeklySummaryScreenState();
}

class _WeeklySummaryScreenState extends ConsumerState<WeeklySummaryScreen> {
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    // The store is created and loaded by the provider; this waits for that
    // rather than showing an empty week that is about to fill in.
    final store = ref.read(habitsProvider);
    if (store.isLoaded) {
      _loaded = true;
    } else {
      store.load().then((_) {
        if (mounted) setState(() => _loaded = true);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final store = ref.watch(habitsProvider);
    final summary = buildWeeklySummary(
      now: DateTime.now(),
      moods: store.moods,
      gratitude: store.gratitude,
      breathingDays: store.breathingDays,
      focusDays: store.focusDays,
    );

    return Scaffold(
      appBar: AppBar(title: Text(l10n.weeklyTitle)),
      body: SafeArea(
        child: !_loaded
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text(
                    l10n.weeklyRange(
                        _shortDate(summary.from), _shortDate(summary.to)),
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 16),
                  if (summary.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 32),
                      child: Text(
                        l10n.weeklyEmpty,
                        textAlign: TextAlign.center,
                        style: const TextStyle(height: 1.5),
                      ),
                    )
                  else ...[
                    _Row(
                      label: l10n.weeklyDaysRecorded,
                      value: '${summary.daysRecorded} / 7',
                    ),
                    _Row(
                      label: l10n.weeklyMoodsRecorded,
                      value: '${summary.moodsRecorded}',
                    ),
                    if (summary.averageMood != null)
                      _Row(
                        label: l10n.weeklyAverageMood,
                        value: l10n.weeklyMoodValue(
                          summary.averageMood!.toStringAsFixed(1),
                          moodWord(summary.averageMood!.round()) ?? '',
                        ),
                      ),
                    if (summary.toolCounts.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      Text(
                        l10n.weeklyCalmTools,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 6),
                      for (final entry in summary.toolCounts.entries)
                        _Row(
                          label: entry.key == 'breathing'
                              ? l10n.weeklyBreathing
                              : l10n.focusTitle,
                          value: '${entry.value}',
                        ),
                    ],
                    if (summary.gratitudeTotal > 0) ...[
                      const SizedBox(height: 16),
                      _Row(
                        label: l10n.weeklyGoodThings,
                        value: '${summary.gratitudeTotal}',
                      ),
                    ],
                    const SizedBox(height: 24),
                    Text(
                      l10n.weeklyDays,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: 8),
                    for (final day in summary.days)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 96,
                              child: Text(_shortDate(day.date)),
                            ),
                            Expanded(
                              child: Text(
                                _describe(day, l10n),
                                style: TextStyle(
                                  color: day.hasAnything
                                      ? null
                                      : Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                  const SizedBox(height: 28),
                  // The honest footer. Not a disclaimer in small grey text at
                  // the bottom of a settings page: the parent is looking at
                  // numbers about their child, and this is the sentence that
                  // tells them what the numbers are worth.
                  Text(
                    l10n.weeklyNoAdvice,
                    style: TextStyle(
                      height: 1.5,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  /// A day as a sentence, or a dash.
  String _describe(SummaryDay day, AppLocalizations l10n) {
    if (!day.hasAnything) return '—';
    final parts = <String>[];
    if (day.mood != null) {
      parts.add(moodWord(day.mood) ?? '');
    }
    // Deduped: the store records a breath session per use, so two in one day
    // turned the sentence into "Breathing · Breathing". The counts the summary
    // reports still come from `toolCounts`.
    for (final tool in day.calmTools.toSet()) {
      parts.add(tool == 'breathing' ? l10n.weeklyBreathing : l10n.focusTitle);
    }
    if (day.gratitude > 0) {
      parts.add(l10n.weeklyGoodThingsCount(day.gratitude));
    }
    return parts.where((p) => p.isNotEmpty).join(' · ');
  }

  String _shortDate(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
}

class _Row extends StatelessWidget {
  const _Row({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(child: Text(label)),
          const SizedBox(width: 12),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}
