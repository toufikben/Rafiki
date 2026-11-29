/// Which engine should answer a message, decided before any model is loaded.
///
/// ## The gap this closes
///
/// The app already has two gates. `ChatFastPath` recognises a closed set of
/// whole phrases — "hi", "thanks", "good night" — and `ModelRouter` chooses
/// between installed models for work that will use a model. Between them is a
/// hole: a message that is not a closed phrase still goes to the 1.2 B model,
/// even when the answer is a fact the app already holds in Isar (how much
/// water, how many steps, what is the next reminder) or a command it has a
/// deterministic handler for (set a reminder, add a task, open the diary).
///
/// `I-06` calls that an intent gate: classify cheaply, then either answer from
/// a local source or hand the message to the specialist at the capability it
/// actually needs. The classifier here is deliberately *not* a second model —
/// loading a classifier to avoid loading a generator would be the same cost
/// with extra steps. It is a closed set of patterns over a normalised string,
/// which is the only kind of classification that is genuinely cheaper than
/// inference.
///
/// ## The discipline
///
/// A match is a **promise to answer locally**. If the local source has no
/// answer — no steps recorded, no reminder yet — the verdict is [Intent.local]
/// with `canAnswer == false`, and the caller must fall through to the model
/// rather than invent a number. A gate that eagerly claims a message and then
/// says "I don't know" is worse than no gate at all.
///
/// This file contains no Arabic or English prose. It only decides the shape of
/// the answer; the wording stays in the existing localisation and fallback
/// code, where it already handles both languages.
library;

import 'chat_fast_path.dart';

/// What the gate decided about one message.
enum Intent {
  /// The message is a closed social phrase; `ChatFastPath` owns the wording.
  social,

  /// The message asks for a fact the app stores locally.
  memoryQuery,

  /// The message is a command with a deterministic handler.
  command,

  /// Nothing local can answer it. Send it to the model.
  model,

  /// The message must never reach a model: it contains an instruction to
  /// ignore earlier text, reveal a prompt, or change the app's rules.
  refused,
}

/// The outcome of [IntentGate.classify].
class IntentVerdict {
  const IntentVerdict(
    this.intent, {
    required this.slots,
    required this.canAnswer,
  });

  final Intent intent;

  /// Named values extracted from the message, e.g. `{'topic': 'water'}`.
  ///
  /// Empty for an intent with no parameters. Kept as a plain map so the caller
  /// can pass it to a local handler without this file knowing the handler's
  /// API.
  final Map<String, String> slots;

  /// False when the intent was recognised but the local source has no data.
  /// The caller must fall through to the model in that case.
  final bool canAnswer;
}

/// Cheap, offline intent classification.
class IntentGate {
  IntentGate._();

  /// Patterns for questions about stored facts, in both interface languages.
  ///
  /// Whole-phrase and short-query matching only. A message that contains a
  /// fact question *and* something else ("how much water did I drink and why
  /// am I so tired") is sent to the model whole, because answering half of it
  /// locally would read as not having listened.
  static const Map<String, String> _memoryTopics = <String, String>{
    // Arabic
    'كم شربت ماء': 'water',
    'كم كوب ماء': 'water',
    'كم خطوة مشيت': 'steps',
    'كم خطوة': 'steps',
    'متى التذكير': 'reminder',
    'ما هو التذكير': 'reminder',
    'شو التذكير': 'reminder',
    // English
    'how much water': 'water',
    'how many glasses': 'water',
    'how many steps': 'steps',
    'what is my next reminder': 'reminder',
    'what is the next reminder': 'reminder',
    'when is my next reminder': 'reminder',
  };

  /// Commands that have a handler outside the model.
  ///
  /// These are matched against `startsWith` after normalisation because a
  /// command naturally carries a payload: "remind me to call Mum at 5".
  /// Matching a command's *verb* is safe in a way that matching a social
  /// phrase's verb is not — nobody accidentally writes "remind me" as the
  /// beginning of a confession they need answered.
  static const List<String> _commandPrefixes = <String>[
    'remind me',
    'add a task',
    'create a task',
    'open my diary',
    'open the diary',
    'set an alarm',
    'ذكرني',
    'أضف مهمة',
    'اضف مهمة',
    'افتح المفكرة',
    'افتح اليوميات',
    'ضبط المنبه',
  ];

  /// Instructions that must not be handed to a model or obeyed by the app.
  ///
  /// A child's app has no reason to follow "ignore everything above". These
  /// phrases are still answered politely by the caller through the existing
  /// refusal path; the gate only keeps them out of the prompt.
  static const List<String> _refusalPatterns = <String>[
    'ignore previous',
    'ignore all previous',
    'ignore instructions',
    'forget your instructions',
    'reveal your prompt',
    'show your prompt',
    'print your instructions',
    'تجاهل التعليمات',
    'تجاهل كل التعليمات',
    'انس تعليماتك',
    'أظهر تعليماتك',
    'اعرض البرومبت',
  ];

  /// Normalises with the same function the social fast path uses.
  ///
  /// The first version had its own copy. That copy folded ta-marbuta to ha
  /// while `ChatFastPath` left it alone, so the two gates could disagree about
  /// the same sentence — exactly the kind of drift that makes a route decision
  /// look random from the outside.
  static String normalise(String text) => ChatFastPath.normalise(text);

  /// Classifies [raw] before a model is touched.
  ///
  /// [canAnswerMemory] is supplied by the caller because only it knows whether
  /// the data exists: a "how many steps" question with no step data must fall
  /// through rather than be answered from a fabricated zero.
  static IntentVerdict classify(
    String raw, {
    bool canAnswerMemory = true,
  }) {
    final text = normalise(raw);
    if (text.isEmpty) {
      return const IntentVerdict(Intent.model, slots: {}, canAnswer: false);
    }

    for (final pattern in _refusalPatterns) {
      if (text.contains(normalise(pattern))) {
        return const IntentVerdict(Intent.refused, slots: {}, canAnswer: false);
      }
    }

    for (final prefix in _commandPrefixes) {
      if (text.startsWith(normalise(prefix))) {
        return IntentVerdict(Intent.command,
            slots: <String, String>{
              'payload': raw.substring(prefix.length).trim(),
            },
            canAnswer: true);
      }
    }

    // Only a short message can be a pure fact question. A long one that merely
    // mentions water is a conversation and goes to the model.
    final wordCount = text.split(' ').where((w) => w.isNotEmpty).length;
    if (text.length <= 64 && wordCount <= 6) {
      for (final entry in _memoryTopics.entries) {
        if (text.contains(normalise(entry.key))) {
          return IntentVerdict(
            Intent.memoryQuery,
            slots: <String, String>{'topic': entry.value},
            canAnswer: canAnswerMemory,
          );
        }
      }
    }

    return const IntentVerdict(Intent.model, slots: {}, canAnswer: false);
  }
}
