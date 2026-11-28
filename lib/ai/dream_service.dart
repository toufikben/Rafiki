import 'package:flutter/foundation.dart';

import '../diary/diary_store.dart';
import 'chat_language.dart';
import 'dream_engine.dart';
import 'local_chat_service.dart';

/// Turns yesterday into tonight's dream, and decides when to show it.
///
/// ## When it runs
///
/// The honest answer is "when the day is over and the person is not looking".
/// There is no background isolate to schedule this in: the app already keeps
/// one for the floating stamp and adding a second for a sentence is not worth
/// the battery. So the dream is written the next time the app is opened **after
/// the day it describes has ended**, which is indistinguishable to the person
/// from it having happened at night. The visible result is the same: they open
/// the app in the morning and the pet was dreaming about their day.
///
/// [shouldDream] is the rule, and it is a pure function of the clock, the day
/// key and what is already stored, so it is testable without a device.
class DreamService {
  DreamService({
    required this.diary,
    LocalChatService? chat,
    DateTime Function()? clock,
  })  : _chat = chat,
        _clock = clock ?? DateTime.now;

  final DiaryStore diary;
  final LocalChatService? _chat;
  final DateTime Function() _clock;

  /// A day must have this much going on before it is worth a dream.
  ///
  /// Not zero: an app opened on a day with nothing at all would keep inventing
  /// dreams about nothing, and the quiet dream is better reserved for a day
  /// that really was quiet but lived in.
  static const int minimumDayActivity = 1;

  /// Dreaming again for the same night is pointless, and a dream regenerated on
  /// every launch would change every morning, which breaks the illusion
  /// instantly.
  bool alreadyDreamtFor(String day) => diary.dreamFor(day) != null;

  /// The day whose events should be dreamt about right now, or null.
  ///
  /// Yesterday, always. Dreaming about this morning's events would be a
  /// summary, not a dream, and the person has not slept since them.
  String? dueDay() {
    final now = _clock();
    // Before noon, "yesterday" is what the person just slept through. After
    // noon, a dream about last night would arrive nine hours late and read as
    // a glitch, so it waits for the next morning.
    if (now.hour >= 12) return null;
    final yesterday = DateTime(now.year, now.month, now.day)
        .subtract(const Duration(days: 1));
    return dayKey(yesterday);
  }

  /// Whether a dream is due, and which day it would be about.
  String? shouldDream({bool requireActivity = true}) {
    final day = dueDay();
    if (day == null) return null;
    if (alreadyDreamtFor(day)) return null;
    if (requireActivity) {
      final log = diary.logFor(DateTime.tryParse(day) ?? _clock());
      if (log.total < minimumDayActivity) return null;
    }
    return day;
  }

  /// Builds tonight's dream and stores it. Returns it, or null when there is
  /// nothing to dream about.
  ///
  /// [english] comes from the caller's language setting, not from detection:
  /// the dream is written before the person has said a word.
  Future<Dream?> dreamNow({
    required String petName,
    required bool english,
    bool useModel = true,
    String? userName,
    int water = 0,
    int? steps,
    int? mood,
  }) async {
    final day = shouldDream(requireActivity: false);
    if (day == null) return null;
    final parsed = DateTime.tryParse(day);
    if (parsed == null) return null;

    final log = diary.logFor(parsed);
    final facts = DayFacts(
      petName: petName,
      userName: userName,
      log: log,
      water: water,
      steps: steps,
      mood: mood,
    );
    final dream = DreamEngine.dreamt(facts, log, english: english);
    if (dream == null) return null;

    // The template is the baseline and the fallback. A model that is installed
    // and free may improve the wording; it never decides whether a dream
    // happens, and a slow or refused generation leaves the template in place.
    String? written;
    final chat = _chat;
    if (useModel && chat != null && chat.hasActiveModel) {
      try {
        written = await chat.oneShot(
          instruction:
              DreamEngine.instructionFor(dream, facts, petName: petName),
          language: english ? ChatLanguage.english : ChatLanguage.arabic,
          maxOutputTokens: 70,
          maxChars: 200,
        );
      } catch (error) {
        // A dream is not worth an exception in the start path.
        debugPrint('Dream generation failed: $error');
      }
    }

    final told = (written != null && written.trim().isNotEmpty)
        ? written.trim()
        : dream.line;
    final stored = Dream(
      subject: dream.subject,
      day: dream.day,
      english: dream.english,
      detail: dream.detail,
      mood: dream.mood,
    );
    await diary.recordDream({
      ...stored.toJson(),
      // The line actually told is what gets shown tomorrow, even when the model
      // wrote it: re-deriving it from the template would silently swap the
      // person's dream for a different sentence on the next launch.
      'x_line': told,
    });
    return stored;
  }

  /// The dream line to show this morning, or null.
  ///
  /// Reads what was stored rather than re-deriving it, so the pet says the same
  /// thing all morning instead of a new dream each time the screen rebuilds.
  String? morningLine({required bool english}) {
    final raw = diary.dreams;
    if (raw.isEmpty) return null;
    final parsed = raw.map(Dream.fromJson).whereType<Dream>().toList();
    final dream = DreamEngine.forMorning(parsed, _clock());
    if (dream == null) return null;
    final stored = diary.dreamFor(dream.day);
    final line = stored?['x_line'];
    if (line is String && line.trim().isNotEmpty) return line.trim();
    // No stored line (an entry written by an older build): fall back to the
    // template in the requested language rather than showing the other one.
    return Dream(
      subject: dream.subject,
      day: dream.day,
      english: english,
      detail: dream.detail,
      mood: dream.mood,
    ).line;
  }

  /// The subject of the dream being shown, for a diagnostic line or an icon.
  DreamSubject? morningSubject() {
    final parsed = diary.dreams.map(Dream.fromJson).whereType<Dream>().toList();
    final dream = DreamEngine.forMorning(parsed, _clock());
    return dream?.subject;
  }

  /// How many nights have a dream stored, for the diagnostics screen.
  int get dreamCount => diary.dreams.length;
}
