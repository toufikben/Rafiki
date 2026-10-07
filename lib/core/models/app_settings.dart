import 'package:isar/isar.dart';

part 'app_settings.g.dart';

/// App-level preferences, stored as a single row (id 0).
///
/// Deliberately separate from [PetState] so "delete all pet data" clears the
/// pet without resetting user preferences such as the sound toggle.
@collection
class AppSettings {
  Id id = 0;
  bool soundEnabled = true;

  /// One of `kLanguageSystem`, `kLanguageArabic`, `kLanguageEnglish`. Stored
  /// as a string so an older build reading a newer value falls back to the
  /// platform language instead of crashing on an unknown enum index.
  String languageMode = 'system';

  /// The notification permission is asked once, in context.
  bool notificationsAsked = false;

  /// Read the pet's chat replies aloud.
  bool speakReplies = true;

  /// The user opted into the Ramadan theme (offered only in Arabic).
  bool ramadanMode = false;

  /// The user turned on the floating pet. It is shown only while the app is
  /// in the background, never on top of the app itself.
  bool floatingPet = false;

  /// The home screen listens for the pet's name (only while it is open).
  bool listenForName = false;

  /// Joke style: kids, witty or sarcastic (kids mode always uses kids).
  String jokeLevel = 'kids';

  /// Language of spoken commands: auto (Arabic and English together), ar
  /// or en. Empty (settings saved before this existed) means auto.
  String voiceLanguage = 'auto';

  /// Kids mode: parent PIN (salted hash), daily limit and today's usage.
  bool kidsMode = false;
  String parentPinHash = '';
  int kidsLimitMinutes = 0;
  String kidsDay = '';
  int kidsMinutes = 0;
}
