import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../assistant/planner_store.dart';
import '../../data/database.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/habits_provider.dart';
import '../../providers/pet_provider.dart';
import '../../services/notification_service.dart';
import '../../services/system_service.dart';
import '../../wellbeing/habits_store.dart';
import '../../wellbeing/steps_service.dart';
import '../alarm/alarm_screen.dart';
import '../alarm/story_screen.dart';
import '../aac/aac_screen.dart';
import '../diary/diary_screen.dart';
import '../documents/documents_screen.dart';
import '../feelings/feelings_screen.dart';
import '../kids/emotion_quiz_screen.dart';
import '../kids/routine_screen.dart';
import '../kids/social_stories_screen.dart';
import '../learn/learn_screen.dart';
import '../social/play_date_screens.dart';
import 'breathing_screen.dart';
import 'focus_screen.dart';
import 'grounding_screen.dart';
import 'support_screen.dart';
import 'wait_screen.dart';
import '../../services/haptics.dart';

/// "My day": the small real-life habits the user shares with the pet.
class WellbeingScreen extends ConsumerStatefulWidget {
  const WellbeingScreen({super.key});

  @override
  ConsumerState<WellbeingScreen> createState() => _WellbeingScreenState();
}

class _WellbeingScreenState extends ConsumerState<WellbeingScreen>
    with WidgetsBindingObserver {
  /// Today's screen time in minutes, null without usage access.
  int? _screenMinutes;
  bool _screenChecked = false;

  Future<void> _loadScreenTime() async {
    final minutes = await SystemService.screenTimeToday();
    if (mounted) {
      setState(() {
        _screenMinutes = minutes;
        _screenChecked = true;
      });
    }
  }

  /// Back from the usage-access settings page.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_loadScreenTime());
  }
  bool _ramadan = false;
  final TextEditingController _gratitudeInput = TextEditingController();
  final TextEditingController _taskInput = TextEditingController();

  // Read once, in initState: `ref` may not be used in dispose, and a throw
  // there left this screen's provider subscriptions alive (the "defunct
  // element" assertion on every pet tick).
  late final HabitsStore _habits = ref.read(habitsProvider);
  late final PlannerStore _planner = ref.read(plannerProvider);

  @override
  void initState() {
    super.initState();
    _habits.addListener(_changed);
    _planner.addListener(_changed);
    unawaited(_habits.load());
    unawaited(_planner.load());
    WidgetsBinding.instance.addObserver(this);
    unawaited(_loadScreenTime());
    Database.getSettings().then((s) {
      if (mounted) setState(() => _ramadan = s.ramadanMode);
    }).catchError((_) {});
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _habits.removeListener(_changed);
    _planner.removeListener(_changed);
    _gratitudeInput.dispose();
    _taskInput.dispose();
    super.dispose();
  }

  void _open(Widget screen) => Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => screen));

  Future<void> _buryGratitude() async {
    final l10n = AppLocalizations.of(context)!;
    final text = _gratitudeInput.text.trim();
    if (text.isEmpty) return;
    final pet = ref.read(petProvider);
    Sense.lightImpact();
    _gratitudeInput.clear();
    FocusScope.of(context).unfocus();
    final first = _habits.gratitudeToday == 0;
    await _habits.addGratitude(text);
    ref.read(petProvider.notifier).shareHabit(
          'pet',
          xp: first ? 4 : 1,
          change: (p) => p.happiness = math.min(1.0, p.happiness + 0.04),
        );
    if (mounted && pet != null) _snack(l10n.gratitudeBuried(pet.name));
  }

  Future<void> _digUp() async {
    final l10n = AppLocalizations.of(context)!;
    final pet = ref.read(petProvider);
    final entry = _habits.digUp(DateTime.now().millisecondsSinceEpoch);
    if (entry == null || pet == null) return;
    Sense.selectionClick();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Text('🦴', style: TextStyle(fontSize: 40)),
        title: Text(l10n.gratitudeDugTitle(pet.name)),
        content: Text(
          '“${entry.text}”\n\n${MaterialLocalizations.of(ctx).formatMediumDate(entry.day)}',
          textAlign: TextAlign.center,
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.gratitudeThanks),
          ),
        ],
      ),
    );
  }

  Future<void> _addTask() async {
    final text = _taskInput.text.trim();
    if (text.isEmpty) return;
    Sense.lightImpact();
    _taskInput.clear();
    await _planner.addTask(text);
  }

  Future<void> _completeTask(PlannerTask task) async {
    final l10n = AppLocalizations.of(context)!;
    final pet = ref.read(petProvider);
    if (!await _planner.completeTask(task.id)) return;
    Sense.mediumImpact();
    ref.read(petProvider.notifier).shareHabit(
          'play',
          xp: 5,
          change: (p) => p.happiness = math.min(1.0, p.happiness + 0.05),
        );
    if (mounted && pet != null) _snack(l10n.taskDoneCheer(pet.name));
  }

  Future<void> _cancelReminder(PlannerReminder r) async {
    await NotificationService.cancel(r.notificationId);
    await _planner.removeReminder(r.id);
  }

  void _calmSheet() {
    final l10n = AppLocalizations.of(context)!;
    final name = ref.read(petProvider)?.name ?? '';
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      // Scrollable, and not by choice: this sheet now holds ten rows and is
      // taller than a phone screen. A `Column` with `mainAxisSize: min` inside a
      // modal sheet does not scroll and does not warn — the rows past the fold
      // are simply cut off, which is how the social stories row became
      // unreachable on the first device pass. Found on the device, not by a test.
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
            ListTile(
              leading: const Icon(Icons.air_rounded, color: Color(0xFF6EC6FF)),
              title: Text(l10n.breathTitle(name)),
              subtitle: Text(l10n.breathSubtitle),
              onTap: () {
                Navigator.pop(ctx);
                _open(const BreathingScreen());
              },
            ),
            ListTile(
              leading: const Icon(Icons.spa_rounded, color: Color(0xFF9BE15D)),
              title: Text(l10n.groundTitle),
              subtitle: Text(l10n.groundSubtitle),
              onTap: () {
                Navigator.pop(ctx);
                _open(const GroundingScreen());
              },
            ),
            ListTile(
              leading: const Icon(Icons.hourglass_bottom_rounded,
                  color: Color(0xFFFFC46B)),
              title: Text(l10n.waitTitle),
              subtitle: Text(l10n.waitNothing),
              onTap: () {
                Navigator.pop(ctx);
                _open(const WaitScreen());
              },
            ),
            ListTile(
              leading: const Icon(Icons.support_agent_rounded, color: Color(0xFFFF8FA3)),
              title: Text(l10n.supportTitle),
              subtitle: Text(l10n.supportSubtitle),
              onTap: () {
                Navigator.pop(ctx);
                _open(const SupportScreen());
              },
            ),
            const SizedBox(height: 12),
            // Talking and reading live here rather than in the app bar: the bar
            // already carries the sun, the wardrobe, chat and settings, and a
            // fifth icon on a phone narrows the title to nothing. These four are
            // also the tools a person reaches for deliberately, not constantly.
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
              child: Text(
                l10n.helpTitle,
                style: Theme.of(ctx).textTheme.labelLarge?.copyWith(
                      color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                    ),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.grid_view_rounded,
                  color: Color(0xFF8FB8FF)),
              title: Text(l10n.aacTitle),
              subtitle: Text(l10n.aacSentenceHint),
              onTap: () {
                Navigator.pop(ctx);
                _open(const AacScreen());
              },
            ),
            ListTile(
              leading: const Icon(Icons.self_improvement_rounded,
                  color: Color(0xFF9BE15D)),
              title: Text(l10n.feelingsTitle),
              subtitle: Text(l10n.feelingsPrompt),
              onTap: () {
                Navigator.pop(ctx);
                _open(const FeelingsScreen());
              },
            ),
            // `AT-12`: one question a day, on the animal the child already
            // knows. Placed beside the feelings board because it is the same
            // skill from the other side — there the child names their own
            // state, here they read someone else's.
            ListTile(
              leading: const Icon(Icons.psychology_alt_rounded,
                  color: Color(0xFF9BE15D)),
              title: Text(l10n.emotionQuizTitle),
              subtitle: Text(l10n.emotionQuizAsk),
              onTap: () {
                Navigator.pop(ctx);
                _open(const EmotionQuizScreen());
              },
            ),
            ListTile(
              leading: const Icon(Icons.view_day_rounded,
                  color: Color(0xFFFFC46B)),
              title: Text(l10n.routineTitle),
              subtitle: Text(l10n.routineNoScore),
              onTap: () {
                Navigator.pop(ctx);
                _open(const RoutineScreen());
              },
            ),
            // The sheet now scrolls, and these are the last three rows. Group
            // them under their own label: on a phone the reader sees one header
            // and two or three rows at a time, and an unlabelled tail of the
            // list reads as settings nobody asked for. The split is by what the
            // person is doing: the rows above help them *say* something; these
            // help them understand what is about to happen.
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Text(
                l10n.helpUnderstandTitle,
                style: Theme.of(ctx).textTheme.labelLarge?.copyWith(
                      color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                    ),
              ),
            ),
            // Social stories: beside the routine strip because it is the same
            // question from the other side. The routine says what today holds;
            // a story says what a thing that has not happened yet will be like.
            ListTile(
              leading: const Icon(Icons.auto_stories_rounded,
                  color: Color(0xFFFFC46B)),
              title: Text(l10n.storiesTitle),
              subtitle: Text(l10n.storiesIntro),
              onTap: () {
                Navigator.pop(ctx);
                _open(const SocialStoriesScreen());
              },
            ),
            ListTile(
              leading: const Icon(Icons.article_outlined,
                  color: Color(0xFFB39DDB)),
              title: Text(l10n.documents),
              onTap: () {
                Navigator.pop(ctx);
                _open(const DocumentsScreen());
              },
            ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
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
    Sense.lightImpact();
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
    Sense.selectionClick();
    await _habits.logMood(mood);
    // Sharing how you feel is company for the pet too.
    ref.read(petProvider.notifier).shareHabit(
          'chat',
          xp: 2,
          change: (p) => p.affection = math.min(1.0, p.affection + 0.05),
        );
    if (!mounted || pet == null) return;
    if (mood <= 1) {
      // A hard day: a good memory if there is one, or breathing together.
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text(l10n.moodReplyLow(pet.name)),
          duration: const Duration(seconds: 8),
          action: _habits.gratitude.isNotEmpty
              ? SnackBarAction(label: l10n.gratitudeDig, onPressed: _digUp)
              : SnackBarAction(
                  label: l10n.breathShort,
                  onPressed: () => _open(const BreathingScreen()),
                ),
        ));
      return;
    }
    _snack(mood >= 3 ? l10n.moodReplyGreat(pet.name) : l10n.moodReplyOk(pet.name));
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
      payload: NotificationService.storyPayload,
    );
  }

  Future<void> _setAlarm({required bool on}) async {
    final l10n = AppLocalizations.of(context)!;
    final name = ref.read(petProvider)?.name ?? '';
    int? minutes;
    if (on) {
      minutes = await _pickTime(_habits.alarmMinutes ?? 7 * 60);
      if (minutes == null) return;
      await NotificationService.requestPermission();
      if (!await NotificationService.canRingExactly()) {
        await NotificationService.requestExactAlarms();
      }
    }
    await _habits.setAlarm(minutes);
    await NotificationService.scheduleAlarm(
      at: minutes == null ? null : nextOccurrence(minutes, DateTime.now()),
      title: l10n.alarmTitle(name),
      body: l10n.alarmBody,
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
    final planner = _planner;
    final pet = ref.read(petProvider);
    final water = h.waterToday;
    final week = h.moodWeek();
    const faces = ['😢', '🙁', '😐', '🙂', '😄'];

    return Scaffold(
      appBar: AppBar(title: Text(l10n.dailyTitle)),
      body: ListView(
        // Clear of the system navigation bar at the bottom.
        padding: EdgeInsets.fromLTRB(
            16, 16, 16, 16 + MediaQuery.paddingOf(context).bottom),
        children: [
          Text(l10n.dailySubtitle),
          const SizedBox(height: 12),

          // Calm corner: always one tap away.
          Card(
            margin: const EdgeInsets.only(bottom: 12),
            color: const Color(0xFF2E3A5C),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: _calmSheet,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    const Icon(Icons.self_improvement_rounded,
                        size: 36, color: Color(0xFF6EC6FF)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(l10n.calmNow,
                              style: const TextStyle(
                                  fontSize: 17, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 2),
                          Text(l10n.calmNowDesc(pet?.name ?? ''),
                              style: const TextStyle(color: Colors.white70)),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded),
                  ],
                ),
              ),
            ),
          ),

          // The pet's diary.
          Card(
            margin: const EdgeInsets.only(bottom: 12),
            color: const Color(0xFF4A3A2C),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              leading: const Text('📔', style: TextStyle(fontSize: 30)),
              title: Text(l10n.diaryTitle(pet?.name ?? ''),
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(l10n.diaryCardDesc(pet?.name ?? '')),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => _open(const DiaryScreen()),
            ),
          ),

          // Learn words together (great with children).
          Card(
            margin: const EdgeInsets.only(bottom: 12),
            color: const Color(0xFF2C4A3A),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              leading: const Text('🔤', style: TextStyle(fontSize: 30)),
              title: Text(l10n.learnTitle(pet?.name ?? ''),
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(l10n.learnCardDesc(pet?.name ?? '')),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => _open(const LearnScreen()),
            ),
          ),

          // Play-dates with friends' dogs.
          Card(
            margin: const EdgeInsets.only(bottom: 12),
            color: const Color(0xFF3A2C4A),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              leading: const Text('🐕', style: TextStyle(fontSize: 30)),
              title: Text(l10n.playTitle, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(l10n.playCardDesc(pet?.name ?? '')),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => _open(const PlayDateHub()),
            ),
          ),

          // Today's tasks with the pet.
          _Card(
            icon: Icons.checklist_rounded,
            color: const Color(0xFFFFB25B),
            title: l10n.tasksTitle(pet?.name ?? ''),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (planner.tasks.isEmpty)
                  Text(l10n.tasksEmpty, style: const TextStyle(color: Colors.white70)),
                for (final task in planner.tasks)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    controlAffinity: ListTileControlAffinity.leading,
                    value: task.done,
                    onChanged: task.done ? null : (_) => _completeTask(task),
                    title: Text(
                      task.text,
                      style: TextStyle(
                        decoration: task.done ? TextDecoration.lineThrough : null,
                        color: task.done ? Colors.white54 : null,
                      ),
                    ),
                    secondary: IconButton(
                      icon: const Icon(Icons.close, size: 18),
                      tooltip: l10n.delete,
                      onPressed: () => _planner.removeTask(task.id),
                    ),
                  ),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _taskInput,
                        maxLength: 80,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => _addTask(),
                        decoration: InputDecoration(
                          hintText: l10n.tasksHint,
                          counterText: '',
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.add_circle_rounded),
                      onPressed: _addTask,
                    ),
                  ],
                ),
                if (planner.upcoming.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(l10n.remindersTitle,
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  for (final r in planner.upcoming)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      leading: const Icon(Icons.alarm_rounded),
                      title: Text(r.text),
                      subtitle: Text(
                          '${MaterialLocalizations.of(context).formatShortDate(r.at)} · ${TimeOfDay.fromDateTime(r.at).format(context)}'),
                      trailing: IconButton(
                        icon: const Icon(Icons.close, size: 18),
                        tooltip: l10n.delete,
                        onPressed: () => _cancelReminder(r),
                      ),
                    ),
                ],
                const SizedBox(height: 4),
                Text(l10n.remindersHowTo,
                    style: const TextStyle(color: Colors.white54, fontSize: 12)),
              ],
            ),
          ),

          // Gratitude bones.
          _Card(
            icon: Icons.favorite_rounded,
            color: const Color(0xFFFF8FA3),
            title: l10n.gratitudeTitle,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l10n.gratitudeDesc(pet?.name ?? '')),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _gratitudeInput,
                        maxLength: 140,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => _buryGratitude(),
                        decoration: InputDecoration(
                          hintText: l10n.gratitudeHint,
                          counterText: '',
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: l10n.gratitudeBury,
                      icon: const Text('🦴', style: TextStyle(fontSize: 22)),
                      onPressed: _buryGratitude,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.gratitudeCount(h.gratitude.length),
                        style: const TextStyle(color: Colors.white70),
                      ),
                    ),
                    if (h.gratitude.isNotEmpty)
                      TextButton.icon(
                        icon: const Icon(Icons.pets_rounded),
                        label: Text(l10n.gratitudeDig),
                        onPressed: _digUp,
                      ),
                  ],
                ),
              ],
            ),
          ),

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

          // Screen time, with the pet's opinion.
          if (_screenChecked)
            _Card(
              icon: Icons.phone_android_rounded,
              color: const Color(0xFF6EC6FF),
              title: l10n.screenTitle,
              child: _screenMinutes == null
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(l10n.screenDesc(pet?.name ?? '')),
                        const SizedBox(height: 6),
                        OutlinedButton.icon(
                          icon: const Icon(Icons.lock_open_rounded),
                          label: Text(l10n.screenAllow),
                          onPressed: SystemService.openUsageAccess,
                        ),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.screenToday(_screenMinutes! ~/ 60, _screenMinutes! % 60),
                          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _screenMinutes! < 120
                              ? l10n.screenLow(pet?.name ?? '')
                              : _screenMinutes! < 240
                                  ? l10n.screenMid(pet?.name ?? '')
                                  : l10n.screenHigh(pet?.name ?? ''),
                          style: const TextStyle(color: Colors.white70),
                        ),
                      ],
                    ),
            ),

          // Wake-up alarm with the pet.
          _Card(
            icon: Icons.alarm_rounded,
            color: const Color(0xFFFFC94A),
            title: l10n.alarmCardTitle,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(child: Text(l10n.alarmCardDesc(pet?.name ?? ''))),
                    TextButton(
                      onPressed: () => _setAlarm(on: true),
                      child: Text(_fmt(h.alarmMinutes, l10n)),
                    ),
                    Switch(
                      value: h.alarmMinutes != null,
                      onChanged: (v) => _setAlarm(on: v),
                    ),
                  ],
                ),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    icon: const Icon(Icons.play_circle_outline_rounded),
                    label: Text(l10n.alarmTry),
                    onPressed: () => _open(const AlarmScreen()),
                  ),
                ),
              ],
            ),
          ),

          // Bedtime.
          _Card(
            icon: Icons.bedtime_rounded,
            color: const Color(0xFF8C9EFF),
            title: l10n.bedtimeTitle,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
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
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    icon: const Icon(Icons.auto_stories_rounded),
                    label: Text(l10n.storyTitle(pet?.name ?? '')),
                    onPressed: () => _open(const StoryScreen()),
                  ),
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
