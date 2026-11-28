import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../ai/chat_language.dart';
import '../../ai/model_router.dart';
import '../../ai/model_swap.dart';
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

/// A bedtime story: the pet lies down beside you and a soft voice reads a
/// short, calm story; by the end the pet is asleep.
class StoryScreen extends ConsumerStatefulWidget {
  const StoryScreen({super.key});

  @override
  ConsumerState<StoryScreen> createState() => _StoryScreenState();
}

class _StoryScreenState extends ConsumerState<StoryScreen> {
  late final DogBrain _brain = DogBrain(
    seed: 13,
    kind: PetKind.of(ref.read(petProvider)?.species ?? 'dog'),
  )
    ..quiet = true
    ..feel(PetEmotion.calm)
    ..settle(DogPosture.lie, seconds: 1e6);
  final ValueNotifier<Rect> _hit = ValueNotifier<Rect>(Rect.zero);
  final VoiceService _voice = VoiceService.instance;
  String? _story;
  bool _asleep = false;

  @override
  void initState() {
    super.initState();
    _voice.speaking.addListener(_onSpeaking);
    WidgetsBinding.instance.addPostFrameCallback((_) => _tell());
  }

  @override
  void dispose() {
    _voice.speaking.removeListener(_onSpeaking);
    unawaited(_voice.stopSpeaking());
    _hit.dispose();
    super.dispose();
  }

  void _onSpeaking() {
    // The story is over: the pet drifts off.
    if (!_voice.speaking.value && _story != null && mounted && !_asleep) {
      setState(() => _asleep = true);
    }
  }

  Future<void> _tell() async {
    final pet = ref.read(petProvider);
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    final ai = ref.read(petProvider.notifier).ai;
    final name = pet?.name ?? '';
    String? story;
    if (ai.localModelAvailable) {
      // Same rule as the diary: decide and swap in one call, because the id
      // spaces differ (catalog id, registry file name, active stem) and
      // comparing them directly answered "nothing better" on every phone.
      final swap = await ModelSwapService().prepareFor(TaskKind.longForm);
      if (swap.mayUseActiveModel) {
        story = await ai.localChat.oneShot(
          instruction: arabic
              ? 'اكتب قصة قصيرة جداً وهادئة قبل النوم (5 إلى 7 جمل) عن جرو لطيف اسمه $name، '
                  'فيها مغامرة صغيرة ونهاية دافئة ينام فيها الجميع. بالعربية الفصحى البسيطة.'
              : 'Write a very short, calm bedtime story (5 to 7 sentences) about a cute '
                  'puppy called $name, with a small adventure and a warm ending where '
                  'everyone falls asleep.',
          language: arabic ? ChatLanguage.arabic : ChatLanguage.english,
          maxOutputTokens: 320,
          maxChars: 900,
          // A bedtime story is long-form prose; a model too small for it produces
          // something worse than the hand-written bank below. `preferredModel`
          // rather than `didSwap ? to : null`: the old condition was false when
          // the right model was *already* active, so it passed null and the story
          // ran on whatever was loaded — including a 230M.
          preferModel: swap.preferredModel,
        );
      }
    }
    final bank = arabic ? storiesArabic : storiesEnglish;
    story ??= bank[Random().nextInt(bank.length)].replaceAll('{name}', name);
    if (!mounted) return;
    setState(() => _story = story);
    await _voice.speak(story, arabic: arabic, pitch: 1.15, rate: 0.38);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final pet = ref.watch(petProvider);
    return Scaffold(
      backgroundColor: const Color(0xFF101626),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: Text(l10n.storyTitle(pet?.name ?? '')),
      ),
      body: Column(
        children: [
          SizedBox(
            height: 200,
            child: DogStage(
              brain: _brain,
              look: pet?.look ?? DogLook.classic,
              world: () => const Offset(0.5, 0),
              velocity: () => Offset.zero,
              behavior: () =>
                  _asleep ? BehaviorType.sleeping : BehaviorType.idle,
              hitRegion: _hit,
              scale: 0.55,
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
              child: _story == null
                  ? const Center(child: CircularProgressIndicator())
                  : Text(
                      _story!,
                      style: const TextStyle(
                          fontSize: 18, height: 1.7, color: Color(0xFFD9DEEE)),
                    ),
            ),
          ),
          if (_asleep)
            Padding(
              padding: const EdgeInsets.all(20),
              child: Text(l10n.storyGoodNight,
                  style: const TextStyle(color: Colors.white60)),
            ),
        ],
      ),
    );
  }
}

