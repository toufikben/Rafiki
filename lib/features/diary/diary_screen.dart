import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../ai/chat_language.dart';
import '../../ai/model_router.dart';
import '../../ai/model_swap.dart';
import '../../core/models/behavior_type.dart';
import '../../diary/diary_store.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/habits_provider.dart';
import '../../core/utils/diag_log.dart';
import '../../providers/pet_provider.dart';
import '../../render/dog/dog_brain.dart';
import '../../render/dog/dog_look.dart';
import '../../render/dog/dog_stage.dart';
import '../../render/dog/pet_look.dart';
import '../../services/system_service.dart';

/// The pet's diary: one page a day, written by the pet about the day it
/// spent with its person, from what really happened. Each page can be shared
/// as a pretty card.
class DiaryScreen extends ConsumerStatefulWidget {
  const DiaryScreen({super.key});

  @override
  ConsumerState<DiaryScreen> createState() => _DiaryScreenState();
}

class _DiaryScreenState extends ConsumerState<DiaryScreen> {
  late final DiaryStore _diary = ref.read(diaryProvider);
  bool _writing = false;

  @override
  void initState() {
    super.initState();
    _diary.addListener(_changed);
    unawaited(_diary.load().then((_) => _catchUp()));
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _diary.removeListener(_changed);
    super.dispose();
  }

  bool get _arabic => Localizations.localeOf(context).languageCode == 'ar';

  DayFacts _facts(DateTime day) {
    final pet = ref.read(petProvider)!;
    final habits = ref.read(habitsProvider);
    final planner = ref.read(plannerProvider);
    final memory = ref.read(petProvider.notifier).ai.memory;
    final key = dayKey(day);
    final today = key == dayKey(DateTime.now());
    final good = habits.gratitude.where((g) => dayKey(g.day) == key).toList();
    final mood = habits.moods.where((m) => dayKey(m.day) == key).toList();
    return DayFacts(
      petName: pet.name,
      userName: memory.userName,
      log: _diary.logFor(day),
      water: today ? habits.waterToday : 0,
      steps: today && habits.stepsEnabled ? habits.stepsToday : null,
      mood: mood.isEmpty ? null : mood.last.mood,
      tasksDone: planner.tasks
          .where((t) => t.done && t.doneAt != null && dayKey(t.doneAt!) == key)
          .length,
      gratitude: good.isEmpty ? null : good.last.text,
      female: pet.gender == 'f',
    );
  }

  /// Yesterday had a life but no page: the pet writes it from templates.
  Future<void> _catchUp() async {
    if (!mounted) return;
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    if (_diary.pageFor(yesterday) != null ||
        _diary.logFor(yesterday).total == 0) {
      return;
    }
    final facts = _facts(yesterday);
    try {
      await _diary.addPage(DiaryPage(
        day: dayKey(yesterday),
        text: facts.template(english: !_arabic),
        mood: facts.mood,
      ));
    } catch (e) {
      DiagLog.event('diary: catch-up page failed: $e');
    }
  }

  Future<void> _writeToday() async {
    if (_writing) return;
    setState(() => _writing = true);
    try {
      await _writeTodayPage();
    } catch (e) {
      // A model that refuses, or a disk write that fails, must not leave the
      // button spinning forever: the page simply was not written, and the
      // person can tap again.
      DiagLog.event('diary: page failed: $e');
    } finally {
      if (mounted) setState(() => _writing = false);
    }
  }

