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

  /// `WD-06`: rain on the window.
  ///
  /// Manual only, and deliberately so. The app has no weather source and the
  /// plan says not to invent one: reading a barometer would be guessing at the
  /// weather from air pressure in one room, which is not a forecast. So this is
  /// a mood the user sets, not a fact the app claims to know.
  ///
  /// **Named so it sorts last on purpose.** Isar assigns property offsets in
  /// *alphabetical* order, not declaration order, so inserting a property
  /// anywhere earlier shifts every later offset and reinterprets rows already on
  /// disk - a saved `ramadanMode` would come back as rain. `windowRain` sorts
  /// after `voiceLanguage`, so every existing offset is preserved.
  bool windowRain = false;

  /// Pause before the pet reacts to a tap, in milliseconds.
  ///
  /// The first of the sensory controls, and the one that matters most for the
  /// people this is for: an instant reaction to every accidental brush is
  /// noise, and noise is the thing that makes an app unusable to someone who
  /// is overwhelmed. `0` means "react immediately", which is what it was.
  ///
  /// **The `@Name` prefix is load-bearing.** Isar 3 has no migrations: a
  /// property's offset is its position in the schema, and the schema is sorted
  /// by *database name*. Adding `touchDelayMs` plainly slotted it between
  /// `ramadanMode` and `soundEnabled` and pushed `soundEnabled` from offset 11
  /// to 15, so every row already on disk would have been read back as a
  /// different setting. Names starting with `z` sort after `windowRain`, the
  /// current last property, so the four new fields are appended and every
  /// existing offset is preserved. `test/app_settings_schema_test.dart` fails
  /// if this ever drifts.
  @Name('zTouchDelayMs')
  int touchDelayMs = 0;

  /// Whether flashes, quick colour changes and the celebration bursts run.
  ///
  /// Separate from [reduceMotion] on purpose. A person can want the pet to
  /// walk around and still need no strobing: the two are different sensory
  /// channels, and folding them into one switch forces a choice nobody should
  /// have to make.
  @Name('zDimFlashing')
  bool dimFlashing = false;

  /// Whether the phone may vibrate for the pet's reactions.
  @Name('zHaptics')
  bool haptics = true;

  /// Whether the pet's drawn motion may run at all.
  ///
  /// Off means the pet holds its pose and only the face moves. The plan's
  /// `reduceMotion` is not about aesthetics: several autistic users report
  /// that continuous background motion makes it impossible to look at
  /// anything else on the screen.
  @Name('zReduceMotion')
  bool reduceMotion = false;

  /// Whether the one-shot sounds — a bark, a whine, a footstep — may play.
  ///
  /// Split from [bodyLoopEnabled] because they are different stimuli, and a
  /// person escaping a continuous drone should not lose the single bark they
  /// wanted. The master [soundEnabled] still silences both.
  ///
  /// **The `zz` prefix is load-bearing, and `z` is not enough.** Isar 3 has no
  /// migrations: a property's offset is its position in the schema, and the
  /// schema is sorted by *database name*. `zCuesEnabled` sorts before
  /// `zTouchDelayMs`, which would push all four existing sensory fields down
  /// one offset and make every row already on disk read back as a different
  /// setting — vibration becoming touch delay, and so on. `zz` sorts after
  /// every `z` name, so these two are appended and every existing offset is
  /// preserved. `test/app_settings_schema_test.dart` fails if this drifts.
  @Name('zzCuesEnabled')
  bool cuesEnabled = true;

  /// Whether the continuous body loop — a purr, breathing — may play.
  @Name('zzBodyLoopEnabled')
  bool bodyLoopEnabled = true;

  /// Whether the animal may make a sound nobody asked for.
  ///
  /// `AT-05`. Not the same question as [soundEnabled] or [cuesEnabled]: those
  /// decide whether sound is *allowed*, and this decides whether it is allowed
  /// to arrive unannounced. A child with sound sensitivity can want the animal
  /// to bark when they press the trick button and still be unable to tolerate
  /// it barking at random.
  ///
  /// `zzS` sorts after `zzC` and `zzB`, so this is appended rather than
  /// inserted and every existing offset is preserved.
  @Name('zzSpontaneousSounds')
  bool spontaneousSounds = true;

  /// How much of its own motion the animal is allowed, 0..1.
  ///
  /// `AT-03`. Stored as a double rather than an enum so the slider can gain a
  /// value without a schema change; the UI offers 0, 0.5 and 1.
  ///
  /// **`zzz` because `zzM` would sort before `zzS`.** Same rule as above, one
  /// level deeper: this is appended after every existing name, including the
  /// two `zz` fields, so no offset moves.
  @Name('zzzMotionScale')
  double motionScale = 1.0;

  /// The hour the room's light is pinned to, or -1 to follow the wall clock.
  ///
  /// `AT-04`. The window brightening at dusk is a real, unrequested change in
  /// the child's environment — the light on the floor travels, the wall colour
  /// shifts, and nothing the child did caused it. For a child who needs the
  /// room to stay the same, that is a stimulus arriving on a schedule they
  /// cannot see.
  ///
  /// -1 rather than null because Isar stores a plain int and a sentinel keeps
  /// the field non-nullable for every reader. `zzzz` sorts after `zzz`, so this
  /// is appended and no offset moves.
  @Name('zzzzRoomHour')
  int roomHour = -1;

  /// The day the emotion question was last asked, `yyyy-mm-dd`, or empty.
  ///
  /// `AT-12`. Without this the screen asks a fresh question every time it is
  /// opened, which makes a "daily" question into a quiz the child can farm —
  /// and the one thing a discrimination exercise must not be is repeatable
  /// until the answer is memorised. The date rather than a counter so a child
  /// who reopens the app in the evening gets *nothing* rather than a second
  /// question about a different face, which would read as the animal changing
  /// its mood to spite them.
  ///
  /// `zzzzz` sorts after `zzzz`, so this is appended and no offset moves.
  @Name('zzzzzEmotionQuizDay')
  String emotionQuizDay = '';

  /// Whether the app may load a different installed model for a task that
  /// deserves one.
  ///
  /// The router could always answer "a bigger model would write this better",
  /// and until now nothing asked it: the chat picked an output budget from the
  /// task and loaded whichever model happened to be active. Turning this off
  /// pins the model the person chose. A phone that reloads a 1.2B before
  /// writing a diary page spends seconds on a blank screen, and someone who
  /// picked the small model on purpose should not be overruled by an
  /// optimisation they never asked for.
  ///
  /// **One `z` more than the field above it.** Isar orders the schema by
  /// database name, so appending is the only way to add a field without
  /// moving an existing offset. `zzzzzzS` sorts after `zzzzzE`.
  @Name('zzzzzzSwapModels')
  bool swapModels = true;

  /// Which of the two ways of being with the animal the app is in.
  ///
  /// `companion` is the app's whole history: the animal notices you, asks to
  /// play, announces itself, fidgets on its own timer. `work` is the animal
  /// present but not initiating — it answers every tap exactly as before, and
  /// stops doing anything unasked.
  ///
  /// ## Why a mode and not the four functional animals
  ///
  /// `PLAN_SCREENSHOTS_AR.md` §2.4 rejected adding four "role" animals on top
  /// of three "species" — a twelve-cell behaviour matrix — and proposed these
  /// two modes instead. That was right, and then nobody built it. The mistake
  /// the modes avoid is real: a "work beaver" would need its own body, its own
  /// idle repertoire and its own sounds, which is a second product. A mode
  /// reuses the animal that is already there and changes only what it does
  /// without being asked.
  ///
  /// ## Why this is not [quiet]
  ///
  /// [quiet] is set by the breathing, story and quiz screens for the duration
  /// of one screen and stops the animal wandering while it is on. It is a
  /// per-screen silence. This is a lasting choice about the animal's
  /// temperament, and it must survive a restart, which a field on the brain
  /// does not.
  ///
  /// ## What it does not do
  ///
  /// It does not make the animal still. A work mode that freezes the pet is
  /// the stillness setting, and someone who wants a picture already has it.
  /// This is the difference between "do not distract me" and "do not move".
  ///
  /// **One `z` more than the field above it**, for the reason given on
  /// [swapModels].
  @Name('zzzzzzzCompanionMode')
  String companionMode = 'companion';

  /// True when the animal may start things by itself.
  ///
  /// A getter rather than comparing the string at each call site: the stored
  /// value is free text, so an unrecognised value must read as the default
  /// rather than as work mode. A corrupt row should not silently mute the pet.
  ///
  /// **`@ignore` is not optional.** Isar generates a property for a getter
  /// with a scalar return type, and this one sorts as `animalInitiates` —
  /// *before* every field on this class. Without the annotation the whole
  /// schema shifts by one and every stored row is read under the wrong name:
  /// `parentPinHash` would come back as `languageMode`. The generated
  /// `app_settings.g.dart` showed exactly that before this line was added.
  @ignore
  bool get animalInitiates => companionMode != 'work';

  /// Whether the home screen's row of buttons is the grown-up one.
  ///
  /// Kept apart from [companionMode] on purpose: that field is about what the
  /// *animal* does unasked, and this is about what the *person* reaches for.
  /// Folding them together would mean a parent who likes a quiet pet could not
  /// get the file-and-diary row, and an adult who wants the grown-up row would
  /// silently lose the pet's self-initiated greetings.
  ///
  /// **Eight `z`s, one more than [companionMode].** Same rule as every appended
  /// field above: Isar orders properties by database name, so a longer prefix
  /// is the only way to add a field without shifting an existing offset.
  @Name('zzzzzzzzAdultRow')
  bool adultRow = false;

  /// The parent's own day, as minutes from midnight, or empty for the default.
  ///
  /// `AUTISM.md` `AT-09`, the half of that row that was never built. The strip
  /// itself exists (`routine_screen.dart`) and reads [DefaultRoutine.day]; there
  /// was no way to change it, so a family whose day does not start at 06:30 with
  /// a wash was looking at somebody else's morning.
  ///
  /// ## The encoding, and why it is a string
  ///
  /// `'id@start:length@start:length…'` — for example
  /// `'wake@390:15@wash@405:20@bed@1230:20'`. One string field rather than a
  /// list of embedded objects, because Isar has no migrations and every new
  /// property must be *appended* at a stable offset; a nested collection would
  /// be a second collection with its own id lifecycle, its own delete cascade
  /// and its own chance to be orphaned. A string at offset 28 costs nothing and
  /// cannot be half-written.
  ///
  /// It is deliberately **not** free text in the UI. The id must be one of the
  /// seven the app has a word and a picture for (`_stepLabel` in
  /// `routine_screen.dart`), so the editor picks ids from a list and only
  /// supplies times. [RoutineStore] rejects anything else on read.
  ///
  /// ## Why an empty string means "the default"
  ///
  /// A stored copy of `DefaultRoutine.day` would freeze today's default forever:
  /// improving the default would then only reach new installs, and a family who
  /// never opened the editor would keep the old morning. Empty means "whatever
  /// the app thinks a day is", and that is the thing worth inheriting.
  ///
  /// **Nine `z`s, one more than [adultRow]**, for the reason on [swapModels].
  @Name('zzzzzzzzzRoutine')
  String routineSpec = '';
}
