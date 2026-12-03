import '../../core/models/app_settings.dart';
import '../../data/database.dart';
import 'visual_routine.dart';

/// The parent's day, read from and written to [AppSettings.routineSpec].
///
/// `AUTISM.md` `AT-09`, the half of the row that was never built: the strip
/// existed but nothing could change it.
///
/// ## Why the codec lives here and not on [AppSettings]
///
/// `app_settings.dart` is an Isar collection under `lib/core/models`. Importing
/// `visual_routine.dart` from it would point the model layer at the kids
/// feature, and the Isar generator would then walk that whole subtree during
/// `build_runner` — the same class of problem the `build.yaml` comment describes
/// for `isar_generator` and `extension type`. A store keeps the direction of the
/// dependency pointing one way.
///
/// ## The format, and what is deliberately not in it
///
/// `id@start:length` triples joined by `@`, e.g. `wake@390:15@wash@405:20`.
///
/// - **No symbol.** The picture is resolved from the id by
///   `DefaultRoutine.symbolFor`, so a routine written in one build and read in a
///   build that changed a picture still draws. Emoji in a config string would
///   also mean surrogate pairs in a value that has to survive a byte-exact
///   round trip.
/// - **No label.** The word comes from the same place, for the same reason.
/// - **No count field.** The list length is the count. A stored count is a
///   second source of truth that can disagree with the list, and the failure
///   mode is a routine that says it has five steps and parses three.
///
/// ## Why the length is stored rather than inferred from the next start
///
/// Because the default day has real gaps. `wash` is 06:45 + 20 = 07:05, and
/// `breakfast` starts at 07:10 — five minutes that belong to nobody. Inferring
/// each length from the distance to the next step would stretch `wash` to
/// twenty-five minutes and start its progress bar five minutes early, which is
/// the app quietly rewriting a day the parent did not touch. The stored number
/// is the one the parent set; the gaps are theirs.
class RoutineStore {
  const RoutineStore._();

  /// The separators: `,` between steps, `@` between an id and its numbers, `:`
  /// between the two numbers.
  ///
  /// **Three distinct characters, and that is not cosmetic.** An earlier version
  /// joined steps with `@` as well, which made `wake@390:15@bed@1230:20`
  /// ambiguous: splitting on `@` yields four pieces, not two, and every step
  /// after the first silently vanished. The vocabulary here cannot contain any
  /// of the three, so no escaping is needed and a hand-edited value stays
  /// readable in a log line.
  static const _stepSep = ',';
  static const _idSep = '@';
  static const _numSep = ':';

  /// The ids a routine may refer to: exactly the seven `_stepLabel` knows.
  ///
  /// Exposed so the editor can offer them and so a test can assert the two
  /// lists have not drifted. An id outside this set is dropped on read rather
  /// than drawn, because `_stepLabel` falls back to the raw id and the child
  /// would be shown a machine word instead of a picture and a word.
  static const knownIds = <String>[
    'wake',
    'wash',
    'breakfast',
    'teeth',
    'outside',
    'dinner',
    'bed',
  ];

  /// The longest a single step may claim to last: twelve hours.
  ///
  /// Not a display limit — a sanity limit on the stored string. A typo that
  /// turns `30` into `3000` would otherwise draw a progress bar that never
  /// moves for two days, and there is no step in a child's day that honestly
  /// lasts longer than half of it.
  static const maxLength = 12 * 60;

  /// The routine to draw: the parent's, or [DefaultRoutine.day].
  ///
  /// Falls back on **any** refusal rather than throwing. A day that will not
  /// parse is a day the child is living through right now, and a crash on the
  /// strip is worse than the default morning.
  static Routine read(AppSettings settings) =>
      decode(settings.routineSpec) ?? DefaultRoutine.day;

  /// Loads and reads in one call, for the screen.
  static Future<Routine> load() async {
    try {
      return read(await Database.getSettings());
    } catch (_) {
      // No database yet: the first frame of a fresh install, or a test with no
      // store. The default day is a valid routine.
      return DefaultRoutine.day;
    }
  }

  /// Writes [routine] and returns whether the write happened.
  ///
  /// Rewrites the whole spec rather than patching one step: the strip's order is
  /// the list's order, so a change to one step's time can only be expressed
  /// against the whole sequence.
  static Future<bool> save(Routine routine) async {
    final spec = encode(routine);
    try {
      final settings = await Database.getSettings();
      settings.routineSpec = spec;
      await Database.saveSettings(settings);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Restores the default day, by writing the empty spec.
  ///
  /// Empty means "whatever the app thinks a day is", so this keeps receiving
  /// future improvements to the default — which is why the editor offers it as
  /// a real action rather than as "delete everything".
  static Future<bool> reset() async {
    try {
      final settings = await Database.getSettings();
      settings.routineSpec = '';
      await Database.saveSettings(settings);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// [routine] as the stored string.
  ///
  /// Sorted by start minute first, through [Routine.from], because
  /// [Routine.around] assumes sorted order and an editor that lets a parent move
  /// a step earlier than the one above it would otherwise hand the screen an
  /// out-of-order list.
  static String encode(Routine routine) {
    final sorted = Routine.from(routine.steps);
    return sorted.steps
        .map((s) => '${s.id}$_idSep${s.minutes}$_numSep${s.length}')
        .join(_stepSep);
  }

  /// Parses a stored spec, or null when it is empty or unusable.
  ///
  /// Null rather than an empty [Routine]: an empty routine is a *valid* day
  /// (nothing is scheduled), so returning one for a corrupt string would make
  /// the strip say "the day is done" at 8 a.m. Missing and empty must not be the
  /// same answer here.
  ///
  /// A malformed **step** is skipped, not fatal: a parent who typed one bad
  /// time into a hand-edited file loses that step, not the morning.
  static Routine? decode(String spec) {
    if (spec.trim().isEmpty) return null;

    final steps = <RoutineStep>[];
    for (final chunk in spec.split(_stepSep)) {
      if (chunk.trim().isEmpty) continue;
      final pair = chunk.split(_idSep);
      if (pair.length != 2) continue;

      final id = pair[0].trim();
      // An id this build has no word for is dropped, not drawn. See [knownIds].
      if (!knownIds.contains(id)) continue;

      final numbers = pair[1].split(_numSep);
      if (numbers.length != 2) continue;
      final minutes = int.tryParse(numbers[0].trim());
      final length = int.tryParse(numbers[1].trim());
      if (minutes == null || length == null) continue;

      // Minutes from midnight, and the day has 1440 of them. A negative or
      // out-of-range start would put a step at a time that never arrives (or
      // always has), so it is treated as corrupt.
      if (minutes < 0 || minutes > 24 * 60) continue;
      if (length < 0 || length > maxLength) continue;

      // The same id twice is a data error: `Routine.around` would show one of
      // them and the other would be unreachable. First wins, because the list
      // is sorted and the earlier one has already started.
      if (steps.any((s) => s.id == id)) continue;

      steps.add(RoutineStep(
        id: id,
        symbol: DefaultRoutine.symbolFor(id),
        minutes: minutes,
        length: length,
        optional: _isOptional(id),
      ));
    }

    if (steps.isEmpty) return null;
    return Routine.from(steps);
  }

  /// Whether the default day marks this step skippable.
  ///
  /// Carried from the default rather than stored, so a parent does not answer
  /// "may I skip this" on every row of the editor.
  static bool _isOptional(String id) {
    for (final step in DefaultRoutine.day.steps) {
      if (step.id == id) return step.optional;
    }
    return false;
  }
}
