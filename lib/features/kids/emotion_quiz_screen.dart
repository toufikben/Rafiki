import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/behavior_type.dart';
import '../../data/database.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/pet_provider.dart';
import '../../render/dog/dog_brain.dart';
import '../../render/dog/dog_look.dart';
import '../../render/dog/dog_rig.dart';
import '../../render/dog/dog_stage.dart';
import '../../render/dog/pet_look.dart';
import '../../services/haptics.dart';
import 'emotion_quiz.dart';
import 'emotion_words.dart';

/// `AT-12`: once a day, the animal shows a face and asks what it is saying.
///
/// ## What this screen refuses to do
///
/// - **No score, no streak, no star.** The mechanism is discrimination, and a
///   score turns practice into a test. `AUTISM.md` §"What I would refuse to
///   build" is explicit about anything that measures the child.
/// - **No correction.** Whichever button is pressed, the animal then names its
///   own face — the same `AT-11` behaviour it already does everywhere else.
///   The child's answer is never evaluated, never stored, never mentioned. A
///   child told "no, it is sad" learns to stop answering, which is the opposite
///   of the skill being practised.
/// - **No second question.** The day key is written the moment the question is
///   shown, so reopening the app does not produce another one.
///
/// ## Why the animal is the real one
///
/// A drawn face beside a question would be a diagram. The pet the child already
/// knows, wearing the expression, is the thing they will meet again in the room
/// — and the transfer from "a face in a quiz" to "my animal looks like that" is
/// the whole point. `DogStage` is used for that reason, exactly as
/// `breathing_screen.dart` uses it.
class EmotionQuizScreen extends ConsumerStatefulWidget {
  const EmotionQuizScreen({super.key});

  @override
  ConsumerState<EmotionQuizScreen> createState() => _EmotionQuizScreenState();
}

class _EmotionQuizScreenState extends ConsumerState<EmotionQuizScreen> {
  late final DogBrain _brain = DogBrain(
    seed: 12,
    kind: PetKind.of(ref.read(petProvider)?.species ?? 'dog'),
  )
    ..quiet = true
    ..settle(DogPosture.sit, seconds: 1e6);

  final ValueNotifier<Rect> _hit = ValueNotifier<Rect>(Rect.zero);

  EmotionQuestion? _question;

  /// False until the saved day has been read.
  ///
  /// Without this the first frame renders with `_question == null`, which shows
  /// "that is today's question" to a child who is about to be asked one. A
  /// sentence that is briefly wrong is still a sentence the child reads.
  bool _loaded = false;

  /// True once the child has answered. Nothing about *what* they answered is
  /// kept — only that the question has been met, so the buttons can retire and
  /// the animal can speak.
  bool _answered = false;

  @override
  void initState() {
    super.initState();
    _loadQuestion();
  }

  /// Reads the saved day before deciding whether a question is due.
  ///
  /// The first version passed `alreadyAsked: ''` and never wrote the day back,
  /// which made a "once a day" question into a question the child could summon
  /// as often as they liked — the exact failure the design was written to
  /// avoid. The day is now written the moment the question is shown, so a
  /// reopen in the same evening produces nothing rather than a second question
  /// about a different face.
  Future<void> _loadQuestion() async {
    var asked = '';
    try {
      final settings = await Database.getSettings();
      asked = settings.emotionQuizDay;
    } catch (_) {
      // A read failure must not turn into a question shown twice. Falling
      // through with `asked = ''` would do exactly that, so the screen shows
      // the "done" state instead of a question it cannot guarantee is due.
      if (mounted) {
        setState(() {
          _question = null;
          _loaded = true;
        });
      }
      return;
    }
    if (!mounted) return;
    final today = dayKeyFor(DateTime.now());
    final question = questionForDay(dayKey: today, alreadyAsked: asked);
    setState(() {
      _question = question;
      _loaded = true;
    });
    if (question == null) return;
    _brain.feel(question.face);
    // Written now, not when answered: the question has been *seen*, and a
    // child who closes the app without answering must not be asked again.
    try {
      final settings = await Database.getSettings();
      settings.emotionQuizDay = today;
      await Database.saveSettings(settings);
    } catch (_) {
      // The question is already on screen; a failed write only means it may
      // appear once more tomorrow. Not worth interrupting the child for.
    }
  }

  @override
  void dispose() {
    _hit.dispose();
    super.dispose();
  }

  /// The child picked a word.
  ///
  /// Deliberately ignores *which* one. The animal naming its own face is not a
  /// correction — it is the animal speaking for itself, which is what makes
  /// this safe to get wrong.
  void _choose() {
    if (_answered) return;
    Sense.selectionClick();
    setState(() => _answered = true);
    final question = _question;
    if (question == null) return;
    final l10n = AppLocalizations.of(context)!;
    // Said after a beat, so the child's own press lands first and the animal's
    // line reads as a reply rather than as an interruption.
    Timer(const Duration(milliseconds: 600), () {
      if (!mounted) return;
      final arabic = Localizations.localeOf(context).languageCode == 'ar';
      final pet = ref.read(petProvider);
      final line = EmotionWords.forEmotion(
        question.face,
        arabic: arabic,
        female: pet?.gender == 'f',
      );
      if (line != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(line, style: const TextStyle(fontSize: 20)),
            duration: const Duration(seconds: 4),
          ),
        );
      } else {
        // A face with no word is not named. Saying nothing is the correct
        // answer: a wrong label teaches the wrong pairing.
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.emotionQuizDone)),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    final pet = ref.read(petProvider);
    final female = pet?.gender == 'f';
    final question = _question;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.emotionQuizTitle)),
      body: SafeArea(
        child: !_loaded
            ? const Center(child: CircularProgressIndicator())
            : question == null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        l10n.emotionQuizDone,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                  )
                : Column(
                    children: [
                      Expanded(
                        flex: 5,
                        child: DogStage(
                          brain: _brain,
                          look: pet?.look ?? DogLook.classic,
                          world: () => const Offset(0.5, 0),
                          velocity: () => Offset.zero,
                          behavior: () => BehaviorType.idle,
                          hitRegion: _hit,
                          scale: 0.9,
                          onTapPet: () {},
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: Text(
                          l10n.emotionQuizAsk,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Expanded(
                        flex: 3,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: _answered
                              ? const SizedBox.shrink()
                              : Column(
                                  mainAxisAlignment: MainAxisAlignment.start,
                                  children: [
                                    for (final choice in question.choices)
                                      Padding(
                                        padding:
                                            const EdgeInsets.only(bottom: 10),
                                        child: SizedBox(
                                          width: double.infinity,
                                          height: 52,
                                          child: OutlinedButton(
                                            onPressed: _choose,
                                            child: Text(
                                              EmotionWords.forEmotion(
                                                    choice,
                                                    arabic: arabic,
                                                    female: female,
                                                  ) ??
                                                  '',
                                              style:
                                                  const TextStyle(fontSize: 18),
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                        ),
                      ),
                    ],
                  ),
      ),
    );
  }
}
