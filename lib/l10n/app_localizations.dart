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
  /// **'This removes the pet, the chat and everything saved beside it, including settings. It cannot be undone.'**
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

  /// No description provided for @lastAsyncError.
  ///
  /// In en, this message translates to:
  /// **'Last uncaught async error'**
  String get lastAsyncError;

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

  /// No description provided for @noticeEventFollowUp.
  ///
  /// In en, this message translates to:
  /// **'{name} remembered: you told me about {event}. How did it go?'**
  String noticeEventFollowUp(Object name, Object event);

  /// No description provided for @noticeWelcomeBack.
  ///
  /// In en, this message translates to:
  /// **'{name} counted the days: you were away {days} days.'**
  String noticeWelcomeBack(Object name, int days);

  /// No description provided for @noticeLowMood.
  ///
  /// In en, this message translates to:
  /// **'{name} leans closer: yesterday felt heavy. I am here today too.'**
  String noticeLowMood(Object name);

  /// No description provided for @noticeWater.
  ///
  /// In en, this message translates to:
  /// **'{name} pushes the bowl towards you: {count} glasses of water today. One more?'**
  String noticeWater(Object name, int count);

  /// No description provided for @noticeSteps.
  ///
  /// In en, this message translates to:
  /// **'{name} looks proud: you walked {count} steps today.'**
  String noticeSteps(Object name, int count);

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

  /// No description provided for @moreLettersDesc.
  ///
  /// In en, this message translates to:
  /// **'Letters the pet kept for you, sealed for 30 days.'**
  String get moreLettersDesc;

  /// No description provided for @moreShowTellDesc.
  ///
  /// In en, this message translates to:
  /// **'A photo with a word you chose. Stays on this phone.'**
  String get moreShowTellDesc;

  /// No description provided for @showTellTitle.
  ///
  /// In en, this message translates to:
  /// **'Show and tell'**
  String get showTellTitle;

  /// No description provided for @showTellIntro.
  ///
  /// In en, this message translates to:
  /// **'Take a picture and tell the pet what it shows. The pet repeats your word. It does not look at the picture or guess what is in it.'**
  String get showTellIntro;

  /// No description provided for @showTellTake.
  ///
  /// In en, this message translates to:
  /// **'Take a picture'**
  String get showTellTake;

  /// No description provided for @showTellPick.
  ///
  /// In en, this message translates to:
  /// **'What did you show?'**
  String get showTellPick;

  /// No description provided for @showTellMissing.
  ///
  /// In en, this message translates to:
  /// **'This picture is no longer on the phone.'**
  String get showTellMissing;

  /// No description provided for @showTellPast.
  ///
  /// In en, this message translates to:
  /// **'Pictures you showed'**
  String get showTellPast;

  /// No description provided for @showTellEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing shown yet.'**
  String get showTellEmpty;

  /// No description provided for @showTellFunny.
  ///
  /// In en, this message translates to:
  /// **'Funny'**
  String get showTellFunny;

  /// No description provided for @showTellHappy.
  ///
  /// In en, this message translates to:
  /// **'Happy'**
  String get showTellHappy;

  /// No description provided for @showTellSad.
  ///
  /// In en, this message translates to:
  /// **'Sad'**
  String get showTellSad;

  /// No description provided for @showTellSoft.
  ///
  /// In en, this message translates to:
  /// **'Soft'**
  String get showTellSoft;

  /// No description provided for @showTellLoud.
  ///
  /// In en, this message translates to:
  /// **'Loud'**
  String get showTellLoud;

  /// No description provided for @showTellQuiet.
  ///
  /// In en, this message translates to:
  /// **'Quiet'**
  String get showTellQuiet;

  /// No description provided for @showTellPetFunny.
  ///
  /// In en, this message translates to:
  /// **'You showed me something funny. I looked.'**
  String get showTellPetFunny;

  /// No description provided for @showTellPetHappy.
  ///
  /// In en, this message translates to:
  /// **'You showed me something happy. I looked.'**
  String get showTellPetHappy;

  /// No description provided for @showTellPetSad.
  ///
  /// In en, this message translates to:
  /// **'You showed me something sad. I looked.'**
  String get showTellPetSad;

  /// No description provided for @showTellPetSoft.
  ///
  /// In en, this message translates to:
  /// **'You showed me something soft. I looked.'**
  String get showTellPetSoft;

  /// No description provided for @showTellPetLoud.
  ///
  /// In en, this message translates to:
  /// **'You showed me something loud. I looked.'**
  String get showTellPetLoud;

  /// No description provided for @showTellPetQuiet.
  ///
  /// In en, this message translates to:
  /// **'You showed me something quiet. I looked.'**
  String get showTellPetQuiet;

  /// No description provided for @lettersTitle.
  ///
  /// In en, this message translates to:
  /// **'Letters'**
  String get lettersTitle;

  /// No description provided for @lettersIntro.
  ///
  /// In en, this message translates to:
  /// **'Once a month the pet writes down what you told it. It keeps the letter closed for 30 days, then you can read it. Nothing is added to your words.'**
  String get lettersIntro;

  /// No description provided for @lettersEmpty.
  ///
  /// In en, this message translates to:
  /// **'No letters yet. Tell the pet something and come back in a month.'**
  String get lettersEmpty;

  /// No description provided for @lettersWrittenOn.
  ///
  /// In en, this message translates to:
  /// **'Written on {date}'**
  String lettersWrittenOn(Object date);

  /// No description provided for @lettersSealed.
  ///
  /// In en, this message translates to:
  /// **'Sealed for {days} more days'**
  String lettersSealed(Object days);

  /// No description provided for @moreGrowingDesc.
  ///
  /// In en, this message translates to:
  /// **'See the five stages and the real days between them.'**
  String get moreGrowingDesc;

  /// No description provided for @growingTitle.
  ///
  /// In en, this message translates to:
  /// **'Growing up'**
  String get growingTitle;

  /// No description provided for @growingAge.
  ///
  /// In en, this message translates to:
  /// **'{days} days together'**
  String growingAge(Object days);

  /// No description provided for @growingNoPet.
  ///
  /// In en, this message translates to:
  /// **'No pet yet.'**
  String get growingNoPet;

  /// No description provided for @growingIntro.
  ///
  /// In en, this message translates to:
  /// **'Growing up takes real days as well as care. Each stage has a time and a number of days. Nothing here is a target.'**
  String get growingIntro;

  /// No description provided for @growingInDays.
  ///
  /// In en, this message translates to:
  /// **'about {days} more days'**
  String growingInDays(Object days);

  /// No description provided for @growingXpLeft.
  ///
  /// In en, this message translates to:
  /// **'{xp} XP still to go'**
  String growingXpLeft(int xp);

  /// No description provided for @stageElder.
  ///
  /// In en, this message translates to:
  /// **'Elder'**
  String get stageElder;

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

  /// No description provided for @statFood.
  ///
  /// In en, this message translates to:
  /// **'Food'**
  String get statFood;

  /// No description provided for @statWater.
  ///
  /// In en, this message translates to:
  /// **'Water'**
  String get statWater;

  /// No description provided for @statEnergy.
  ///
  /// In en, this message translates to:
  /// **'Energy'**
  String get statEnergy;

  /// No description provided for @statHappy.
  ///
  /// In en, this message translates to:
  /// **'Joy'**
  String get statHappy;

  /// No description provided for @statClean.
  ///
  /// In en, this message translates to:
  /// **'Clean'**
  String get statClean;

  /// No description provided for @statLove.
  ///
  /// In en, this message translates to:
  /// **'Love'**
  String get statLove;

  /// No description provided for @statCalm.
  ///
  /// In en, this message translates to:
  /// **'Calm'**
  String get statCalm;

  /// Screen-reader label for the drawn pet, which has no widgets of its own.
  ///
  /// In en, this message translates to:
  /// **'{name} is {behavior}'**
  String petSemantics(Object name, Object behavior);

  /// No description provided for @statSemantics.
  ///
  /// In en, this message translates to:
  /// **'{label} {percent} percent'**
  String statSemantics(Object label, int percent);

  /// No description provided for @dragHint.
  ///
  /// In en, this message translates to:
  /// **'Tip: drag food or water onto your pet'**
  String get dragHint;

  /// No description provided for @chatTitle.
  ///
  /// In en, this message translates to:
  /// **'Chat with {name}'**
  String chatTitle(Object name);

  /// No description provided for @chatTyping.
  ///
  /// In en, this message translates to:
  /// **'{name} is typing…'**
  String chatTyping(Object name);

  /// No description provided for @chatListening.
  ///
  /// In en, this message translates to:
  /// **'Listening… speak now'**
  String get chatListening;

  /// No description provided for @chatMic.
  ///
  /// In en, this message translates to:
  /// **'Speak to your pet'**
  String get chatMic;

  /// No description provided for @chatSpeakReplies.
  ///
  /// In en, this message translates to:
  /// **'Read replies aloud'**
  String get chatSpeakReplies;

  /// No description provided for @chatClearMemory.
  ///
  /// In en, this message translates to:
  /// **'Forget everything'**
  String get chatClearMemory;

  /// No description provided for @chatClearConfirm.
  ///
  /// In en, this message translates to:
  /// **'Your pet will forget the conversation and everything it learned about you.'**
  String get chatClearConfirm;

  /// No description provided for @chatSuggestHowAreYou.
  ///
  /// In en, this message translates to:
  /// **'How are you?'**
  String get chatSuggestHowAreYou;

  /// No description provided for @chatSuggestJoke.
  ///
  /// In en, this message translates to:
  /// **'Tell me a joke'**
  String get chatSuggestJoke;

  /// No description provided for @chatSuggestHungry.
  ///
  /// In en, this message translates to:
  /// **'Are you hungry?'**
  String get chatSuggestHungry;

  /// No description provided for @chatSuggestLove.
  ///
  /// In en, this message translates to:
  /// **'I love you!'**
  String get chatSuggestLove;

  /// No description provided for @chatBasicBrain.
  ///
  /// In en, this message translates to:
  /// **'Basic brain: simple replies. Install a smart brain for real conversations.'**
  String get chatBasicBrain;

  /// No description provided for @chatInstallBrain.
  ///
  /// In en, this message translates to:
  /// **'Get smart brain'**
  String get chatInstallBrain;

  /// No description provided for @morePlaySection.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get morePlaySection;

  /// No description provided for @moreMemoryDesc.
  ///
  /// In en, this message translates to:
  /// **'Find six pairs. No timer, no score, nothing to lose.'**
  String get moreMemoryDesc;

  /// No description provided for @memoryTitle.
  ///
  /// In en, this message translates to:
  /// **'Memory pairs'**
  String get memoryTitle;

  /// No description provided for @memoryProgress.
  ///
  /// In en, this message translates to:
  /// **'Pairs found: {found} of {total}'**
  String memoryProgress(Object found, Object total);

  /// No description provided for @memoryDone.
  ///
  /// In en, this message translates to:
  /// **'All six pairs found!'**
  String get memoryDone;

  /// No description provided for @memoryAgain.
  ///
  /// In en, this message translates to:
  /// **'Play again'**
  String get memoryAgain;

  /// No description provided for @chatWeeklyMemoryTitle.
  ///
  /// In en, this message translates to:
  /// **'What I learned this week'**
  String get chatWeeklyMemoryTitle;

  /// No description provided for @chatWeeklyMemoryEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing new this week.'**
  String get chatWeeklyMemoryEmpty;

  /// No description provided for @chatMemoryTitle.
  ///
  /// In en, this message translates to:
  /// **'What I remember'**
  String get chatMemoryTitle;

  /// No description provided for @chatMemoryEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing yet. Tell me your name, what you like, or what is coming up!'**
  String get chatMemoryEmpty;

  /// No description provided for @memoryKindName.
  ///
  /// In en, this message translates to:
  /// **'Your name'**
  String get memoryKindName;

  /// No description provided for @memoryKindLikes.
  ///
  /// In en, this message translates to:
  /// **'You like'**
  String get memoryKindLikes;

  /// No description provided for @memoryKindDislikes.
  ///
  /// In en, this message translates to:
  /// **'You dislike'**
  String get memoryKindDislikes;

  /// No description provided for @memoryKindEvent.
  ///
  /// In en, this message translates to:
  /// **'Coming up'**
  String get memoryKindEvent;

  /// No description provided for @memoryKindBirthday.
  ///
  /// In en, this message translates to:
  /// **'Birthday'**
  String get memoryKindBirthday;

  /// No description provided for @micUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Speech recognition is not available on this phone.'**
  String get micUnavailable;

  /// No description provided for @notifHungryTitle.
  ///
  /// In en, this message translates to:
  /// **'{name} is hungry'**
  String notifHungryTitle(Object name);

  /// No description provided for @notifThirstyTitle.
  ///
  /// In en, this message translates to:
  /// **'{name} is thirsty'**
  String notifThirstyTitle(Object name);

  /// No description provided for @notifTiredBody.
  ///
  /// In en, this message translates to:
  /// **'{name} would love a cuddle before bed.'**
  String notifTiredBody(Object name);

  /// No description provided for @notifAskTitle.
  ///
  /// In en, this message translates to:
  /// **'Stay in touch?'**
  String get notifAskTitle;

  /// No description provided for @notifAskBody.
  ///
  /// In en, this message translates to:
  /// **'Your pet can send a gentle note when it is hungry or misses you. Never at night.'**
  String get notifAskBody;

  /// No description provided for @allow.
  ///
  /// In en, this message translates to:
  /// **'Allow'**
  String get allow;

  /// No description provided for @notNow.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get notNow;

  /// No description provided for @rewardTreat.
  ///
  /// In en, this message translates to:
  /// **'Golden treat'**
  String get rewardTreat;

  /// No description provided for @rewardTreatDesc.
  ///
  /// In en, this message translates to:
  /// **'Watch a short video to give a golden treat (+happiness, +XP)'**
  String get rewardTreatDesc;

  /// No description provided for @brainTitle.
  ///
  /// In en, this message translates to:
  /// **'Pet brain'**
  String get brainTitle;

  /// No description provided for @brainSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Give your pet a smarter on-device brain for real conversations and its own jokes. Everything stays on your phone.'**
  String get brainSubtitle;

  /// No description provided for @brainCurrent.
  ///
  /// In en, this message translates to:
  /// **'Current brain: {name}'**
  String brainCurrent(Object name);

  /// No description provided for @brainBasic.
  ///
  /// In en, this message translates to:
  /// **'Basic (built in)'**
  String get brainBasic;

  /// No description provided for @tierLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get tierLight;

  /// No description provided for @tierSmart.
  ///
  /// In en, this message translates to:
  /// **'Smart · recommended'**
  String get tierSmart;

  /// No description provided for @tierGenius.
  ///
  /// In en, this message translates to:
  /// **'Genius'**
  String get tierGenius;

  /// No description provided for @brainSize.
  ///
  /// In en, this message translates to:
  /// **'{mb} MB · needs {ram} GB RAM'**
  String brainSize(int mb, int ram);

  /// No description provided for @brainInstall.
  ///
  /// In en, this message translates to:
  /// **'Install'**
  String get brainInstall;

  /// No description provided for @brainInstalled.
  ///
  /// In en, this message translates to:
  /// **'Installed'**
  String get brainInstalled;

  /// No description provided for @brainUseThis.
  ///
  /// In en, this message translates to:
  /// **'Use this brain'**
  String get brainUseThis;

  /// No description provided for @brainSwitching.
  ///
  /// In en, this message translates to:
  /// **'Switching brain…'**
  String get brainSwitching;

  /// No description provided for @brainActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get brainActive;

  /// No description provided for @brainVerifying.
  ///
  /// In en, this message translates to:
  /// **'Checking the file…'**
  String get brainVerifying;

  /// No description provided for @brainDownloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading… {percent}%'**
  String brainDownloading(int percent);

  /// No description provided for @brainConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Download {name}?'**
  String brainConfirmTitle(Object name);

  /// No description provided for @brainConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'About {mb} MB. Use Wi-Fi if you can. The file is checked after download and nothing is sent anywhere.'**
  String brainConfirmBody(int mb);

  /// No description provided for @brainDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete this brain from the phone?'**
  String get brainDeleteConfirm;

  /// No description provided for @brainAdvanced.
  ///
  /// In en, this message translates to:
  /// **'Advanced'**
  String get brainAdvanced;

  /// No description provided for @errNoInternet.
  ///
  /// In en, this message translates to:
  /// **'No internet connection. Try again when you are online.'**
  String get errNoInternet;

  /// No description provided for @errIntegrity.
  ///
  /// In en, this message translates to:
  /// **'The downloaded file was damaged and has been removed. Please try again.'**
  String get errIntegrity;

  /// No description provided for @errGeneric.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Please try again.'**
  String get errGeneric;

  /// No description provided for @renamePet.
  ///
  /// In en, this message translates to:
  /// **'Rename pet'**
  String get renamePet;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @premiumTitle.
  ///
  /// In en, this message translates to:
  /// **'AnimAi+'**
  String get premiumTitle;

  /// No description provided for @premiumSubtitle.
  ///
  /// In en, this message translates to:
  /// **'No ads, the downloaded brain, and the whole wardrobe.'**
  String get premiumSubtitle;

  /// No description provided for @premiumLifetime.
  ///
  /// In en, this message translates to:
  /// **'Lifetime'**
  String get premiumLifetime;

  /// No description provided for @premiumMonthly.
  ///
  /// In en, this message translates to:
  /// **'Monthly'**
  String get premiumMonthly;

  /// No description provided for @premiumRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore purchases'**
  String get premiumRestore;

  /// No description provided for @premiumActive.
  ///
  /// In en, this message translates to:
  /// **'AnimAi+ is active. Thank you!'**
  String get premiumActive;

  /// No description provided for @premiumUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The store is not available right now.'**
  String get premiumUnavailable;

  /// No description provided for @premiumNoProducts.
  ///
  /// In en, this message translates to:
  /// **'The store is reachable, but this version has no plan on sale yet. Nothing is charged, and everything the free app does keeps working.'**
  String get premiumNoProducts;

  /// No description provided for @notifications.
  ///
  /// In en, this message translates to:
  /// **'Care reminders'**
  String get notifications;

  /// No description provided for @notificationsDesc.
  ///
  /// In en, this message translates to:
  /// **'A gentle note when your pet needs you. Never at night.'**
  String get notificationsDesc;

  /// No description provided for @ramadanMode.
  ///
  /// In en, this message translates to:
  /// **'Ramadan mode'**
  String get ramadanMode;

  /// No description provided for @ramadanModeDesc.
  ///
  /// In en, this message translates to:
  /// **'Lantern decorations and iftar reminders with your pet.'**
  String get ramadanModeDesc;

  /// No description provided for @windowRain.
  ///
  /// In en, this message translates to:
  /// **'Rain on the window'**
  String get windowRain;

  /// No description provided for @windowRainDesc.
  ///
  /// In en, this message translates to:
  /// **'Drops running down the glass. You choose this, the app never guesses the weather.'**
  String get windowRainDesc;

  /// No description provided for @privacyChoices.
  ///
  /// In en, this message translates to:
  /// **'Privacy choices'**
  String get privacyChoices;

  /// No description provided for @genderMale.
  ///
  /// In en, this message translates to:
  /// **'Boy'**
  String get genderMale;

  /// No description provided for @genderFemale.
  ///
  /// In en, this message translates to:
  /// **'Girl'**
  String get genderFemale;

  /// No description provided for @legalTitle.
  ///
  /// In en, this message translates to:
  /// **'Privacy and terms'**
  String get legalTitle;

  /// No description provided for @legalOnDeviceTitle.
  ///
  /// In en, this message translates to:
  /// **'What stays on your phone'**
  String get legalOnDeviceTitle;

  /// No description provided for @legalOnDeviceBody.
  ///
  /// In en, this message translates to:
  /// **'Your pet, its learned habits, your chat history and what the pet remembers about you are stored only on this device. They are never uploaded. Conversations with the smart brain run entirely on your phone.'**
  String get legalOnDeviceBody;

  /// No description provided for @legalVoiceTitle.
  ///
  /// In en, this message translates to:
  /// **'Voice'**
  String get legalVoiceTitle;

  /// No description provided for @legalVoiceBody.
  ///
  /// In en, this message translates to:
  /// **'When you tap the microphone, your phone\'s own speech recognition service turns your voice into text. Depending on your phone, that service may process audio on the device or send it to its provider.'**
  String get legalVoiceBody;

  /// No description provided for @legalAdsTitle.
  ///
  /// In en, this message translates to:
  /// **'Ads and purchases'**
  String get legalAdsTitle;

  /// No description provided for @legalAdsBody.
  ///
  /// In en, this message translates to:
  /// **'Optional rewarded videos are provided by Google AdMob, which may use your device\'s advertising ID. You are asked for consent where the law requires it, ads are family-safe and non-personalised, and AnimAi+ removes them. Purchases are handled by Google Play.'**
  String get legalAdsBody;

  /// No description provided for @legalModelsTitle.
  ///
  /// In en, this message translates to:
  /// **'Smart brain downloads'**
  String get legalModelsTitle;

  /// No description provided for @legalModelsBody.
  ///
  /// In en, this message translates to:
  /// **'A model is downloaded only when you tap Install, from Hugging Face, and is checked against its published fingerprint before use. Each model has its own license, shown before download.'**
  String get legalModelsBody;

  /// No description provided for @legalDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Deleting your data'**
  String get legalDeleteTitle;

  /// No description provided for @legalDeleteBody.
  ///
  /// In en, this message translates to:
  /// **'Settings › Delete all data removes your pet, the chat history and everything the pet remembers. Installed brains are removed from the Pet brain page.'**
  String get legalDeleteBody;

  /// No description provided for @legalTermsTitle.
  ///
  /// In en, this message translates to:
  /// **'Terms'**
  String get legalTermsTitle;

  /// No description provided for @legalTermsBody.
  ///
  /// In en, this message translates to:
  /// **'AnimAi is a companion for fun and wellbeing. It does not give medical, legal, financial or emergency advice.'**
  String get legalTermsBody;

  /// No description provided for @dailyTitle.
  ///
  /// In en, this message translates to:
  /// **'My day'**
  String get dailyTitle;

  /// No description provided for @dailySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Small habits you share with your pet.'**
  String get dailySubtitle;

  /// No description provided for @waterTitle.
  ///
  /// In en, this message translates to:
  /// **'Water'**
  String get waterTitle;

  /// No description provided for @waterProgress.
  ///
  /// In en, this message translates to:
  /// **'{count} of {goal} glasses today'**
  String waterProgress(int count, int goal);

  /// No description provided for @waterDrank.
  ///
  /// In en, this message translates to:
  /// **'I drank a glass'**
  String get waterDrank;

  /// No description provided for @waterPetDrinks.
  ///
  /// In en, this message translates to:
  /// **'{name} drinks with you! 💧'**
  String waterPetDrinks(Object name);

  /// No description provided for @moodTitle.
  ///
  /// In en, this message translates to:
  /// **'How are you feeling?'**
  String get moodTitle;

  /// No description provided for @moodWeek.
  ///
  /// In en, this message translates to:
  /// **'This week'**
  String get moodWeek;

  /// No description provided for @moodReplyGreat.
  ///
  /// In en, this message translates to:
  /// **'{name} does a happy spin with you!'**
  String moodReplyGreat(Object name);

  /// No description provided for @moodReplyOk.
  ///
  /// In en, this message translates to:
  /// **'{name} sits next to you. A calm day is a good day.'**
  String moodReplyOk(Object name);

  /// No description provided for @moodReplyLow.
  ///
  /// In en, this message translates to:
  /// **'{name} snuggles up close. I\'m here for you. 💛'**
  String moodReplyLow(Object name);

  /// No description provided for @focusTitle.
  ///
  /// In en, this message translates to:
  /// **'Focus with your pet'**
  String get focusTitle;

  /// No description provided for @focusDesc.
  ///
  /// In en, this message translates to:
  /// **'Your pet naps beside you while you study or work. Stay in the app until the timer ends.'**
  String get focusDesc;

  /// No description provided for @focusStart.
  ///
  /// In en, this message translates to:
  /// **'Start {minutes} min'**
  String focusStart(int minutes);

  /// No description provided for @focusStop.
  ///
  /// In en, this message translates to:
  /// **'Give up'**
  String get focusStop;

  /// No description provided for @focusDone.
  ///
  /// In en, this message translates to:
  /// **'Well done! {name} is proud of you.'**
  String focusDone(Object name);

  /// No description provided for @focusBroken.
  ///
  /// In en, this message translates to:
  /// **'You left early… {name} woke up alone.'**
  String focusBroken(Object name);

  /// No description provided for @focusSessions.
  ///
  /// In en, this message translates to:
  /// **'{count} focus sessions done'**
  String focusSessions(int count);

  /// No description provided for @bedtimeTitle.
  ///
  /// In en, this message translates to:
  /// **'Bedtime'**
  String get bedtimeTitle;

  /// No description provided for @bedtimeDesc.
  ///
  /// In en, this message translates to:
  /// **'Your pet reminds you to put the phone down.'**
  String get bedtimeDesc;

  /// No description provided for @bedtimeOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get bedtimeOff;

  /// No description provided for @bedtimeNotifTitle.
  ///
  /// In en, this message translates to:
  /// **'{name} is getting sleepy'**
  String bedtimeNotifTitle(Object name);

  /// No description provided for @bedtimeNotifBody.
  ///
  /// In en, this message translates to:
  /// **'Time to rest. Put the phone down and sleep well! 🌙'**
  String get bedtimeNotifBody;

  /// No description provided for @ramadanTitle.
  ///
  /// In en, this message translates to:
  /// **'Ramadan'**
  String get ramadanTitle;

  /// No description provided for @ramadanGreeting.
  ///
  /// In en, this message translates to:
  /// **'Ramadan Kareem!'**
  String get ramadanGreeting;

  /// No description provided for @ramadanSuhoor.
  ///
  /// In en, this message translates to:
  /// **'Suhoor reminder'**
  String get ramadanSuhoor;

  /// No description provided for @ramadanIftar.
  ///
  /// In en, this message translates to:
  /// **'Iftar reminder'**
  String get ramadanIftar;

  /// No description provided for @ramadanSuhoorNotif.
  ///
  /// In en, this message translates to:
  /// **'{name}: time for suhoor! 🌙'**
  String ramadanSuhoorNotif(Object name);

  /// No description provided for @ramadanIftarNotif.
  ///
  /// In en, this message translates to:
  /// **'{name}: iftar time, enjoy your meal! 🏮'**
  String ramadanIftarNotif(Object name);

  /// No description provided for @setTime.
  ///
  /// In en, this message translates to:
  /// **'Set time'**
  String get setTime;

  /// No description provided for @stepsTitle.
  ///
  /// In en, this message translates to:
  /// **'Walks together'**
  String get stepsTitle;

  /// No description provided for @stepsDesc.
  ///
  /// In en, this message translates to:
  /// **'Every 1,000 steps you take is a walk with your pet. Uses the phone\'s step sensor.'**
  String get stepsDesc;

  /// No description provided for @stepsProgress.
  ///
  /// In en, this message translates to:
  /// **'{steps} steps today · {walks} walks'**
  String stepsProgress(int steps, int walks);

  /// No description provided for @stepsEnable.
  ///
  /// In en, this message translates to:
  /// **'Count my walks'**
  String get stepsEnable;

  /// No description provided for @stepsWalkEarned.
  ///
  /// In en, this message translates to:
  /// **'A walk with {name}! 🐾'**
  String stepsWalkEarned(Object name);

  /// No description provided for @stepsPermissionDenied.
  ///
  /// In en, this message translates to:
  /// **'Step counting needs the physical activity permission.'**
  String get stepsPermissionDenied;

  /// No description provided for @supportTitle.
  ///
  /// In en, this message translates to:
  /// **'You are not alone'**
  String get supportTitle;

  /// No description provided for @supportSubtitle.
  ///
  /// In en, this message translates to:
  /// **'People who can help, right now'**
  String get supportSubtitle;

  /// No description provided for @supportIntro.
  ///
  /// In en, this message translates to:
  /// **'What you feel matters, and so do you. {name} is right here with you, but a real person can help in ways a little pet cannot. Please reach out to someone you trust, or to one of these lines.'**
  String supportIntro(Object name);

  /// No description provided for @supportEmergency.
  ///
  /// In en, this message translates to:
  /// **'If you might hurt yourself or you are in danger now, call {number}.'**
  String supportEmergency(Object number);

  /// No description provided for @supportCall.
  ///
  /// In en, this message translates to:
  /// **'Call {number}'**
  String supportCall(Object number);

  /// No description provided for @supportDirectory.
  ///
  /// In en, this message translates to:
  /// **'Find a free helpline in your country'**
  String get supportDirectory;

  /// No description provided for @supportTrusted.
  ///
  /// In en, this message translates to:
  /// **'You can also call or message a friend or family member and simply say: I\'m not okay, can we talk?'**
  String get supportTrusted;

  /// No description provided for @supportDisclaimer.
  ///
  /// In en, this message translates to:
  /// **'{name} is a friendly companion, not a doctor or a therapist, and cannot replace professional help.'**
  String supportDisclaimer(Object name);

  /// No description provided for @supportCardText.
  ///
  /// In en, this message translates to:
  /// **'I\'m here with you. Would you like some help?'**
  String get supportCardText;

  /// No description provided for @supportGetHelp.
  ///
  /// In en, this message translates to:
  /// **'Get support'**
  String get supportGetHelp;

  /// No description provided for @crisisReplyDanger.
  ///
  /// In en, this message translates to:
  /// **'Thank you for telling me. You matter so much to me. I\'m only a little pet and I can\'t keep you safe the way a person can, so please talk to someone right now. I\'ve opened a page with people who can help. {name} is staying right here with you. 💛'**
  String crisisReplyDanger(Object name);

  /// No description provided for @crisisReplyDistress.
  ///
  /// In en, this message translates to:
  /// **'That sounds really heavy. {name} is right here with you. Do you want to breathe together for a minute, or tell me what happened?'**
  String crisisReplyDistress(Object name);

  /// No description provided for @calmTitle.
  ///
  /// In en, this message translates to:
  /// **'Calm down together'**
  String get calmTitle;

  /// No description provided for @calmNow.
  ///
  /// In en, this message translates to:
  /// **'I feel anxious right now'**
  String get calmNow;

  /// No description provided for @calmNowDesc.
  ///
  /// In en, this message translates to:
  /// **'Breathe with {name} or come back to the present, in one minute.'**
  String calmNowDesc(Object name);

  /// No description provided for @breathTitle.
  ///
  /// In en, this message translates to:
  /// **'Breathe with {name}'**
  String breathTitle(Object name);

  /// No description provided for @breathSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Slow breathing calms the body in about a minute'**
  String get breathSubtitle;

  /// No description provided for @breathShort.
  ///
  /// In en, this message translates to:
  /// **'Breathe'**
  String get breathShort;

  /// No description provided for @breathIn.
  ///
  /// In en, this message translates to:
  /// **'Breathe in'**
  String get breathIn;

  /// No description provided for @breathHold.
  ///
  /// In en, this message translates to:
  /// **'Hold'**
  String get breathHold;

  /// No description provided for @breathOut.
  ///
  /// In en, this message translates to:
  /// **'Breathe out'**
  String get breathOut;

  /// No description provided for @breathCalm.
  ///
  /// In en, this message translates to:
  /// **'Calm (4·6)'**
  String get breathCalm;

  /// No description provided for @breathBox.
  ///
  /// In en, this message translates to:
  /// **'Box (4·4·4·4)'**
  String get breathBox;

  /// No description provided for @breath478.
  ///
  /// In en, this message translates to:
  /// **'Sleep (4·7·8)'**
  String get breath478;

  /// No description provided for @breathReady.
  ///
  /// In en, this message translates to:
  /// **'Ready when you are'**
  String get breathReady;

  /// No description provided for @breathStart.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get breathStart;

  /// No description provided for @breathStop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get breathStop;

  /// No description provided for @breathCycle.
  ///
  /// In en, this message translates to:
  /// **'breath {current} of {total}'**
  String breathCycle(int current, int total);

  /// No description provided for @breathDone.
  ///
  /// In en, this message translates to:
  /// **'Well done. {name} feels calmer too.'**
  String breathDone(Object name);

  /// No description provided for @groundTitle.
  ///
  /// In en, this message translates to:
  /// **'Here and now'**
  String get groundTitle;

  /// No description provided for @groundSubtitle.
  ///
  /// In en, this message translates to:
  /// **'5-4-3-2-1: bring your mind back to the room'**
  String get groundSubtitle;

  /// No description provided for @groundSee.
  ///
  /// In en, this message translates to:
  /// **'Name 5 things you can see'**
  String get groundSee;

  /// No description provided for @groundTouch.
  ///
  /// In en, this message translates to:
  /// **'Name 4 things you can touch'**
  String get groundTouch;

  /// No description provided for @groundHear.
  ///
  /// In en, this message translates to:
  /// **'Name 3 things you can hear'**
  String get groundHear;

  /// No description provided for @groundSmell.
  ///
  /// In en, this message translates to:
  /// **'Name 2 things you can smell'**
  String get groundSmell;

  /// No description provided for @groundTaste.
  ///
  /// In en, this message translates to:
  /// **'Name 1 thing you can taste'**
  String get groundTaste;

  /// No description provided for @groundTapHint.
  ///
  /// In en, this message translates to:
  /// **'Say each one in your head and tap a paw. {name} is counting with you.'**
  String groundTapHint(Object name);

  /// No description provided for @groundDone.
  ///
  /// In en, this message translates to:
  /// **'You\'re here, right now, with {name}. Well done.'**
  String groundDone(Object name);

  /// No description provided for @tasksTitle.
  ///
  /// In en, this message translates to:
  /// **'Today with {name}'**
  String tasksTitle(Object name);

  /// No description provided for @tasksEmpty.
  ///
  /// In en, this message translates to:
  /// **'No tasks yet. Add one small thing for today.'**
  String get tasksEmpty;

  /// No description provided for @tasksHint.
  ///
  /// In en, this message translates to:
  /// **'Add a small task…'**
  String get tasksHint;

  /// No description provided for @taskDoneCheer.
  ///
  /// In en, this message translates to:
  /// **'{name} is proud of you! +5 XP'**
  String taskDoneCheer(Object name);

  /// No description provided for @taskAdded.
  ///
  /// In en, this message translates to:
  /// **'Added to today\'s list: {what} ✅'**
  String taskAdded(Object what);

  /// No description provided for @actionFailed.
  ///
  /// In en, this message translates to:
  /// **'I wanted to do that, but something went wrong. Ask me again?'**
  String get actionFailed;

  /// No description provided for @remindersTitle.
  ///
  /// In en, this message translates to:
  /// **'Reminders'**
  String get remindersTitle;

  /// No description provided for @remindersHowTo.
  ///
  /// In en, this message translates to:
  /// **'Tip: in the chat, say \"Remind me in 20 minutes to drink water\" or \"Add task call grandma\".'**
  String get remindersHowTo;

  /// No description provided for @reminderNotifTitle.
  ///
  /// In en, this message translates to:
  /// **'{name} reminds you 🐾'**
  String reminderNotifTitle(Object name);

  /// No description provided for @reminderSet.
  ///
  /// In en, this message translates to:
  /// **'Got it! I\'ll remind you {when}: {what} ⏰'**
  String reminderSet(Object when, Object what);

  /// No description provided for @reminderTomorrowAt.
  ///
  /// In en, this message translates to:
  /// **'tomorrow at {time}'**
  String reminderTomorrowAt(Object time);

  /// No description provided for @chatSuggestRemind.
  ///
  /// In en, this message translates to:
  /// **'Remind me in 10 minutes to stretch'**
  String get chatSuggestRemind;

  /// No description provided for @chatSuggestTask.
  ///
  /// In en, this message translates to:
  /// **'Add task '**
  String get chatSuggestTask;

  /// No description provided for @gratitudeTitle.
  ///
  /// In en, this message translates to:
  /// **'Gratitude bones'**
  String get gratitudeTitle;

  /// No description provided for @gratitudeDesc.
  ///
  /// In en, this message translates to:
  /// **'Write one good thing from today. {name} buries it like a treasure bone and digs it up for you on a hard day.'**
  String gratitudeDesc(Object name);

  /// No description provided for @gratitudeHint.
  ///
  /// In en, this message translates to:
  /// **'Something good today…'**
  String get gratitudeHint;

  /// No description provided for @gratitudeBury.
  ///
  /// In en, this message translates to:
  /// **'Bury it'**
  String get gratitudeBury;

  /// No description provided for @gratitudeBuried.
  ///
  /// In en, this message translates to:
  /// **'{name} buried it carefully 🦴'**
  String gratitudeBuried(Object name);

  /// No description provided for @gratitudeCount.
  ///
  /// In en, this message translates to:
  /// **'Bones buried: {count}'**
  String gratitudeCount(int count);

  /// No description provided for @gratitudeDig.
  ///
  /// In en, this message translates to:
  /// **'Dig one up'**
  String get gratitudeDig;

  /// No description provided for @gratitudeDugTitle.
  ///
  /// In en, this message translates to:
  /// **'{name} dug up a memory for you'**
  String gratitudeDugTitle(Object name);

  /// No description provided for @gratitudeThanks.
  ///
  /// In en, this message translates to:
  /// **'Thank you'**
  String get gratitudeThanks;

  /// No description provided for @floatingPetOnLeave.
  ///
  /// In en, this message translates to:
  /// **'Your pet will join you on screen when you leave the app.'**
  String get floatingPetOnLeave;

  /// No description provided for @chatHandsFree.
  ///
  /// In en, this message translates to:
  /// **'Hands-free conversation'**
  String get chatHandsFree;

  /// No description provided for @chatSuggestRiddle.
  ///
  /// In en, this message translates to:
  /// **'Give me a riddle'**
  String get chatSuggestRiddle;

  /// No description provided for @wardrobeTitle.
  ///
  /// In en, this message translates to:
  /// **'{name}\'s wardrobe'**
  String wardrobeTitle(Object name);

  /// No description provided for @wardrobeCoat.
  ///
  /// In en, this message translates to:
  /// **'Coat'**
  String get wardrobeCoat;

  /// No description provided for @wardrobeMarks.
  ///
  /// In en, this message translates to:
  /// **'Marks'**
  String get wardrobeMarks;

  /// No description provided for @wardrobeEars.
  ///
  /// In en, this message translates to:
  /// **'Ears'**
  String get wardrobeEars;

  /// No description provided for @wardrobeHats.
  ///
  /// In en, this message translates to:
  /// **'Hats'**
  String get wardrobeHats;

  /// No description provided for @wardrobeNeck.
  ///
  /// In en, this message translates to:
  /// **'Around the neck'**
  String get wardrobeNeck;

  /// No description provided for @wardrobeGlasses.
  ///
  /// In en, this message translates to:
  /// **'Glasses'**
  String get wardrobeGlasses;

  /// No description provided for @wardrobeCollar.
  ///
  /// In en, this message translates to:
  /// **'Collar colour'**
  String get wardrobeCollar;

  /// No description provided for @wardrobeNone.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get wardrobeNone;

  /// No description provided for @wardrobeHint.
  ///
  /// In en, this message translates to:
  /// **'Play together to unlock more: {count} moments shared so far.'**
  String wardrobeHint(int count);

  /// No description provided for @coatCaramel.
  ///
  /// In en, this message translates to:
  /// **'Caramel'**
  String get coatCaramel;

  /// No description provided for @coatChocolate.
  ///
  /// In en, this message translates to:
  /// **'Chocolate'**
  String get coatChocolate;

  /// No description provided for @coatSnow.
  ///
  /// In en, this message translates to:
  /// **'Snow'**
  String get coatSnow;

  /// No description provided for @coatMidnight.
  ///
  /// In en, this message translates to:
  /// **'Midnight'**
  String get coatMidnight;

  /// No description provided for @coatGolden.
  ///
  /// In en, this message translates to:
  /// **'Golden'**
  String get coatGolden;

  /// No description provided for @coatAsh.
  ///
  /// In en, this message translates to:
  /// **'Ash'**
  String get coatAsh;

  /// No description provided for @markEyePatch.
  ///
  /// In en, this message translates to:
  /// **'Eye patch'**
  String get markEyePatch;

  /// No description provided for @markSpots.
  ///
  /// In en, this message translates to:
  /// **'Spots'**
  String get markSpots;

  /// No description provided for @markBlaze.
  ///
  /// In en, this message translates to:
  /// **'Blaze'**
  String get markBlaze;

  /// No description provided for @earsFloppy.
  ///
  /// In en, this message translates to:
  /// **'Floppy'**
  String get earsFloppy;

  /// No description provided for @earsPerky.
  ///
  /// In en, this message translates to:
  /// **'Perky'**
  String get earsPerky;

  /// No description provided for @hatParty.
  ///
  /// In en, this message translates to:
  /// **'Party hat'**
  String get hatParty;

  /// No description provided for @hatCrown.
  ///
  /// In en, this message translates to:
  /// **'Crown'**
  String get hatCrown;

  /// No description provided for @hatBeanie.
  ///
  /// In en, this message translates to:
  /// **'Winter beanie'**
  String get hatBeanie;

  /// No description provided for @hatCap.
  ///
  /// In en, this message translates to:
  /// **'Cap'**
  String get hatCap;

  /// No description provided for @hatFlower.
  ///
  /// In en, this message translates to:
  /// **'Flower'**
  String get hatFlower;

  /// No description provided for @neckBandana.
  ///
  /// In en, this message translates to:
  /// **'Bandana'**
  String get neckBandana;

  /// No description provided for @neckBowtie.
  ///
  /// In en, this message translates to:
  /// **'Bow tie'**
  String get neckBowtie;

  /// No description provided for @neckScarf.
  ///
  /// In en, this message translates to:
  /// **'Scarf'**
  String get neckScarf;

  /// No description provided for @glassesRound.
  ///
  /// In en, this message translates to:
  /// **'Round glasses'**
  String get glassesRound;

  /// No description provided for @glassesSun.
  ///
  /// In en, this message translates to:
  /// **'Sunglasses'**
  String get glassesSun;

  /// No description provided for @unlockPremium.
  ///
  /// In en, this message translates to:
  /// **'AnimAi+'**
  String get unlockPremium;

  /// No description provided for @unlockStage.
  ///
  /// In en, this message translates to:
  /// **'at {stage}'**
  String unlockStage(Object stage);

  /// No description provided for @unlockInteractions.
  ///
  /// In en, this message translates to:
  /// **'after {count} moments together'**
  String unlockInteractions(int count);

  /// No description provided for @senseDizzy.
  ///
  /// In en, this message translates to:
  /// **'Whoa whoa whoa! {name} is so dizzy… {gender, select, f{she} other{he}} sees three of you! 😵‍💫'**
  String senseDizzy(Object name, String gender);

  /// No description provided for @senseDark.
  ///
  /// In en, this message translates to:
  /// **'{name}: It got dark… is it bedtime? *yawn*'**
  String senseDark(Object name);

  /// No description provided for @senseLight.
  ///
  /// In en, this message translates to:
  /// **'{name}: Hey! Who turned on the light? 👀'**
  String senseLight(Object name);

  /// No description provided for @senseCharging.
  ///
  /// In en, this message translates to:
  /// **'{name}: Yum, electricity snacks for the phone! ⚡'**
  String senseCharging(Object name);

  /// No description provided for @senseBatteryLow.
  ///
  /// In en, this message translates to:
  /// **'{name}: The phone is at {level}%… we both need a recharge 🔋'**
  String senseBatteryLow(Object name, int level);

  /// No description provided for @senseMusic.
  ///
  /// In en, this message translates to:
  /// **'{name} hears music… dance time! 🎶'**
  String senseMusic(Object name);

  /// No description provided for @trickTrain.
  ///
  /// In en, this message translates to:
  /// **'Teach a trick by voice (hold: trick book)'**
  String get trickTrain;

  /// No description provided for @trickHint.
  ///
  /// In en, this message translates to:
  /// **'{name}: Say a command like \"sit\" or \"jump\"! I\'m listening 👂'**
  String trickHint(Object name);

  /// No description provided for @trickUnknown.
  ///
  /// In en, this message translates to:
  /// **'{name}: \"{heard}\"? I haven\'t learned that one yet 🤔'**
  String trickUnknown(Object name, Object heard);

  /// No description provided for @trickConfused.
  ///
  /// In en, this message translates to:
  /// **'{name}: I\'m trying to understand… try again!'**
  String trickConfused(Object name);

  /// No description provided for @trickDone.
  ///
  /// In en, this message translates to:
  /// **'{name}: Did I do it right? Pat me if I did! 🐾'**
  String trickDone(Object name);

  /// No description provided for @trickPraised.
  ///
  /// In en, this message translates to:
  /// **'{name}: Yay! I\'ll remember that! 💛'**
  String trickPraised(Object name);

  /// No description provided for @trickMastered.
  ///
  /// In en, this message translates to:
  /// **'{name} has mastered \"{trick}\"! 🏆'**
  String trickMastered(Object name, Object trick);

  /// No description provided for @trickBookTitle.
  ///
  /// In en, this message translates to:
  /// **'Trick book'**
  String get trickBookTitle;

  /// No description provided for @trickBookHelp.
  ///
  /// In en, this message translates to:
  /// **'Tap the mic and say the command. Pat or stroke the dog right after it gets it right: that\'s how it learns.'**
  String get trickBookHelp;

  /// No description provided for @trickSit.
  ///
  /// In en, this message translates to:
  /// **'Sit'**
  String get trickSit;

  /// No description provided for @trickLieDown.
  ///
  /// In en, this message translates to:
  /// **'Lie down'**
  String get trickLieDown;

  /// No description provided for @trickPaw.
  ///
  /// In en, this message translates to:
  /// **'Paw'**
  String get trickPaw;

  /// No description provided for @trickSpin.
  ///
  /// In en, this message translates to:
  /// **'Spin'**
  String get trickSpin;

  /// No description provided for @trickSpeak.
  ///
  /// In en, this message translates to:
  /// **'Speak'**
  String get trickSpeak;

  /// No description provided for @trickJump.
  ///
  /// In en, this message translates to:
  /// **'Jump'**
  String get trickJump;

  /// No description provided for @diaryTitle.
  ///
  /// In en, this message translates to:
  /// **'{name}\'s diary'**
  String diaryTitle(Object name);

  /// No description provided for @diaryCardDesc.
  ///
  /// In en, this message translates to:
  /// **'Every day {name} writes a page about your day together.'**
  String diaryCardDesc(Object name);

  /// No description provided for @diaryWrite.
  ///
  /// In en, this message translates to:
  /// **'Write today\'s page'**
  String get diaryWrite;

  /// No description provided for @diaryRewrite.
  ///
  /// In en, this message translates to:
  /// **'Rewrite today'**
  String get diaryRewrite;

  /// No description provided for @diaryEmpty.
  ///
  /// In en, this message translates to:
  /// **'No pages yet. Spend some time with {name}, then ask for today\'s page!'**
  String diaryEmpty(Object name);

  /// No description provided for @diaryShare.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get diaryShare;

  /// No description provided for @diaryDreamt.
  ///
  /// In en, this message translates to:
  /// **'That night it dreamt'**
  String get diaryDreamt;

  /// No description provided for @diaryShareLine.
  ///
  /// In en, this message translates to:
  /// **'Written by my pet in AnimAi 🐾'**
  String get diaryShareLine;

  /// No description provided for @alarmCardTitle.
  ///
  /// In en, this message translates to:
  /// **'Wake up with your pet'**
  String get alarmCardTitle;

  /// No description provided for @alarmCardDesc.
  ///
  /// In en, this message translates to:
  /// **'{name} barks and jumps until you give five pats. No more endless snoozing!'**
  String alarmCardDesc(Object name);

  /// No description provided for @alarmTry.
  ///
  /// In en, this message translates to:
  /// **'Try it now'**
  String get alarmTry;

  /// No description provided for @alarmTitle.
  ///
  /// In en, this message translates to:
  /// **'{name} is waking you up! ⏰'**
  String alarmTitle(Object name);

  /// No description provided for @alarmBody.
  ///
  /// In en, this message translates to:
  /// **'Good morning! Come and pat me 🐾'**
  String get alarmBody;

  /// No description provided for @alarmPatToStop.
  ///
  /// In en, this message translates to:
  /// **'Pat {name} {count} more times to wake up'**
  String alarmPatToStop(Object name, int count);

  /// No description provided for @alarmSnooze.
  ///
  /// In en, this message translates to:
  /// **'Snooze 9 min'**
  String get alarmSnooze;

  /// No description provided for @alarmGoodMorning.
  ///
  /// In en, this message translates to:
  /// **'Good morning! ☀️ {name} is so happy you\'re up!'**
  String alarmGoodMorning(Object name);

  /// No description provided for @alarmTasksToday.
  ///
  /// In en, this message translates to:
  /// **'You have {count} things to do today. You\'ve got this!'**
  String alarmTasksToday(int count);

  /// No description provided for @alarmStartDay.
  ///
  /// In en, this message translates to:
  /// **'Start my day'**
  String get alarmStartDay;

  /// No description provided for @storyTitle.
  ///
  /// In en, this message translates to:
  /// **'A bedtime story with {name}'**
  String storyTitle(Object name);

  /// No description provided for @storyGoodNight.
  ///
  /// In en, this message translates to:
  /// **'Good night… 🌙'**
  String get storyGoodNight;

  /// No description provided for @screenBreak.
  ///
  /// In en, this message translates to:
  /// **'{name}: We\'ve been on the phone for {minutes} minutes… shall we rest our eyes for a moment? 👀'**
  String screenBreak(Object name, int minutes);

  /// No description provided for @screenTitle.
  ///
  /// In en, this message translates to:
  /// **'Screen time'**
  String get screenTitle;

  /// No description provided for @screenDesc.
  ///
  /// In en, this message translates to:
  /// **'Let {name} see how long you use your phone each day, to remind you to take breaks. Allow usage access for AnimAi.'**
  String screenDesc(Object name);

  /// No description provided for @screenAllow.
  ///
  /// In en, this message translates to:
  /// **'Allow in Settings'**
  String get screenAllow;

  /// No description provided for @screenToday.
  ///
  /// In en, this message translates to:
  /// **'Today: {hours} h {minutes} min'**
  String screenToday(int hours, int minutes);

  /// No description provided for @screenLow.
  ///
  /// In en, this message translates to:
  /// **'{name}: Nice balance today! 🌿'**
  String screenLow(Object name);

  /// No description provided for @screenMid.
  ///
  /// In en, this message translates to:
  /// **'{name}: How about a little walk together? 🐾'**
  String screenMid(Object name);

  /// No description provided for @screenHigh.
  ///
  /// In en, this message translates to:
  /// **'{name}: That\'s a lot of screen today… let\'s put the phone down for a bit 💛'**
  String screenHigh(Object name);

  /// No description provided for @kidsMode.
  ///
  /// In en, this message translates to:
  /// **'Kids mode'**
  String get kidsMode;

  /// No description provided for @kidsModeDesc.
  ///
  /// In en, this message translates to:
  /// **'Parent PIN for settings, no ads or purchases, a simple safe chat and an optional daily play limit.'**
  String get kidsModeDesc;

  /// No description provided for @kidsModeOnNoLimit.
  ///
  /// In en, this message translates to:
  /// **'On · no daily limit'**
  String get kidsModeOnNoLimit;

  /// No description provided for @kidsModeOn.
  ///
  /// In en, this message translates to:
  /// **'On · {limit} min a day ({used} used today)'**
  String kidsModeOn(int limit, int used);

  /// No description provided for @kidsLimitTitle.
  ///
  /// In en, this message translates to:
  /// **'Daily play time'**
  String get kidsLimitTitle;

  /// No description provided for @kidsNoLimit.
  ///
  /// In en, this message translates to:
  /// **'No limit'**
  String get kidsNoLimit;

  /// No description provided for @kidsMinutes.
  ///
  /// In en, this message translates to:
  /// **'{minutes} minutes'**
  String kidsMinutes(int minutes);

  /// No description provided for @kidsResting.
  ///
  /// In en, this message translates to:
  /// **'{name} is sleeping now. Playtime is over for today: see you tomorrow! 🌙'**
  String kidsResting(Object name);

  /// No description provided for @kidsMoreTime.
  ///
  /// In en, this message translates to:
  /// **'Parent: 15 more minutes'**
  String get kidsMoreTime;

  /// No description provided for @pinCreate.
  ///
  /// In en, this message translates to:
  /// **'Create a parent PIN'**
  String get pinCreate;

  /// No description provided for @pinForParents.
  ///
  /// In en, this message translates to:
  /// **'Parent PIN'**
  String get pinForParents;

  /// No description provided for @pinEnter.
  ///
  /// In en, this message translates to:
  /// **'4-digit PIN'**
  String get pinEnter;

  /// No description provided for @pinRepeat.
  ///
  /// In en, this message translates to:
  /// **'Repeat the PIN'**
  String get pinRepeat;

  /// No description provided for @pinMismatch.
  ///
  /// In en, this message translates to:
  /// **'The PINs don\'t match'**
  String get pinMismatch;

  /// No description provided for @pinWrong.
  ///
  /// In en, this message translates to:
  /// **'Wrong PIN'**
  String get pinWrong;

  /// No description provided for @learnTitle.
  ///
  /// In en, this message translates to:
  /// **'Learn words with {name}'**
  String learnTitle(Object name);

  /// No description provided for @learnCardDesc.
  ///
  /// In en, this message translates to:
  /// **'A picture game: learn English or Arabic words while {name} cheers you on.'**
  String learnCardDesc(Object name);

  /// No description provided for @learnLanguage.
  ///
  /// In en, this message translates to:
  /// **'Learn:'**
  String get learnLanguage;

  /// No description provided for @learnListen.
  ///
  /// In en, this message translates to:
  /// **'Listen'**
  String get learnListen;

  /// No description provided for @learnAnimals.
  ///
  /// In en, this message translates to:
  /// **'Animals'**
  String get learnAnimals;

  /// No description provided for @learnFruits.
  ///
  /// In en, this message translates to:
  /// **'Fruits'**
  String get learnFruits;

  /// No description provided for @learnColors.
  ///
  /// In en, this message translates to:
  /// **'Colours'**
  String get learnColors;

  /// No description provided for @learnHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get learnHome;

  /// No description provided for @learnNumbers.
  ///
  /// In en, this message translates to:
  /// **'Numbers'**
  String get learnNumbers;

  /// No description provided for @playTitle.
  ///
  /// In en, this message translates to:
  /// **'Play-dates'**
  String get playTitle;

  /// No description provided for @playCardDesc.
  ///
  /// In en, this message translates to:
  /// **'Invite a friend\'s dog to play with {name}, no internet needed.'**
  String playCardDesc(Object name);

  /// No description provided for @playIntro.
  ///
  /// In en, this message translates to:
  /// **'Let a friend scan {name}\'s code with their phone camera, or send it in any chat. Paste their code below and their dog comes to play!'**
  String playIntro(Object name);

  /// No description provided for @playScanHint.
  ///
  /// In en, this message translates to:
  /// **'Scan with the phone camera to visit'**
  String get playScanHint;

  /// No description provided for @playShareCode.
  ///
  /// In en, this message translates to:
  /// **'Send code'**
  String get playShareCode;

  /// No description provided for @playCopyCode.
  ///
  /// In en, this message translates to:
  /// **'Copy code'**
  String get playCopyCode;

  /// No description provided for @playCopied.
  ///
  /// In en, this message translates to:
  /// **'Code copied'**
  String get playCopied;

  /// No description provided for @playShareText.
  ///
  /// In en, this message translates to:
  /// **'{name} wants to play with your dog in AnimAi! 🐾 Open this link on your phone: {link}'**
  String playShareText(Object name, Object link);

  /// No description provided for @playVisitTitle.
  ///
  /// In en, this message translates to:
  /// **'A friend\'s code'**
  String get playVisitTitle;

  /// No description provided for @playPasteHint.
  ///
  /// In en, this message translates to:
  /// **'Paste the code or link here'**
  String get playPasteHint;

  /// No description provided for @playCodeInvalid.
  ///
  /// In en, this message translates to:
  /// **'This doesn\'t look like a dog code'**
  String get playCodeInvalid;

  /// No description provided for @playFriends.
  ///
  /// In en, this message translates to:
  /// **'Friends'**
  String get playFriends;

  /// No description provided for @playVisits.
  ///
  /// In en, this message translates to:
  /// **'{count} play-dates'**
  String playVisits(int count);

  /// No description provided for @playAgain.
  ///
  /// In en, this message translates to:
  /// **'Play again'**
  String get playAgain;

  /// No description provided for @playSceneTitle.
  ///
  /// In en, this message translates to:
  /// **'{mine} & {friend}'**
  String playSceneTitle(Object mine, Object friend);

  /// No description provided for @playPlaying.
  ///
  /// In en, this message translates to:
  /// **'Playing together! 🐾'**
  String get playPlaying;

  /// No description provided for @playFriendsNow.
  ///
  /// In en, this message translates to:
  /// **'Best friends! 💛'**
  String get playFriendsNow;

  /// No description provided for @playNewFriend.
  ///
  /// In en, this message translates to:
  /// **'{name} is a new friend! +15 XP'**
  String playNewFriend(Object name);

  /// No description provided for @playWelcomeBack.
  ///
  /// In en, this message translates to:
  /// **'{name} again! Play-date number {count}'**
  String playWelcomeBack(Object name, int count);

  /// No description provided for @personalityLine.
  ///
  /// In en, this message translates to:
  /// **'{name} is {trait}'**
  String personalityLine(Object name, Object trait);

  /// No description provided for @traitPlayful.
  ///
  /// In en, this message translates to:
  /// **'playful 🎾'**
  String get traitPlayful;

  /// No description provided for @traitShy.
  ///
  /// In en, this message translates to:
  /// **'a little shy 🙈'**
  String get traitShy;

  /// No description provided for @traitLazy.
  ///
  /// In en, this message translates to:
  /// **'lazy and cuddly 😴'**
  String get traitLazy;

  /// No description provided for @traitCurious.
  ///
  /// In en, this message translates to:
  /// **'curious 🔍'**
  String get traitCurious;

  /// No description provided for @traitCheeky.
  ///
  /// In en, this message translates to:
  /// **'cheeky 😜'**
  String get traitCheeky;

  /// No description provided for @anotherPuppy.
  ///
  /// In en, this message translates to:
  /// **'Show me another one'**
  String get anotherPuppy;

  /// No description provided for @levelGrowsIn.
  ///
  /// In en, this message translates to:
  /// **'{stage} · grows up in {days} days'**
  String levelGrowsIn(Object stage, int days);

  /// No description provided for @voiceCallToggle.
  ///
  /// In en, this message translates to:
  /// **'Call by name'**
  String get voiceCallToggle;

  /// No description provided for @voiceCallHint.
  ///
  /// In en, this message translates to:
  /// **'{name}: Call my name, then tell me what to do! Like \"{name}, jump!\" 👂'**
  String voiceCallHint(Object name);

  /// No description provided for @voiceYes.
  ///
  /// In en, this message translates to:
  /// **'{name}: Yes? I\'m listening 👂'**
  String voiceYes(Object name);

  /// No description provided for @voiceLove.
  ///
  /// In en, this message translates to:
  /// **'{name}: I love you more! 💛'**
  String voiceLove(Object name);

  /// No description provided for @voiceComing.
  ///
  /// In en, this message translates to:
  /// **'{name}: Coming! 🐾'**
  String voiceComing(Object name);

  /// No description provided for @voiceSleepy.
  ///
  /// In en, this message translates to:
  /// **'{name}: Nap time… *yawn*'**
  String voiceSleepy(Object name);

  /// No description provided for @voiceHello.
  ///
  /// In en, this message translates to:
  /// **'{name}: Hi hi hi! 🐶'**
  String voiceHello(Object name);

  /// No description provided for @trickRollOver.
  ///
  /// In en, this message translates to:
  /// **'Roll over'**
  String get trickRollOver;

  /// No description provided for @jokeStyle.
  ///
  /// In en, this message translates to:
  /// **'Joke style'**
  String get jokeStyle;

  /// No description provided for @jokeKids.
  ///
  /// In en, this message translates to:
  /// **'For kids: sweet and silly'**
  String get jokeKids;

  /// No description provided for @jokeWitty.
  ///
  /// In en, this message translates to:
  /// **'Witty: clever wordplay for grown-ups'**
  String get jokeWitty;

  /// No description provided for @jokeSarcastic.
  ///
  /// In en, this message translates to:
  /// **'Sarcastic: bold, cheeky, breaks the fourth wall'**
  String get jokeSarcastic;

  /// No description provided for @jokeKidsForced.
  ///
  /// In en, this message translates to:
  /// **'Kids mode keeps jokes for kids'**
  String get jokeKidsForced;

  /// No description provided for @coatOrangeTabby.
  ///
  /// In en, this message translates to:
  /// **'Orange tabby'**
  String get coatOrangeTabby;

  /// No description provided for @coatGrayTabby.
  ///
  /// In en, this message translates to:
  /// **'Gray tabby'**
  String get coatGrayTabby;

  /// No description provided for @coatCalico.
  ///
  /// In en, this message translates to:
  /// **'Calico'**
  String get coatCalico;

  /// No description provided for @coatSiamese.
  ///
  /// In en, this message translates to:
  /// **'Siamese'**
  String get coatSiamese;

  /// No description provided for @coatDutch.
  ///
  /// In en, this message translates to:
  /// **'Dutch'**
  String get coatDutch;

  /// No description provided for @markStripes.
  ///
  /// In en, this message translates to:
  /// **'Tabby stripes'**
  String get markStripes;

  /// No description provided for @markPoints.
  ///
  /// In en, this message translates to:
  /// **'Colour points'**
  String get markPoints;

  /// No description provided for @markPatches.
  ///
  /// In en, this message translates to:
  /// **'Patches'**
  String get markPatches;

  /// No description provided for @markSocks.
  ///
  /// In en, this message translates to:
  /// **'White socks'**
  String get markSocks;

  /// No description provided for @markMask.
  ///
  /// In en, this message translates to:
  /// **'Dark mask'**
  String get markMask;

  /// No description provided for @markTailTip.
  ///
  /// In en, this message translates to:
  /// **'Coloured tail tip'**
  String get markTailTip;

  /// No description provided for @markBelly.
  ///
  /// In en, this message translates to:
  /// **'Pale belly'**
  String get markBelly;

  /// No description provided for @coatTortoiseshell.
  ///
  /// In en, this message translates to:
  /// **'Tortoiseshell'**
  String get coatTortoiseshell;

  /// No description provided for @coatTuxedo.
  ///
  /// In en, this message translates to:
  /// **'Tuxedo'**
  String get coatTuxedo;

  /// No description provided for @coatAgouti.
  ///
  /// In en, this message translates to:
  /// **'Agouti'**
  String get coatAgouti;

  /// No description provided for @coatChinchilla.
  ///
  /// In en, this message translates to:
  /// **'Chinchilla'**
  String get coatChinchilla;

  /// No description provided for @earsUpright.
  ///
  /// In en, this message translates to:
  /// **'Upright'**
  String get earsUpright;

  /// No description provided for @earsLop.
  ///
  /// In en, this message translates to:
  /// **'Lop'**
  String get earsLop;

  /// No description provided for @voiceHeardNothing.
  ///
  /// In en, this message translates to:
  /// **'{name}: I didn\'t catch any words 👂 Come a little closer and say e.g. \"{name}, jump!\"'**
  String voiceHeardNothing(String name);

  /// No description provided for @voiceNeedsNetwork.
  ///
  /// In en, this message translates to:
  /// **'Speech recognition needs the internet, or the offline language pack (Settings › Google › Voice › Offline speech recognition).'**
  String get voiceNeedsNetwork;

  /// No description provided for @voiceHeard.
  ///
  /// In en, this message translates to:
  /// **'👂 \"{words}\"'**
  String voiceHeard(String words);

  /// No description provided for @whistleCome.
  ///
  /// In en, this message translates to:
  /// **'{name}: A whistle! Coming! 🐾'**
  String whistleCome(String name);

  /// No description provided for @clapLook.
  ///
  /// In en, this message translates to:
  /// **'{name}: 👀 Yes?'**
  String clapLook(String name);

  /// No description provided for @whistleHint.
  ///
  /// In en, this message translates to:
  /// **'Whistle or clap and {name} comes running — works offline.'**
  String whistleHint(String name);

  /// No description provided for @wardrobeBed.
  ///
  /// In en, this message translates to:
  /// **'Bed'**
  String get wardrobeBed;

  /// No description provided for @bedCushion.
  ///
  /// In en, this message translates to:
  /// **'Cushion'**
  String get bedCushion;

  /// No description provided for @bedPlaid.
  ///
  /// In en, this message translates to:
  /// **'Plaid pillow'**
  String get bedPlaid;

  /// No description provided for @bedHeart.
  ///
  /// In en, this message translates to:
  /// **'Heart'**
  String get bedHeart;

  /// No description provided for @bedDonut.
  ///
  /// In en, this message translates to:
  /// **'Fluffy donut'**
  String get bedDonut;

  /// No description provided for @bedCloud.
  ///
  /// In en, this message translates to:
  /// **'Dream cloud'**
  String get bedCloud;

  /// No description provided for @bedRoyal.
  ///
  /// In en, this message translates to:
  /// **'Royal velvet'**
  String get bedRoyal;

  /// No description provided for @bedNightSky.
  ///
  /// In en, this message translates to:
  /// **'Starry night'**
  String get bedNightSky;

  /// No description provided for @bedStrawberry.
  ///
  /// In en, this message translates to:
  /// **'Strawberry'**
  String get bedStrawberry;

  /// No description provided for @voiceAwake.
  ///
  /// In en, this message translates to:
  /// **'{name}: *stretch* I\'m up, I\'m up! ☀️'**
  String voiceAwake(String name);

  /// No description provided for @voiceStay.
  ///
  /// In en, this message translates to:
  /// **'{name}: Staying right here. 🐾'**
  String voiceStay(String name);

  /// No description provided for @freeAnswersTitle.
  ///
  /// In en, this message translates to:
  /// **'Free answers (no filtering)'**
  String get freeAnswersTitle;

  /// No description provided for @freeAnswersDesc.
  ///
  /// In en, this message translates to:
  /// **'Sends your message to the model without the pet persona, canned replies, blocked-word list, language check or 320-character cap, so the model answers freely and completely. Off = the child-safe default. Not used in kids mode.'**
  String get freeAnswersDesc;

  /// No description provided for @voiceLanguage.
  ///
  /// In en, this message translates to:
  /// **'Voice command language'**
  String get voiceLanguage;

  /// No description provided for @voiceLangAuto.
  ///
  /// In en, this message translates to:
  /// **'Automatic: Arabic and English together'**
  String get voiceLangAuto;

  /// No description provided for @voiceLangAr.
  ///
  /// In en, this message translates to:
  /// **'Arabic only'**
  String get voiceLangAr;

  /// No description provided for @voiceLangEn.
  ///
  /// In en, this message translates to:
  /// **'English only'**
  String get voiceLangEn;

  /// No description provided for @waitTitle.
  ///
  /// In en, this message translates to:
  /// **'Waiting timer'**
  String get waitTitle;

  /// No description provided for @waitHowLong.
  ///
  /// In en, this message translates to:
  /// **'How long is the wait?'**
  String get waitHowLong;

  /// No description provided for @waitMinutes.
  ///
  /// In en, this message translates to:
  /// **'{minutes} min'**
  String waitMinutes(String minutes);

  /// No description provided for @waitRemainingLabel.
  ///
  /// In en, this message translates to:
  /// **'Time remaining: {time}'**
  String waitRemainingLabel(String time);

  /// No description provided for @waitProgressLabel.
  ///
  /// In en, this message translates to:
  /// **'How much of the wait has passed'**
  String get waitProgressLabel;

  /// No description provided for @waitPause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get waitPause;

  /// No description provided for @waitResume.
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get waitResume;

  /// No description provided for @waitPlusOne.
  ///
  /// In en, this message translates to:
  /// **'+1 min'**
  String get waitPlusOne;

  /// No description provided for @waitPlusFive.
  ///
  /// In en, this message translates to:
  /// **'+5 min'**
  String get waitPlusFive;

  /// No description provided for @waitStop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get waitStop;

  /// No description provided for @waitAgain.
  ///
  /// In en, this message translates to:
  /// **'Start again'**
  String get waitAgain;

  /// No description provided for @waitMinutesLeft.
  ///
  /// In en, this message translates to:
  /// **'{minutes} minutes left.'**
  String waitMinutesLeft(int minutes);

  /// No description provided for @waitFinished.
  ///
  /// In en, this message translates to:
  /// **'Time\'s up. The wait is over.'**
  String get waitFinished;

  /// No description provided for @waitNothing.
  ///
  /// In en, this message translates to:
  /// **'Nothing needs doing right now.'**
  String get waitNothing;

  /// No description provided for @sensorySettings.
  ///
  /// In en, this message translates to:
  /// **'Sensory comfort'**
  String get sensorySettings;

  /// No description provided for @sensorySettingsDesc.
  ///
  /// In en, this message translates to:
  /// **'Change how much the pet moves, flashes and vibrates.'**
  String get sensorySettingsDesc;

  /// No description provided for @reduceMotion.
  ///
  /// In en, this message translates to:
  /// **'Less movement'**
  String get reduceMotion;

  /// No description provided for @reduceMotionDesc.
  ///
  /// In en, this message translates to:
  /// **'The pet holds still and only its face moves. Useful when moving background is hard to look past.'**
  String get reduceMotionDesc;

  /// No description provided for @dimFlashing.
  ///
  /// In en, this message translates to:
  /// **'No flashing'**
  String get dimFlashing;

  /// No description provided for @dimFlashingDesc.
  ///
  /// In en, this message translates to:
  /// **'Stops bright flashes and colour bursts. The pet still walks around if movement is left on.'**
  String get dimFlashingDesc;

  /// No description provided for @hapticsLabel.
  ///
  /// In en, this message translates to:
  /// **'Vibration'**
  String get hapticsLabel;

  /// No description provided for @hapticsDesc.
  ///
  /// In en, this message translates to:
  /// **'Let the phone vibrate for the pet\'s reactions.'**
  String get hapticsDesc;

  /// No description provided for @touchDelay.
  ///
  /// In en, this message translates to:
  /// **'Tap response delay'**
  String get touchDelay;

  /// No description provided for @touchDelayDesc.
  ///
  /// In en, this message translates to:
  /// **'Wait a moment before the pet reacts, so an accidental brush is not an answer.'**
  String get touchDelayDesc;

  /// No description provided for @touchDelayNone.
  ///
  /// In en, this message translates to:
  /// **'No delay'**
  String get touchDelayNone;

  /// No description provided for @documents.
  ///
  /// In en, this message translates to:
  /// **'Documents'**
  String get documents;

  /// No description provided for @documentsDesc.
  ///
  /// In en, this message translates to:
  /// **'Read a file, and ask about what it says.'**
  String get documentsDesc;

  /// No description provided for @documentsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No documents yet.'**
  String get documentsEmpty;

  /// No description provided for @documentsEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Import a PDF or a text file. A scanned page can be read too, but that result is a guess and is marked as one.'**
  String get documentsEmptyHint;

  /// No description provided for @documentImport.
  ///
  /// In en, this message translates to:
  /// **'Import a file'**
  String get documentImport;

  /// No description provided for @archiveSearch.
  ///
  /// In en, this message translates to:
  /// **'Search my folders'**
  String get archiveSearch;

  /// No description provided for @archiveAllFilesTitle.
  ///
  /// In en, this message translates to:
  /// **'Search every file on the phone'**
  String get archiveAllFilesTitle;

  /// No description provided for @archiveAllFilesNeedSettings.
  ///
  /// In en, this message translates to:
  /// **'Nothing changed. Android did not open its settings page on this device.'**
  String get archiveAllFilesNeedSettings;

  /// No description provided for @archiveAllFilesExplainTitle.
  ///
  /// In en, this message translates to:
  /// **'Allow all files?'**
  String get archiveAllFilesExplainTitle;

  /// No description provided for @archiveAllFilesExplainBody.
  ///
  /// In en, this message translates to:
  /// **'The folder picker keeps this app inside the folders you choose, which is enough for most people. Full access covers the rest of shared storage in one search instead of adding folders one by one. Either way the app reads a file only when you search for a word or open a result.'**
  String get archiveAllFilesExplainBody;

  /// No description provided for @archiveAllFilesExplainAllow.
  ///
  /// In en, this message translates to:
  /// **'Open the settings page'**
  String get archiveAllFilesExplainAllow;

  /// No description provided for @archiveAllFilesExplainCancel.
  ///
  /// In en, this message translates to:
  /// **'Keep folders only'**
  String get archiveAllFilesExplainCancel;

  /// No description provided for @archiveAllFilesOn.
  ///
  /// In en, this message translates to:
  /// **'On. Searches can reach every shared folder.'**
  String get archiveAllFilesOn;

  /// No description provided for @archiveAllFilesOff.
  ///
  /// In en, this message translates to:
  /// **'Off. Searches stay inside the folders you added.'**
  String get archiveAllFilesOff;

  /// No description provided for @archiveFolderTemporary.
  ///
  /// In en, this message translates to:
  /// **'Added for now. This folder's provider refused a lasting permission, so you may need to add it again after the app restarts.'**
  String get archiveFolderTemporary;

  /// No description provided for @documentReading.
  ///
  /// In en, this message translates to:
  /// **'Reading…'**
  String get documentReading;

  /// No description provided for @documentReadingScan.
  ///
  /// In en, this message translates to:
  /// **'This page is a picture. Reading the letters takes a moment, and the result may be imperfect.'**
  String get documentReadingScan;

  /// No description provided for @documentReadingScanPdf.
  ///
  /// In en, this message translates to:
  /// **'This PDF is only page pictures, with no text layer. Reading the letters takes a moment, and the result may be imperfect.'**
  String get documentReadingScanPdf;

  /// No description provided for @documentScanPartial.
  ///
  /// In en, this message translates to:
  /// **'Only the first {count} pages were read; the rest of the scan was skipped.'**
  String documentScanPartial(int count);

  /// No description provided for @documentScanConfirm.
  ///
  /// In en, this message translates to:
  /// **'Read it as text anyway'**
  String get documentScanConfirm;

  /// No description provided for @documentScanCancel.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get documentScanCancel;

  /// No description provided for @documentPassword.
  ///
  /// In en, this message translates to:
  /// **'This file is locked. Remove its password on a computer, then import it again.'**
  String get documentPassword;

  /// No description provided for @documentDamaged.
  ///
  /// In en, this message translates to:
  /// **'This file could not be opened. It may be damaged.'**
  String get documentDamaged;

  /// No description provided for @documentTooLarge.
  ///
  /// In en, this message translates to:
  /// **'This file is too large to open on a phone.'**
  String get documentTooLarge;

  /// No description provided for @documentUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Only PDF and text files can be imported.'**
  String get documentUnsupported;

  /// No description provided for @documentEmpty.
  ///
  /// In en, this message translates to:
  /// **'This file has nothing in it.'**
  String get documentEmpty;

  /// No description provided for @documentMissing.
  ///
  /// In en, this message translates to:
  /// **'That file is no longer there.'**
  String get documentMissing;

  /// No description provided for @documentUnreadable.
  ///
  /// In en, this message translates to:
  /// **'That file could not be read.'**
  String get documentUnreadable;

  /// No description provided for @documentNoLanguage.
  ///
  /// In en, this message translates to:
  /// **'That language is not installed.'**
  String get documentNoLanguage;

  /// No description provided for @documentNoText.
  ///
  /// In en, this message translates to:
  /// **'No text was found in that picture.'**
  String get documentNoText;

  /// No description provided for @documentGuess.
  ///
  /// In en, this message translates to:
  /// **'Read from a picture'**
  String get documentGuess;

  /// No description provided for @documentExact.
  ///
  /// In en, this message translates to:
  /// **'From the file itself'**
  String get documentExact;

  /// No description provided for @documentPages.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 page} other{{count} pages}}'**
  String documentPages(num count);

  /// No description provided for @documentDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get documentDelete;

  /// No description provided for @documentDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete this document? The original file stays where it is.'**
  String get documentDeleteConfirm;

  /// No description provided for @documentRename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get documentRename;

  /// No description provided for @documentSearch.
  ///
  /// In en, this message translates to:
  /// **'Search inside'**
  String get documentSearch;

  /// No description provided for @documentNoMatch.
  ///
  /// In en, this message translates to:
  /// **'Nothing in this document matches that.'**
  String get documentNoMatch;

  /// No description provided for @documentSource.
  ///
  /// In en, this message translates to:
  /// **'Source'**
  String get documentSource;

  /// No description provided for @documentConfidence.
  ///
  /// In en, this message translates to:
  /// **'How sure'**
  String get documentConfidence;

  /// No description provided for @aacTitle.
  ///
  /// In en, this message translates to:
  /// **'Talk with pictures'**
  String get aacTitle;

  /// No description provided for @aacBack.
  ///
  /// In en, this message translates to:
  /// **'Back to the first board'**
  String get aacBack;

  /// No description provided for @aacSentenceHint.
  ///
  /// In en, this message translates to:
  /// **'Tap pictures to build a sentence'**
  String get aacSentenceHint;

  /// No description provided for @aacSpeak.
  ///
  /// In en, this message translates to:
  /// **'Say it'**
  String get aacSpeak;

  /// No description provided for @aacBackspace.
  ///
  /// In en, this message translates to:
  /// **'Undo last word'**
  String get aacBackspace;

  /// No description provided for @aacClear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get aacClear;

  /// No description provided for @boardHome.
  ///
  /// In en, this message translates to:
  /// **'First words'**
  String get boardHome;

  /// No description provided for @boardFood.
  ///
  /// In en, this message translates to:
  /// **'Food and drink'**
  String get boardFood;

  /// No description provided for @boardFeel.
  ///
  /// In en, this message translates to:
  /// **'How I feel'**
  String get boardFeel;

  /// No description provided for @aacI.
  ///
  /// In en, this message translates to:
  /// **'I'**
  String get aacI;

  /// No description provided for @aacWant.
  ///
  /// In en, this message translates to:
  /// **'want'**
  String get aacWant;

  /// No description provided for @aacMore.
  ///
  /// In en, this message translates to:
  /// **'more'**
  String get aacMore;

  /// No description provided for @aacStop.
  ///
  /// In en, this message translates to:
  /// **'stop'**
  String get aacStop;

  /// No description provided for @aacHelp.
  ///
  /// In en, this message translates to:
  /// **'help'**
  String get aacHelp;

  /// No description provided for @aacYes.
  ///
  /// In en, this message translates to:
  /// **'yes'**
  String get aacYes;

  /// No description provided for @aacNo.
  ///
  /// In en, this message translates to:
  /// **'no'**
  String get aacNo;

  /// No description provided for @aacFinished.
  ///
  /// In en, this message translates to:
  /// **'finished'**
  String get aacFinished;

  /// No description provided for @aacFood.
  ///
  /// In en, this message translates to:
  /// **'food'**
  String get aacFood;

  /// No description provided for @aacFeel.
  ///
  /// In en, this message translates to:
  /// **'feel'**
  String get aacFeel;

  /// No description provided for @aacPlease.
  ///
  /// In en, this message translates to:
  /// **'please'**
  String get aacPlease;

  /// No description provided for @aacThanks.
  ///
  /// In en, this message translates to:
  /// **'thank you'**
  String get aacThanks;

  /// No description provided for @aacWater.
  ///
  /// In en, this message translates to:
  /// **'water'**
  String get aacWater;

  /// No description provided for @aacMilk.
  ///
  /// In en, this message translates to:
  /// **'milk'**
  String get aacMilk;

  /// No description provided for @aacBread.
  ///
  /// In en, this message translates to:
  /// **'bread'**
  String get aacBread;

  /// No description provided for @aacRice.
  ///
  /// In en, this message translates to:
  /// **'rice'**
  String get aacRice;

  /// No description provided for @aacFruit.
  ///
  /// In en, this message translates to:
  /// **'fruit'**
  String get aacFruit;

  /// No description provided for @aacJuice.
  ///
  /// In en, this message translates to:
  /// **'juice'**
  String get aacJuice;

  /// No description provided for @aacHot.
  ///
  /// In en, this message translates to:
  /// **'hot'**
  String get aacHot;

  /// No description provided for @aacCold.
  ///
  /// In en, this message translates to:
  /// **'cold'**
  String get aacCold;

  /// No description provided for @aacHappy.
  ///
  /// In en, this message translates to:
  /// **'happy'**
  String get aacHappy;

  /// No description provided for @aacSad.
  ///
  /// In en, this message translates to:
  /// **'sad'**
  String get aacSad;

  /// No description provided for @aacTired.
  ///
  /// In en, this message translates to:
  /// **'tired'**
  String get aacTired;

  /// No description provided for @aacScared.
  ///
  /// In en, this message translates to:
  /// **'scared'**
  String get aacScared;

  /// No description provided for @aacAngry.
  ///
  /// In en, this message translates to:
  /// **'angry'**
  String get aacAngry;

  /// No description provided for @aacHurt.
  ///
  /// In en, this message translates to:
  /// **'hurt'**
  String get aacHurt;

  /// No description provided for @aacLoud.
  ///
  /// In en, this message translates to:
  /// **'loud'**
  String get aacLoud;

  /// No description provided for @aacQuiet.
  ///
  /// In en, this message translates to:
  /// **'quiet'**
  String get aacQuiet;

  /// No description provided for @feelingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Name how I feel'**
  String get feelingsTitle;

  /// No description provided for @feelingsPrompt.
  ///
  /// In en, this message translates to:
  /// **'Which of these is closest?'**
  String get feelingsPrompt;

  /// No description provided for @feelingsAgain.
  ///
  /// In en, this message translates to:
  /// **'Name it again'**
  String get feelingsAgain;

  /// No description provided for @feelingsRecorded.
  ///
  /// In en, this message translates to:
  /// **'Recorded. Nothing else is required of you.'**
  String get feelingsRecorded;

  /// No description provided for @feelingsMightHelp.
  ///
  /// In en, this message translates to:
  /// **'Sometimes one of these helps'**
  String get feelingsMightHelp;

  /// No description provided for @feelingHeavy.
  ///
  /// In en, this message translates to:
  /// **'Heavy'**
  String get feelingHeavy;

  /// No description provided for @feelingTense.
  ///
  /// In en, this message translates to:
  /// **'Wound up'**
  String get feelingTense;

  /// No description provided for @feelingTired.
  ///
  /// In en, this message translates to:
  /// **'Worn out'**
  String get feelingTired;

  /// No description provided for @feelingBody.
  ///
  /// In en, this message translates to:
  /// **'In my body'**
  String get feelingBody;

  /// No description provided for @feelingOkay.
  ///
  /// In en, this message translates to:
  /// **'All right'**
  String get feelingOkay;

  /// No description provided for @feelingSad.
  ///
  /// In en, this message translates to:
  /// **'sad'**
  String get feelingSad;

  /// No description provided for @feelingLonely.
  ///
  /// In en, this message translates to:
  /// **'lonely'**
  String get feelingLonely;

  /// No description provided for @feelingEmpty.
  ///
  /// In en, this message translates to:
  /// **'empty'**
  String get feelingEmpty;

  /// No description provided for @feelingHurt.
  ///
  /// In en, this message translates to:
  /// **'hurt'**
  String get feelingHurt;

  /// No description provided for @feelingAnxious.
  ///
  /// In en, this message translates to:
  /// **'anxious'**
  String get feelingAnxious;

  /// No description provided for @feelingAngry.
  ///
  /// In en, this message translates to:
  /// **'angry'**
  String get feelingAngry;

  /// No description provided for @feelingOverwhelmed.
  ///
  /// In en, this message translates to:
  /// **'overwhelmed'**
  String get feelingOverwhelmed;

  /// No description provided for @feelingScared.
  ///
  /// In en, this message translates to:
  /// **'scared'**
  String get feelingScared;

  /// No description provided for @feelingExhausted.
  ///
  /// In en, this message translates to:
  /// **'exhausted'**
  String get feelingExhausted;

  /// No description provided for @feelingSleepy.
  ///
  /// In en, this message translates to:
  /// **'sleepy'**
  String get feelingSleepy;

  /// No description provided for @feelingNumb.
  ///
  /// In en, this message translates to:
  /// **'numb'**
  String get feelingNumb;

  /// No description provided for @feelingRestless.
  ///
  /// In en, this message translates to:
  /// **'restless'**
  String get feelingRestless;

  /// No description provided for @feelingHungry.
  ///
  /// In en, this message translates to:
  /// **'hungry'**
  String get feelingHungry;

  /// No description provided for @feelingThirsty.
  ///
  /// In en, this message translates to:
  /// **'thirsty'**
  String get feelingThirsty;

  /// No description provided for @feelingHot.
  ///
  /// In en, this message translates to:
  /// **'too hot'**
  String get feelingHot;

  /// No description provided for @feelingCold.
  ///
  /// In en, this message translates to:
  /// **'too cold'**
  String get feelingCold;

  /// No description provided for @feelingCalm.
  ///
  /// In en, this message translates to:
  /// **'calm'**
  String get feelingCalm;

  /// No description provided for @feelingOkayWord.
  ///
  /// In en, this message translates to:
  /// **'okay'**
  String get feelingOkayWord;

  /// No description provided for @feelingGrateful.
  ///
  /// In en, this message translates to:
  /// **'grateful'**
  String get feelingGrateful;

  /// No description provided for @feelingHopeful.
  ///
  /// In en, this message translates to:
  /// **'hopeful'**
  String get feelingHopeful;

  /// No description provided for @needWater.
  ///
  /// In en, this message translates to:
  /// **'water'**
  String get needWater;

  /// No description provided for @needRest.
  ///
  /// In en, this message translates to:
  /// **'rest'**
  String get needRest;

  /// No description provided for @needQuiet.
  ///
  /// In en, this message translates to:
  /// **'quiet'**
  String get needQuiet;

  /// No description provided for @needCompany.
  ///
  /// In en, this message translates to:
  /// **'company'**
  String get needCompany;

  /// No description provided for @needAir.
  ///
  /// In en, this message translates to:
  /// **'fresh air'**
  String get needAir;

  /// No description provided for @needFood.
  ///
  /// In en, this message translates to:
  /// **'food'**
  String get needFood;

  /// No description provided for @needTalk.
  ///
  /// In en, this message translates to:
  /// **'talk about it'**
  String get needTalk;

  /// No description provided for @needMove.
  ///
  /// In en, this message translates to:
  /// **'move'**
  String get needMove;

  /// No description provided for @routineTitle.
  ///
  /// In en, this message translates to:
  /// **'My day'**
  String get routineTitle;

  /// No description provided for @routineWake.
  ///
  /// In en, this message translates to:
  /// **'wake up'**
  String get routineWake;

  /// No description provided for @routineWash.
  ///
  /// In en, this message translates to:
  /// **'wash'**
  String get routineWash;

  /// No description provided for @routineBreakfast.
  ///
  /// In en, this message translates to:
  /// **'breakfast'**
  String get routineBreakfast;

  /// No description provided for @routineTeeth.
  ///
  /// In en, this message translates to:
  /// **'brush teeth'**
  String get routineTeeth;

  /// No description provided for @routineOutside.
  ///
  /// In en, this message translates to:
  /// **'go outside'**
  String get routineOutside;

  /// No description provided for @routineDinner.
  ///
  /// In en, this message translates to:
  /// **'dinner'**
  String get routineDinner;

  /// No description provided for @routineBed.
  ///
  /// In en, this message translates to:
  /// **'bedtime'**
  String get routineBed;

  /// No description provided for @routineGap.
  ///
  /// In en, this message translates to:
  /// **'A quiet moment'**
  String get routineGap;

  /// No description provided for @routineDone.
  ///
  /// In en, this message translates to:
  /// **'The day is done'**
  String get routineDone;

  /// No description provided for @routineDoneBody.
  ///
  /// In en, this message translates to:
  /// **'Nothing else is expected of you today.'**
  String get routineDoneBody;

  /// No description provided for @routineOptional.
  ///
  /// In en, this message translates to:
  /// **'you may skip this one'**
  String get routineOptional;

  /// No description provided for @routineThen.
  ///
  /// In en, this message translates to:
  /// **'Then: {step}'**
  String routineThen(String step);

  /// No description provided for @routineInMinutes.
  ///
  /// In en, this message translates to:
  /// **'In {minutes} min: {step}'**
  String routineInMinutes(int minutes, String step);

  /// No description provided for @routineMinutesLeft.
  ///
  /// In en, this message translates to:
  /// **'{minutes} min left'**
  String routineMinutesLeft(int minutes);

  /// No description provided for @routineNoScore.
  ///
  /// In en, this message translates to:
  /// **'No score, no streak. This is only a map of the day.'**
  String get routineNoScore;

  /// No description provided for @routineEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit the day'**
  String get routineEdit;

  /// No description provided for @routineEditExplain.
  ///
  /// In en, this message translates to:
  /// **'Set what time each part of the day starts. The strip shows the three steps around the current time. Turning a step off hides it without losing the time you picked, so you can turn it back on later.'**
  String get routineEditExplain;

  /// No description provided for @routineNeedsOneStep.
  ///
  /// In en, this message translates to:
  /// **'Keep at least one step. An empty day makes the strip say the day is over, even in the morning.'**
  String get routineNeedsOneStep;

  /// No description provided for @routineResetDefault.
  ///
  /// In en, this message translates to:
  /// **'Back to the suggested day'**
  String get routineResetDefault;

  /// No description provided for @routineResetExplain.
  ///
  /// In en, this message translates to:
  /// **'Puts the day back to the one the app suggests. It is a suggestion, not a rule, and you can edit it again at any time.'**
  String get routineResetExplain;

  /// No description provided for @helpTitle.
  ///
  /// In en, this message translates to:
  /// **'Help me say it'**
  String get helpTitle;

  /// No description provided for @documentScanLanguage.
  ///
  /// In en, this message translates to:
  /// **'Which language is the page in?'**
  String get documentScanLanguage;

  /// No description provided for @languageArabic.
  ///
  /// In en, this message translates to:
  /// **'Arabic'**
  String get languageArabic;

  /// No description provided for @languageFrench.
  ///
  /// In en, this message translates to:
  /// **'French'**
  String get languageFrench;

  /// No description provided for @languageEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// No description provided for @languageTurkish.
  ///
  /// In en, this message translates to:
  /// **'Turkish'**
  String get languageTurkish;

  /// No description provided for @languageSpanish.
  ///
  /// In en, this message translates to:
  /// **'Spanish'**
  String get languageSpanish;

  /// No description provided for @languageGerman.
  ///
  /// In en, this message translates to:
  /// **'German'**
  String get languageGerman;

  /// No description provided for @languagePersian.
  ///
  /// In en, this message translates to:
  /// **'Persian'**
  String get languagePersian;

  /// No description provided for @languageUrdu.
  ///
  /// In en, this message translates to:
  /// **'Urdu'**
  String get languageUrdu;

  /// No description provided for @soundCues.
  ///
  /// In en, this message translates to:
  /// **'Single sounds'**
  String get soundCues;

  /// No description provided for @soundCuesDesc.
  ///
  /// In en, this message translates to:
  /// **'A bark, a whine, a purr when stroked. Off leaves the rest of the sound alone.'**
  String get soundCuesDesc;

  /// No description provided for @soundBodyLoop.
  ///
  /// In en, this message translates to:
  /// **'The steady sound'**
  String get soundBodyLoop;

  /// No description provided for @soundBodyLoopDesc.
  ///
  /// In en, this message translates to:
  /// **'Breathing and purring, running underneath. Off stops the drone and keeps the rest.'**
  String get soundBodyLoopDesc;

  /// No description provided for @playTimeLeft.
  ///
  /// In en, this message translates to:
  /// **'{minutes} min left'**
  String playTimeLeft(int minutes);

  /// No description provided for @playWarningFive.
  ///
  /// In en, this message translates to:
  /// **'I\'m getting sleepy. Five minutes, then I need a nap.'**
  String get playWarningFive;

  /// No description provided for @playWarningOne.
  ///
  /// In en, this message translates to:
  /// **'One minute. I\'ll lie down when it\'s time.'**
  String get playWarningOne;

  /// No description provided for @kidsBreatheTogether.
  ///
  /// In en, this message translates to:
  /// **'Breathe with me'**
  String get kidsBreatheTogether;

  /// No description provided for @soundSpontaneous.
  ///
  /// In en, this message translates to:
  /// **'No surprise sounds'**
  String get soundSpontaneous;

  /// No description provided for @soundSpontaneousDesc.
  ///
  /// In en, this message translates to:
  /// **'Stops the animal barking on its own. Sounds you ask for still play.'**
  String get soundSpontaneousDesc;

  /// No description provided for @motionAmount.
  ///
  /// In en, this message translates to:
  /// **'How much the animal moves'**
  String get motionAmount;

  /// No description provided for @motionNone.
  ///
  /// In en, this message translates to:
  /// **'Still'**
  String get motionNone;

  /// No description provided for @motionHalf.
  ///
  /// In en, this message translates to:
  /// **'Half'**
  String get motionHalf;

  /// No description provided for @motionFull.
  ///
  /// In en, this message translates to:
  /// **'Full'**
  String get motionFull;

  /// No description provided for @fixedRoomLight.
  ///
  /// In en, this message translates to:
  /// **'Keep the room light still'**
  String get fixedRoomLight;

  /// No description provided for @fixedRoomLightDesc.
  ///
  /// In en, this message translates to:
  /// **'Stops the window\'s light moving as the day passes.'**
  String get fixedRoomLightDesc;

  /// No description provided for @emotionQuizTitle.
  ///
  /// In en, this message translates to:
  /// **'What is the animal feeling'**
  String get emotionQuizTitle;

  /// No description provided for @emotionQuizAsk.
  ///
  /// In en, this message translates to:
  /// **'Look at the face. Which word fits'**
  String get emotionQuizAsk;

  /// No description provided for @emotionQuizDone.
  ///
  /// In en, this message translates to:
  /// **'That is today\'s question.'**
  String get emotionQuizDone;

  /// No description provided for @profileTitle.
  ///
  /// In en, this message translates to:
  /// **'Sensory settings file'**
  String get profileTitle;

  /// No description provided for @profileExplain.
  ///
  /// In en, this message translates to:
  /// **'The settings you settled on are saved to a file you can keep. If you reinstall the app, or move to a new phone, restore the file and the app comes back the way your child knows it.'**
  String get profileExplain;

  /// No description provided for @profileSave.
  ///
  /// In en, this message translates to:
  /// **'Save settings to a file'**
  String get profileSave;

  /// No description provided for @profileRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore from a file'**
  String get profileRestore;

  /// No description provided for @profileSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved. The file is here:'**
  String get profileSaved;

  /// No description provided for @profileRestored.
  ///
  /// In en, this message translates to:
  /// **'Settings restored.'**
  String get profileRestored;

  /// No description provided for @profileExportFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save the file.'**
  String get profileExportFailed;

  /// No description provided for @profileImportFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not restore from that file.'**
  String get profileImportFailed;

  /// No description provided for @profileWhatIsIncluded.
  ///
  /// In en, this message translates to:
  /// **'What the file contains'**
  String get profileWhatIsIncluded;

  /// No description provided for @profileContents.
  ///
  /// In en, this message translates to:
  /// **'Motion, sounds, haptics, the room\'s light, and touch timing. It does not contain your child\'s pet, chat history, PIN or the time used today.'**
  String get profileContents;

  /// No description provided for @weeklyTitle.
  ///
  /// In en, this message translates to:
  /// **'This week'**
  String get weeklyTitle;

  /// No description provided for @weeklyRange.
  ///
  /// In en, this message translates to:
  /// **'{from} to {to}'**
  String weeklyRange(Object from, Object to);

  /// No description provided for @weeklyEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing recorded this week.'**
  String get weeklyEmpty;

  /// No description provided for @weeklyDaysRecorded.
  ///
  /// In en, this message translates to:
  /// **'Days with an entry'**
  String get weeklyDaysRecorded;

  /// No description provided for @weeklyMoodsRecorded.
  ///
  /// In en, this message translates to:
  /// **'Days with a mood'**
  String get weeklyMoodsRecorded;

  /// No description provided for @weeklyAverageMood.
  ///
  /// In en, this message translates to:
  /// **'Average mood'**
  String get weeklyAverageMood;

  /// No description provided for @weeklyMoodValue.
  ///
  /// In en, this message translates to:
  /// **'{value} ({word})'**
  String weeklyMoodValue(Object value, Object word);

  /// No description provided for @weeklyCalmTools.
  ///
  /// In en, this message translates to:
  /// **'Calm tools used'**
  String get weeklyCalmTools;

  /// No description provided for @weeklyGoodThings.
  ///
  /// In en, this message translates to:
  /// **'Good things written down'**
  String get weeklyGoodThings;

  /// No description provided for @weeklyDays.
  ///
  /// In en, this message translates to:
  /// **'Day by day'**
  String get weeklyDays;

  /// No description provided for @weeklyGoodThingsCount.
  ///
  /// In en, this message translates to:
  /// **'{count} good things'**
  String weeklyGoodThingsCount(Object count);

  /// No description provided for @weeklyNoAdvice.
  ///
  /// In en, this message translates to:
  /// **'These are the numbers you recorded, nothing more. This app does not interpret them, score them, or advise you. Bring them to someone qualified if they would help.'**
  String get weeklyNoAdvice;

  /// No description provided for @weeklyBreathing.
  ///
  /// In en, this message translates to:
  /// **'Breathing'**
  String get weeklyBreathing;

  /// No description provided for @brainSwapModels.
  ///
  /// In en, this message translates to:
  /// **'Load a better model for long writing'**
  String get brainSwapModels;

  /// No description provided for @brainSwapModelsDesc.
  ///
  /// In en, this message translates to:
  /// **'When you ask for a story or a diary page, the app may switch to the largest model you have installed. Turn this off to keep the model you chose.'**
  String get brainSwapModelsDesc;

  /// No description provided for @brainSwapModelsOff.
  ///
  /// In en, this message translates to:
  /// **'Off: every task uses the model you chose.'**
  String get brainSwapModelsOff;

  /// No description provided for @documentMore.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get documentMore;

  /// No description provided for @documentAsk.
  ///
  /// In en, this message translates to:
  /// **'Ask about this document'**
  String get documentAsk;

  /// No description provided for @documentAskHint.
  ///
  /// In en, this message translates to:
  /// **'What do you want to know?'**
  String get documentAskHint;

  /// No description provided for @documentAskScope.
  ///
  /// In en, this message translates to:
  /// **'The answer is written from a few pages of this document, and each sentence names the page it came from.'**
  String get documentAskScope;

  /// No description provided for @documentNothingFound.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Nothing in this page matches that.} other{Nothing in these {count} pages matches that.}}'**
  String documentNothingFound(int count);

  /// No description provided for @documentNoModel.
  ///
  /// In en, this message translates to:
  /// **'No model is installed, so this needs a moment. Download one from the model screen first.'**
  String get documentNoModel;

  /// No description provided for @documentToolFailed.
  ///
  /// In en, this message translates to:
  /// **'That did not finish. The document is unchanged.'**
  String get documentToolFailed;

  /// No description provided for @documentAnswerUnsourced.
  ///
  /// In en, this message translates to:
  /// **'This answer does not name a page it read, so treat it as a guess rather than a quotation.'**
  String get documentAnswerUnsourced;

  /// No description provided for @documentAnswerPartial.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{One matching page did not fit, so the answer may be incomplete.} other{{count} matching pages did not fit, so the answer may be incomplete.}}'**
  String documentAnswerPartial(int count);

  /// No description provided for @documentAnswerPages.
  ///
  /// In en, this message translates to:
  /// **'Pages the answer cites'**
  String get documentAnswerPages;

  /// No description provided for @documentPageNumber.
  ///
  /// In en, this message translates to:
  /// **'Page {number}'**
  String documentPageNumber(int number);

  /// No description provided for @documentPagesRead.
  ///
  /// In en, this message translates to:
  /// **'Read from pages: {pages}'**
  String documentPagesRead(String pages);

  /// No description provided for @documentSummarize.
  ///
  /// In en, this message translates to:
  /// **'Summarise'**
  String get documentSummarize;

  /// No description provided for @documentTranslate.
  ///
  /// In en, this message translates to:
  /// **'Translate'**
  String get documentTranslate;

  /// No description provided for @documentCompare.
  ///
  /// In en, this message translates to:
  /// **'Compare with another'**
  String get documentCompare;

  /// No description provided for @documentComparePick.
  ///
  /// In en, this message translates to:
  /// **'Compare with which file?'**
  String get documentComparePick;

  /// No description provided for @documentCompareNeedTwo.
  ///
  /// In en, this message translates to:
  /// **'Import a second version of this file to compare them.'**
  String get documentCompareNeedTwo;

  /// No description provided for @documentCompareIdentical.
  ///
  /// In en, this message translates to:
  /// **'The two documents are the same, line for line.'**
  String get documentCompareIdentical;

  /// No description provided for @documentCompareSummary.
  ///
  /// In en, this message translates to:
  /// **'{added} added, {removed} removed'**
  String documentCompareSummary(int added, int removed);

  /// No description provided for @documentPartialRun.
  ///
  /// In en, this message translates to:
  /// **'Finished {done} of {total} parts. The rest did not come back.'**
  String documentPartialRun(int done, int total);

  /// No description provided for @documentPageRange.
  ///
  /// In en, this message translates to:
  /// **'Pages {span}'**
  String documentPageRange(String span);

  /// No description provided for @documentTags.
  ///
  /// In en, this message translates to:
  /// **'Tags'**
  String get documentTags;

  /// No description provided for @documentTagsHint.
  ///
  /// In en, this message translates to:
  /// **'work, invoices, school'**
  String get documentTagsHint;

  /// No description provided for @documentTagsHelp.
  ///
  /// In en, this message translates to:
  /// **'Separate tags with a comma. They are for you to find things by; nothing else reads them.'**
  String get documentTagsHelp;

  /// No description provided for @documentFilterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get documentFilterAll;

  /// No description provided for @documentNoTagMatch.
  ///
  /// In en, this message translates to:
  /// **'No document has that tag.'**
  String get documentNoTagMatch;

  /// No description provided for @companionMode.
  ///
  /// In en, this message translates to:
  /// **'How the animal behaves'**
  String get companionMode;

  /// No description provided for @companionModeCompanion.
  ///
  /// In en, this message translates to:
  /// **'Companion'**
  String get companionModeCompanion;

  /// No description provided for @companionModeWork.
  ///
  /// In en, this message translates to:
  /// **'Work'**
  String get companionModeWork;

  /// No description provided for @companionModeCompanionDesc.
  ///
  /// In en, this message translates to:
  /// **'It comes to you: it asks to play, greets you when you come back, and makes its own small noises.'**
  String get companionModeCompanionDesc;

  /// No description provided for @companionModeWorkDesc.
  ///
  /// In en, this message translates to:
  /// **'It waits for you: nothing happens unless you do something. It still answers every tap.'**
  String get companionModeWorkDesc;

  /// No description provided for @storiesTitle.
  ///
  /// In en, this message translates to:
  /// **'What happens next'**
  String get storiesTitle;

  /// No description provided for @storiesIntro.
  ///
  /// In en, this message translates to:
  /// **'A short story about something that is going to happen. The same words every time you read it.'**
  String get storiesIntro;

  /// No description provided for @storyTapToTurn.
  ///
  /// In en, this message translates to:
  /// **'Tap the picture to turn the page'**
  String get storyTapToTurn;

  /// No description provided for @storyEnd.
  ///
  /// In en, this message translates to:
  /// **'That is the end of the story.'**
  String get storyEnd;

  /// No description provided for @storyClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get storyClose;

  /// No description provided for @storyBloodTest.
  ///
  /// In en, this message translates to:
  /// **'A blood test'**
  String get storyBloodTest;

  /// No description provided for @storyBloodTest1.
  ///
  /// In en, this message translates to:
  /// **'I go into a room with a grown-up.'**
  String get storyBloodTest1;

  /// No description provided for @storyBloodTest2.
  ///
  /// In en, this message translates to:
  /// **'I sit in a chair and put my arm out.'**
  String get storyBloodTest2;

  /// No description provided for @storyBloodTest3.
  ///
  /// In en, this message translates to:
  /// **'There is a small sharp feeling. It lasts a short time.'**
  String get storyBloodTest3;

  /// No description provided for @storyBloodTest4.
  ///
  /// In en, this message translates to:
  /// **'Then it is done and I have a plaster. I can go.'**
  String get storyBloodTest4;

  /// No description provided for @storyPlanChanged.
  ///
  /// In en, this message translates to:
  /// **'When the plan changes'**
  String get storyPlanChanged;

  /// No description provided for @storyPlanChanged1.
  ///
  /// In en, this message translates to:
  /// **'I know what we are going to do today.'**
  String get storyPlanChanged1;

  /// No description provided for @storyPlanChanged2.
  ///
  /// In en, this message translates to:
  /// **'Sometimes the plan changes. Nobody did anything wrong.'**
  String get storyPlanChanged2;

  /// No description provided for @storyPlanChanged3.
  ///
  /// In en, this message translates to:
  /// **'I might feel upset. That feeling is allowed.'**
  String get storyPlanChanged3;

  /// No description provided for @storyPlanChanged4.
  ///
  /// In en, this message translates to:
  /// **'A grown-up tells me what happens instead.'**
  String get storyPlanChanged4;

  /// No description provided for @storyPlanChanged5.
  ///
  /// In en, this message translates to:
  /// **'Then we do the new thing, and I am still okay.'**
  String get storyPlanChanged5;

  /// No description provided for @storyNewPlace.
  ///
  /// In en, this message translates to:
  /// **'Going somewhere new'**
  String get storyNewPlace;

  /// No description provided for @storyNewPlace1.
  ///
  /// In en, this message translates to:
  /// **'We go somewhere I have not been before.'**
  String get storyNewPlace1;

  /// No description provided for @storyNewPlace2.
  ///
  /// In en, this message translates to:
  /// **'It looks different. Different is not dangerous.'**
  String get storyNewPlace2;

  /// No description provided for @storyNewPlace3.
  ///
  /// In en, this message translates to:
  /// **'A person there says hello to me.'**
  String get storyNewPlace3;

  /// No description provided for @storyNewPlace4.
  ///
  /// In en, this message translates to:
  /// **'I wait. Waiting is boring, and it ends.'**
  String get storyNewPlace4;

  /// No description provided for @storyNewPlace5.
  ///
  /// In en, this message translates to:
  /// **'Then I can look around. I bring something I like.'**
  String get storyNewPlace5;

  /// No description provided for @storyMyTurn.
  ///
  /// In en, this message translates to:
  /// **'Waiting for my turn'**
  String get storyMyTurn;

  /// No description provided for @storyMyTurn1.
  ///
  /// In en, this message translates to:
  /// **'Someone else is having a turn.'**
  String get storyMyTurn1;

  /// No description provided for @storyMyTurn2.
  ///
  /// In en, this message translates to:
  /// **'I want it to be my turn now. I can say that.'**
  String get storyMyTurn2;

  /// No description provided for @storyMyTurn3.
  ///
  /// In en, this message translates to:
  /// **'I watch, and I wait.'**
  String get storyMyTurn3;

  /// No description provided for @storyMyTurn4.
  ///
  /// In en, this message translates to:
  /// **'Then it is my turn.'**
  String get storyMyTurn4;

  /// No description provided for @storyCardCount.
  ///
  /// In en, this message translates to:
  /// **'{count} cards'**
  String storyCardCount(int count);

  /// No description provided for @diaryTemplateReason.
  ///
  /// In en, this message translates to:
  /// **'This page is written from a template. None of the models installed on this phone can write long text — install a larger one from the brain screen.'**
  String get diaryTemplateReason;

  /// No description provided for @naturalVoiceTitle.
  ///
  /// In en, this message translates to:
  /// **'Natural Arabic voice'**
  String get naturalVoiceTitle;

  /// No description provided for @naturalVoiceDesc.
  ///
  /// In en, this message translates to:
  /// **'Speech made on the device, closer to a person than the phone voice. One 123 MB download covers Arabic, English and 29 more languages.'**
  String get naturalVoiceDesc;

  /// No description provided for @naturalVoiceOn.
  ///
  /// In en, this message translates to:
  /// **'On — the pet uses the natural voice'**
  String get naturalVoiceOn;

  /// No description provided for @naturalVoiceOff.
  ///
  /// In en, this message translates to:
  /// **'Off — the pet uses the phone voice'**
  String get naturalVoiceOff;

  /// No description provided for @naturalVoiceInstall.
  ///
  /// In en, this message translates to:
  /// **'Install natural voice'**
  String get naturalVoiceInstall;

  /// No description provided for @naturalVoiceInstalling.
  ///
  /// In en, this message translates to:
  /// **'Installing the voice…'**
  String get naturalVoiceInstalling;

  /// No description provided for @naturalVoiceInstallingPercent.
  ///
  /// In en, this message translates to:
  /// **'Installing the voice… {percent}%'**
  String naturalVoiceInstallingPercent(int percent);

  /// No description provided for @voiceBackupExport.
  ///
  /// In en, this message translates to:
  /// **'Export voice backup'**
  String get voiceBackupExport;

  /// No description provided for @voiceBackupExportDesc.
  ///
  /// In en, this message translates to:
  /// **'Save the downloaded voice files (123 MB) to a file you keep'**
  String get voiceBackupExportDesc;

  /// No description provided for @voiceBackupImport.
  ///
  /// In en, this message translates to:
  /// **'Import voice backup'**
  String get voiceBackupImport;

  /// No description provided for @voiceBackupImportDesc.
  ///
  /// In en, this message translates to:
  /// **'Restore the voice from a backup file — no download needed'**
  String get voiceBackupImportDesc;

  /// No description provided for @voiceBackupSaved.
  ///
  /// In en, this message translates to:
  /// **'Voice backup saved'**
  String get voiceBackupSaved;

  /// No description provided for @voiceBackupRestored.
  ///
  /// In en, this message translates to:
  /// **'Voice restored from backup'**
  String get voiceBackupRestored;

  /// No description provided for @voiceBackupFailed.
  ///
  /// In en, this message translates to:
  /// **'Voice backup did not work. Nothing was changed.'**
  String get voiceBackupFailed;

  /// No description provided for @naturalVoiceFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not install the voice. The pet still speaks with the phone voice.'**
  String get naturalVoiceFailed;

  /// No description provided for @piperVoiceTitle.
  ///
  /// In en, this message translates to:
  /// **'Fast voice for chat'**
  String get piperVoiceTitle;

  /// No description provided for @piperVoiceArTitle.
  ///
  /// In en, this message translates to:
  /// **'Fast Arabic voice'**
  String get piperVoiceArTitle;

  /// No description provided for @piperVoiceEnTitle.
  ///
  /// In en, this message translates to:
  /// **'Fast English voice'**
  String get piperVoiceEnTitle;

  /// No description provided for @piperVoiceDesc.
  ///
  /// In en, this message translates to:
  /// **'A lighter voice that starts speaking almost as soon as chat text appears, with no long pauses at commas. The natural voice still speaks every other line. One 67 MB download per language.'**
  String get piperVoiceDesc;

  /// No description provided for @piperVoiceOn.
  ///
  /// In en, this message translates to:
  /// **'On — chat replies use the fast voice'**
  String get piperVoiceOn;

  /// No description provided for @piperVoiceOff.
  ///
  /// In en, this message translates to:
  /// **'Off — chat replies use the natural voice'**
  String get piperVoiceOff;

  /// No description provided for @piperVoiceInstalling.
  ///
  /// In en, this message translates to:
  /// **'Installing the fast voice…'**
  String get piperVoiceInstalling;

  /// No description provided for @piperVoiceInstallingPercent.
  ///
  /// In en, this message translates to:
  /// **'Installing the fast voice… {percent}%'**
  String piperVoiceInstallingPercent(int percent);

  /// No description provided for @piperVoiceFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not install the fast voice. The pet still speaks as before.'**
  String get piperVoiceFailed;

  /// No description provided for @piperVoiceFromFile.
  ///
  /// In en, this message translates to:
  /// **'Install from a file'**
  String get piperVoiceFromFile;

  /// No description provided for @piperVoiceRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove fast voice'**
  String get piperVoiceRemove;

  /// No description provided for @naturalVoiceNote.
  ///
  /// In en, this message translates to:
  /// **'The pet\'s speech is generated by a model on this device.'**
  String get naturalVoiceNote;

  /// No description provided for @helpUnderstandTitle.
  ///
  /// In en, this message translates to:
  /// **'Help me understand'**
  String get helpUnderstandTitle;

  /// No description provided for @legalSpeechTitle.
  ///
  /// In en, this message translates to:
  /// **'The pet voice'**
  String get legalSpeechTitle;

  /// No description provided for @legalSpeechBody.
  ///
  /// In en, this message translates to:
  /// **'The pet\'s speech is generated by a model, not recorded from a person. By default it uses your phone\'s voice. If you install the optional natural Arabic voice, a model on this device generates the speech; nothing is sent away.'**
  String get legalSpeechBody;

  /// No description provided for @navHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get navHome;

  /// No description provided for @navTalk.
  ///
  /// In en, this message translates to:
  /// **'Talk'**
  String get navTalk;

  /// No description provided for @navCalm.
  ///
  /// In en, this message translates to:
  /// **'Calm'**
  String get navCalm;

  /// No description provided for @navDay.
  ///
  /// In en, this message translates to:
  /// **'My day'**
  String get navDay;

  /// No description provided for @navMore.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get navMore;

  /// No description provided for @calmIntro.
  ///
  /// In en, this message translates to:
  /// **'Tools for right now. Each one is a single screen, and nothing in it is required of you.'**
  String get calmIntro;

  /// No description provided for @calmNowSection.
  ///
  /// In en, this message translates to:
  /// **'Right now'**
  String get calmNowSection;

  /// No description provided for @calmSensesSection.
  ///
  /// In en, this message translates to:
  /// **'My senses'**
  String get calmSensesSection;

  /// No description provided for @moreTitle.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get moreTitle;

  /// No description provided for @moreAppSection.
  ///
  /// In en, this message translates to:
  /// **'The app'**
  String get moreAppSection;

  /// No description provided for @moreInfoSection.
  ///
  /// In en, this message translates to:
  /// **'Information'**
  String get moreInfoSection;

  /// No description provided for @moreWardrobeDesc.
  ///
  /// In en, this message translates to:
  /// **'Hats, collars and coats.'**
  String get moreWardrobeDesc;

  /// No description provided for @moreWeeklyDesc.
  ///
  /// In en, this message translates to:
  /// **'The numbers you recorded this week.'**
  String get moreWeeklyDesc;

  /// No description provided for @moreMedicineDesc.
  ///
  /// In en, this message translates to:
  /// **'Your medicine times, and whether you took each dose.'**
  String get moreMedicineDesc;

  /// No description provided for @settingsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Language, sound, kids mode, data and the parent PIN.'**
  String get settingsSubtitle;

  /// No description provided for @speakLanguageTitle.
  ///
  /// In en, this message translates to:
  /// **'The language the pet speaks'**
  String get speakLanguageTitle;

  /// No description provided for @speakLanguageAuto.
  ///
  /// In en, this message translates to:
  /// **'Follow the app language'**
  String get speakLanguageAuto;

  /// No description provided for @speakLanguageDesc.
  ///
  /// In en, this message translates to:
  /// **'The downloaded voice speaks 31 languages. Pick one, or let it follow the app. A language the downloaded voice does not speak is read by the phone voice instead.'**
  String get speakLanguageDesc;

  /// No description provided for @speakLanguageFallback.
  ///
  /// In en, this message translates to:
  /// **'Not in the downloaded voice. The phone voice reads it.'**
  String get speakLanguageFallback;

  /// No description provided for @speakLanguageInterfaceNote.
  ///
  /// In en, this message translates to:
  /// **'The menus are Arabic and English. The pet can still speak any language in this list.'**
  String get speakLanguageInterfaceNote;

  /// No description provided for @speakLanguageAutoHint.
  ///
  /// In en, this message translates to:
  /// **'Follows the app language, so an Arabic app gets an Arabic pet.'**
  String get speakLanguageAutoHint;

  /// No description provided for @speakLanguageMore.
  ///
  /// In en, this message translates to:
  /// **'More languages'**
  String get speakLanguageMore;

  /// No description provided for @introTitle.
  ///
  /// In en, this message translates to:
  /// **'What AnimAi can do'**
  String get introTitle;

  /// No description provided for @introSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Four short pages. Skip any time.'**
  String get introSubtitle;

  /// No description provided for @introNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get introNext;

  /// No description provided for @introSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get introSkip;

  /// No description provided for @introDone.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get introDone;

  /// No description provided for @introCard1Title.
  ///
  /// In en, this message translates to:
  /// **'A pet that talks'**
  String get introCard1Title;

  /// No description provided for @introCard1Body.
  ///
  /// In en, this message translates to:
  /// **'Speak to AnimAi in Arabic or English. It answers in a natural voice in 31 languages.'**
  String get introCard1Body;

  /// No description provided for @introCard2Title.
  ///
  /// In en, this message translates to:
  /// **'It remembers your day'**
  String get introCard2Title;

  /// No description provided for @introCard2Body.
  ///
  /// In en, this message translates to:
  /// **'A diary, sealed letters you open after 30 days, and answers about water, steps and reminders from this phone.'**
  String get introCard2Body;

  /// No description provided for @introCard3Title.
  ///
  /// In en, this message translates to:
  /// **'Play and calm'**
  String get introCard3Title;

  /// No description provided for @introCard3Body.
  ///
  /// In en, this message translates to:
  /// **'Three games with no timer or score. A Calm tab, a shared walk, and a weekly report for a parent.'**
  String get introCard3Body;

  /// No description provided for @introCard4Title.
  ///
  /// In en, this message translates to:
  /// **'Private by design'**
  String get introCard4Title;

  /// No description provided for @introCard4Body.
  ///
  /// In en, this message translates to:
  /// **'Kids mode is PIN-gated and ad-free. Chat, photos and letters stay on this device. No account.'**
  String get introCard4Body;

  /// No description provided for @introReopen.
  ///
  /// In en, this message translates to:
  /// **'How AnimAi works'**
  String get introReopen;

  /// No description provided for @storeLinkTitle.
  ///
  /// In en, this message translates to:
  /// **'Get AnimAi on Google Play'**
  String get storeLinkTitle;

  /// No description provided for @storeLinkBody.
  ///
  /// In en, this message translates to:
  /// **'Open, copy or scan to share the app link.'**
  String get storeLinkBody;

  /// No description provided for @storeLinkCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy link'**
  String get storeLinkCopy;

  /// No description provided for @storeLinkCopied.
  ///
  /// In en, this message translates to:
  /// **'Link copied'**
  String get storeLinkCopied;

  /// No description provided for @storeLinkOpen.
  ///
  /// In en, this message translates to:
  /// **'Open store page'**
  String get storeLinkOpen;

  /// No description provided for @storeLinkUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Store link is not configured yet.'**
  String get storeLinkUnavailable;

  /// No description provided for @trialTitle.
  ///
  /// In en, this message translates to:
  /// **'Try AnimAi+ free for 21 days'**
  String get trialTitle;

  /// No description provided for @trialBody.
  ///
  /// In en, this message translates to:
  /// **'Every feature is open during the trial. After 21 days, AnimAi+ keeps no ads, the downloaded brain and the whole wardrobe. The pet, chat and diary stay free.'**
  String get trialBody;

  /// No description provided for @trialBadge.
  ///
  /// In en, this message translates to:
  /// **'Free trial · 21 days'**
  String get trialBadge;

  /// No description provided for @trialRemaining.
  ///
  /// In en, this message translates to:
  /// **'{days} days of trial left'**
  String trialRemaining(int days);

  /// No description provided for @trialEnded.
  ///
  /// In en, this message translates to:
  /// **'Trial ended'**
  String get trialEnded;

  /// No description provided for @premiumLimitsTitle.
  ///
  /// In en, this message translates to:
  /// **'What AnimAi+ adds'**
  String get premiumLimitsTitle;

  /// No description provided for @premiumLimitBrain.
  ///
  /// In en, this message translates to:
  /// **'The downloaded brain, with better answers'**
  String get premiumLimitBrain;

  /// No description provided for @premiumLimitWardrobe.
  ///
  /// In en, this message translates to:
  /// **'The whole wardrobe, not a few pieces'**
  String get premiumLimitWardrobe;

  /// No description provided for @premiumLimitAds.
  ///
  /// In en, this message translates to:
  /// **'No ads at all'**
  String get premiumLimitAds;

  /// No description provided for @premiumNeverLocked.
  ///
  /// In en, this message translates to:
  /// **'Never behind this: the pet, chat, memory, letters, the diary, the natural voice, kids mode, calm, and every reminder.'**
  String get premiumNeverLocked;

  /// No description provided for @premiumNotNow.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get premiumNotNow;

  /// No description provided for @premiumSeePlans.
  ///
  /// In en, this message translates to:
  /// **'See the plans'**
  String get premiumSeePlans;

  /// No description provided for @premiumLimitSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'That needs AnimAi+'**
  String get premiumLimitSheetTitle;

  /// No description provided for @premiumLimitSheetBody.
  ///
  /// In en, this message translates to:
  /// **'{feature} is part of AnimAi+. Everything you already have stays exactly as it is.'**
  String premiumLimitSheetBody(String feature);

  /// No description provided for @careDiary.
  ///
  /// In en, this message translates to:
  /// **'Diary'**
  String get careDiary;

  /// No description provided for @careFocus.
  ///
  /// In en, this message translates to:
  /// **'Focus'**
  String get careFocus;

  /// No description provided for @companionModeAdult.
  ///
  /// In en, this message translates to:
  /// **'Adult'**
  String get companionModeAdult;

  /// No description provided for @companionModeAdultDesc.
  ///
  /// In en, this message translates to:
  /// **'A grown-up row: food and water first, then your files, the diary page and a focus timer.'**
  String get companionModeAdultDesc;

  /// No description provided for @documentListen.
  ///
  /// In en, this message translates to:
  /// **'Read aloud'**
  String get documentListen;

  /// No description provided for @documentListenStop.
  ///
  /// In en, this message translates to:
  /// **'Stop reading'**
  String get documentListenStop;

  /// No description provided for @brainWhereUsed.
  ///
  /// In en, this message translates to:
  /// **'Where the app uses it'**
  String get brainWhereUsed;

  /// No description provided for @brainWhereUsedBody.
  ///
  /// In en, this message translates to:
  /// **'Chat replies, one-line reactions, and the wording of daily summaries. Nothing here runs on a server.'**
  String get brainWhereUsedBody;

  /// No description provided for @brainWhereUsedLongForm.
  ///
  /// In en, this message translates to:
  /// **'Also writes diary pages and bedtime stories, which need sentences that still refer to each other by the last one.'**
  String get brainWhereUsedLongForm;

  /// No description provided for @brainRuntime.
  ///
  /// In en, this message translates to:
  /// **'Runtime: {runtime} · {params} parameters'**
  String brainRuntime(String runtime, String params);

  /// No description provided for @brainMemoryTitle.
  ///
  /// In en, this message translates to:
  /// **'Memory brain'**
  String get brainMemoryTitle;

  /// No description provided for @brainMemoryBody.
  ///
  /// In en, this message translates to:
  /// **'A second kind of brain. It does not write sentences; it turns them into points, so it can find what you meant even when you use different words. Runs fully on this phone.'**
  String get brainMemoryBody;

  /// No description provided for @brainMemoryNotInstalled.
  ///
  /// In en, this message translates to:
  /// **'Not installed. Until it is, the pet remembers by matching words, which misses paraphrases.'**
  String get brainMemoryNotInstalled;

  /// No description provided for @brainMemoryInstalled.
  ///
  /// In en, this message translates to:
  /// **'Working: {lines} remembered lines, {dimensions} dimensions.'**
  String brainMemoryInstalled(int lines, int dimensions);

  /// No description provided for @brainMemoryInstall.
  ///
  /// In en, this message translates to:
  /// **'Install memory brain'**
  String get brainMemoryInstall;

  /// No description provided for @brainMemoryDelete.
  ///
  /// In en, this message translates to:
  /// **'Remove memory brain'**
  String get brainMemoryDelete;

  /// No description provided for @brainMemoryDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Remove the memory brain? Remembered lines stay on the device but stop being searchable by meaning.'**
  String get brainMemoryDeleteConfirm;

  /// No description provided for @brainMemoryTokenTitle.
  ///
  /// In en, this message translates to:
  /// **'Hugging Face token needed'**
  String get brainMemoryTokenTitle;

  /// No description provided for @brainMemoryTokenBody.
  ///
  /// In en, this message translates to:
  /// **'EmbeddingGemma is a gated model: the download needs a free Hugging Face account and an access token with the Gemma licence accepted. The token is used for this download only and is not stored.'**
  String get brainMemoryTokenBody;

  /// No description provided for @brainMemoryTokenField.
  ///
  /// In en, this message translates to:
  /// **'Access token (hf_…)'**
  String get brainMemoryTokenField;

  /// No description provided for @brainMemoryUse.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get brainMemoryUse;

  /// No description provided for @brainMemoryUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This brain could not be loaded on this device.'**
  String get brainMemoryUnavailable;

  /// No description provided for @medicineTitle.
  ///
  /// In en, this message translates to:
  /// **'Medicines'**
  String get medicineTitle;

  /// No description provided for @medicineIntro.
  ///
  /// In en, this message translates to:
  /// **'The times you entered. The app only reminds: it does not suggest a dose and does not know what the medicine is.'**
  String get medicineIntro;

  /// No description provided for @medicineEmpty.
  ///
  /// In en, this message translates to:
  /// **'No medicines yet.'**
  String get medicineEmpty;

  /// No description provided for @medicineAdd.
  ///
  /// In en, this message translates to:
  /// **'Add a medicine'**
  String get medicineAdd;

  /// No description provided for @medicineName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get medicineName;

  /// No description provided for @medicineNameHint.
  ///
  /// In en, this message translates to:
  /// **'For example: blood pressure pill'**
  String get medicineNameHint;

  /// No description provided for @medicineTimes.
  ///
  /// In en, this message translates to:
  /// **'Times'**
  String get medicineTimes;

  /// No description provided for @medicineAddTime.
  ///
  /// In en, this message translates to:
  /// **'Add a time'**
  String get medicineAddTime;

  /// No description provided for @medicineEveryHours.
  ///
  /// In en, this message translates to:
  /// **'Every how many hours'**
  String get medicineEveryHours;

  /// No description provided for @medicineRemaining.
  ///
  /// In en, this message translates to:
  /// **'Amount left'**
  String get medicineRemaining;

  /// No description provided for @medicineRemainingHint.
  ///
  /// In en, this message translates to:
  /// **'Leave empty if you do not track it'**
  String get medicineRemainingHint;

  /// No description provided for @medicineNextDose.
  ///
  /// In en, this message translates to:
  /// **'Next dose'**
  String get medicineNextDose;

  /// No description provided for @medicineNoDose.
  ///
  /// In en, this message translates to:
  /// **'No time'**
  String get medicineNoDose;

  /// No description provided for @medicineTaken.
  ///
  /// In en, this message translates to:
  /// **'Took it'**
  String get medicineTaken;

  /// No description provided for @medicineUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get medicineUndo;

  /// No description provided for @medicineTakenAt.
  ///
  /// In en, this message translates to:
  /// **'Taken'**
  String get medicineTakenAt;

  /// No description provided for @medicineMissed.
  ///
  /// In en, this message translates to:
  /// **'Doses missed in 24 hours'**
  String get medicineMissed;

  /// No description provided for @medicineNoneMissed.
  ///
  /// In en, this message translates to:
  /// **'No dose missed in 24 hours.'**
  String get medicineNoneMissed;

  /// No description provided for @medicineSupplyLow.
  ///
  /// In en, this message translates to:
  /// **'Running low'**
  String get medicineSupplyLow;

  /// No description provided for @medicineRunsOut.
  ///
  /// In en, this message translates to:
  /// **'Runs out on'**
  String get medicineRunsOut;

  /// No description provided for @medicineDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get medicineDelete;

  /// No description provided for @medicineDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete this medicine and its schedule?'**
  String get medicineDeleteConfirm;

  /// No description provided for @medicineSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get medicineSave;

  /// No description provided for @medicineCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get medicineCancel;

  /// No description provided for @medicineNeedsTime.
  ///
  /// In en, this message translates to:
  /// **'Add at least one time.'**
  String get medicineNeedsTime;

  /// No description provided for @medicineNeedsName.
  ///
  /// In en, this message translates to:
  /// **'Enter a name.'**
  String get medicineNeedsName;

  /// No description provided for @medicineScheduleDaily.
  ///
  /// In en, this message translates to:
  /// **'At fixed times'**
  String get medicineScheduleDaily;

  /// No description provided for @medicineScheduleHourly.
  ///
  /// In en, this message translates to:
  /// **'Every number of hours'**
  String get medicineScheduleHourly;

  /// No description provided for @medicineDisclosure.
  ///
  /// In en, this message translates to:
  /// **'This is a reminder, not a medical device. Follow your prescription.'**
  String get medicineDisclosure;

  /// No description provided for @medicineNotifTitle.
  ///
  /// In en, this message translates to:
  /// **'Medicine time: {name}'**
  String medicineNotifTitle(Object name);

  /// No description provided for @medicineNotifBody.
  ///
  /// In en, this message translates to:
  /// **'Your dose is due. Open the app to record it.'**
  String get medicineNotifBody;

  /// No description provided for @invoiceConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Check the numbers'**
  String get invoiceConfirmTitle;

  /// No description provided for @invoiceConfirmIntro.
  ///
  /// In en, this message translates to:
  /// **'These numbers were read from a photo, so each one may be wrong. Fix anything that does not match the paper before confirming.'**
  String get invoiceConfirmIntro;

  /// No description provided for @invoiceLines.
  ///
  /// In en, this message translates to:
  /// **'Lines'**
  String get invoiceLines;

  /// No description provided for @invoiceAddLine.
  ///
  /// In en, this message translates to:
  /// **'Add a line'**
  String get invoiceAddLine;

  /// No description provided for @invoiceLineLabel.
  ///
  /// In en, this message translates to:
  /// **'What it says'**
  String get invoiceLineLabel;

  /// No description provided for @invoiceLineAmount.
  ///
  /// In en, this message translates to:
  /// **'Amount'**
  String get invoiceLineAmount;

  /// No description provided for @invoiceLineKind.
  ///
  /// In en, this message translates to:
  /// **'What this line is'**
  String get invoiceLineKind;

  /// No description provided for @invoiceLineDelete.
  ///
  /// In en, this message translates to:
  /// **'Remove this line'**
  String get invoiceLineDelete;

  /// No description provided for @invoiceCurrency.
  ///
  /// In en, this message translates to:
  /// **'Currency (optional)'**
  String get invoiceCurrency;

  /// No description provided for @invoicePrintedTotal.
  ///
  /// In en, this message translates to:
  /// **'Total on the receipt'**
  String get invoicePrintedTotal;

  /// No description provided for @invoicePrintedTotalHint.
  ///
  /// In en, this message translates to:
  /// **'Leave empty if the receipt has no total'**
  String get invoicePrintedTotalHint;

  /// No description provided for @invoiceItemsSum.
  ///
  /// In en, this message translates to:
  /// **'Items'**
  String get invoiceItemsSum;

  /// No description provided for @invoiceTaxSum.
  ///
  /// In en, this message translates to:
  /// **'Tax'**
  String get invoiceTaxSum;

  /// No description provided for @invoiceDiscountSum.
  ///
  /// In en, this message translates to:
  /// **'Discount'**
  String get invoiceDiscountSum;

  /// No description provided for @invoiceExpectedTotal.
  ///
  /// In en, this message translates to:
  /// **'Adds up to'**
  String get invoiceExpectedTotal;

  /// No description provided for @invoiceDeclaredTotal.
  ///
  /// In en, this message translates to:
  /// **'Printed total'**
  String get invoiceDeclaredTotal;

  /// No description provided for @invoiceMatches.
  ///
  /// In en, this message translates to:
  /// **'The lines agree with the printed total.'**
  String get invoiceMatches;

  /// No description provided for @invoiceOverBy.
  ///
  /// In en, this message translates to:
  /// **'The receipt charges {amount} more than its lines add up to.'**
  String invoiceOverBy(Object amount);

  /// No description provided for @invoiceUnderBy.
  ///
  /// In en, this message translates to:
  /// **'The receipt charges {amount} less than its lines add up to.'**
  String invoiceUnderBy(Object amount);

  /// No description provided for @invoiceNoTotal.
  ///
  /// In en, this message translates to:
  /// **'No total was found, so there is nothing to check against. Add it above if the receipt has one.'**
  String get invoiceNoTotal;

  /// No description provided for @invoiceCannotKnow.
  ///
  /// In en, this message translates to:
  /// **'The app only adds what you confirmed. It does not know tax rates, prices, or whether a discount was meant.'**
  String get invoiceCannotKnow;

  /// No description provided for @invoiceDiscard.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get invoiceDiscard;

  /// No description provided for @invoiceConfirmAction.
  ///
  /// In en, this message translates to:
  /// **'Confirm these numbers'**
  String get invoiceConfirmAction;

  /// No description provided for @invoiceKindItem.
  ///
  /// In en, this message translates to:
  /// **'Purchase'**
  String get invoiceKindItem;

  /// No description provided for @invoiceKindSubtotal.
  ///
  /// In en, this message translates to:
  /// **'Subtotal'**
  String get invoiceKindSubtotal;

  /// No description provided for @invoiceKindTax.
  ///
  /// In en, this message translates to:
  /// **'Tax'**
  String get invoiceKindTax;

  /// No description provided for @invoiceKindDiscount.
  ///
  /// In en, this message translates to:
  /// **'Discount'**
  String get invoiceKindDiscount;

  /// No description provided for @invoiceKindTotal.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get invoiceKindTotal;

  /// No description provided for @invoiceKindOther.
  ///
  /// In en, this message translates to:
  /// **'Not part of the sum'**
  String get invoiceKindOther;

  /// No description provided for @invoiceRowAction.
  ///
  /// In en, this message translates to:
  /// **'Check a receipt'**
  String get invoiceRowAction;

  /// No description provided for @invoiceRowDesc.
  ///
  /// In en, this message translates to:
  /// **'Photograph a receipt and check its arithmetic. Every number is confirmed by you first.'**
  String get invoiceRowDesc;

  /// No description provided for @invoiceCameraFailed.
  ///
  /// In en, this message translates to:
  /// **'The camera did not return a photo. Try again, or check that the app may use the camera.'**
  String get invoiceCameraFailed;

  /// No description provided for @documentOtherScript.
  ///
  /// In en, this message translates to:
  /// **'This looks like another script'**
  String get documentOtherScript;

  /// No description provided for @documentOtherScriptBody.
  ///
  /// In en, this message translates to:
  /// **'The letters on this page look like {found}, but it was read as {chosen}. Reading a page in the wrong script does not produce obvious garbage; it produces different words that look right. Read it again with {found}?'**
  String documentOtherScriptBody(String found, String chosen);

  /// No description provided for @documentKeepReading.
  ///
  /// In en, this message translates to:
  /// **'Keep this reading'**
  String get documentKeepReading;

  /// No description provided for @documentReadAgain.
  ///
  /// In en, this message translates to:
  /// **'Read it again'**
  String get documentReadAgain;

  /// No description provided for @translateTitle.
  ///
  /// In en, this message translates to:
  /// **'Translate'**
  String get translateTitle;

  /// No description provided for @translateSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Paste or type text and translate it on the phone.'**
  String get translateSubtitle;

  /// No description provided for @translateFrom.
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get translateFrom;

  /// No description provided for @translateTo.
  ///
  /// In en, this message translates to:
  /// **'To'**
  String get translateTo;

  /// No description provided for @translateSameLanguage.
  ///
  /// In en, this message translates to:
  /// **'Both sides are the same language. Pick a different one.'**
  String get translateSameLanguage;

  /// No description provided for @translateAction.
  ///
  /// In en, this message translates to:
  /// **'Translate'**
  String get translateAction;

  /// No description provided for @translateClear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get translateClear;

  /// No description provided for @translateInputHint.
  ///
  /// In en, this message translates to:
  /// **'Text to translate'**
  String get translateInputHint;

  /// No description provided for @translatePackNote.
  ///
  /// In en, this message translates to:
  /// **'Your words are translated on the phone and never sent anywhere. The first time you use a language, Google\'s language pack is downloaded once, about 30 MB each way.'**
  String get translatePackNote;

  /// No description provided for @translatePackAskTitle.
  ///
  /// In en, this message translates to:
  /// **'Download the language pack?'**
  String get translatePackAskTitle;

  /// No description provided for @translatePackAskBody.
  ///
  /// In en, this message translates to:
  /// **'Translating {from} to {to} needs Google\'s on-device pack for one or both languages, about 30 MB each. It is downloaded once and then used offline. Your text is not sent.'**
  String translatePackAskBody(String from, String to);

  /// No description provided for @translatePackDownload.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get translatePackDownload;

  /// No description provided for @translatePackWait.
  ///
  /// In en, this message translates to:
  /// **'Waiting for a connection'**
  String get translatePackWait;

  /// No description provided for @translatePackMissing.
  ///
  /// In en, this message translates to:
  /// **'No translation yet: a language pack still has to be downloaded.'**
  String get translatePackMissing;

  /// No description provided for @translatePackFailed.
  ///
  /// In en, this message translates to:
  /// **'The pack could not be downloaded. Check your connection and try again.'**
  String get translatePackFailed;

  /// No description provided for @translateUnchanged.
  ///
  /// In en, this message translates to:
  /// **'The phone returned the text unchanged, which means it could not translate this. Try a shorter piece.'**
  String get translateUnchanged;

  /// No description provided for @translateUnsupported.
  ///
  /// In en, this message translates to:
  /// **'One of those languages is not offered.'**
  String get translateUnsupported;

  /// No description provided for @translateFailed.
  ///
  /// In en, this message translates to:
  /// **'The translation did not finish. Try again, or a shorter piece.'**
  String get translateFailed;

  /// No description provided for @translatePartial.
  ///
  /// In en, this message translates to:
  /// **'{done} of {total} parts translated. The rest could not be.'**
  String translatePartial(int done, int total);

  /// No description provided for @translateEmptyInput.
  ///
  /// In en, this message translates to:
  /// **'There is nothing to translate yet.'**
  String get translateEmptyInput;

  /// No description provided for @translateResultTitle.
  ///
  /// In en, this message translates to:
  /// **'Translation'**
  String get translateResultTitle;

  /// No description provided for @translateRowAction.
  ///
  /// In en, this message translates to:
  /// **'Translate text'**
  String get translateRowAction;

  /// No description provided for @translateRowDesc.
  ///
  /// In en, this message translates to:
  /// **'Between {count} languages, on the phone, with no text leaving it.'**
  String translateRowDesc(int count);

  /// No description provided for @translatePackWaitWifi.
  ///
  /// In en, this message translates to:
  /// **'The language pack is waiting for Wi-Fi. You can let it download on mobile data instead.'**
  String get translatePackWaitWifi;

  /// No description provided for @translatePackUseDataTitle.
  ///
  /// In en, this message translates to:
  /// **'Download on mobile data?'**
  String get translatePackUseDataTitle;

  /// No description provided for @translatePackUseDataBody.
  ///
  /// In en, this message translates to:
  /// **'The pack is about 30 MB and this is your mobile data, not Wi-Fi. It is downloaded once.'**
  String get translatePackUseDataBody;

  /// No description provided for @translatePackUseData.
  ///
  /// In en, this message translates to:
  /// **'Use mobile data'**
  String get translatePackUseData;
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
