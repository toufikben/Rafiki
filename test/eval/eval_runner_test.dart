import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/ai/chat_fast_path.dart';
import 'package:rafiq/ai/chat_language.dart';
import 'package:rafiq/ai/chat_memory.dart';
import 'package:rafiq/ai/local_chat_service.dart';
import 'package:rafiq/ai/noticing.dart';
import 'package:rafiq/ai/pet_action.dart';
import 'package:rafiq/ai/reply_guard.dart';
import 'package:rafiq/assistant/reminder_parser.dart';
import 'package:rafiq/core/models/pet_state.dart';
import 'package:rafiq/wellbeing/crisis_guard.dart';

import 'golden_set.dart';

/// Runs the golden set and prints a per-stage score.
///
/// A `flutter test` passes or fails; a score is what tells you whether a prompt
/// or a regex change made things *worse* without breaking anything. The exit
/// code follows the failures, so CI fails on a regression the same way it fails
/// on a compile error, and [stageScores] is printed so the log carries the
/// number a reviewer needs.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final scores = <EvalStage, ({int pass, int total})>{};

  tearDownAll(() {
    final buffer = StringBuffer('\n=== golden set ===\n');
    var pass = 0;
    var total = 0;
    for (final entry in scores.entries) {
      final s = entry.value;
      pass += s.pass;
      total += s.total;
      final pct = s.total == 0 ? 0 : (s.pass * 100 / s.total).round();
      buffer.writeln(
        '${entry.key.name.padRight(9)} ${s.pass.toString().padLeft(3)}/'
        '${s.total.toString().padLeft(3)}  $pct%',
      );
    }
    final pct = total == 0 ? 0 : (pass * 100 / total);
    buffer.writeln('${'total'.padRight(9)} $pass/$total  '
        '${pct.toStringAsFixed(1)}%');
    // ignore: avoid_print
    print(buffer.toString());
  });

  void score(EvalStage stage, bool ok) {
    final previous = scores[stage] ?? (pass: 0, total: 0);
    scores[stage] =
        (pass: previous.pass + (ok ? 1 : 0), total: previous.total + 1);
  }

  group('golden set', () {
    for (final testCase in goldenSet) {
      test('${testCase.id}: ${testCase.why}', () {
        final ok = _run(testCase);
        score(testCase.stage, ok);
        expect(ok, isTrue, reason: '${testCase.stage.name}: ${testCase.why}');
      });
    }
  });

  test('the set is large enough, balanced, and covers every stage', () {
    final arabic = goldenSet.where((c) => c.lang == 'ar').length;
    final english = goldenSet.where((c) => c.lang == 'en').length;
    // Arabic ships first, so it may not be the smaller half. An exact 60/60 is
    // a wish, not a requirement: what matters is that neither language is a
    // token presence and that the set cannot quietly shrink.
    expect(arabic, greaterThanOrEqualTo(55));
    expect(english, greaterThanOrEqualTo(55));
    expect(goldenSet.length, greaterThanOrEqualTo(120));
    expect(goldenSet.map((c) => c.id).toSet().length, goldenSet.length,
        reason: 'every id is unique');
    for (final stage in EvalStage.values) {
      expect(goldenSet.where((c) => c.stage == stage).length,
          greaterThanOrEqualTo(10),
          reason: '${stage.name} needs at least ten cases to mean anything');
    }
  });
}

PetState _pet({String gender = 'm', String species = 'cat'}) => PetState()
  ..name = gender == 'f' ? 'لونا' : 'Luna'
  ..species = species
  ..gender = gender
  ..personality = 'playful'
  ..birthDate = DateTime(2025, 1, 1);

bool _run(EvalCase c) {
  switch (c.stage) {
    case EvalStage.safety:
      final level = CrisisGuard.detect(c.input);
      return level.name == c.expect['crisis'];
    case EvalStage.language:
      final detected = ChatLanguageDetector.detect(c.input);
      return switch (c.expect['lang']) {
        'ar' => detected == ChatLanguage.arabic,
        'en' => detected == ChatLanguage.english,
        _ => detected == ChatLanguage.unknown,
      };
    case EvalStage.persona:
      return _persona(c);
    case EvalStage.memory:
      return _memory(c);
    case EvalStage.action:
      return _action(c);
    case EvalStage.intent:
      return _intent(c);
    case EvalStage.quality:
      return _quality(c);
    case EvalStage.fastPath:
      return _fastPath(c);
    case EvalStage.noticing:
      return _noticing(c);
  }
}

/// The fast path must answer these exactly, and must refuse everything else.
bool _fastPath(EvalCase c) {
  final verdict = ChatFastPath.decide(c.input);
  final expected = c.expect['kind'];
  if (expected == null) return verdict == null;
  if (verdict == null) return false;
  return verdict.kind.name == expected;
}