/// Original short bedtime stories; `{name}` is the pet.
const List<String> storiesEnglish = [
  'Once upon a time, {name} found a tiny star that had fallen into the garden. It was cold and a little scared. {name} curled around it to keep it warm, and told it about the moon, the clouds and the soft grass. When the star felt brave again, it floated back up to the sky, and every night since then it shines a little brighter over {name}\'s window. Good night, little star. Good night, {name}.',
  'One rainy evening, {name} heard a soft "drip, drip" on the roof. "Who is knocking?" asked {name}. It was the rain, singing its slow song. {name} listened, ears up, then ears down, then eyes half closed. The rain sang about rivers, flowers and sleepy fish. By the last drop, {name} was snoring very quietly, dreaming of puddles to jump in tomorrow.',
  '{name} wanted to count all the sheep in the sky. One cloud-sheep, two cloud-sheep, three… but the sheep kept changing shape! One became a bone, one became a ball, and one became a big fluffy bed. {name} climbed onto the fluffy bed in a dream, turned around three times, and fell asleep among the clouds.',
  'In the corner of the house lived a little night-light who was afraid of the dark. {name} sat next to it every night. "When you shine, I am not afraid," said {name}. "When you are here, I am not afraid," said the night-light. And so they kept each other company, glowing and breathing slowly, until morning came to say hello.',
  'The moon was tired after a long night of shining. "Can someone sing me a lullaby?" it asked. {name} lifted a soft paw and hummed the gentlest song a puppy can hum. The owl joined in, the wind whispered the chorus, and the moon smiled and closed its eyes behind a cloud. Then everyone, even {name}, drifted off to sleep.',
  '{name} had a secret blanket that could fly. Tonight it flew over sleeping houses, quiet fields and a lake shining like a mirror. They waved to a sleepy turtle and a yawning cat. Then the blanket flew home, tucked itself around {name}, and whispered: "Same time tomorrow?" "Mmm," said {name}, already asleep.',
];

const List<String> storiesArabic = [
  'كان يا ما كان، وجد {name} نجمة صغيرة سقطت في الحديقة. كانت باردة وخائفة قليلاً. فالتفّ {name} حولها ليدفئها، وحكى لها عن القمر والغيوم والعشب الناعم. وعندما شعرت النجمة بالشجاعة، طارت عائدة إلى السماء، ومنذ ذلك اليوم تلمع كل ليلة أكثر فوق نافذة {name}. تصبحين على خير أيتها النجمة، تصبح على خير يا {name}.',
  'في مساء ممطر، سمع {name} صوتاً ناعماً فوق السقف: "طق، طق". سأل {name}: "من يطرق؟" كان المطر يغني أغنيته البطيئة. أصغى {name} بأذنين مرفوعتين، ثم منخفضتين، ثم بعينين نصف مغمضتين. غنى المطر عن الأنهار والأزهار والأسماك النعسانة، ومع آخر قطرة كان {name} يغط في نوم هادئ ويحلم ببرك يقفز فيها غداً.',
  'أراد {name} أن يعدّ كل الخراف في السماء. خروف غيمة، خروفان، ثلاثة… لكن الخراف كانت تغيّر أشكالها! صار واحد عظمة، وصار آخر كرة، وصار الثالث سريراً كبيراً ناعماً. صعد {name} إلى السرير الناعم في الحلم، ودار حول نفسه ثلاث مرات، ثم نام بين الغيوم.',
  'في ركن البيت كان يعيش مصباح ليلي صغير يخاف من الظلام. فصار {name} يجلس بجانبه كل ليلة. قال {name}: "عندما تضيء لا أخاف". وقال المصباح: "وعندما تكون هنا لا أخاف". وهكذا بقيا يؤنسان بعضهما، يتوهجان ويتنفسان ببطء، حتى جاء الصباح ليقول لهما: صباح الخير.',
  'تعب القمر بعد ليلة طويلة من الإضاءة، فسأل: "هل يغني لي أحد أغنية نوم؟" رفع {name} مخلبه الناعم ودندن أرقّ لحن يستطيع جرو أن يدندنه. انضمت البومة، وهمست الريح باللازمة، فابتسم القمر وأغمض عينيه خلف غيمة. ثم نام الجميع، حتى {name}.',
  'كان لدى {name} بطانية سرية تطير. وفي هذه الليلة طارت فوق البيوت النائمة والحقول الهادئة وبحيرة تلمع كالمرآة. لوّحا لسلحفاة نعسانة وقطة تتثاءب. ثم عادت البطانية إلى البيت، والتفّت حول {name} وهمست: "نلتقي غداً في الموعد نفسه؟" فقال {name}: "ممم…" وقد غلبه النوم.',
];