  Future<void> _writeTodayPage() async {
    final now = DateTime.now();
    final facts = _facts(now);
    final arabic = _arabic;
    final ai = ref.read(petProvider.notifier).ai;
    String? text;
    if (ai.localModelAvailable) {
      final instruction = arabic
          ? 'أنت ${facts.petName}، كلب أليف لطيف يكتب يومياته. اكتب صفحة يوميات '
              'قصيرة ومضحكة وحنونة بصيغة المتكلم (3 إلى 5 جمل) عن يومك مع '
              '${facts.userName ?? 'صاحبك'}، بالعربية الفصحى البسيطة، اعتماداً '
              'فقط على هذه الحقائق: ${facts.forModel(english: false)}. ابدأ بـ "عزيزي الدفتر".'
          : 'You are ${facts.petName}, a cute pet dog writing your diary. Write a '
              'short, funny and warm diary page in first person (3 to 5 '
              'sentences) about your day with ${facts.userName ?? 'your person'}, '
              'using only these facts: ${facts.forModel(english: true)}. Start with "Dear diary".';
      // A diary page is where prose quality shows, so the task is routed to
      // the model that deserves it. The decision and the swap are one call:
      // comparing the catalog against the registry by hand is what silently
      // returned "no better model" on every phone and fell back to the
      // template below even with a 1.2B installed.
      final swap = await ModelSwapService().prepareFor(TaskKind.longForm);
      // `mayUseActiveModel`, not `didSwap`. The old condition was false for
      // `alreadyRight` — the right model already active — so it passed null and
      // `oneShot` ran on whatever was loaded. With a 1.2B active that was
      // harmless; with a 230M active and nothing larger installed it meant the
      // diary page was written by the 230M, which is the exact thing this
      // comment claimed to prevent.
      if (swap.mayUseActiveModel) {
        text = await ai.localChat.oneShot(
          instruction: instruction,
          language: arabic ? ChatLanguage.arabic : ChatLanguage.english,
          maxOutputTokens: 220,
          maxChars: 600,
          preferModel: swap.preferredModel,
        );
      } else {
        // Nothing installed can write this, so the template below is used. That
        // is a legitimate outcome, not a failure — but a person who installed a
        // model and still got a template deserves to know why, once.
        //
        // Only `noCapableModel` is worth saying out loud. The other refusals
        // (`notWorthIt`, `pinned`) mean the model the person chose is being
        // respected, and a message there would be the app arguing with a
        // decision the person already made.
        DiagLog.event('diary: ${swap.describe()}');
        if (swap.outcome == SwapOutcome.noCapableModel && mounted) {
          // Said once, after the page appears, and not as a dialog: nothing
          // failed, and a modal over a page the person just asked for would
          // read as one.
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
                content:
                    Text(AppLocalizations.of(context)!.diaryTemplateReason)),
          );
        }
      }
    }
    text ??= facts.template(english: !arabic);
    await _diary
        .addPage(DiaryPage(day: dayKey(now), text: text, mood: facts.mood));
  }

  Future<void> _share(DiaryPage page) async {
    final l10n = AppLocalizations.of(context)!;
    final pet = ref.read(petProvider);
    if (pet == null) return;
    final key = GlobalKey();
    final png = await showDialog<List<int>>(
      context: context,
      builder: (ctx) => AlertDialog(
        contentPadding: const EdgeInsets.all(12),
        content: RepaintBoundary(
          key: key,
          child: _DiaryCard(
              page: page,
              petName: pet.name,
              look: pet.look,
              appLine: l10n.diaryShareLine),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: Text(l10n.cancel)),
          FilledButton.icon(
            icon: const Icon(Icons.share_rounded),
            label: Text(l10n.diaryShare),
            onPressed: () async {
              final boundary = key.currentContext?.findRenderObject()
                  as RenderRepaintBoundary?;
              if (boundary == null) return;
              final image = await boundary.toImage(pixelRatio: 3);
              final data =
                  await image.toByteData(format: ui.ImageByteFormat.png);
              if (ctx.mounted) Navigator.pop(ctx, data?.buffer.asUint8List());
            },
          ),
        ],
      ),
    );
    if (png == null) return;
    await SystemService.shareImage(png, text: l10n.diaryShareLine);
  }

  static const _faces = ['😢', '🙁', '😐', '🙂', '😄'];

  /// The line the pet dreamt after [day], or null.
  ///
  /// Read from the stored dream rather than re-derived, for the same reason the
  /// morning line is: the diary must show what was actually said, not a new
  /// sentence generated by today's template.
  String? _dreamLine(String day) {
    final raw = _diary.dreamFor(day);
    if (raw == null) return null;
    final line = raw['x_line'];
    return line is String && line.trim().isNotEmpty ? line.trim() : null;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final pet = ref.watch(petProvider.select((p) => p?.name)) ?? '';
    final pages = _diary.pages;
    final hasToday = _diary.pageFor(DateTime.now()) != null;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.diaryTitle(pet))),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _writing ? null : _writeToday,
        icon: _writing
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2))
            : const Icon(Icons.edit_note_rounded),
        label: Text(hasToday ? l10n.diaryRewrite : l10n.diaryWrite),
      ),
      body: pages.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(l10n.diaryEmpty(pet), textAlign: TextAlign.center),
              ),
            )
          : ListView.builder(
              padding: EdgeInsets.fromLTRB(
                  16, 12, 16, 96 + MediaQuery.paddingOf(context).bottom),
              itemCount: pages.length,
              itemBuilder: (context, i) {
                final page = pages[i];
                final date = DateTime.tryParse(page.day);
                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  color: const Color(0xFFFFF6E5),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18)),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                date == null
                                    ? page.day
                                    : MaterialLocalizations.of(context)
                                        .formatFullDate(date),
                                style: const TextStyle(
                                  color: Color(0xFF8A5A2B),
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            if (page.mood != null)
                              Text(_faces[page.mood!.clamp(0, 4)],
                                  style: const TextStyle(fontSize: 20)),
                            IconButton(
                              tooltip: l10n.diaryShare,
                              icon: const Icon(Icons.share_rounded,
                                  color: Color(0xFF8A5A2B)),
                              onPressed: () => _share(page),
                            ),
                          ],
                        ),
                        Text(
                          page.text,
                          style: const TextStyle(
                              color: Color(0xFF3A2A1E),
                              fontSize: 15,
                              height: 1.5),
                        ),
                        // The night that followed this day. Shown after the
                        // page because that is the order it happened in: the
                        // day, then the dream about it.
                        if (_dreamLine(page.day) != null) ...[
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              const Text('🌙', style: TextStyle(fontSize: 14)),
                              const SizedBox(width: 6),
                              Text(
                                l10n.diaryDreamt,
                                style: const TextStyle(
                                  color: Color(0xFF8A5A2B),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _dreamLine(page.day)!,
                            style: const TextStyle(
                              color: Color(0xFF5A4030),
                              fontSize: 14,
                              height: 1.45,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}

/// The card that is shared: the dog's portrait, the page, and the app.
class _DiaryCard extends StatefulWidget {
  const _DiaryCard({
    required this.page,
    required this.petName,
    required this.look,
    required this.appLine,
  });
  final DiaryPage page;
  final String petName;
  final DogLook look;
  final String appLine;

  @override
  State<_DiaryCard> createState() => _DiaryCardState();
}

class _DiaryCardState extends State<_DiaryCard> {
  late final DogBrain _brain = DogBrain(seed: 5, kind: widget.look.kind)
    ..lookAt(const Offset(60, -120), hold: 60);
  final ValueNotifier<Rect> _hit = ValueNotifier<Rect>(Rect.zero);

  @override
  void dispose() {
    _hit.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 320,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFFFF6E5), Color(0xFFFFE3C2)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox(
                width: 90,
                height: 80,
                child: IgnorePointer(
                  child: DogStage(
                    brain: _brain,
                    look: widget.look,
                    world: () => const Offset(0.5, 0),
                    velocity: () => Offset.zero,
                    behavior: () => BehaviorType.idle,
                    hitRegion: _hit,
                    scale: 0.95,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '📔 ${widget.petName}',
                  style: const TextStyle(
                    color: Color(0xFF8A5A2B),
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            widget.page.text,
            style: const TextStyle(
                color: Color(0xFF3A2A1E), fontSize: 15, height: 1.5),
          ),
          const SizedBox(height: 12),
          Text(
            widget.appLine,
            style: const TextStyle(color: Color(0xFFB07A44), fontSize: 12),
          ),
        ],
      ),
    );
  }
}
