// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'AnimAi';

  @override
  String get chooseCompanion => 'Choose your companion';

  @override
  String get giveName => 'Give them a name...';

  @override
  String get petName => 'Pet name';

  @override
  String get nameRequired => 'Please give them a name';

  @override
  String get start => 'Start';

  @override
  String get feed => 'Feed';

  @override
  String get play => 'Play';

  @override
  String get pet => 'Pet';

  @override
  String get clean => 'Clean';

  @override
  String get drink => 'Drink';

  @override
  String get settings => 'Settings';

  @override
  String get language => 'Language';

  @override
  String get languageSystem => 'Follow system';

  @override
  String get soundEffects => 'Sound Effects';

  @override
  String get soundEffectsDesc => 'Play pet sounds on interaction';

  @override
  String get floatingPet => 'Floating Pet';

  @override
  String get floatingPetDesc => 'Show your pet on top of other apps';

  @override
  String get floatingPetPermission =>
      'Permission required to show floating pet';

  @override
  String get deleteAllData => 'Delete All Data';

  @override
  String get deleteAllDataDesc =>
      'This removes the pet, the chat and everything saved beside it, including settings. It cannot be undone.';

  @override
  String get deleteWarning => 'This cannot be undone';

  @override
  String get privacyPolicy => 'Privacy Policy';

  @override
  String get privacyDescription => 'All data stays on your device';

  @override
  String get version => 'Version';

  @override
  String get diagnostics => 'Diagnostics';

  @override
  String get diagnosticsDesc => 'Copyable on-device report for bug reports';

  @override
  String get cancel => 'Cancel';

  @override
  String get delete => 'Delete';

  @override
  String get close => 'Close';

  @override
  String get retry => 'Retry';

  @override
  String get confirmDelete => 'Delete everything?';

  @override
  String get confirmDeleteBody =>
      'Your pet and all memories will be permanently deleted.';

  @override
  String missesYou(Object name) {
    return '$name misses you';
  }

  @override
  String get comeBackSoon => 'Come back soon, I will wait';

  @override
  String grewUp(Object name) {
    return '$name grew up!';
  }

  @override
  String get lookHowBig => 'Look how big they are now';

  @override
  String get chatLocally => 'Chat locally';

  @override
  String get manualTestControls => 'Manual test controls';

  @override
  String get localPetChat => 'Local pet chat';

  @override
  String get chatHint => 'Talk to your pet...';

  @override
  String get chatEmpty => 'Say hello to your pet to begin.';

  @override
  String get sendMessage => 'Send message';

  @override
  String get stopResponse => 'Stop response';

  @override
  String get hudUnknown => 'Unknown';

  @override
  String get localAiModel => 'Local AI model';

  @override
  String get fastGpuInference => 'Fast GPU inference';

  @override
  String get fastGpuInferenceDesc =>
      'Uses the GPU when supported; it can crash on some graphics drivers. Takes effect on the next chat message.';

  @override
  String get activeModel => 'Active model';

  @override
  String get none => 'None';

  @override
  String get unavailable => 'Unavailable';

  @override
  String get installedModels => 'Installed models';

  @override
  String get noModelInstalled => 'No local model installed.';

  @override
  String get modelStorageUsed => 'Model storage currently used';

  @override
  String get chooseLocalModel => 'Choose local .litertlm file';

  @override
  String get installLocalFile => 'Install local file';

  @override
  String get modelUrl => 'Model URL';

  @override
  String get linkModel => 'Link';

  @override
  String get download => 'Download';

  @override
  String get downloadAndInstall => 'Download and install';

  @override
  String get cancelInstallation => 'Cancel installation';

  @override
  String get confirmModelDownload => 'Confirm model download';

  @override
  String get estimatedDownloadSize => 'Estimated download size';

  @override
  String get unknownDownloadSize =>
      'Unknown (server did not provide Content-Length)';

  @override
  String get deleteModel => 'Delete model';

  @override
  String get sharedModelVault => 'Shared model vault (survives app reinstall)';

  @override
  String get saveSharedCopy => 'Save a shared copy (survives reinstall)';

  @override
  String get deleteVaultCopy => 'Delete vault copy';

  @override
  String get vaultEmpty => 'Vault is empty.';

  @override
  String get vaultExportNote =>
      'Exported copies stay in Download/RafiqModels. Android deletes nothing there on uninstall - remove copies explicitly if needed.';

  @override
  String get vaultReinstallHint =>
      'After reinstall, link one instead of downloading it again.';

  @override
  String get copyReport => 'Copy report';

  @override
  String get copyFullReport => 'Copy full report';

  @override
  String get clear => 'Clear';

  @override
  String get diagnosticsCleared => 'Diagnostics cleared.';

  @override
  String get diagnosticsCopied => 'Report copied - paste it to the developer.';

  @override
  String get diagnosticsBuild => 'Build';

  @override
  String get diagnosticsModel => 'Model';

  @override
  String get lastFrameworkError => 'Last framework error';

  @override
  String get lastAsyncError => 'Last uncaught async error';

  @override
  String get diagnosticsIntro =>
      'Copy this report after reproducing a bug and paste it to the developer.';

  @override
  String diagnosticsEvents(Object count) {
    return 'Events ($count)';
  }

  @override
  String get localAiModelDesc =>
      'Install a selected .litertlm model; nothing downloads automatically';

  @override
  String get modelDialogIntro =>
      'Models stay on this device. Choose an explicit local file or URL to install.';

  @override
  String storageLine(Object value) {
    return 'Storage: $value';
  }

  @override
  String storageSummary(Object count, Object size) {
    return '$size MB in $count file(s)';
  }

  @override
  String activeModelLine(Object model) {
    return 'Active model: $model';
  }

  @override
  String recommendedDefault(Object label, Object size) {
    return 'Recommended default (best quality): $label (~$size MB). No model is bundled or downloaded automatically; verify the license of any file you install.';
  }

  @override
  String get oneTapDownloadsNote =>
      'One-tap verified downloads (same confirmation and Wi-Fi warning apply):';

  @override
  String get modelDiskWarning =>
      'Large models may use significant storage and mobile data. Wi-Fi is recommended.';

  @override
  String get confirmDownloadBody =>
      'This action downloads model data to this device. Wi-Fi is recommended; mobile data and additional storage may be used.';

  @override
  String get defaultModelFile => 'LiteRT-LM model';

  @override
  String progressPercent(Object percent) {
    return 'Progress: $percent%';
  }

  @override
  String get onboardingPrivacyNote =>
      'Privacy: all data stays on this device. Read the privacy policy and terms.';

  @override
  String get speciesCat => 'Cat';

  @override
  String get speciesDog => 'Dog';

  @override
  String get speciesBunny => 'Rabbit';

  @override
  String chooseSpecies(Object name) {
    return 'Choose $name';
  }

  @override
  String get chatOfflineNote =>
      'On-device only. Works offline; replies improve when a local model is installed from Settings.';

  @override
  String statPercent(Object percent) {
    return '$percent percent';
  }

  @override
  String hudMood(Object mood) {
    return 'Mood: $mood';
  }

  @override
  String hudMotion(Object motion) {
    return 'Motion: $motion';
  }

  @override
  String get behaviorIdle => 'Resting';

  @override
  String get behaviorWalking => 'Walking';

  @override
  String get behaviorRunning => 'Running';

  @override
  String get behaviorSleeping => 'Sleeping';

  @override
  String get behaviorEating => 'Eating';

  @override
  String get behaviorPlaying => 'Playing';

  @override
  String get behaviorFollowingCursor => 'Following your finger';

  @override
  String get behaviorHiding => 'Hiding';

  @override
  String get behaviorBegging => 'Begging';

  @override
  String get behaviorCelebrating => 'Celebrating';

  @override
  String get moodNeutral => 'Neutral';

  @override
  String get moodHappy => 'Happy';

  @override
  String get moodExcited => 'Excited';

  @override
  String get moodSad => 'Sad';

  @override
  String get moodSleepy => 'Sleepy';

  @override
  String get moodHungry => 'Hungry';

  @override
  String get moodLonely => 'Lonely';

  @override
  String get moodStressed => 'Stressed';

  @override
  String noticeEventFollowUp(Object name, Object event) {
    return '$name remembered: you told me about $event. How did it go?';
  }

  @override
  String noticeWelcomeBack(Object name, int days) {
    return '$name counted the days: you were away $days days.';
  }

  @override
  String noticeLowMood(Object name) {
    return '$name leans closer: yesterday felt heavy. I am here today too.';
  }

  @override
  String noticeWater(Object name, int count) {
    return '$name pushes the bowl towards you: $count glasses of water today. One more?';
  }

  @override
  String noticeSteps(Object name, int count) {
    return '$name looks proud: you walked $count steps today.';
  }

  @override
  String remarkHungry(Object name) {
    return '$name looks at the empty bowl: is it dinner time already?';
  }

  @override
  String remarkThirsty(Object name) {
    return '$name pants softly: a little water, please?';
  }

  @override
  String remarkTired(Object name) {
    return '$name yawns: five minutes of sleep and I am lively again.';
  }

  @override
  String remarkLonely(Object name) {
    return '$name comes closer: you left me alone for a long time.';
  }

  @override
  String remarkPlayful(Object name) {
    return '$name jumps in place: let us play!';
  }

  @override
  String remarkContent(Object name) {
    return '$name is happy just sitting next to you.';
  }

  @override
  String remarkJokeOne(Object name) {
    return '$name says: why is a dog afraid of a computer? It is full of mice!';
  }

  @override
  String remarkJokeTwo(Object name) {
    return '$name says: what did the pen tell the paper? Forgive me, I never stop writing!';
  }

  @override
  String remarkJokeThree(Object name) {
    return '$name says: why does the night go to bed so early? It finished its homework!';
  }

  @override
  String remarkJokeFour(Object name) {
    return '$name says: what walks without any legs? The rain... and I hate getting wet!';
  }

  @override
  String reactionGreetWarmOne(Object name) {
    return '$name runs over and rubs against you.';
  }

  @override
  String reactionGreetWarmTwo(Object name) {
    return '$name chirps happily: I missed you!';
  }

  @override
  String reactionGreetWarmThree(Object name) {
    return '$name looks up at you with bright eyes.';
  }

  @override
  String reactionGreetShyOne(Object name) {
    return '$name watches you carefully from nearby.';
  }

  @override
  String reactionGreetShyTwo(Object name) {
    return '$name gives a tiny welcoming sound.';
  }

  @override
  String reactionGreetShyThree(Object name) {
    return '$name slowly comes closer to say hello.';
  }

  @override
  String reactionIgnoredHungry(Object name) {
    return '$name looks at the food bowl and then at you.';
  }

  @override
  String reactionIgnoredWaiting(Object name) {
    return '$name waits patiently for your attention.';
  }

  @override
  String reactionIgnoredTired(Object name) {
    return '$name curls up while waiting for you.';
  }

  @override
  String reactionIgnoredNudge(Object name) {
    return '$name gently nudges your hand.';
  }

  @override
  String reactionFeedOne(Object name) {
    return 'That was delicious! $name licks their little nose.';
  }

  @override
  String reactionFeedTwo(Object name) {
    return '$name is quiet and content after the tasty meal.';
  }

  @override
  String reactionFeedThree(Object name) {
    return '$name looks satisfied and gives you a grateful nudge.';
  }

  @override
  String reactionPlayOne(Object name) {
    return '$name bounces forward, ready to play!';
  }

  @override
  String reactionPlayTwo(Object name) {
    return '$name makes a playful little leap.';
  }

  @override
  String reactionPlayThree(Object name) {
    return '$name watches the moving target with focused eyes.';
  }

  @override
  String reactionPetOne(Object name) {
    return '$name relaxes into your hand.';
  }

  @override
  String reactionPetTwo(Object name) {
    return '$name closes their eyes and enjoys the gentle touch.';
  }

  @override
  String reactionPetThree(Object name) {
    return '$name leans closer: that feels nice.';
  }

  @override
  String reactionCleanOne(Object name) {
    return '$name feels fresh and proud.';
  }

  @override
  String reactionCleanTwo(Object name) {
    return '$name shakes off and looks sparkling clean.';
  }

  @override
  String reactionDrinkOne(Object name) {
    return '$name takes a refreshing drink and looks more comfortable.';
  }

  @override
  String reactionDrinkTwo(Object name) {
    return '$name laps the water happily.';
  }

  @override
  String reactionEvolvedOne(Object name) {
    return '$name grew up! Look how strong they are now.';
  }

  @override
  String reactionEvolvedTwo(Object name) {
    return '$name celebrates the next step of their journey.';
  }

  @override
  String reactionIdleCheerful(Object name) {
    return '$name seems cheerful and full of energy.';
  }

  @override
  String reactionIdleClose(Object name) {
    return '$name stays close to you.';
  }

  @override
  String reactionLearned(Object name, Object action) {
    return '$name seems especially engaged when you pick $action.';
  }

  @override
  String get sleep => 'Sleep';

  @override
  String reactionSleep(Object name, String gender) {
    String _temp0 = intl.Intl.selectLogic(
      gender,
      {
        'f': 'her',
        'other': 'his',
      },
    );
    return '$name curls up and closes $_temp0 eyes… zzz';
  }

  @override
  String reactionStrokeOne(Object name, String gender) {
    return '$name leans into your hand and wags happily.';
  }

  @override
  String reactionStrokeTwo(Object name, String gender) {
    String _temp0 = intl.Intl.selectLogic(
      gender,
      {
        'f': 'her',
        'other': 'his',
      },
    );
    return '$name closes $_temp0 eyes: more, please!';
  }

  @override
  String reactionRefuseFull(Object name, String gender) {
    return '$name sniffs the bowl and turns away: “I’m full!”';
  }

  @override
  String reactionRefuseTired(Object name, String gender) {
    return '$name yawns: too tired to play right now… maybe a nap first?';
  }

  @override
  String reactionRefuseClean(Object name, String gender) {
    return '$name is already spotless and shiny!';
  }

  @override
  String reactionRefuseNotThirsty(Object name, String gender) {
    return '$name takes one polite sip and walks away.';
  }

  @override
  String reactionRefuseNotTired(Object name, String gender) {
    return '$name is way too excited to sleep — let’s play!';
  }

  @override
  String xpGained(int xp) {
    return '+$xp XP';
  }

  @override
  String get stageBaby => 'Baby';

  @override
  String get stageChild => 'Puppy';

  @override
  String get stageTeen => 'Teen';

  @override
  String get moreLettersDesc =>
      'Letters the pet kept for you, sealed for 30 days.';

  @override
  String get moreShowTellDesc =>
      'A photo with a word you chose. Stays on this phone.';

  @override
  String get showTellTitle => 'Show and tell';

  @override
  String get showTellIntro =>
      'Take a picture and tell the pet what it shows. The pet repeats your word. It does not look at the picture or guess what is in it.';

  @override
  String get showTellTake => 'Take a picture';

  @override
  String get showTellPick => 'What did you show?';

  @override
  String get showTellMissing => 'This picture is no longer on the phone.';

  @override
  String get showTellPast => 'Pictures you showed';

  @override
  String get showTellEmpty => 'Nothing shown yet.';

  @override
  String get showTellFunny => 'Funny';

  @override
  String get showTellHappy => 'Happy';

  @override
  String get showTellSad => 'Sad';

  @override
  String get showTellSoft => 'Soft';

  @override
  String get showTellLoud => 'Loud';

  @override
  String get showTellQuiet => 'Quiet';

  @override
  String get showTellPetFunny =>
      'You showed me something funny. Thank you for telling me.';

  @override
  String get showTellPetHappy =>
      'You showed me something happy. Thank you for telling me.';

  @override
  String get showTellPetSad =>
      'You showed me something sad. Thank you for telling me.';

  @override
  String get showTellPetSoft =>
      'You showed me something soft. Thank you for telling me.';

  @override
  String get showTellPetLoud =>
      'You showed me something loud. Thank you for telling me.';

  @override
  String get showTellPetQuiet =>
      'You showed me something quiet. Thank you for telling me.';

  @override
  String get lettersTitle => 'Letters';

  @override
  String get lettersIntro =>
      'Once a month the pet writes down what you told it. It keeps the letter closed for 30 days, then you can read it. Nothing is added to your words.';

  @override
  String get lettersEmpty =>
      'No letters yet. Tell the pet something and come back in a month.';

  @override
  String lettersWrittenOn(Object date) {
    return 'Written on $date';
  }

  @override
  String lettersSealed(Object days) {
    return 'Sealed for $days more days';
  }

  @override
  String get moreGrowingDesc =>
      'See the five stages and the real days between them.';

  @override
  String get growingTitle => 'Growing up';

  @override
  String growingAge(Object days) {
    return '$days days together';
  }

  @override
  String get growingNoPet => 'No pet yet.';

  @override
  String get growingIntro =>
      'Growing up takes real days as well as care. Each stage has a time and a number of days. Nothing here is a target.';

  @override
  String growingInDays(Object days) {
    return 'about $days more days';
  }

  @override
  String growingXpLeft(int xp) {
    return '$xp XP still to go';
  }

  @override
  String get stageElder => 'Elder';

  @override
  String get stageAdult => 'Adult';

  @override
  String levelProgress(Object stage, int xp, int next) {
    return '$stage · $xp/$next XP';
  }

  @override
  String levelMax(Object stage) {
    return '$stage · fully grown';
  }

  @override
  String evolvedTitle(Object name, Object stage, String gender) {
    return '$name grew into a $stage!';
  }

  @override
  String get asleepTapToWake => 'Sleeping… tap to wake';

  @override
  String get statFood => 'Food';

  @override
  String get statWater => 'Water';

  @override
  String get statEnergy => 'Energy';

  @override
  String get statHappy => 'Joy';

  @override
  String get statClean => 'Clean';

  @override
  String get statLove => 'Love';

  @override
  String get statCalm => 'Calm';

  @override
  String petSemantics(Object name, Object behavior) {
    return '$name is $behavior';
  }

  @override
  String statSemantics(Object label, int percent) {
    return '$label $percent percent';
  }

  @override
  String get dragHint => 'Tip: drag food or water onto your pet';

  @override
  String chatTitle(Object name) {
    return 'Chat with $name';
  }

  @override
  String chatTyping(Object name) {
    return '$name is typing…';
  }

  @override
  String get chatListening => 'Listening… speak now';

  @override
  String get chatMic => 'Speak to your pet';

  @override
  String get chatSpeakReplies => 'Read replies aloud';

  @override
  String get chatClearMemory => 'Forget everything';

  @override
  String get chatClearConfirm =>
      'Your pet will forget the conversation and everything it learned about you.';

  @override
  String get chatSuggestHowAreYou => 'How are you?';

  @override
  String get chatSuggestJoke => 'Tell me a joke';

  @override
  String get chatSuggestHungry => 'Are you hungry?';

  @override
  String get chatSuggestLove => 'I love you!';

  @override
  String get chatBasicBrain =>
      'Basic brain: simple replies. Install a smart brain for real conversations.';

  @override
  String get chatInstallBrain => 'Get smart brain';

  @override
  String get morePlaySection => 'Play';

  @override
  String get moreMemoryDesc =>
      'Find six pairs. No timer, no score, nothing to lose.';

  @override
  String get memoryTitle => 'Memory pairs';

  @override
  String memoryProgress(Object found, Object total) {
    return 'Pairs found: $found of $total';
  }

  @override
  String get memoryDone => 'All six pairs found!';

  @override
  String get memoryAgain => 'Play again';

  @override
  String get chatWeeklyMemoryTitle => 'What I learned this week';

  @override
  String get chatWeeklyMemoryEmpty => 'Nothing new this week.';

  @override
  String get chatMemoryTitle => 'What I remember';

  @override
  String get chatMemoryEmpty =>
      'Nothing yet. Tell me your name, what you like, or what is coming up!';

  @override
  String get memoryKindName => 'Your name';

  @override
  String get memoryKindLikes => 'You like';

  @override
  String get memoryKindDislikes => 'You dislike';

  @override
  String get memoryKindEvent => 'Coming up';

  @override
  String get memoryKindBirthday => 'Birthday';

  @override
  String get micUnavailable =>
      'Speech recognition is not available on this phone.';

  @override
  String notifHungryTitle(Object name) {
    return '$name is hungry';
  }

  @override
  String notifThirstyTitle(Object name) {
    return '$name is thirsty';
  }

  @override
  String notifTiredBody(Object name) {
    return '$name would love a cuddle before bed.';
  }

  @override
  String get notifAskTitle => 'Stay in touch?';

  @override
  String get notifAskBody =>
      'Your pet can send a gentle note when it is hungry or misses you. Never at night.';

  @override
  String get allow => 'Allow';

  @override
  String get notNow => 'Not now';

  @override
  String get rewardTreat => 'Golden treat';

  @override
  String get rewardTreatDesc =>
      'Watch a short video to give a golden treat (+happiness, +XP)';

  @override
  String get brainTitle => 'Pet brain';

  @override
  String get brainSubtitle =>
      'Give your pet a smarter on-device brain for real conversations and its own jokes. Everything stays on your phone.';

  @override
  String brainCurrent(Object name) {
    return 'Current brain: $name';
  }

  @override
  String get brainBasic => 'Basic (built in)';

  @override
  String get tierLight => 'Light';

  @override
  String get tierSmart => 'Smart · recommended';

  @override
  String get tierGenius => 'Genius';

  @override
  String brainSize(int mb, int ram) {
    return '$mb MB · needs $ram GB RAM';
  }

  @override
  String get brainInstall => 'Install';

  @override
  String get brainInstalled => 'Installed';

  @override
  String get brainUseThis => 'Use this brain';

  @override
  String get brainSwitching => 'Switching brain…';

  @override
  String get brainActive => 'Active';

  @override
  String get brainVerifying => 'Checking the file…';

  @override
  String brainDownloading(int percent) {
    return 'Downloading… $percent%';
  }

  @override
  String brainConfirmTitle(Object name) {
    return 'Download $name?';
  }

  @override
  String brainConfirmBody(int mb) {
    return 'About $mb MB. Use Wi-Fi if you can. The file is checked after download and nothing is sent anywhere.';
  }

  @override
  String get brainDeleteConfirm => 'Delete this brain from the phone?';

  @override
  String get brainAdvanced => 'Advanced';

  @override
  String get errNoInternet =>
      'No internet connection. Try again when you are online.';

  @override
  String get errIntegrity =>
      'The downloaded file was damaged and has been removed. Please try again.';

  @override
  String get errGeneric => 'Something went wrong. Please try again.';

  @override
  String get renamePet => 'Rename pet';

  @override
  String get save => 'Save';

  @override
  String get premiumTitle => 'AnimAi+';

  @override
  String get premiumSubtitle =>
      'No ads, the downloaded brain, and the whole wardrobe.';

  @override
  String get premiumLifetime => 'Lifetime';

  @override
  String get premiumMonthly => 'Monthly';

  @override
  String get premiumRestore => 'Restore purchases';

  @override
  String get premiumActive => 'AnimAi+ is active. Thank you!';

  @override
  String get premiumUnavailable => 'The store is not available right now.';

  @override
  String get premiumNoProducts =>
      'The store is reachable, but this version has no plan on sale yet. Nothing is charged, and everything the free app does keeps working.';

  @override
  String get notifications => 'Care reminders';

  @override
  String get notificationsDesc =>
      'A gentle note when your pet needs you. Never at night.';

  @override
  String get ramadanMode => 'Ramadan mode';

  @override
  String get ramadanModeDesc =>
      'Lantern decorations and iftar reminders with your pet.';

  @override
  String get windowRain => 'Rain on the window';

  @override
  String get windowRainDesc =>
      'Drops running down the glass. You choose this, the app never guesses the weather.';

  @override
  String get privacyChoices => 'Privacy choices';

  @override
  String get genderMale => 'Boy';

  @override
  String get genderFemale => 'Girl';

  @override
  String get legalTitle => 'Privacy and terms';

  @override
  String get legalOnDeviceTitle => 'What stays on your phone';

  @override
  String get legalOnDeviceBody =>
      'Your pet, its learned habits, your chat history and what the pet remembers about you are stored only on this device. They are never uploaded. Conversations with the smart brain run entirely on your phone.';

  @override
  String get legalVoiceTitle => 'Voice';

  @override
  String get legalVoiceBody =>
      'When you tap the microphone, your phone\'s own speech recognition service turns your voice into text. Depending on your phone, that service may process audio on the device or send it to its provider.';

  @override
  String get legalAdsTitle => 'Ads and purchases';

  @override
  String get legalAdsBody =>
      'Optional rewarded videos are provided by Google AdMob, which may use your device\'s advertising ID. You are asked for consent where the law requires it, ads are family-safe and non-personalised, and AnimAi+ removes them. Purchases are handled by Google Play.';

  @override
  String get legalModelsTitle => 'Smart brain downloads';

  @override
  String get legalModelsBody =>
      'A model is downloaded only when you tap Install, from Hugging Face, and is checked against its published fingerprint before use. Each model has its own license, shown before download.';

  @override
  String get legalDeleteTitle => 'Deleting your data';

  @override
  String get legalDeleteBody =>
      'Settings › Delete all data removes your pet, the chat history and everything the pet remembers. Installed brains are removed from the Pet brain page.';

  @override
  String get legalTermsTitle => 'Terms';

  @override
  String get legalTermsBody =>
      'AnimAi is a companion for fun and wellbeing. It does not give medical, legal, financial or emergency advice.';

  @override
  String get dailyTitle => 'My day';

  @override
  String get dailySubtitle => 'Small habits you share with your pet.';

  @override
  String get waterTitle => 'Water';

  @override
  String waterProgress(int count, int goal) {
    return '$count of $goal glasses today';
  }

  @override
  String get waterDrank => 'I drank a glass';

  @override
  String waterPetDrinks(Object name) {
    return '$name drinks with you! 💧';
  }

  @override
  String get moodTitle => 'How are you feeling?';

  @override
  String get moodWeek => 'This week';

  @override
  String moodReplyGreat(Object name) {
    return '$name does a happy spin with you!';
  }

  @override
  String moodReplyOk(Object name) {
    return '$name sits next to you. A calm day is a good day.';
  }

  @override
  String moodReplyLow(Object name) {
    return '$name snuggles up close. I\'m here for you. 💛';
  }

  @override
  String get focusTitle => 'Focus with your pet';

  @override
  String get focusDesc =>
      'Your pet naps beside you while you study or work. Stay in the app until the timer ends.';

  @override
  String focusStart(int minutes) {
    return 'Start $minutes min';
  }

  @override
  String get focusStop => 'Give up';

  @override
  String focusDone(Object name) {
    return 'Well done! $name is proud of you.';
  }

  @override
  String focusBroken(Object name) {
    return 'You left early… $name woke up alone.';
  }

  @override
  String focusSessions(int count) {
    return '$count focus sessions done';
  }

  @override
  String get bedtimeTitle => 'Bedtime';

  @override
  String get bedtimeDesc => 'Your pet reminds you to put the phone down.';

  @override
  String get bedtimeOff => 'Off';

  @override
  String bedtimeNotifTitle(Object name) {
    return '$name is getting sleepy';
  }

  @override
  String get bedtimeNotifBody =>
      'Time to rest. Put the phone down and sleep well! 🌙';

  @override
  String get ramadanTitle => 'Ramadan';

  @override
  String get ramadanGreeting => 'Ramadan Kareem!';

  @override
  String get ramadanSuhoor => 'Suhoor reminder';

  @override
  String get ramadanIftar => 'Iftar reminder';

  @override
  String ramadanSuhoorNotif(Object name) {
    return '$name: time for suhoor! 🌙';
  }

  @override
  String ramadanIftarNotif(Object name) {
    return '$name: iftar time, enjoy your meal! 🏮';
  }

  @override
  String get setTime => 'Set time';

  @override
  String get stepsTitle => 'Walks together';

  @override
  String get stepsDesc =>
      'Every 1,000 steps you take is a walk with your pet. Uses the phone\'s step sensor.';

  @override
  String stepsProgress(int steps, int walks) {
    return '$steps steps today · $walks walks';
  }

  @override
  String get stepsEnable => 'Count my walks';

  @override
  String stepsWalkEarned(Object name) {
    return 'A walk with $name! 🐾';
  }

  @override
  String get stepsPermissionDenied =>
      'Step counting needs the physical activity permission.';

  @override
  String get supportTitle => 'You are not alone';

  @override
  String get supportSubtitle => 'People who can help, right now';

  @override
  String supportIntro(Object name) {
    return 'What you feel matters, and so do you. $name is right here with you, but a real person can help in ways a little pet cannot. Please reach out to someone you trust, or to one of these lines.';
  }

  @override
  String supportEmergency(Object number) {
    return 'If you might hurt yourself or you are in danger now, call $number.';
  }

  @override
  String supportCall(Object number) {
    return 'Call $number';
  }

  @override
  String get supportDirectory => 'Find a free helpline in your country';

  @override
  String get supportTrusted =>
      'You can also call or message a friend or family member and simply say: I\'m not okay, can we talk?';

  @override
  String supportDisclaimer(Object name) {
    return '$name is a friendly companion, not a doctor or a therapist, and cannot replace professional help.';
  }

  @override
  String get supportCardText => 'I\'m here with you. Would you like some help?';

  @override
  String get supportGetHelp => 'Get support';

  @override
  String crisisReplyDanger(Object name) {
    return 'Thank you for telling me. You matter so much to me. I\'m only a little pet and I can\'t keep you safe the way a person can, so please talk to someone right now. I\'ve opened a page with people who can help. $name is staying right here with you. 💛';
  }

  @override
  String crisisReplyDistress(Object name) {
    return 'That sounds really heavy. $name is right here with you. Do you want to breathe together for a minute, or tell me what happened?';
  }

  @override
  String get calmTitle => 'Calm down together';

  @override
  String get calmNow => 'I feel anxious right now';

  @override
  String calmNowDesc(Object name) {
    return 'Breathe with $name or come back to the present, in one minute.';
  }

  @override
  String breathTitle(Object name) {
    return 'Breathe with $name';
  }

  @override
  String get breathSubtitle =>
      'Slow breathing calms the body in about a minute';

  @override
  String get breathShort => 'Breathe';

  @override
  String get breathIn => 'Breathe in';

  @override
  String get breathHold => 'Hold';

  @override
  String get breathOut => 'Breathe out';

  @override
  String get breathCalm => 'Calm (4·6)';

  @override
  String get breathBox => 'Box (4·4·4·4)';

  @override
  String get breath478 => 'Sleep (4·7·8)';

  @override
  String get breathReady => 'Ready when you are';

  @override
  String get breathStart => 'Start';

  @override
  String get breathStop => 'Stop';

  @override
  String breathCycle(int current, int total) {
    return 'breath $current of $total';
  }

  @override
  String breathDone(Object name) {
    return 'Well done. $name feels calmer too.';
  }

  @override
  String get groundTitle => 'Here and now';

  @override
  String get groundSubtitle => '5-4-3-2-1: bring your mind back to the room';

  @override
  String get groundSee => 'Name 5 things you can see';

  @override
  String get groundTouch => 'Name 4 things you can touch';

  @override
  String get groundHear => 'Name 3 things you can hear';

  @override
  String get groundSmell => 'Name 2 things you can smell';

  @override
  String get groundTaste => 'Name 1 thing you can taste';

  @override
  String groundTapHint(Object name) {
    return 'Say each one in your head and tap a paw. $name is counting with you.';
  }

  @override
  String groundDone(Object name) {
    return 'You\'re here, right now, with $name. Well done.';
  }

  @override
  String tasksTitle(Object name) {
    return 'Today with $name';
  }

  @override
  String get tasksEmpty => 'No tasks yet. Add one small thing for today.';

  @override
  String get tasksHint => 'Add a small task…';

  @override
  String taskDoneCheer(Object name) {
    return '$name is proud of you! +5 XP';
  }

  @override
  String taskAdded(Object what) {
    return 'Added to today\'s list: $what ✅';
  }

  @override
  String get actionFailed =>
      'I wanted to do that, but something went wrong. Ask me again?';

  @override
  String get remindersTitle => 'Reminders';

  @override
  String get remindersHowTo =>
      'Tip: in the chat, say \"Remind me in 20 minutes to drink water\" or \"Add task call grandma\".';

  @override
  String reminderNotifTitle(Object name) {
    return '$name reminds you 🐾';
  }

  @override
  String reminderSet(Object when, Object what) {
    return 'Got it! I\'ll remind you $when: $what ⏰';
  }

  @override
  String reminderTomorrowAt(Object time) {
    return 'tomorrow at $time';
  }

  @override
  String get chatSuggestRemind => 'Remind me in 10 minutes to stretch';

  @override
  String get chatSuggestTask => 'Add task ';

  @override
  String get gratitudeTitle => 'Gratitude bones';

  @override
  String gratitudeDesc(Object name) {
    return 'Write one good thing from today. $name buries it like a treasure bone and digs it up for you on a hard day.';
  }

  @override
  String get gratitudeHint => 'Something good today…';

  @override
  String get gratitudeBury => 'Bury it';

  @override
  String gratitudeBuried(Object name) {
    return '$name buried it carefully 🦴';
  }

  @override
  String gratitudeCount(int count) {
    return 'Bones buried: $count';
  }

  @override
  String get gratitudeDig => 'Dig one up';

  @override
  String gratitudeDugTitle(Object name) {
    return '$name dug up a memory for you';
  }

  @override
  String get gratitudeThanks => 'Thank you';

  @override
  String get floatingPetOnLeave =>
      'Your pet will join you on screen when you leave the app.';

  @override
  String get chatHandsFree => 'Hands-free conversation';

  @override
  String get chatSuggestRiddle => 'Give me a riddle';

  @override
  String wardrobeTitle(Object name) {
    return '$name\'s wardrobe';
  }

  @override
  String get wardrobeCoat => 'Coat';

  @override
  String get wardrobeMarks => 'Marks';

  @override
  String get wardrobeEars => 'Ears';

  @override
  String get wardrobeHats => 'Hats';

  @override
  String get wardrobeNeck => 'Around the neck';

  @override
  String get wardrobeGlasses => 'Glasses';

  @override
  String get wardrobeCollar => 'Collar colour';

  @override
  String get wardrobeNone => 'None';

  @override
  String wardrobeHint(int count) {
    return 'Play together to unlock more: $count moments shared so far.';
  }

  @override
  String get coatCaramel => 'Caramel';

  @override
  String get coatChocolate => 'Chocolate';

  @override
  String get coatSnow => 'Snow';

  @override
  String get coatMidnight => 'Midnight';

  @override
  String get coatGolden => 'Golden';

  @override
  String get coatAsh => 'Ash';

  @override
  String get markEyePatch => 'Eye patch';

  @override
  String get markSpots => 'Spots';

  @override
  String get markBlaze => 'Blaze';

  @override
  String get earsFloppy => 'Floppy';

  @override
  String get earsPerky => 'Perky';

  @override
  String get hatParty => 'Party hat';

  @override
  String get hatCrown => 'Crown';

  @override
  String get hatBeanie => 'Winter beanie';

  @override
  String get hatCap => 'Cap';

  @override
  String get hatFlower => 'Flower';

  @override
  String get neckBandana => 'Bandana';

  @override
  String get neckBowtie => 'Bow tie';

  @override
  String get neckScarf => 'Scarf';

  @override
  String get glassesRound => 'Round glasses';

  @override
  String get glassesSun => 'Sunglasses';

  @override
  String get unlockPremium => 'AnimAi+';

  @override
  String unlockStage(Object stage) {
    return 'at $stage';
  }

  @override
  String unlockInteractions(int count) {
    return 'after $count moments together';
  }

  @override
  String senseDizzy(Object name, String gender) {
    String _temp0 = intl.Intl.selectLogic(
      gender,
      {
        'f': 'she',
        'other': 'he',
      },
    );
    return 'Whoa whoa whoa! $name is so dizzy… $_temp0 sees three of you! 😵‍💫';
  }

  @override
  String senseDark(Object name) {
    return '$name: It got dark… is it bedtime? *yawn*';
  }

  @override
  String senseLight(Object name) {
    return '$name: Hey! Who turned on the light? 👀';
  }

  @override
  String senseCharging(Object name) {
    return '$name: Yum, electricity snacks for the phone! ⚡';
  }

  @override
  String senseBatteryLow(Object name, int level) {
    return '$name: The phone is at $level%… we both need a recharge 🔋';
  }

  @override
  String senseMusic(Object name) {
    return '$name hears music… dance time! 🎶';
  }

  @override
  String get trickTrain => 'Teach a trick by voice (hold: trick book)';

  @override
  String trickHint(Object name) {
    return '$name: Say a command like \"sit\" or \"jump\"! I\'m listening 👂';
  }

  @override
  String trickUnknown(Object name, Object heard) {
    return '$name: \"$heard\"? I haven\'t learned that one yet 🤔';
  }

  @override
  String trickConfused(Object name) {
    return '$name: I\'m trying to understand… try again!';
  }

  @override
  String trickDone(Object name) {
    return '$name: Did I do it right? Pat me if I did! 🐾';
  }

  @override
  String trickPraised(Object name) {
    return '$name: Yay! I\'ll remember that! 💛';
  }

  @override
  String trickMastered(Object name, Object trick) {
    return '$name has mastered \"$trick\"! 🏆';
  }

  @override
  String get trickBookTitle => 'Trick book';

  @override
  String get trickBookHelp =>
      'Tap the mic and say the command. Pat or stroke the dog right after it gets it right: that\'s how it learns.';

  @override
  String get trickSit => 'Sit';

  @override
  String get trickLieDown => 'Lie down';

  @override
  String get trickPaw => 'Paw';

  @override
  String get trickSpin => 'Spin';

  @override
  String get trickSpeak => 'Speak';

  @override
  String get trickJump => 'Jump';

  @override
  String diaryTitle(Object name) {
    return '$name\'s diary';
  }

  @override
  String diaryCardDesc(Object name) {
    return 'Every day $name writes a page about your day together.';
  }

  @override
  String get diaryWrite => 'Write today\'s page';

  @override
  String get diaryRewrite => 'Rewrite today';

  @override
  String diaryEmpty(Object name) {
    return 'No pages yet. Spend some time with $name, then ask for today\'s page!';
  }

  @override
  String get diaryShare => 'Share';

  @override
  String get diaryDreamt => 'That night it dreamt';

  @override
  String get diaryShareLine => 'Written by my pet in AnimAi 🐾';

  @override
  String get alarmCardTitle => 'Wake up with your pet';

  @override
  String alarmCardDesc(Object name) {
    return '$name barks and jumps until you give five pats. No more endless snoozing!';
  }

  @override
  String get alarmTry => 'Try it now';

  @override
  String alarmTitle(Object name) {
    return '$name is waking you up! ⏰';
  }

  @override
  String get alarmBody => 'Good morning! Come and pat me 🐾';

  @override
  String alarmPatToStop(Object name, int count) {
    return 'Pat $name $count more times to wake up';
  }

  @override
  String get alarmSnooze => 'Snooze 9 min';

  @override
  String alarmGoodMorning(Object name) {
    return 'Good morning! ☀️ $name is so happy you\'re up!';
  }

  @override
  String alarmTasksToday(int count) {
    return 'You have $count things to do today. You\'ve got this!';
  }

  @override
  String get alarmStartDay => 'Start my day';

  @override
  String storyTitle(Object name) {
    return 'A bedtime story with $name';
  }

  @override
  String get storyGoodNight => 'Good night… 🌙';

  @override
  String screenBreak(Object name, int minutes) {
    return '$name: We\'ve been on the phone for $minutes minutes… shall we rest our eyes for a moment? 👀';
  }

  @override
  String get screenTitle => 'Screen time';

  @override
  String screenDesc(Object name) {
    return 'Let $name see how long you use your phone each day, to remind you to take breaks. Allow usage access for AnimAi.';
  }

  @override
  String get screenAllow => 'Allow in Settings';

  @override
  String screenToday(int hours, int minutes) {
    return 'Today: $hours h $minutes min';
  }

  @override
  String screenLow(Object name) {
    return '$name: Nice balance today! 🌿';
  }

  @override
  String screenMid(Object name) {
    return '$name: How about a little walk together? 🐾';
  }

  @override
  String screenHigh(Object name) {
    return '$name: That\'s a lot of screen today… let\'s put the phone down for a bit 💛';
  }

  @override
  String get kidsMode => 'Kids mode';

  @override
  String get kidsModeDesc =>
      'Parent PIN for settings, no ads or purchases, a simple safe chat and an optional daily play limit.';

  @override
  String get kidsModeOnNoLimit => 'On · no daily limit';

  @override
  String kidsModeOn(int limit, int used) {
    return 'On · $limit min a day ($used used today)';
  }

  @override
  String get kidsLimitTitle => 'Daily play time';

  @override
  String get kidsNoLimit => 'No limit';

  @override
  String kidsMinutes(int minutes) {
    return '$minutes minutes';
  }

  @override
  String kidsResting(Object name) {
    return '$name is sleeping now. Playtime is over for today: see you tomorrow! 🌙';
  }

  @override
  String get kidsMoreTime => 'Parent: 15 more minutes';

  @override
  String get pinCreate => 'Create a parent PIN';

  @override
  String get pinForParents => 'Parent PIN';

  @override
  String get pinEnter => '4-digit PIN';

  @override
  String get pinRepeat => 'Repeat the PIN';

  @override
  String get pinMismatch => 'The PINs don\'t match';

  @override
  String get pinWrong => 'Wrong PIN';

  @override
  String learnTitle(Object name) {
    return 'Learn words with $name';
  }

  @override
  String learnCardDesc(Object name) {
    return 'A picture game: learn English or Arabic words while $name cheers you on.';
  }

  @override
  String get learnLanguage => 'Learn:';

  @override
  String get learnListen => 'Listen';

  @override
  String get learnAnimals => 'Animals';

  @override
  String get learnFruits => 'Fruits';

  @override
  String get learnColors => 'Colours';

  @override
  String get learnHome => 'Home';

  @override
  String get learnNumbers => 'Numbers';

  @override
  String get playTitle => 'Play-dates';

  @override
  String playCardDesc(Object name) {
    return 'Invite a friend\'s dog to play with $name, no internet needed.';
  }

  @override
  String playIntro(Object name) {
    return 'Let a friend scan $name\'s code with their phone camera, or send it in any chat. Paste their code below and their dog comes to play!';
  }

  @override
  String get playScanHint => 'Scan with the phone camera to visit';

  @override
  String get playShareCode => 'Send code';

  @override
  String get playCopyCode => 'Copy code';

  @override
  String get playCopied => 'Code copied';

  @override
  String playShareText(Object name, Object link) {
    return '$name wants to play with your dog in AnimAi! 🐾 Open this link on your phone: $link';
  }

  @override
  String get playVisitTitle => 'A friend\'s code';

  @override
  String get playPasteHint => 'Paste the code or link here';

  @override
  String get playCodeInvalid => 'This doesn\'t look like a dog code';

  @override
  String get playFriends => 'Friends';

  @override
  String playVisits(int count) {
    return '$count play-dates';
  }

  @override
  String get playAgain => 'Play again';

  @override
  String playSceneTitle(Object mine, Object friend) {
    return '$mine & $friend';
  }

  @override
  String get playPlaying => 'Playing together! 🐾';

  @override
  String get playFriendsNow => 'Best friends! 💛';

  @override
  String playNewFriend(Object name) {
    return '$name is a new friend! +15 XP';
  }

  @override
  String playWelcomeBack(Object name, int count) {
    return '$name again! Play-date number $count';
  }

  @override
  String personalityLine(Object name, Object trait) {
    return '$name is $trait';
  }

  @override
  String get traitPlayful => 'playful 🎾';

  @override
  String get traitShy => 'a little shy 🙈';

  @override
  String get traitLazy => 'lazy and cuddly 😴';

  @override
  String get traitCurious => 'curious 🔍';

  @override
  String get traitCheeky => 'cheeky 😜';

  @override
  String get anotherPuppy => 'Show me another one';

  @override
  String levelGrowsIn(Object stage, int days) {
    return '$stage · grows up in $days days';
  }

  @override
  String get voiceCallToggle => 'Call by name';

  @override
  String voiceCallHint(Object name) {
    return '$name: Call my name, then tell me what to do! Like \"$name, jump!\" 👂';
  }

  @override
  String voiceYes(Object name) {
    return '$name: Yes? I\'m listening 👂';
  }

  @override
  String voiceLove(Object name) {
    return '$name: I love you more! 💛';
  }

  @override
  String voiceComing(Object name) {
    return '$name: Coming! 🐾';
  }

  @override
  String voiceSleepy(Object name) {
    return '$name: Nap time… *yawn*';
  }

  @override
  String voiceHello(Object name) {
    return '$name: Hi hi hi! 🐶';
  }

  @override
  String get trickRollOver => 'Roll over';

  @override
  String get jokeStyle => 'Joke style';

  @override
  String get jokeKids => 'For kids: sweet and silly';

  @override
  String get jokeWitty => 'Witty: clever wordplay for grown-ups';

  @override
  String get jokeSarcastic => 'Sarcastic: bold, cheeky, breaks the fourth wall';

  @override
  String get jokeKidsForced => 'Kids mode keeps jokes for kids';

  @override
  String get coatOrangeTabby => 'Orange tabby';

  @override
  String get coatGrayTabby => 'Gray tabby';

  @override
  String get coatCalico => 'Calico';

  @override
  String get coatSiamese => 'Siamese';

  @override
  String get coatDutch => 'Dutch';

  @override
  String get markStripes => 'Tabby stripes';

  @override
  String get markPoints => 'Colour points';

  @override
  String get markPatches => 'Patches';

  @override
  String get markSocks => 'White socks';

  @override
  String get markMask => 'Dark mask';

  @override
  String get markTailTip => 'Coloured tail tip';

  @override
  String get markBelly => 'Pale belly';

  @override
  String get coatTortoiseshell => 'Tortoiseshell';

  @override
  String get coatTuxedo => 'Tuxedo';

  @override
  String get coatAgouti => 'Agouti';

  @override
  String get coatChinchilla => 'Chinchilla';

  @override
  String get earsUpright => 'Upright';

  @override
  String get earsLop => 'Lop';

  @override
  String voiceHeardNothing(String name) {
    return '$name: I didn\'t catch any words 👂 Come a little closer and say e.g. \"$name, jump!\"';
  }

  @override
  String get voiceNeedsNetwork =>
      'Speech recognition needs the internet, or the offline language pack (Settings › Google › Voice › Offline speech recognition).';

  @override
  String voiceHeard(String words) {
    return '👂 \"$words\"';
  }

  @override
  String whistleCome(String name) {
    return '$name: A whistle! Coming! 🐾';
  }

  @override
  String clapLook(String name) {
    return '$name: 👀 Yes?';
  }

  @override
  String whistleHint(String name) {
    return 'Whistle or clap and $name comes running — works offline.';
  }

  @override
  String get wardrobeBed => 'Bed';

  @override
  String get bedCushion => 'Cushion';

  @override
  String get bedPlaid => 'Plaid pillow';

  @override
  String get bedHeart => 'Heart';

  @override
  String get bedDonut => 'Fluffy donut';

  @override
  String get bedCloud => 'Dream cloud';

  @override
  String get bedRoyal => 'Royal velvet';

  @override
  String get bedNightSky => 'Starry night';

  @override
  String get bedStrawberry => 'Strawberry';

  @override
  String voiceAwake(String name) {
    return '$name: *stretch* I\'m up, I\'m up! ☀️';
  }

  @override
  String voiceStay(String name) {
    return '$name: Staying right here. 🐾';
  }

  @override
  String get freeAnswersTitle => 'Free answers (no filtering)';

  @override
  String get freeAnswersDesc =>
      'Sends your message to the model without the pet persona, canned replies, blocked-word list, language check or 320-character cap, so the model answers freely and completely. Off = the child-safe default. Not used in kids mode.';

  @override
  String get voiceLanguage => 'Voice command language';

  @override
  String get voiceLangAuto => 'Automatic: Arabic and English together';

  @override
  String get voiceLangAr => 'Arabic only';

  @override
  String get voiceLangEn => 'English only';

  @override
  String get waitTitle => 'Waiting timer';

  @override
  String get waitHowLong => 'How long is the wait?';

  @override
  String waitMinutes(String minutes) {
    return '$minutes min';
  }

  @override
  String waitRemainingLabel(String time) {
    return 'Time remaining: $time';
  }

  @override
  String get waitProgressLabel => 'How much of the wait has passed';

  @override
  String get waitPause => 'Pause';

  @override
  String get waitResume => 'Resume';

  @override
  String get waitPlusOne => '+1 min';

  @override
  String get waitPlusFive => '+5 min';

  @override
  String get waitStop => 'Stop';

  @override
  String get waitAgain => 'Start again';

  @override
  String waitMinutesLeft(int minutes) {
    return '$minutes minutes left.';
  }

  @override
  String get waitFinished => 'Time\'s up. The wait is over.';

  @override
  String get waitNothing => 'Nothing needs doing right now.';

  @override
  String get sensorySettings => 'Sensory comfort';

  @override
  String get sensorySettingsDesc =>
      'Change how much the pet moves, flashes and vibrates.';

  @override
  String get reduceMotion => 'Less movement';

  @override
  String get reduceMotionDesc =>
      'The pet holds still and only its face moves. Useful when moving background is hard to look past.';

  @override
  String get dimFlashing => 'No flashing';

  @override
  String get dimFlashingDesc =>
      'Stops bright flashes and colour bursts. The pet still walks around if movement is left on.';

  @override
  String get hapticsLabel => 'Vibration';

  @override
  String get hapticsDesc => 'Let the phone vibrate for the pet\'s reactions.';

  @override
  String get touchDelay => 'Tap response delay';

  @override
  String get touchDelayDesc =>
      'Wait a moment before the pet reacts, so an accidental brush is not an answer.';

  @override
  String get touchDelayNone => 'No delay';

  @override
  String get documents => 'Documents';

  @override
  String get documentsDesc => 'Read a file, and ask about what it says.';

  @override
  String get documentsEmpty => 'No documents yet.';

  @override
  String get documentsEmptyHint =>
      'Import a PDF or a text file. A scanned page can be read too, but that result is a guess and is marked as one.';

  @override
  String get documentImport => 'Import a file';

  @override
  String get archiveSearch => 'Search my folders';

  @override
  String get archiveAllFilesTitle => 'Search every file on the phone';

  @override
  String get archiveAllFilesNeedSettings =>
      'Nothing changed. Android did not open its settings page on this device.';

  @override
  String get archiveAllFilesExplainTitle => 'Allow all files?';

  @override
  String get archiveAllFilesExplainBody =>
      'The folder picker keeps this app inside the folders you choose, which is enough for most people. Full access covers the rest of shared storage in one search instead of adding folders one by one. Either way the app reads a file only when you search for a word or open a result.';

  @override
  String get archiveAllFilesExplainAllow => 'Open the settings page';

  @override
  String get archiveAllFilesExplainCancel => 'Keep folders only';

  @override
  String get archiveAllFilesOn => 'On. Searches can reach every shared folder.';

  @override
  String get archiveAllFilesOff =>
      'Off. Searches stay inside the folders you added.';

  @override
  String get archiveFolderTemporary =>
      "Added for now. This folder's provider refused a lasting permission, so you may need to add it again after the app restarts.";

  @override
  String get documentReading => 'Reading…';

  @override
  String get documentReadingScan =>
      'This page is a picture. Reading the letters takes a moment, and the result may be imperfect.';

  @override
  String get documentReadingScanPdf =>
      'This PDF is only page pictures, with no text layer. Reading the letters takes a moment, and the result may be imperfect.';

  @override
  String documentScanPartial(int count) {
    return 'Only the first $count pages were read; the rest of the scan was skipped.';
  }

  @override
  String get documentScanConfirm => 'Read it as text anyway';

  @override
  String get documentScanCancel => 'Not now';

  @override
  String get documentPassword =>
      'This file is locked. Remove its password on a computer, then import it again.';

  @override
  String get documentDamaged =>
      'This file could not be opened. It may be damaged.';

  @override
  String get documentTooLarge => 'This file is too large to open on a phone.';

  @override
  String get documentUnsupported => 'Only PDF and text files can be imported.';

  @override
  String get documentEmpty => 'This file has nothing in it.';

  @override
  String get documentMissing => 'That file is no longer there.';

  @override
  String get documentUnreadable => 'That file could not be read.';

  @override
  String get documentNoLanguage => 'That language is not installed.';

  @override
  String get documentNoText => 'No text was found in that picture.';

  @override
  String get documentGuess => 'Read from a picture';

  @override
  String get documentExact => 'From the file itself';

  @override
  String documentPages(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages',
      one: '1 page',
    );
    return '$_temp0';
  }

  @override
  String get documentDelete => 'Delete';

  @override
  String get documentDeleteConfirm =>
      'Delete this document? The original file stays where it is.';

  @override
  String get documentRename => 'Rename';

  @override
  String get documentSearch => 'Search inside';

  @override
  String get documentNoMatch => 'Nothing in this document matches that.';

  @override
  String get documentSource => 'Source';

  @override
  String get documentConfidence => 'How sure';

  @override
  String get aacTitle => 'Talk with pictures';

  @override
  String get aacBack => 'Back to the first board';

  @override
  String get aacSentenceHint => 'Tap pictures to build a sentence';

  @override
  String get aacSpeak => 'Say it';

  @override
  String get aacBackspace => 'Undo last word';

  @override
  String get aacClear => 'Clear';

  @override
  String get boardHome => 'First words';

  @override
  String get boardFood => 'Food and drink';

  @override
  String get boardFeel => 'How I feel';

  @override
  String get aacI => 'I';

  @override
  String get aacWant => 'want';

  @override
  String get aacMore => 'more';

  @override
  String get aacStop => 'stop';

  @override
  String get aacHelp => 'help';

  @override
  String get aacYes => 'yes';

  @override
  String get aacNo => 'no';

  @override
  String get aacFinished => 'finished';

  @override
  String get aacFood => 'food';

  @override
  String get aacFeel => 'feel';

  @override
  String get aacPlease => 'please';

  @override
  String get aacThanks => 'thank you';

  @override
  String get aacWater => 'water';

  @override
  String get aacMilk => 'milk';

  @override
  String get aacBread => 'bread';

  @override
  String get aacRice => 'rice';

  @override
  String get aacFruit => 'fruit';

  @override
  String get aacJuice => 'juice';

  @override
  String get aacHot => 'hot';

  @override
  String get aacCold => 'cold';

  @override
  String get aacHappy => 'happy';

  @override
  String get aacSad => 'sad';

  @override
  String get aacTired => 'tired';

  @override
  String get aacScared => 'scared';

  @override
  String get aacAngry => 'angry';

  @override
  String get aacHurt => 'hurt';

  @override
  String get aacLoud => 'loud';

  @override
  String get aacQuiet => 'quiet';

  @override
  String get feelingsTitle => 'Name how I feel';

  @override
  String get feelingsPrompt => 'Which of these is closest?';

  @override
  String get feelingsAgain => 'Name it again';

  @override
  String get feelingsRecorded => 'Recorded. Nothing else is required of you.';

  @override
  String get feelingsMightHelp => 'Sometimes one of these helps';

  @override
  String get feelingHeavy => 'Heavy';

  @override
  String get feelingTense => 'Wound up';

  @override
  String get feelingTired => 'Worn out';

  @override
  String get feelingBody => 'In my body';

  @override
  String get feelingOkay => 'All right';

  @override
  String get feelingSad => 'sad';

  @override
  String get feelingLonely => 'lonely';

  @override
  String get feelingEmpty => 'empty';

  @override
  String get feelingHurt => 'hurt';

  @override
  String get feelingAnxious => 'anxious';

  @override
  String get feelingAngry => 'angry';

  @override
  String get feelingOverwhelmed => 'overwhelmed';

  @override
  String get feelingScared => 'scared';

  @override
  String get feelingExhausted => 'exhausted';

  @override
  String get feelingSleepy => 'sleepy';

  @override
  String get feelingNumb => 'numb';

  @override
  String get feelingRestless => 'restless';

  @override
  String get feelingHungry => 'hungry';

  @override
  String get feelingThirsty => 'thirsty';

  @override
  String get feelingHot => 'too hot';

  @override
  String get feelingCold => 'too cold';

  @override
  String get feelingCalm => 'calm';

  @override
  String get feelingOkayWord => 'okay';

  @override
  String get feelingGrateful => 'grateful';

  @override
  String get feelingHopeful => 'hopeful';

  @override
  String get needWater => 'water';

  @override
  String get needRest => 'rest';

  @override
  String get needQuiet => 'quiet';

  @override
  String get needCompany => 'company';

  @override
  String get needAir => 'fresh air';

  @override
  String get needFood => 'food';

  @override
  String get needTalk => 'talk about it';

  @override
  String get needMove => 'move';

  @override
  String get routineTitle => 'My day';

  @override
  String get routineWake => 'wake up';

  @override
  String get routineWash => 'wash';

  @override
  String get routineBreakfast => 'breakfast';

  @override
  String get routineTeeth => 'brush teeth';

  @override
  String get routineOutside => 'go outside';

  @override
  String get routineDinner => 'dinner';

  @override
  String get routineBed => 'bedtime';

  @override
  String get routineGap => 'A quiet moment';

  @override
  String get routineDone => 'The day is done';

  @override
  String get routineDoneBody => 'Nothing else is expected of you today.';

  @override
  String get routineOptional => 'you may skip this one';

  @override
  String routineThen(String step) {
    return 'Then: $step';
  }

  @override
  String routineInMinutes(int minutes, String step) {
    return 'In $minutes min: $step';
  }

  @override
  String routineMinutesLeft(int minutes) {
    return '$minutes min left';
  }

  @override
  String get routineNoScore =>
      'No score, no streak. This is only a map of the day.';

  @override
  String get routineEdit => 'Edit the day';

  @override
  String get routineEditExplain =>
      'Set what time each part of the day starts. The strip shows the three steps around the current time. Turning a step off hides it without losing the time you picked, so you can turn it back on later.';

  @override
  String get routineNeedsOneStep =>
      'Keep at least one step. An empty day makes the strip say the day is over, even in the morning.';

  @override
  String get routineResetDefault => 'Back to the suggested day';

  @override
  String get routineResetExplain =>
      'Puts the day back to the one the app suggests. It is a suggestion, not a rule, and you can edit it again at any time.';

  @override
  String get helpTitle => 'Help me say it';

  @override
  String get documentScanLanguage => 'Which language is the page in?';

  @override
  String get languageArabic => 'Arabic';

  @override
  String get languageFrench => 'French';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageTurkish => 'Turkish';

  @override
  String get languageSpanish => 'Spanish';

  @override
  String get languageGerman => 'German';

  @override
  String get languagePersian => 'Persian';

  @override
  String get languageUrdu => 'Urdu';

  @override
  String get soundCues => 'Single sounds';

  @override
  String get soundCuesDesc =>
      'A bark, a whine, a purr when stroked. Off leaves the rest of the sound alone.';

  @override
  String get soundBodyLoop => 'The steady sound';

  @override
  String get soundBodyLoopDesc =>
      'Breathing and purring, running underneath. Off stops the drone and keeps the rest.';

  @override
  String playTimeLeft(int minutes) {
    return '$minutes min left';
  }

  @override
  String get playWarningFive =>
      'I\'m getting sleepy. Five minutes, then I need a nap.';

  @override
  String get playWarningOne => 'One minute. I\'ll lie down when it\'s time.';

  @override
  String get kidsBreatheTogether => 'Breathe with me';

  @override
  String get soundSpontaneous => 'No surprise sounds';

  @override
  String get soundSpontaneousDesc =>
      'Stops the animal barking on its own. Sounds you ask for still play.';

  @override
  String get motionAmount => 'How much the animal moves';

  @override
  String get motionNone => 'Still';

  @override
  String get motionHalf => 'Half';

  @override
  String get motionFull => 'Full';

  @override
  String get fixedRoomLight => 'Keep the room light still';

  @override
  String get fixedRoomLightDesc =>
      'Stops the window\'s light moving as the day passes.';

  @override
  String get emotionQuizTitle => 'What is the animal feeling';

  @override
  String get emotionQuizAsk => 'Look at the face. Which word fits';

  @override
  String get emotionQuizDone => 'That is today\'s question.';

  @override
  String get profileTitle => 'Sensory settings file';

  @override
  String get profileExplain =>
      'The settings you settled on are saved to a file you can keep. If you reinstall the app, or move to a new phone, restore the file and the app comes back the way your child knows it.';

  @override
  String get profileSave => 'Save settings to a file';

  @override
  String get profileRestore => 'Restore from a file';

  @override
  String get profileSaved => 'Saved. The file is here:';

  @override
  String get profileRestored => 'Settings restored.';

  @override
  String get profileExportFailed => 'Could not save the file.';

  @override
  String get profileImportFailed => 'Could not restore from that file.';

  @override
  String get profileWhatIsIncluded => 'What the file contains';

  @override
  String get profileContents =>
      'Motion, sounds, haptics, the room\'s light, and touch timing. It does not contain your child\'s pet, chat history, PIN or the time used today.';

  @override
  String get weeklyTitle => 'This week';

  @override
  String weeklyRange(Object from, Object to) {
    return '$from to $to';
  }

  @override
  String get weeklyEmpty => 'Nothing recorded this week.';

  @override
  String get weeklyDaysRecorded => 'Days with an entry';

  @override
  String get weeklyMoodsRecorded => 'Days with a mood';

  @override
  String get weeklyAverageMood => 'Average mood';

  @override
  String weeklyMoodValue(Object value, Object word) {
    return '$value ($word)';
  }

  @override
  String get weeklyCalmTools => 'Calm tools used';

  @override
  String get weeklyGoodThings => 'Good things written down';

  @override
  String get weeklyDays => 'Day by day';

  @override
  String weeklyGoodThingsCount(Object count) {
    return '$count good things';
  }

  @override
  String get weeklyNoAdvice =>
      'These are the numbers you recorded, nothing more. This app does not interpret them, score them, or advise you. Bring them to someone qualified if they would help.';

  @override
  String get weeklyBreathing => 'Breathing';

  @override
  String get brainSwapModels => 'Load a better model for long writing';

  @override
  String get brainSwapModelsDesc =>
      'When you ask for a story or a diary page, the app may switch to the largest model you have installed. Turn this off to keep the model you chose.';

  @override
  String get brainSwapModelsOff => 'Off: every task uses the model you chose.';

  @override
  String get documentMore => 'More';

  @override
  String get documentAsk => 'Ask about this document';

  @override
  String get documentAskHint => 'What do you want to know?';

  @override
  String get documentAskScope =>
      'The answer is written from a few pages of this document, and each sentence names the page it came from.';

  @override
  String documentNothingFound(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Nothing in these $count pages matches that.',
      one: 'Nothing in this page matches that.',
    );
    return '$_temp0';
  }

  @override
  String get documentNoModel =>
      'No model is installed, so this needs a moment. Download one from the model screen first.';

  @override
  String get documentToolFailed =>
      'That did not finish. The document is unchanged.';

  @override
  String get documentAnswerUnsourced =>
      'This answer does not name a page it read, so treat it as a guess rather than a quotation.';

  @override
  String documentAnswerPartial(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count matching pages did not fit, so the answer may be incomplete.',
      one: 'One matching page did not fit, so the answer may be incomplete.',
    );
    return '$_temp0';
  }

  @override
  String get documentAnswerPages => 'Pages the answer cites';

  @override
  String documentPageNumber(int number) {
    return 'Page $number';
  }

  @override
  String documentPagesRead(String pages) {
    return 'Read from pages: $pages';
  }

  @override
  String get documentSummarize => 'Summarise';

  @override
  String get documentTranslate => 'Translate';

  @override
  String get documentCompare => 'Compare with another';

  @override
  String get documentComparePick => 'Compare with which file?';

  @override
  String get documentCompareNeedTwo =>
      'Import a second version of this file to compare them.';

  @override
  String get documentCompareIdentical =>
      'The two documents are the same, line for line.';

  @override
  String documentCompareSummary(int added, int removed) {
    return '$added added, $removed removed';
  }

  @override
  String documentPartialRun(int done, int total) {
    return 'Finished $done of $total parts. The rest did not come back.';
  }

  @override
  String documentPageRange(String span) {
    return 'Pages $span';
  }

  @override
  String get documentTags => 'Tags';

  @override
  String get documentTagsHint => 'work, invoices, school';

  @override
  String get documentTagsHelp =>
      'Separate tags with a comma. They are for you to find things by; nothing else reads them.';

  @override
  String get documentFilterAll => 'All';

  @override
  String get documentNoTagMatch => 'No document has that tag.';

  @override
  String get companionMode => 'How the animal behaves';

  @override
  String get companionModeCompanion => 'Companion';

  @override
  String get companionModeWork => 'Work';

  @override
  String get companionModeCompanionDesc =>
      'It comes to you: it asks to play, greets you when you come back, and makes its own small noises.';

  @override
  String get companionModeWorkDesc =>
      'It waits for you: nothing happens unless you do something. It still answers every tap.';

  @override
  String get storiesTitle => 'What happens next';

  @override
  String get storiesIntro =>
      'A short story about something that is going to happen. The same words every time you read it.';

  @override
  String get storyTapToTurn => 'Tap the picture to turn the page';

  @override
  String get storyEnd => 'That is the end of the story.';

  @override
  String get storyClose => 'Close';

  @override
  String get storyBloodTest => 'A blood test';

  @override
  String get storyBloodTest1 => 'I go into a room with a grown-up.';

  @override
  String get storyBloodTest2 => 'I sit in a chair and put my arm out.';

  @override
  String get storyBloodTest3 =>
      'There is a small sharp feeling. It lasts a short time.';

  @override
  String get storyBloodTest4 =>
      'Then it is done and I have a plaster. I can go.';

  @override
  String get storyPlanChanged => 'When the plan changes';

  @override
  String get storyPlanChanged1 => 'I know what we are going to do today.';

  @override
  String get storyPlanChanged2 =>
      'Sometimes the plan changes. Nobody did anything wrong.';

  @override
  String get storyPlanChanged3 =>
      'I might feel upset. That feeling is allowed.';

  @override
  String get storyPlanChanged4 => 'A grown-up tells me what happens instead.';

  @override
  String get storyPlanChanged5 =>
      'Then we do the new thing, and I am still okay.';

  @override
  String get storyNewPlace => 'Going somewhere new';

  @override
  String get storyNewPlace1 => 'We go somewhere I have not been before.';

  @override
  String get storyNewPlace2 =>
      'It looks different. Different is not dangerous.';

  @override
  String get storyNewPlace3 => 'A person there says hello to me.';

  @override
  String get storyNewPlace4 => 'I wait. Waiting is boring, and it ends.';

  @override
  String get storyNewPlace5 =>
      'Then I can look around. I bring something I like.';

  @override
  String get storyMyTurn => 'Waiting for my turn';

  @override
  String get storyMyTurn1 => 'Someone else is having a turn.';

  @override
  String get storyMyTurn2 => 'I want it to be my turn now. I can say that.';

  @override
  String get storyMyTurn3 => 'I watch, and I wait.';

  @override
  String get storyMyTurn4 => 'Then it is my turn.';

  @override
  String storyCardCount(int count) {
    return '$count cards';
  }

  @override
  String get diaryTemplateReason =>
      'This page is written from a template. None of the models installed on this phone can write long text — install a larger one from the brain screen.';

  @override
  String get naturalVoiceTitle => 'Natural Arabic voice';

  @override
  String get naturalVoiceDesc =>
      'Speech made on the device, closer to a person than the phone voice. One 123 MB download covers Arabic, English and 29 more languages.';

  @override
  String get naturalVoiceOn => 'On — the pet uses the natural voice';

  @override
  String get naturalVoiceOff => 'Off — the pet uses the phone voice';

  @override
  String get naturalVoiceInstall => 'Install natural voice';

  @override
  String get naturalVoiceInstalling => 'Installing the voice…';

  @override
  String naturalVoiceInstallingPercent(int percent) {
    return 'Installing the voice… $percent%';
  }

  @override
  String get voiceBackupExport => 'Export voice backup';

  @override
  String get voiceBackupExportDesc =>
      'Save the downloaded voice files (123 MB) to a file you keep';

  @override
  String get voiceBackupImport => 'Import voice backup';

  @override
  String get voiceBackupImportDesc =>
      'Restore the voice from a backup file — no download needed';

  @override
  String get voiceBackupSaved => 'Voice backup saved';

  @override
  String get voiceBackupRestored => 'Voice restored from backup';

  @override
  String get voiceBackupFailed =>
      'Voice backup did not work. Nothing was changed.';

  @override
  String get naturalVoiceFailed =>
      'Could not install the voice. The pet still speaks with the phone voice.';

  @override
  String get piperVoiceTitle => 'Fast voice for chat';

  @override
  String get piperVoiceArTitle => 'Fast Arabic voice';

  @override
  String get piperVoiceEnTitle => 'Fast English voice';

  @override
  String get piperVoiceDesc =>
      'A lighter voice that starts speaking almost as soon as chat text appears, with no long pauses at commas. The natural voice still speaks every other line. One 67 MB download per language.';

  @override
  String get piperVoiceOn => 'On — chat replies use the fast voice';

  @override
  String get piperVoiceOff => 'Off — chat replies use the natural voice';

  @override
  String get piperVoiceInstalling => 'Installing the fast voice…';

  @override
  String piperVoiceInstallingPercent(int percent) {
    return 'Installing the fast voice… $percent%';
  }

  @override
  String get piperVoiceFailed =>
      'Could not install the fast voice. The pet still speaks as before.';

  @override
  String get piperVoiceFromFile => 'Install from a file';

  @override
  String get piperVoiceRemove => 'Remove fast voice';

  @override
  String get naturalVoiceNote =>
      'The pet\'s speech is generated by a model on this device.';

  @override
  String get helpUnderstandTitle => 'Help me understand';

  @override
  String get legalSpeechTitle => 'The pet voice';

  @override
  String get legalSpeechBody =>
      'The pet\'s speech is generated by a model, not recorded from a person. By default it uses your phone\'s voice. If you install the optional natural Arabic voice, a model on this device generates the speech; nothing is sent away.';

  @override
  String get navHome => 'Home';

  @override
  String get navTalk => 'Talk';

  @override
  String get navCalm => 'Calm';

  @override
  String get navDay => 'My day';

  @override
  String get navMore => 'More';

  @override
  String get calmIntro =>
      'Tools for right now. Each one is a single screen, and nothing in it is required of you.';

  @override
  String get calmNowSection => 'Right now';

  @override
  String get calmSensesSection => 'My senses';

  @override
  String get moreTitle => 'More';

  @override
  String get moreAppSection => 'The app';

  @override
  String get moreInfoSection => 'Information';

  @override
  String get moreWardrobeDesc => 'Hats, collars and coats.';

  @override
  String get moreWeeklyDesc => 'The numbers you recorded this week.';

  @override
  String get moreMedicineDesc =>
      'Your medicine times, and whether you took each dose.';

  @override
  String get settingsSubtitle =>
      'Language, sound, kids mode, data and the parent PIN.';

  @override
  String get speakLanguageTitle => 'The language the pet speaks';

  @override
  String get speakLanguageAuto => 'Follow the app language';

  @override
  String get speakLanguageDesc =>
      'The downloaded voice speaks 31 languages. Pick one, or let it follow the app. A language the downloaded voice does not speak is read by the phone voice instead.';

  @override
  String get speakLanguageFallback =>
      'Not in the downloaded voice. The phone voice reads it.';

  @override
  String get speakLanguageInterfaceNote =>
      'The menus are Arabic and English. The pet can still speak any language in this list.';

  @override
  String get speakLanguageAutoHint =>
      'Follows the app language, so an Arabic app gets an Arabic pet.';

  @override
  String get speakLanguageMore => 'More languages';

  @override
  String get introTitle => 'What AnimAi can do';

  @override
  String get introSubtitle => 'Four short pages. Skip any time.';

  @override
  String get introNext => 'Next';

  @override
  String get introSkip => 'Skip';

  @override
  String get introDone => 'Start';

  @override
  String get introCard1Title => 'A pet that talks';

  @override
  String get introCard1Body =>
      'Speak to AnimAi in Arabic or English. It answers in a natural voice in 31 languages.';

  @override
  String get introCard2Title => 'It remembers your day';

  @override
  String get introCard2Body =>
      'A diary, sealed letters you open after 30 days, and answers about water, steps and reminders from this phone.';

  @override
  String get introCard3Title => 'Play and calm';

  @override
  String get introCard3Body =>
      'Three games with no timer or score. A Calm tab, a shared walk, and a weekly report for a parent.';

  @override
  String get introCard4Title => 'Private by design';

  @override
  String get introCard4Body =>
      'Kids mode is PIN-gated and ad-free. Chat, photos and letters stay on this device. No account.';

  @override
  String get introReopen => 'How AnimAi works';

  @override
  String get storeLinkTitle => 'Get AnimAi on Google Play';

  @override
  String get storeLinkBody => 'Open, copy or scan to share the app link.';

  @override
  String get storeLinkCopy => 'Copy link';

  @override
  String get storeLinkCopied => 'Link copied';

  @override
  String get storeLinkOpen => 'Open store page';

  @override
  String get storeLinkUnavailable => 'Store link is not configured yet.';

  @override
  String get trialTitle => 'Try AnimAi+ free for 21 days';

  @override
  String get trialBody =>
      'Every feature is open during the trial. After 21 days, AnimAi+ keeps no ads, the downloaded brain and the whole wardrobe. The pet, chat and diary stay free.';

  @override
  String get trialBadge => 'Free trial · 21 days';

  @override
  String trialRemaining(int days) {
    return '$days days of trial left';
  }

  @override
  String get trialEnded => 'Trial ended';

  @override
  String get premiumLimitsTitle => 'What AnimAi+ adds';

  @override
  String get premiumLimitBrain => 'The downloaded brain, with better answers';

  @override
  String get premiumLimitWardrobe => 'The whole wardrobe, not a few pieces';

  @override
  String get premiumLimitAds => 'No ads at all';

  @override
  String get premiumNeverLocked =>
      'Never behind this: the pet, chat, memory, letters, the diary, the natural voice, kids mode, calm, and every reminder.';

  @override
  String get premiumNotNow => 'Not now';

  @override
  String get premiumSeePlans => 'See the plans';

  @override
  String get premiumLimitSheetTitle => 'That needs AnimAi+';

  @override
  String premiumLimitSheetBody(String feature) {
    return '$feature is part of AnimAi+. Everything you already have stays exactly as it is.';
  }

  @override
  String get careDiary => 'Diary';

  @override
  String get careFocus => 'Focus';

  @override
  String get companionModeAdult => 'Adult';

  @override
  String get companionModeAdultDesc =>
      'A grown-up row: food and water first, then your files, the diary page and a focus timer.';

  @override
  String get documentListen => 'Read aloud';

  @override
  String get documentListenStop => 'Stop reading';

  @override
  String get brainWhereUsed => 'Where the app uses it';

  @override
  String get brainWhereUsedBody =>
      'Chat replies, one-line reactions, and the wording of daily summaries. Nothing here runs on a server.';

  @override
  String get brainWhereUsedLongForm =>
      'Also writes diary pages and bedtime stories, which need sentences that still refer to each other by the last one.';

  @override
  String brainRuntime(String runtime, String params) {
    return 'Runtime: $runtime · $params parameters';
  }

  @override
  String get brainMemoryTitle => 'Memory brain';

  @override
  String get brainMemoryBody =>
      'A second kind of brain. It does not write sentences; it turns them into points, so it can find what you meant even when you use different words. Runs fully on this phone.';

  @override
  String get brainMemoryNotInstalled =>
      'Not installed. Until it is, the pet remembers by matching words, which misses paraphrases.';

  @override
  String brainMemoryInstalled(int lines, int dimensions) {
    return 'Working: $lines remembered lines, $dimensions dimensions.';
  }

  @override
  String get brainMemoryInstall => 'Install memory brain';

  @override
  String get brainMemoryDelete => 'Remove memory brain';

  @override
  String get brainMemoryDeleteConfirm =>
      'Remove the memory brain? Remembered lines stay on the device but stop being searchable by meaning.';

  @override
  String get brainMemoryTokenTitle => 'Hugging Face token needed';

  @override
  String get brainMemoryTokenBody =>
      'EmbeddingGemma is a gated model: the download needs a free Hugging Face account and an access token with the Gemma licence accepted. The token is used for this download only and is not stored.';

  @override
  String get brainMemoryTokenField => 'Access token (hf_…)';

  @override
  String get brainMemoryUse => 'Download';

  @override
  String get brainMemoryUnavailable =>
      'This brain could not be loaded on this device.';

  @override
  String get medicineTitle => 'Medicines';

  @override
  String get medicineIntro =>
      'The times you entered. The app only reminds: it does not suggest a dose and does not know what the medicine is.';

  @override
  String get medicineEmpty => 'No medicines yet.';

  @override
  String get medicineAdd => 'Add a medicine';

  @override
  String get medicineName => 'Name';

  @override
  String get medicineNameHint => 'For example: blood pressure pill';

  @override
  String get medicineTimes => 'Times';

  @override
  String get medicineAddTime => 'Add a time';

  @override
  String get medicineEveryHours => 'Every how many hours';

  @override
  String get medicineRemaining => 'Amount left';

  @override
  String get medicineRemainingHint => 'Leave empty if you do not track it';

  @override
  String get medicineNextDose => 'Next dose';

  @override
  String get medicineNoDose => 'No time';

  @override
  String get medicineTaken => 'Took it';

  @override
  String get medicineUndo => 'Undo';

  @override
  String get medicineTakenAt => 'Taken';

  @override
  String get medicineMissed => 'Doses missed in 24 hours';

  @override
  String get medicineNoneMissed => 'No dose missed in 24 hours.';

  @override
  String get medicineSupplyLow => 'Running low';

  @override
  String get medicineRunsOut => 'Runs out on';

  @override
  String get medicineDelete => 'Delete';

  @override
  String get medicineDeleteConfirm => 'Delete this medicine and its schedule?';

  @override
  String get medicineSave => 'Save';

  @override
  String get medicineCancel => 'Cancel';

  @override
  String get medicineNeedsTime => 'Add at least one time.';

  @override
  String get medicineNeedsName => 'Enter a name.';

  @override
  String get medicineScheduleDaily => 'At fixed times';

  @override
  String get medicineScheduleHourly => 'Every number of hours';

  @override
  String get medicineDisclosure =>
      'This is a reminder, not a medical device. Follow your prescription.';

  @override
  String medicineNotifTitle(Object name) {
    return 'Medicine time: $name';
  }

  @override
  String get medicineNotifBody =>
      'Your dose is due. Open the app to record it.';

  @override
  String get invoiceConfirmTitle => 'Check the numbers';

  @override
  String get invoiceConfirmIntro =>
      'These numbers were read from a photo, so each one may be wrong. Fix anything that does not match the paper before confirming.';

  @override
  String get invoiceLines => 'Lines';

  @override
  String get invoiceAddLine => 'Add a line';

  @override
  String get invoiceLineLabel => 'What it says';

  @override
  String get invoiceLineAmount => 'Amount';

  @override
  String get invoiceLineKind => 'What this line is';

  @override
  String get invoiceLineDelete => 'Remove this line';

  @override
  String get invoiceCurrency => 'Currency (optional)';

  @override
  String get invoicePrintedTotal => 'Total on the receipt';

  @override
  String get invoicePrintedTotalHint =>
      'Leave empty if the receipt has no total';

  @override
  String get invoiceItemsSum => 'Items';

  @override
  String get invoiceTaxSum => 'Tax';

  @override
  String get invoiceDiscountSum => 'Discount';

  @override
  String get invoiceExpectedTotal => 'Adds up to';

  @override
  String get invoiceDeclaredTotal => 'Printed total';

  @override
  String get invoiceMatches => 'The lines agree with the printed total.';

  @override
  String invoiceOverBy(Object amount) {
    return 'The receipt charges $amount more than its lines add up to.';
  }

  @override
  String invoiceUnderBy(Object amount) {
    return 'The receipt charges $amount less than its lines add up to.';
  }

  @override
  String get invoiceNoTotal =>
      'No total was found, so there is nothing to check against. Add it above if the receipt has one.';

  @override
  String get invoiceCannotKnow =>
      'The app only adds what you confirmed. It does not know tax rates, prices, or whether a discount was meant.';

  @override
  String get invoiceDiscard => 'Discard';

  @override
  String get invoiceConfirmAction => 'Confirm these numbers';

  @override
  String get invoiceKindItem => 'Purchase';

  @override
  String get invoiceKindSubtotal => 'Subtotal';

  @override
  String get invoiceKindTax => 'Tax';

  @override
  String get invoiceKindDiscount => 'Discount';

  @override
  String get invoiceKindTotal => 'Total';

  @override
  String get invoiceKindOther => 'Not part of the sum';

  @override
  String get invoiceRowAction => 'Check a receipt';

  @override
  String get invoiceRowDesc =>
      'Photograph a receipt and check its arithmetic. Every number is confirmed by you first.';

  @override
  String get invoiceCameraFailed =>
      'The camera did not return a photo. Try again, or check that the app may use the camera.';

  @override
  String get documentOtherScript => 'This looks like another script';

  @override
  String documentOtherScriptBody(String found, String chosen) {
    return 'The letters on this page look like $found, but it was read as $chosen. Reading a page in the wrong script does not produce obvious garbage; it produces different words that look right. Read it again with $found?';
  }

  @override
  String get documentKeepReading => 'Keep this reading';

  @override
  String get documentReadAgain => 'Read it again';

  @override
  String get translateTitle => 'Translate';

  @override
  String get translateSubtitle =>
      'Paste or type text and translate it on the phone.';

  @override
  String get translateFrom => 'From';

  @override
  String get translateTo => 'To';

  @override
  String get translateSameLanguage =>
      'Both sides are the same language. Pick a different one.';

  @override
  String get translateAction => 'Translate';

  @override
  String get translateClear => 'Clear';

  @override
  String get translateInputHint => 'Text to translate';

  @override
  String get translatePackNote =>
      'Your words are translated on the phone and never sent anywhere. The first time you use a language, Google\'s language pack is downloaded once, about 30 MB each way.';

  @override
  String get translatePackAskTitle => 'Download the language pack?';

  @override
  String translatePackAskBody(String from, String to) {
    return 'Translating $from to $to needs Google\'s on-device pack for one or both languages, about 30 MB each. It is downloaded once and then used offline. Your text is not sent.';
  }

  @override
  String get translatePackDownload => 'Download';

  @override
  String get translatePackWait => 'Waiting for a connection';

  @override
  String get translatePackMissing =>
      'No translation yet: a language pack still has to be downloaded.';

  @override
  String get translatePackFailed =>
      'The pack could not be downloaded. Check your connection and try again.';

  @override
  String get translateUnchanged =>
      'The phone returned the text unchanged, which means it could not translate this. Try a shorter piece.';

  @override
  String get translateUnsupported => 'One of those languages is not offered.';

  @override
  String get translateFailed =>
      'The translation did not finish. Try again, or a shorter piece.';

  @override
  String translatePartial(int done, int total) {
    return '$done of $total parts translated. The rest could not be.';
  }

  @override
  String get translateEmptyInput => 'There is nothing to translate yet.';

  @override
  String get translateResultTitle => 'Translation';

  @override
  String get translateRowAction => 'Translate text';

  @override
  String translateRowDesc(int count) {
    return 'Between $count languages, on the phone, with no text leaving it.';
  }

  @override
  String get translatePackWaitWifi =>
      'The language pack is waiting for Wi-Fi. You can let it download on mobile data instead.';

  @override
  String get translatePackUseDataTitle => 'Download on mobile data?';

  @override
  String get translatePackUseDataBody =>
      'The pack is about 30 MB and this is your mobile data, not Wi-Fi. It is downloaded once.';

  @override
  String get translatePackUseData => 'Use mobile data';
}