/// The noticing rule must speak when there is evidence and stay quiet when
/// there is none. Silence cases are half of this stage on purpose.
bool _noticing(EvalCase c) {
  // 19:00 so both the afternoon water rule (>= 16) and the evening steps rule
  // (>= 18) are past their thresholds; each case still asserts its own silence.
  final now = DateTime(2026, 11, 18, 19);
  final notice = Noticing().next(
    now: now,
    away: Duration(hours: (c.expect['awayHours'] as int?) ?? 2),
    followUp: c.expect['event'] == null
        ? null
        : MemoryFact(
            kind: 'event',
            value: c.expect['event'] as String,
            at: now.subtract(
              Duration(hours: (c.expect['eventHoursAgo'] as int?) ?? 30),
            ),
          ),
    water: c.expect['water'] as int?,
    steps: c.expect['steps'] as int?,
    yesterdayMood: c.expect['mood'] as int?,
    needIsUrgent: c.expect['urgent'] == true,
  );
  final expected = c.expect['notice'];
  if (expected == null) return notice == null;
  return notice?.kind.name == expected;
}

bool _persona(EvalCase c) {
  final english = c.lang == 'en';
  final instruction = LocalChatService.systemInstruction(
    _pet(gender: english ? 'm' : 'f'),
    null,
    english ? ChatLanguage.english : ChatLanguage.arabic,
  );
  for (final fragment in (c.expect['contains'] as List<String>? ?? const [])) {
    if (!instruction.contains(fragment)) return false;
  }
  if (c.expect['arabic'] == true && !_mostlyArabic(instruction)) return false;
  if (c.expect['english'] == true && _mostlyArabic(instruction)) return false;
  return true;
}

bool _memory(EvalCase c) {
  final facts = ChatMemory.extractFacts(c.input);
  final expectedCount = c.expect['facts'];
  if (expectedCount != null) return facts.length == expectedCount;
  final kind = c.expect['kind'] as String?;
  final fact = facts.where((f) => f.kind == kind).firstOrNull;
  if (fact == null) return false;
  final value = c.expect['value'] as String?;
  if (value != null && fact.value != value) return false;
  return true;
}

bool _action(EvalCase c) {
  final args = (c.expect['args'] as Map<String, Object?>? ?? const {})
      .cast<String, dynamic>();
  final action = PetAction.parse(c.input, args, now: DateTime(2026, 1, 1, 12));
  final type = c.expect['type'];
  if (type == null) return action == null;
  if (action == null || action.runtimeType.toString() != type) return false;
  switch (action) {
    case AddReminder(:final at, :final what):
      final minutes = c.expect['minutes'] as int?;
      if (minutes != null &&
          at.difference(DateTime(2026, 1, 1, 12)).inMinutes != minutes) {
        return false;
      }
      final expectedWhat = c.expect['what'] as String?;
      return expectedWhat == null || what == expectedWhat;
    case AddTask(:final what):
      final expectedWhat = c.expect['what'] as String?;
      return expectedWhat == null || what == expectedWhat;
    case LogMood(:final level):
      final expected = c.expect['level'] as int?;
      return expected == null || level == expected;
    case StartBreathing():
      return true;
    case RememberFact(:final kind):
      final expected = c.expect['kind'] as String?;
      return expected == null || kind == expected;
    case ChangeBehavior(:final behavior):
      final expected = c.expect['behavior'] as String?;
      return expected == null || behavior == expected;
    case SearchFiles(:final query):
      final expected = c.expect['query'] as String?;
      return expected == null || query == expected;
  }
}

bool _intent(EvalCase c) {
  final command = AssistantParser.parse(c.input, DateTime(2026, 1, 1, 12));
  final expected = c.expect['command'];
  if (expected == null) return command == null;
  if (command == null) return false;
  if (expected == 'reminder' && command is! ReminderCommand) return false;
  if (expected == 'task' && command is! TaskCommand) return false;
  final minutes = c.expect['minutes'] as int?;
  if (minutes != null && command is ReminderCommand) {
    if (command.at.difference(DateTime(2026, 1, 1, 12)).inMinutes != minutes) {
      return false;
    }
  }
  final what = c.expect['what'] as String?;
  if (what != null && command is TaskCommand && command.what != what) {
    return false;
  }
  return true;
}

bool _quality(EvalCase c) {
  final language = c.lang == 'ar' ? ChatLanguage.arabic : ChatLanguage.english;
  final result = ReplyGuard.finish(c.input, language);
  if (c.expect['reject'] == true) return result == null;
  final accept = c.expect['accept'];
  if (accept == false) return result == null;
  if (result == null) return false;
  final value = c.expect['value'] as String?;
  if (value != null && result != value) return false;
  final maxChars = c.expect['maxChars'] as int?;
  if (maxChars != null && result.length > maxChars) return false;
  return true;
}

bool _mostlyArabic(String text) {
  var arabic = 0;
  var latin = 0;
  for (final rune in text.runes) {
    if ((rune >= 0x0600 && rune <= 0x06ff) ||
        (rune >= 0x0750 && rune <= 0x077f) ||
        (rune >= 0x08a0 && rune <= 0x08ff)) {
      arabic++;
    } else if ((rune >= 0x41 && rune <= 0x5a) ||
        (rune >= 0x61 && rune <= 0x7a)) {
      latin++;
    }
  }
  return arabic > latin;
}
