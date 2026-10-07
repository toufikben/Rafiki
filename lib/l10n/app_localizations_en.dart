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
      'This removes the local pet and cannot be undone.';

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
}
