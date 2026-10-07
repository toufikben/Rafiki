import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
      : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
    delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('en')
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'AnimAi'**
  String get appTitle;

  /// No description provided for @chooseCompanion.
  ///
  /// In en, this message translates to:
  /// **'Choose your companion'**
  String get chooseCompanion;

  /// No description provided for @giveName.
  ///
  /// In en, this message translates to:
  /// **'Give them a name...'**
  String get giveName;

  /// No description provided for @petName.
  ///
  /// In en, this message translates to:
  /// **'Pet name'**
  String get petName;

  /// No description provided for @nameRequired.
  ///
  /// In en, this message translates to:
  /// **'Please give them a name'**
  String get nameRequired;

  /// No description provided for @start.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get start;

  /// No description provided for @feed.
  ///
  /// In en, this message translates to:
  /// **'Feed'**
  String get feed;

  /// No description provided for @play.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get play;

  /// No description provided for @pet.
  ///
  /// In en, this message translates to:
  /// **'Pet'**
  String get pet;

  /// No description provided for @clean.
  ///
  /// In en, this message translates to:
  /// **'Clean'**
  String get clean;

  /// No description provided for @drink.
  ///
  /// In en, this message translates to:
  /// **'Drink'**
  String get drink;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @languageSystem.
  ///
  /// In en, this message translates to:
  /// **'Follow system'**
  String get languageSystem;

  /// No description provided for @soundEffects.
  ///
  /// In en, this message translates to:
  /// **'Sound Effects'**
  String get soundEffects;

  /// No description provided for @soundEffectsDesc.
  ///
  /// In en, this message translates to:
  /// **'Play pet sounds on interaction'**
  String get soundEffectsDesc;

  /// No description provided for @floatingPet.
  ///
  /// In en, this message translates to:
  /// **'Floating Pet'**
  String get floatingPet;

  /// No description provided for @floatingPetDesc.
  ///
  /// In en, this message translates to:
  /// **'Show your pet on top of other apps'**
  String get floatingPetDesc;

  /// No description provided for @floatingPetPermission.
  ///
  /// In en, this message translates to:
  /// **'Permission required to show floating pet'**
  String get floatingPetPermission;

  /// No description provided for @deleteAllData.
  ///
  /// In en, this message translates to:
  /// **'Delete All Data'**
  String get deleteAllData;

  /// No description provided for @deleteAllDataDesc.
  ///
  /// In en, this message translates to:
  /// **'This removes the local pet and cannot be undone.'**
  String get deleteAllDataDesc;

  /// No description provided for @deleteWarning.
  ///
  /// In en, this message translates to:
  /// **'This cannot be undone'**
  String get deleteWarning;

  /// No description provided for @privacyPolicy.
  ///
  /// In en, this message translates to:
  /// **'Privacy Policy'**
  String get privacyPolicy;

  /// No description provided for @privacyDescription.
  ///
  /// In en, this message translates to:
  /// **'All data stays on your device'**
  String get privacyDescription;

  /// No description provided for @version.
  ///
  /// In en, this message translates to:
  /// **'Version'**
  String get version;

  /// No description provided for @diagnostics.
  ///
  /// In en, this message translates to:
  /// **'Diagnostics'**
  String get diagnostics;

  /// No description provided for @diagnosticsDesc.
  ///
  /// In en, this message translates to:
  /// **'Copyable on-device report for bug reports'**
  String get diagnosticsDesc;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @confirmDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete everything?'**
  String get confirmDelete;

  /// No description provided for @confirmDeleteBody.
  ///
  /// In en, this message translates to:
  /// **'Your pet and all memories will be permanently deleted.'**
  String get confirmDeleteBody;

  /// No description provided for @missesYou.
  ///
  /// In en, this message translates to:
  /// **'{name} misses you'**
  String missesYou(Object name);

  /// No description provided for @comeBackSoon.
  ///
  /// In en, this message translates to:
  /// **'Come back soon, I will wait'**
  String get comeBackSoon;

  /// No description provided for @grewUp.
  ///
  /// In en, this message translates to:
  /// **'{name} grew up!'**
  String grewUp(Object name);

  /// No description provided for @lookHowBig.
  ///
  /// In en, this message translates to:
  /// **'Look how big they are now'**
  String get lookHowBig;

  /// No description provided for @chatLocally.
  ///
  /// In en, this message translates to:
  /// **'Chat locally'**
  String get chatLocally;

  /// No description provided for @manualTestControls.
  ///
  /// In en, this message translates to:
  /// **'Manual test controls'**
  String get manualTestControls;

  /// No description provided for @localPetChat.
  ///
  /// In en, this message translates to:
  /// **'Local pet chat'**
  String get localPetChat;

  /// No description provided for @chatHint.
  ///
  /// In en, this message translates to:
  /// **'Talk to your pet...'**
  String get chatHint;

  /// No description provided for @chatEmpty.
  ///
  /// In en, this message translates to:
  /// **'Say hello to your pet to begin.'**
  String get chatEmpty;

  /// No description provided for @sendMessage.
  ///
  /// In en, this message translates to:
  /// **'Send message'**
  String get sendMessage;

  /// No description provided for @stopResponse.
  ///
  /// In en, this message translates to:
  /// **'Stop response'**
  String get stopResponse;

  /// No description provided for @hudUnknown.
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get hudUnknown;

  /// No description provided for @localAiModel.
  ///
  /// In en, this message translates to:
  /// **'Local AI model'**
  String get localAiModel;

  /// No description provided for @fastGpuInference.
  ///
  /// In en, this message translates to:
  /// **'Fast GPU inference'**
  String get fastGpuInference;

  /// No description provided for @fastGpuInferenceDesc.
  ///
  /// In en, this message translates to:
  /// **'Uses the GPU when supported; it can crash on some graphics drivers. Takes effect on the next chat message.'**
  String get fastGpuInferenceDesc;

  /// No description provided for @activeModel.
  ///
  /// In en, this message translates to:
  /// **'Active model'**
  String get activeModel;

  /// No description provided for @none.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get none;

  /// No description provided for @unavailable.
  ///
  /// In en, this message translates to:
  /// **'Unavailable'**
  String get unavailable;

  /// No description provided for @installedModels.
  ///
  /// In en, this message translates to:
  /// **'Installed models'**
  String get installedModels;

  /// No description provided for @noModelInstalled.
  ///
  /// In en, this message translates to:
  /// **'No local model installed.'**
  String get noModelInstalled;

  /// No description provided for @modelStorageUsed.
  ///
  /// In en, this message translates to:
  /// **'Model storage currently used'**
  String get modelStorageUsed;

  /// No description provided for @chooseLocalModel.
  ///
  /// In en, this message translates to:
  /// **'Choose local .litertlm file'**
  String get chooseLocalModel;

  /// No description provided for @installLocalFile.
  ///
  /// In en, this message translates to:
  /// **'Install local file'**
  String get installLocalFile;

  /// No description provided for @modelUrl.
  ///
  /// In en, this message translates to:
  /// **'Model URL'**
  String get modelUrl;

  /// No description provided for @linkModel.
  ///
  /// In en, this message translates to:
  /// **'Link'**
  String get linkModel;

  /// No description provided for @download.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get download;

  /// No description provided for @downloadAndInstall.
  ///
  /// In en, this message translates to:
  /// **'Download and install'**
  String get downloadAndInstall;

  /// No description provided for @cancelInstallation.
  ///
  /// In en, this message translates to:
  /// **'Cancel installation'**
  String get cancelInstallation;

  /// No description provided for @confirmModelDownload.
  ///
  /// In en, this message translates to:
  /// **'Confirm model download'**
  String get confirmModelDownload;

  /// No description provided for @estimatedDownloadSize.
  ///
  /// In en, this message translates to:
  /// **'Estimated download size'**
  String get estimatedDownloadSize;

  /// No description provided for @unknownDownloadSize.
  ///
  /// In en, this message translates to:
  /// **'Unknown (server did not provide Content-Length)'**
  String get unknownDownloadSize;

  /// No description provided for @deleteModel.
  ///
  /// In en, this message translates to:
  /// **'Delete model'**
  String get deleteModel;

  /// No description provided for @sharedModelVault.
  ///
  /// In en, this message translates to:
  /// **'Shared model vault (survives app reinstall)'**
  String get sharedModelVault;

  /// No description provided for @saveSharedCopy.
  ///
  /// In en, this message translates to:
  /// **'Save a shared copy (survives reinstall)'**
  String get saveSharedCopy;

  /// No description provided for @deleteVaultCopy.
  ///
  /// In en, this message translates to:
  /// **'Delete vault copy'**
  String get deleteVaultCopy;

  /// No description provided for @vaultEmpty.
  ///
  /// In en, this message translates to:
  /// **'Vault is empty.'**
  String get vaultEmpty;

  /// No description provided for @vaultExportNote.
  ///
  /// In en, this message translates to:
  /// **'Exported copies stay in Download/RafiqModels. Android deletes nothing there on uninstall - remove copies explicitly if needed.'**
  String get vaultExportNote;

  /// No description provided for @vaultReinstallHint.
  ///
  /// In en, this message translates to:
  /// **'After reinstall, link one instead of downloading it again.'**
  String get vaultReinstallHint;

  /// No description provided for @copyReport.
  ///
  /// In en, this message translates to:
  /// **'Copy report'**
  String get copyReport;

  /// No description provided for @copyFullReport.
  ///
  /// In en, this message translates to:
  /// **'Copy full report'**
  String get copyFullReport;

  /// No description provided for @clear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get clear;

  /// No description provided for @diagnosticsCleared.
  ///
  /// In en, this message translates to:
  /// **'Diagnostics cleared.'**
  String get diagnosticsCleared;

  /// No description provided for @diagnosticsCopied.
  ///
  /// In en, this message translates to:
  /// **'Report copied - paste it to the developer.'**
  String get diagnosticsCopied;

  /// No description provided for @diagnosticsBuild.
  ///
  /// In en, this message translates to:
  /// **'Build'**
  String get diagnosticsBuild;

  /// No description provided for @diagnosticsModel.
  ///
  /// In en, this message translates to:
  /// **'Model'**
  String get diagnosticsModel;

  /// No description provided for @lastFrameworkError.
  ///
  /// In en, this message translates to:
  /// **'Last framework error'**
  String get lastFrameworkError;

  /// No description provided for @diagnosticsIntro.
  ///
  /// In en, this message translates to:
  /// **'Copy this report after reproducing a bug and paste it to the developer.'**
  String get diagnosticsIntro;

  /// No description provided for @diagnosticsEvents.
  ///
  /// In en, this message translates to:
  /// **'Events ({count})'**
  String diagnosticsEvents(Object count);

  /// No description provided for @localAiModelDesc.
  ///
  /// In en, this message translates to:
  /// **'Install a selected .litertlm model; nothing downloads automatically'**
  String get localAiModelDesc;

  /// No description provided for @modelDialogIntro.
  ///
  /// In en, this message translates to:
  /// **'Models stay on this device. Choose an explicit local file or URL to install.'**
  String get modelDialogIntro;

  /// No description provided for @storageLine.
  ///
  /// In en, this message translates to:
  /// **'Storage: {value}'**
  String storageLine(Object value);

  /// No description provided for @storageSummary.
  ///
  /// In en, this message translates to:
  /// **'{size} MB in {count} file(s)'**
  String storageSummary(Object count, Object size);

  /// No description provided for @activeModelLine.
  ///
  /// In en, this message translates to:
  /// **'Active model: {model}'**
  String activeModelLine(Object model);

  /// No description provided for @recommendedDefault.
  ///
  /// In en, this message translates to:
  /// **'Recommended default (best quality): {label} (~{size} MB). No model is bundled or downloaded automatically; verify the license of any file you install.'**
  String recommendedDefault(Object label, Object size);

  /// No description provided for @oneTapDownloadsNote.
  ///
  /// In en, this message translates to:
  /// **'One-tap verified downloads (same confirmation and Wi-Fi warning apply):'**
  String get oneTapDownloadsNote;

  /// No description provided for @modelDiskWarning.
  ///
  /// In en, this message translates to:
  /// **'Large models may use significant storage and mobile data. Wi-Fi is recommended.'**
  String get modelDiskWarning;

  /// No description provided for @confirmDownloadBody.
  ///
  /// In en, this message translates to:
  /// **'This action downloads model data to this device. Wi-Fi is recommended; mobile data and additional storage may be used.'**
  String get confirmDownloadBody;

  /// No description provided for @defaultModelFile.
  ///
  /// In en, this message translates to:
  /// **'LiteRT-LM model'**
  String get defaultModelFile;

  /// No description provided for @progressPercent.
  ///
  /// In en, this message translates to:
  /// **'Progress: {percent}%'**
  String progressPercent(Object percent);

  /// No description provided for @onboardingPrivacyNote.
  ///
  /// In en, this message translates to:
  /// **'Privacy: all data stays on this device. Read the privacy policy and terms.'**
  String get onboardingPrivacyNote;

  /// No description provided for @speciesCat.
  ///
  /// In en, this message translates to:
  /// **'Cat'**
  String get speciesCat;

  /// No description provided for @speciesDog.
  ///
  /// In en, this message translates to:
  /// **'Dog'**
  String get speciesDog;

  /// No description provided for @speciesBunny.
  ///
  /// In en, this message translates to:
  /// **'Rabbit'**
  String get speciesBunny;

  /// No description provided for @chooseSpecies.
  ///
  /// In en, this message translates to:
  /// **'Choose {name}'**
  String chooseSpecies(Object name);

  /// No description provided for @chatOfflineNote.
  ///
  /// In en, this message translates to:
  /// **'On-device only. Works offline; replies improve when a local model is installed from Settings.'**
  String get chatOfflineNote;

  /// No description provided for @statPercent.
  ///
  /// In en, this message translates to:
  /// **'{percent} percent'**
  String statPercent(Object percent);

  /// No description provided for @hudMood.
  ///
  /// In en, this message translates to:
  /// **'Mood: {mood}'**
  String hudMood(Object mood);

  /// No description provided for @hudMotion.
  ///
  /// In en, this message translates to:
  /// **'Motion: {motion}'**
  String hudMotion(Object motion);

  /// No description provided for @behaviorIdle.
  ///
  /// In en, this message translates to:
  /// **'Resting'**
  String get behaviorIdle;

  /// No description provided for @behaviorWalking.
  ///
  /// In en, this message translates to:
  /// **'Walking'**
  String get behaviorWalking;

  /// No description provided for @behaviorRunning.
  ///
  /// In en, this message translates to:
  /// **'Running'**
  String get behaviorRunning;

  /// No description provided for @behaviorSleeping.
  ///
  /// In en, this message translates to:
  /// **'Sleeping'**
  String get behaviorSleeping;

  /// No description provided for @behaviorEating.
  ///
  /// In en, this message translates to:
  /// **'Eating'**
  String get behaviorEating;

  /// No description provided for @behaviorPlaying.
  ///
  /// In en, this message translates to:
  /// **'Playing'**
  String get behaviorPlaying;

  /// No description provided for @behaviorFollowingCursor.
  ///
  /// In en, this message translates to:
  /// **'Following your finger'**
  String get behaviorFollowingCursor;

  /// No description provided for @behaviorHiding.
  ///
  /// In en, this message translates to:
  /// **'Hiding'**
  String get behaviorHiding;

  /// No description provided for @behaviorBegging.
  ///
  /// In en, this message translates to:
  /// **'Begging'**
  String get behaviorBegging;

  /// No description provided for @behaviorCelebrating.
  ///
  /// In en, this message translates to:
  /// **'Celebrating'**
  String get behaviorCelebrating;

  /// No description provided for @moodNeutral.
  ///
  /// In en, this message translates to:
  /// **'Neutral'**
  String get moodNeutral;

  /// No description provided for @moodHappy.
  ///
  /// In en, this message translates to:
  /// **'Happy'**
  String get moodHappy;

  /// No description provided for @moodExcited.
  ///
  /// In en, this message translates to:
  /// **'Excited'**
  String get moodExcited;

  /// No description provided for @moodSad.
  ///
  /// In en, this message translates to:
  /// **'Sad'**
  String get moodSad;

  /// No description provided for @moodSleepy.
  ///
  /// In en, this message translates to:
  /// **'Sleepy'**
  String get moodSleepy;

  /// No description provided for @moodHungry.
  ///
  /// In en, this message translates to:
  /// **'Hungry'**
  String get moodHungry;

  /// No description provided for @moodLonely.
  ///
  /// In en, this message translates to:
  /// **'Lonely'**
  String get moodLonely;

  /// No description provided for @moodStressed.
  ///
  /// In en, this message translates to:
  /// **'Stressed'**
  String get moodStressed;

  /// No description provided for @remarkHungry.
  ///
  /// In en, this message translates to:
  /// **'{name} looks at the empty bowl: is it dinner time already?'**
  String remarkHungry(Object name);

  /// No description provided for @remarkThirsty.
  ///
  /// In en, this message translates to:
  /// **'{name} pants softly: a little water, please?'**
  String remarkThirsty(Object name);

  /// No description provided for @remarkTired.
  ///
  /// In en, this message translates to:
  /// **'{name} yawns: five minutes of sleep and I am lively again.'**
  String remarkTired(Object name);

  /// No description provided for @remarkLonely.
  ///
  /// In en, this message translates to:
  /// **'{name} comes closer: you left me alone for a long time.'**
  String remarkLonely(Object name);

  /// No description provided for @remarkPlayful.
  ///
  /// In en, this message translates to:
  /// **'{name} jumps in place: let us play!'**
  String remarkPlayful(Object name);

  /// No description provided for @remarkContent.
  ///
  /// In en, this message translates to:
  /// **'{name} is happy just sitting next to you.'**
  String remarkContent(Object name);

  /// No description provided for @remarkJokeOne.
  ///
  /// In en, this message translates to:
  /// **'{name} says: why is a dog afraid of a computer? It is full of mice!'**
  String remarkJokeOne(Object name);

  /// No description provided for @remarkJokeTwo.
  ///
  /// In en, this message translates to:
  /// **'{name} says: what did the pen tell the paper? Forgive me, I never stop writing!'**
  String remarkJokeTwo(Object name);

  /// No description provided for @remarkJokeThree.
  ///
  /// In en, this message translates to:
  /// **'{name} says: why does the night go to bed so early? It finished its homework!'**
  String remarkJokeThree(Object name);

  /// No description provided for @remarkJokeFour.
  ///
  /// In en, this message translates to:
  /// **'{name} says: what walks without any legs? The rain... and I hate getting wet!'**
  String remarkJokeFour(Object name);

  /// No description provided for @reactionGreetWarmOne.
  ///
  /// In en, this message translates to:
  /// **'{name} runs over and rubs against you.'**
  String reactionGreetWarmOne(Object name);

  /// No description provided for @reactionGreetWarmTwo.
  ///
  /// In en, this message translates to:
  /// **'{name} chirps happily: I missed you!'**
  String reactionGreetWarmTwo(Object name);

  /// No description provided for @reactionGreetWarmThree.
  ///
  /// In en, this message translates to:
  /// **'{name} looks up at you with bright eyes.'**
  String reactionGreetWarmThree(Object name);

  /// No description provided for @reactionGreetShyOne.
  ///
  /// In en, this message translates to:
  /// **'{name} watches you carefully from nearby.'**
  String reactionGreetShyOne(Object name);

  /// No description provided for @reactionGreetShyTwo.
  ///
  /// In en, this message translates to:
  /// **'{name} gives a tiny welcoming sound.'**
  String reactionGreetShyTwo(Object name);

  /// No description provided for @reactionGreetShyThree.
  ///
  /// In en, this message translates to:
  /// **'{name} slowly comes closer to say hello.'**
  String reactionGreetShyThree(Object name);

  /// No description provided for @reactionIgnoredHungry.
  ///
  /// In en, this message translates to:
  /// **'{name} looks at the food bowl and then at you.'**
  String reactionIgnoredHungry(Object name);

  /// No description provided for @reactionIgnoredWaiting.
  ///
  /// In en, this message translates to:
  /// **'{name} waits patiently for your attention.'**
  String reactionIgnoredWaiting(Object name);

  /// No description provided for @reactionIgnoredTired.
  ///
  /// In en, this message translates to:
  /// **'{name} curls up while waiting for you.'**
  String reactionIgnoredTired(Object name);

  /// No description provided for @reactionIgnoredNudge.
  ///
  /// In en, this message translates to:
  /// **'{name} gently nudges your hand.'**
  String reactionIgnoredNudge(Object name);

  /// No description provided for @reactionFeedOne.
  ///
  /// In en, this message translates to:
  /// **'That was delicious! {name} licks their little nose.'**
  String reactionFeedOne(Object name);

  /// No description provided for @reactionFeedTwo.
  ///
  /// In en, this message translates to:
  /// **'{name} is quiet and content after the tasty meal.'**
  String reactionFeedTwo(Object name);

  /// No description provided for @reactionFeedThree.
  ///
  /// In en, this message translates to:
  /// **'{name} looks satisfied and gives you a grateful nudge.'**
  String reactionFeedThree(Object name);

  /// No description provided for @reactionPlayOne.
  ///
  /// In en, this message translates to:
  /// **'{name} bounces forward, ready to play!'**
  String reactionPlayOne(Object name);

  /// No description provided for @reactionPlayTwo.
  ///
  /// In en, this message translates to:
  /// **'{name} makes a playful little leap.'**
  String reactionPlayTwo(Object name);

  /// No description provided for @reactionPlayThree.
  ///
  /// In en, this message translates to:
  /// **'{name} watches the moving target with focused eyes.'**
  String reactionPlayThree(Object name);

  /// No description provided for @reactionPetOne.
  ///
  /// In en, this message translates to:
  /// **'{name} relaxes into your hand.'**
  String reactionPetOne(Object name);

  /// No description provided for @reactionPetTwo.
  ///
  /// In en, this message translates to:
  /// **'{name} closes their eyes and enjoys the gentle touch.'**
  String reactionPetTwo(Object name);

  /// No description provided for @reactionPetThree.
  ///
  /// In en, this message translates to:
  /// **'{name} leans closer: that feels nice.'**
  String reactionPetThree(Object name);

  /// No description provided for @reactionCleanOne.
  ///
  /// In en, this message translates to:
  /// **'{name} feels fresh and proud.'**
  String reactionCleanOne(Object name);

  /// No description provided for @reactionCleanTwo.
  ///
  /// In en, this message translates to:
  /// **'{name} shakes off and looks sparkling clean.'**
  String reactionCleanTwo(Object name);

  /// No description provided for @reactionDrinkOne.
  ///
  /// In en, this message translates to:
  /// **'{name} takes a refreshing drink and looks more comfortable.'**
  String reactionDrinkOne(Object name);

  /// No description provided for @reactionDrinkTwo.
  ///
  /// In en, this message translates to:
  /// **'{name} laps the water happily.'**
  String reactionDrinkTwo(Object name);

  /// No description provided for @reactionEvolvedOne.
  ///
  /// In en, this message translates to:
  /// **'{name} grew up! Look how strong they are now.'**
  String reactionEvolvedOne(Object name);

  /// No description provided for @reactionEvolvedTwo.
  ///
  /// In en, this message translates to:
  /// **'{name} celebrates the next step of their journey.'**
  String reactionEvolvedTwo(Object name);

  /// No description provided for @reactionIdleCheerful.
  ///
  /// In en, this message translates to:
  /// **'{name} seems cheerful and full of energy.'**
  String reactionIdleCheerful(Object name);

  /// No description provided for @reactionIdleClose.
  ///
  /// In en, this message translates to:
  /// **'{name} stays close to you.'**
  String reactionIdleClose(Object name);

  /// No description provided for @reactionLearned.
  ///
  /// In en, this message translates to:
  /// **'{name} seems especially engaged when you pick {action}.'**
  String reactionLearned(Object name, Object action);

  /// No description provided for @sleep.
  ///
  /// In en, this message translates to:
  /// **'Sleep'**
  String get sleep;

  /// No description provided for @reactionSleep.
  ///
  /// In en, this message translates to:
  /// **'{name} curls up and closes {gender, select, f{her} other{his}} eyes… zzz'**
  String reactionSleep(Object name, String gender);

  /// No description provided for @reactionStrokeOne.
  ///
  /// In en, this message translates to:
  /// **'{name} leans into your hand and wags happily.'**
  String reactionStrokeOne(Object name, String gender);

  /// No description provided for @reactionStrokeTwo.
  ///
  /// In en, this message translates to:
  /// **'{name} closes {gender, select, f{her} other{his}} eyes: more, please!'**
  String reactionStrokeTwo(Object name, String gender);

  /// No description provided for @reactionRefuseFull.
  ///
  /// In en, this message translates to:
  /// **'{name} sniffs the bowl and turns away: “I’m full!”'**
  String reactionRefuseFull(Object name, String gender);

  /// No description provided for @reactionRefuseTired.
  ///
  /// In en, this message translates to:
  /// **'{name} yawns: too tired to play right now… maybe a nap first?'**
  String reactionRefuseTired(Object name, String gender);

  /// No description provided for @reactionRefuseClean.
  ///
  /// In en, this message translates to:
  /// **'{name} is already spotless and shiny!'**
  String reactionRefuseClean(Object name, String gender);

  /// No description provided for @reactionRefuseNotThirsty.
  ///
  /// In en, this message translates to:
  /// **'{name} takes one polite sip and walks away.'**
  String reactionRefuseNotThirsty(Object name, String gender);

  /// No description provided for @reactionRefuseNotTired.
  ///
  /// In en, this message translates to:
  /// **'{name} is way too excited to sleep — let’s play!'**
  String reactionRefuseNotTired(Object name, String gender);

  /// No description provided for @xpGained.
  ///
  /// In en, this message translates to:
  /// **'+{xp} XP'**
  String xpGained(int xp);

  /// No description provided for @stageBaby.
  ///
  /// In en, this message translates to:
  /// **'Baby'**
  String get stageBaby;

  /// No description provided for @stageChild.
  ///
  /// In en, this message translates to:
  /// **'Puppy'**
  String get stageChild;

  /// No description provided for @stageTeen.
  ///
  /// In en, this message translates to:
  /// **'Teen'**
  String get stageTeen;

  /// No description provided for @stageAdult.
  ///
  /// In en, this message translates to:
  /// **'Adult'**
  String get stageAdult;

  /// No description provided for @levelProgress.
  ///
  /// In en, this message translates to:
  /// **'{stage} · {xp}/{next} XP'**
  String levelProgress(Object stage, int xp, int next);

  /// No description provided for @levelMax.
  ///
  /// In en, this message translates to:
  /// **'{stage} · fully grown'**
  String levelMax(Object stage);

  /// No description provided for @evolvedTitle.
  ///
  /// In en, this message translates to:
  /// **'{name} grew into a {stage}!'**
  String evolvedTitle(Object name, Object stage, String gender);

  /// No description provided for @asleepTapToWake.
  ///
  /// In en, this message translates to:
  /// **'Sleeping… tap to wake'**
  String get asleepTapToWake;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
      'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
      'an issue with the localizations generation tool. Please file an issue '
      'on GitHub with a reproducible sample app and the gen-l10n configuration '
      'that was used.');
}
