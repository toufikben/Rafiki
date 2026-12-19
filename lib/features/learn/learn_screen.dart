import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/behavior_type.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/pet_provider.dart';
import '../../render/dog/dog_brain.dart';
import '../../render/dog/dog_rig.dart';
import '../../render/dog/dog_look.dart';
import '../../render/dog/dog_stage.dart';
import '../../render/dog/pet_look.dart';
import '../../render/pet_2d/pet_emotion.dart';
import '../../services/voice_service.dart';
import 'learn_game.dart';
import 'word_bank.dart';
import '../../services/haptics.dart';

final learnGameProvider = Provider<LearnGame>((ref) {
  final game = LearnGame();
  game.load();
  ref.onDispose(game.dispose);
  return game;
});

/// "Learn with your pet": a picture, three words, and a dog that cheers.
/// Children reading the app in Arabic learn English words and the other way
/// round; the word is read aloud each time.
class LearnScreen extends ConsumerStatefulWidget {
  const LearnScreen({super.key});

  @override
  ConsumerState<LearnScreen> createState() => _LearnScreenState();
}

class _LearnScreenState extends ConsumerState<LearnScreen> {
  late final DogBrain _brain = DogBrain(
    seed: 17,
    kind: PetKind.of(ref.read(petProvider)?.species ?? 'dog'),
  );
  final ValueNotifier<Rect> _hit = ValueNotifier<Rect>(Rect.zero);
  late final LearnGame _game = ref.read(learnGameProvider);
  String _category = learnCategories.first;
  LearnQuestion? _q;
  LearnWord? _chosen;
  bool? _learnEnglish;

  @override
  void initState() {
    super.initState();
    _game.addListener(_changed);
    // The provider may already be loading (settings cleared it, or another
    // screen read it first). Await the same future and only deal a question
    // when this screen has none, so two completions cannot replace the card
    // the child is looking at.
    unawaited(_game.load().then((_) {
      if (!mounted || _q != null) return;
      _next();
    }));
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _game.removeListener(_changed);
    unawaited(VoiceService.instance.stopSpeaking());
    _hit.dispose();
    super.dispose();
  }

  bool get _english =>
      _learnEnglish ?? Localizations.localeOf(context).languageCode == 'ar';

  String _word(LearnWord w) => _english ? w.en : w.ar;
  String _native(LearnWord w) => _english ? w.ar : w.en;

  void _say(LearnWord w) => unawaited(VoiceService.instance
      .speak(_word(w), arabic: !_english, pitch: 1.2, rate: 0.42));

  void _next() {
    if (!mounted) return;
    setState(() {
      _q = _game.next(_category);
      _chosen = null;
    });
    _say(_q!.word);
  }

  Future<void> _pick(LearnWord w) async {
    final q = _q;
    if (q == null || _chosen != null) return;
    setState(() => _chosen = w);
    final right = await _game.answer(q, w);
    if (!mounted) return;
    if (right) {
      Sense.lightImpact();
      _brain.perform(DogAction.jump);
      _brain.particles.sparkles(_brain.skeleton.headCenter, count: 10);
      if (_game.stars % 10 == 0) {
        ref.read(petProvider.notifier).shareHabit('play', xp: 5, change: (p) {
          p.happiness = math.min(1.0, p.happiness + 0.05);
        });
      }
      _say(q.word);
      Timer(const Duration(milliseconds: 1400), _next);
    } else {
      Sense.mediumImpact();
      _brain.perform(DogAction.headTilt);
      _brain.flash(PetEmotion.surprise, seconds: 1.2);
      _say(q.word);
      Timer(const Duration(milliseconds: 2200), _next);
    }
  }

  String _categoryName(AppLocalizations l10n, String c) => switch (c) {
        'animals' => l10n.learnAnimals,
        'fruits' => l10n.learnFruits,
        'colors' => l10n.learnColors,
        'home' => l10n.learnHome,
        _ => l10n.learnNumbers,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final pet = ref.watch(petProvider);
    final q = _q;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.learnTitle(pet?.name ?? '')),
        actions: [
          Center(
            child: Padding(
              padding: const EdgeInsetsDirectional.only(end: 16),
              child: Text('⭐ ${_game.stars}',
                  style: const TextStyle(fontSize: 18)),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            children: [
              SizedBox(
                height: 48,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  children: [
                    for (final c in learnCategories)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: ChoiceChip(
                          label: Text(
                            '${_categoryName(l10n, c)} '
                            '${_game.knownIn(c)}/${learnWords.where((w) => w.category == c).length}',
                          ),
                          selected: _category == c,
                          onSelected: (_) {
                            _category = c;
                            _next();
                          },
                        ),
                      ),
                  ],
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(l10n.learnLanguage),
                  const SizedBox(width: 8),
                  // The segmented button labels are "English" and the Arabic
                  // word for it, so at a large font the row is wider than a
                  // 360dp phone (measured: 38dp overflow in English, 23dp in
                  // Arabic). Flexible shrinks the button to what is left.
                  Flexible(
                    child: SegmentedButton<bool>(
                      segments: [
                        ButtonSegment(
                            value: true, label: Text(l10n.languageEnglish)),
                        ButtonSegment(
                            value: false, label: Text(l10n.languageArabic)),
                      ],
                      selected: {_english},
                      onSelectionChanged: (s) {
                        setState(() => _learnEnglish = s.first);
                        _next();
                      },
                    ),
                  ),
                ],
              ),
              SizedBox(
                height: 130,
                child: DogStage(
                  brain: _brain,
                  look: pet?.look ?? DogLook.classic,
                  world: () => const Offset(0.5, 0),
                  velocity: () => Offset.zero,
                  behavior: () => BehaviorType.idle,
                  hitRegion: _hit,
                  scale: 0.45,
                  onTapPet: () => _brain.react('pet'),
                ),
              ),
              if (q != null) ...[
                GestureDetector(
                  onTap: () => _say(q.word),
                  child:
                      Text(q.word.emoji, style: const TextStyle(fontSize: 96)),
                ),
                TextButton.icon(
                  icon: const Icon(Icons.volume_up_rounded),
                  label: Text(l10n.learnListen),
                  onPressed: () => _say(q.word),
                ),
                const SizedBox(height: 8),
                for (final o in q.options)
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 32, vertical: 6),
                    child: SizedBox(
                      width: double.infinity,
                      height: 56,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: _chosen == null
                              ? const Color(0xFF34365C)
                              : o == q.word
                                  ? const Color(0xFF2FBF71)
                                  : o == _chosen
                                      ? const Color(0xFFE5484D)
                                      : const Color(0xFF34365C),
                          foregroundColor: Colors.white,
                        ),
                        onPressed: () => _pick(o),
                        child: Text(
                          _chosen != null && o == q.word
                              ? '${_word(o)}  ·  ${_native(o)}'
                              : _word(o),
                          style: const TextStyle(fontSize: 22),
                        ),
                      ),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
