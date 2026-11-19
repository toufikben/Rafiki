import '../l10n/app_localizations.dart';
import 'chat_memory.dart';

/// What the pet noticed about *the person*, as opposed to what it feels.
enum NoticeKind {
  /// An event they mentioned a day or more ago.
  eventFollowUp,

  /// They have not opened the app in days.
  welcomeBack,

  /// Yesterday's logged mood was low.
  lowMood,

  /// They have drunk very little today.
  water,

  /// They have walked a long way today.
  steps,
}

/// One thing worth saying first, with the fact it refers to.
class Notice {
  const Notice(this.kind, {this.subject, this.count});

  final NoticeKind kind;

  /// The event text, when [kind] is [NoticeKind.eventFollowUp].
  final String? subject;

  /// Days away, glasses of water or steps, depending on [kind].
  final int? count;

  @override
  String toString() => 'Notice(${kind.name}, $subject, $count)';
}

/// Decides whether the pet has something specific to say before the user
/// speaks, and refuses far more often than it agrees.
///
/// ## Why this is not another reminder
///
/// The app already has `spontaneousRemark`, which speaks about the *pet*: it is
/// hungry, it is lonely, it wants to play. That is a body talking. Noticing is
/// the other direction: it is about the person's day, and it can only come from
/// something they actually said or logged.
///
/// The failure mode of a companion app is a pet that talks constantly and
/// notices nothing. So the rule is deliberately stingy:
///
/// - a need the pet feels outranks anything it noticed (handled by the caller,
///   which passes [needIsUrgent]);
/// - at most one notice per [cooldown], and never the same event or the same
///   day twice;
/// - every notice is anchored to stored evidence: a fact from `ChatMemory`, the
///   last-interaction date, yesterday's mood entry, today's water or steps;
/// - no evidence, no line. Silence is the default, not the fallback.
///
/// It calls no model and reads no clock of its own: [next] takes `now`, so the
/// same inputs always produce the same answer and a test can replay a day.
class Noticing {
  Noticing({
    this.cooldown = const Duration(hours: 5),
    this.awayBeforeWelcome = const Duration(days: 2),
  });

  /// How long the pet stays quiet after noticing something.
  final Duration cooldown;

  /// How long an absence has to be before it is worth mentioning.
  final Duration awayBeforeWelcome;

  DateTime? _lastAt;
  final Set<String> _told = <String>{};

  /// When the pet last noticed something, for the diagnostics screen.
  DateTime? get lastAt => _lastAt;

  /// The notice to speak now, or null to leave the moment to the normal
  /// remarks.
  ///
  /// [followUp] is normally `ChatMemory.followUpCandidate(now)`; [water] and
  /// [steps] are today's counters; [yesterdayMood] is 0..4 and null when the
  /// person did not log one. [needIsUrgent] is the caller saying "the pet is
  /// hungry, thirsty or exhausted": a body need is not postponed for a story.
  Notice? next({
    required DateTime now,
    required Duration away,
    MemoryFact? followUp,
    int? water,
    int? steps,
    int? yesterdayMood,
    bool needIsUrgent = false,
  }) {
    if (needIsUrgent) return null;
    final last = _lastAt;
    if (last != null && now.difference(last) < cooldown) return null;

    final yesterday = now.subtract(const Duration(days: 1));
    final candidates = <(Notice?, String)>[
      (_welcomeBack(now, away), 'back:${_day(now)}'),
      (_eventFollowUp(now, followUp), 'event:${followUp?.value}'),
      (_lowMood(now, yesterdayMood), 'mood:${_day(yesterday)}'),
      (_water(now, water), 'water:${_day(now)}'),
      (_steps(now, steps), 'steps:${_day(now)}'),
    ];
    for (final (notice, key) in candidates) {
      if (notice == null) continue;
      // A notice already told is not a reason to say nothing at all: if the
      // event has been asked about, an unfired water or steps notice later in
      // the day still deserves its turn.
      if (_told.contains(key)) continue;
      _told.add(key);
      _lastAt = now;
      return notice;
    }
    return null;
  }

  Notice? _welcomeBack(DateTime now, Duration away) {
    if (away < awayBeforeWelcome) return null;
    final days = away.inDays;
    if (days < awayBeforeWelcome.inDays) return null;
    return Notice(NoticeKind.welcomeBack, count: days);
  }

  Notice? _eventFollowUp(DateTime now, MemoryFact? fact) {
    if (fact == null || fact.kind != 'event') return null;
    final age = now.difference(fact.at);
    // The same window the chat follow-up uses: old enough to have happened,
    // recent enough to still be a question rather than a history lesson.
    if (age < const Duration(hours: 16)) return null;
    if (age > const Duration(days: 4)) return null;
    if (fact.value.trim().isEmpty) return null;
    return Notice(NoticeKind.eventFollowUp, subject: fact.value);
  }

  Notice? _lowMood(DateTime now, int? yesterdayMood) {
    if (yesterdayMood == null || yesterdayMood > 1) return null;
    return const Notice(NoticeKind.lowMood);
  }

  Notice? _water(DateTime now, int? water) {
    if (water == null || water >= 4) return null;
    // Before the afternoon it is not a habit yet, it is just morning.
    if (now.hour < 16) return null;
    return Notice(NoticeKind.water, count: water);
  }

  Notice? _steps(DateTime now, int? steps) {
    if (steps == null || steps < 6000) return null;
    // Praise in the evening, when the day's walking is mostly done.
    if (now.hour < 18) return null;
    return Notice(NoticeKind.steps, count: steps);
  }

  static String _day(DateTime d) => '${d.year}-${d.month}-${d.day}';
}

/// The notice in the language the app is being read in.
String noticeText(AppLocalizations l10n, Notice notice, String petName) {
  return switch (notice.kind) {
    NoticeKind.eventFollowUp =>
      l10n.noticeEventFollowUp(petName, notice.subject ?? ''),
    NoticeKind.welcomeBack =>
      l10n.noticeWelcomeBack(petName, notice.count ?? 0),
    NoticeKind.lowMood => l10n.noticeLowMood(petName),
    NoticeKind.water => l10n.noticeWater(petName, notice.count ?? 0),
    NoticeKind.steps => l10n.noticeSteps(petName, notice.count ?? 0),
  };
}
