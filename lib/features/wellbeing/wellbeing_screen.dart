import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/habits_provider.dart';
import '../../providers/pet_provider.dart';
import '../../services/notification_service.dart';
import '../../wellbeing/habits_store.dart';
import '../../wellbeing/steps_service.dart';
import 'focus_screen.dart';

/// "My day": the small real-life habits the user shares with the pet.
class WellbeingScreen extends ConsumerStatefulWidget {
  const WellbeingScreen({super.key});

  @override
  ConsumerState<WellbeingScreen> createState() => _WellbeingScreenState();
}

class _WellbeingScreenState extends ConsumerState<WellbeingScreen> {
  bool _ramadan = false;

  HabitsStore get _habits => ref.read(habitsProvider);

  @override
  void initState() {
    super.initState();
    _habits.addListener(_changed);
    unawaited(_habits.load());
    Database.getSettings().then((s) {
      if (mounted) setState(() => _ramadan = s.ramadanMode);
    }).catchError((_) {});
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _habits.removeListener(_changed);
    super.dispose();
  }

  bool get _arabic => Localizations.localeOf(context).languageCode == 'ar';

  void _snack(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _drinkWater() async {
    final l10n = AppLocalizations.of(context)!;
    final pet = ref.read(petProvider);
    HapticFeedback.lightImpact();
    await _habits.drinkWater();
    ref.read(petProvider.notifier).shareHabit(
          'drink',
          xp: 3,
          change: (p) => p.hydration = math.min(1.0, p.hydration + 0.15),
        );
    if (mounted && pet != null) _snack(l10n.waterPetDrinks(pet.name));
  }

  Future<void> _logMood(int mood) async {
    final l10n = AppLocalizations.of(context)!;
    final pet = ref.read(petProvider);
    HapticFeedback.selectionClick();
    await _habits.logMood(mood);
    // Sharing how you feel is company for the pet too.
    ref.read(petProvider.notifier).shareHabit(
          'chat',
          xp: 2,
          change: (p) => p.affection = math.min(1.0, p.affection + 0.05),
        );
    if (!mounted || pet == null) return;
    _snack(mood >= 3
        ? l10n.moodReplyGreat(pet.name)
        : mood == 2
            ? l10n.moodReplyOk(pet.name)
            : l10n.moodReplyLow(pet.name));
  }

  Future<int?> _pickTime(int? current) async {
    final initial = current == null
        ? const TimeOfDay(hour: 22, minute: 30)
        : TimeOfDay(hour: current ~/ 60, minute: current % 60);
    final picked = await showTimePicker(context: context, initialTime: initial);
    return picked == null ? null : picked.hour * 60 + picked.minute;
  }

  Future<void> _setBedtime({required bool on}) async {
    final l10n = AppLocalizations.of(context)!;
    final pet = ref.read(petProvider);
    int? minutes;
    if (on) {
      minutes = await _pickTime(_habits.bedtimeMinutes);
      if (minutes == null) return;
      await NotificationService.requestPermission();
    }
    await _habits.setBedtime(minutes);
    await NotificationService.scheduleDaily(
      id: NotificationService.bedtimeId,
      at: minutes == null ? null : nextOccurrence(minutes, DateTime.now()),
      title: l10n.bedtimeNotifTitle(pet?.name ?? ''),
      body: l10n.bedtimeNotifBody,
    );
  }

  Future<void> _setRamadanTime({required bool suhoor}) async {
    final l10n = AppLocalizations.of(context)!;
    final name = ref.read(petProvider)?.name ?? '';
    final minutes =
        await _pickTime(suhoor ? _habits.suhoorMinutes : _habits.iftarMinutes);
    if (minutes == null) return;
    await NotificationService.requestPermission();
    if (suhoor) {
      await _habits.setRamadanTimes(suhoor: minutes, iftar: _habits.iftarMinutes);
    } else {
      await _habits.setRamadanTimes(suhoor: _habits.suhoorMinutes, iftar: minutes);
    }
    await NotificationService.scheduleDaily(
      id: suhoor ? NotificationService.suhoorId : NotificationService.iftarId,
      at: nextOccurrence(minutes, DateTime.now()),
      title: suhoor ? l10n.ramadanSuhoorNotif(name) : l10n.ramadanIftarNotif(name),
      body: l10n.ramadanGreeting,
    );
  }

  Future<void> _toggleSteps(bool on) async {
    final l10n = AppLocalizations.of(context)!;
    if (on && !await StepsService.requestPermission()) {
      if (mounted) _snack(l10n.stepsPermissionDenied);
      return;
    }
    await _habits.setStepsEnabled(on);
  }

  String _fmt(int? minutes, AppLocalizations l10n) {
    if (minutes == null) return l10n.bedtimeOff;
    return TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60).format(context);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final h = _habits;
    final water = h.waterToday;
    final week = h.moodWeek();
    const faces = ['😢', '🙁', '😐', '🙂', '😄'];

    return Scaffold(
      appBar: AppBar(title: Text(l10n.dailyTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(l10n.dailySubtitle),
          const SizedBox(height: 12),

          // Water.
          _Card(
            icon: Icons.water_drop_rounded,
            color: const Color(0xFF6EC6FF),
            title: l10n.waterTitle,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.waterProgress(water, HabitsStore.waterGoal)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 4,
                  children: [
                    for (var i = 0; i < HabitsStore.waterGoal; i++)
                      Icon(
                        i < water ? Icons.local_drink : Icons.local_drink_outlined,
                        color: i < water ? const Color(0xFF6EC6FF) : Colors.white24,
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                FilledButton.icon(
                  onPressed: _drinkWater,
                  icon: const Icon(Icons.add),
                  label: Text(l10n.waterDrank),
                ),
              ],
            ),
          ),

          // Mood.
          _Card(
            icon: Icons.mood_rounded,
            color: const Color(0xFFFFD45E),
            title: l10n.moodTitle,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    for (var i = 0; i < faces.length; i++)
                      InkResponse(
                        onTap: () => _logMood(i),
                        radius: 28,
                        child: AnimatedScale(
                          scale: h.moodToday == i ? 1.3 : 1.0,
                          duration: const Duration(milliseconds: 180),
                          child: Text(faces[i], style: const TextStyle(fontSize: 32)),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(l10n.moodWeek, style: const TextStyle(color: Colors.white70)),
                const SizedBox(height: 6),
                SizedBox(
                  height: 48,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (final m in week)
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 3),
                            child: Container(
                              height: m == null ? 4 : 10 + m * 9.0,
                              decoration: BoxDecoration(
                                color: m == null
                                    ? Colors.white12
                                    : Color.lerp(const Color(0xFF8C9EFF),
                                        const Color(0xFFFFD45E), m / 4),
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Walks from real steps.
          _Card(
            icon: Icons.directions_walk_rounded,
            color: const Color(0xFFFFB25B),
            title: l10n.stepsTitle,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.stepsDesc),
                if (h.stepsEnabled) ...[
                  const SizedBox(height: 6),
                  Text(
                    l10n.stepsProgress(h.stepsToday, h.walksToday),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ],
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.stepsEnable),
                  value: h.stepsEnabled,
                  onChanged: _toggleSteps,
                ),
              ],
            ),
          ),

          // Focus.
          _Card(
            icon: Icons.self_improvement_rounded,
            color: const Color(0xFF9BE15D),
            title: l10n.focusTitle,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.focusDesc),
                const SizedBox(height: 6),
                Text(l10n.focusSessions(h.focusSessions),
                    style: const TextStyle(color: Colors.white70)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final minutes in const [15, 25, 45])
                      OutlinedButton(
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => FocusScreen(minutes: minutes),
                          ),
                        ),
                        child: Text(l10n.focusStart(minutes)),
                      ),
                  ],
                ),
              ],
            ),
          ),

          // Bedtime.
          _Card(
            icon: Icons.bedtime_rounded,
            color: const Color(0xFF8C9EFF),
            title: l10n.bedtimeTitle,
            child: Row(
              children: [
                Expanded(child: Text(l10n.bedtimeDesc)),
                TextButton(
                  onPressed: () => _setBedtime(on: true),
                  child: Text(_fmt(h.bedtimeMinutes, l10n)),
                ),
                Switch(
                  value: h.bedtimeMinutes != null,
                  onChanged: (v) => _setBedtime(on: v),
                ),
              ],
            ),
          ),

          // Ramadan: only in Arabic and only when the user turned it on.
          if (_arabic && _ramadan)
            _Card(
              icon: Icons.nightlight_round,
              color: const Color(0xFFFFC94A),
              title: '${l10n.ramadanTitle} · ${l10n.ramadanGreeting}',
              child: Column(
                children: [
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(l10n.ramadanSuhoor),
                    trailing: TextButton(
                      onPressed: () => _setRamadanTime(suhoor: true),
                      child: Text(h.suhoorMinutes == null
                          ? l10n.setTime
                          : _fmt(h.suhoorMinutes, l10n)),
                    ),
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(l10n.ramadanIftar),
                    trailing: TextButton(
                      onPressed: () => _setRamadanTime(suhoor: false),
                      child: Text(h.iftarMinutes == null
                          ? l10n.setTime
                          : _fmt(h.iftarMinutes, l10n)),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({
    required this.icon,
    required this.color,
    required this.title,
    required this.child,
  });
  final IconData icon;
  final Color color;
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: color),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            child,
          ],
        ),
      ),
    );
  }
}
