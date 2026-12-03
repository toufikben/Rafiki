import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/core/models/app_settings.dart';

/// Guards the offsets of every property already on people's phones.
///
/// Isar 3 has no migrations. A collection's property offset is its index in a
/// schema sorted by *database name*, and the generated reader/writer use those
/// offsets positionally. So inserting a property anywhere but the end shifts
/// every name after it, and the next launch reads each stored value as a
/// different setting — silently, with no exception and no way to tell from the
/// UI except that everything is wrong.
///
/// That is not hypothetical here: adding the sensory fields without `@Name`
/// moved `soundEnabled` from offset 11 to 15, which would have turned a saved
/// "sound off" into whatever was sitting in the old `soundEnabled` slot.
///
/// The ids below are the ones shipped before the sensory work. They must never
/// change; new properties get new ids at the end.
const _shippedOffsets = <String, int>{
  'floatingPet': 0,
  'jokeLevel': 1,
  'kidsDay': 2,
  'kidsLimitMinutes': 3,
  'kidsMinutes': 4,
  'kidsMode': 5,
  'languageMode': 6,
  'listenForName': 7,
  'notificationsAsked': 8,
  'parentPinHash': 9,
  'ramadanMode': 10,
  'soundEnabled': 11,
  'speakReplies': 12,
  'voiceLanguage': 13,
  'windowRain': 14,

  // --- The sensory work ---------------------------------------------------
  //
  // These were shipped in the same release as the switches that read them, so
  // they are already on phones that have run that build. Their offsets are now
  // as load-bearing as the eight above: moving one would reinterpret a saved
  // "vibration off" as a saved touch delay.
  'zDimFlashing': 15,
  'zHaptics': 16,
  'zReduceMotion': 17,
  'zTouchDelayMs': 18,
  'zzBodyLoopEnabled': 19,
  'zzCuesEnabled': 20,
  'zzSpontaneousSounds': 21,
  // `AT-03` and `AT-04`, in the same release as the controls that read them.
  'zzzMotionScale': 22,
  'zzzzRoomHour': 23,
  // `AT-12`, in the same release as the screen that reads it.
  'zzzzzEmotionQuizDay': 24,
  // Phase 2 of `PLAN_SCREENSHOTS_AR.md`: the switch that lets the router load
  // a better model for long-form work.
  'zzzzzzSwapModels': 25,
  // `PLAN_SCREENSHOTS_AR.md` §2.4: the Work/Companion mode, in the release
  // that lets the animal act on it.
  'zzzzzzzCompanionMode': 26,
  // The adult home row, in the release that shipped it.
  'zzzzzzzzAdultRow': 27,
  // `AUTISM.md` `AT-09`, parent-editability half: the stored day.
  'zzzzzzzzzRoutine': 28,
};

/// Dart field name to the name Isar stores it under.
///
/// `AppSettingsSchema.properties` is keyed by *database* name, which is the
/// `@Name` when there is one and the field name otherwise. The first fifteen
/// have no `@Name`, so the two are identical and the table above was correct
/// for them by accident. The sensory fields do have one — that is the whole
/// point of the prefix — so a table written with field names silently found
/// nothing and reported seven properties as missing.
const _fieldToDbName = <String, String>{
  'dimFlashing': 'zDimFlashing',
  'haptics': 'zHaptics',
  'reduceMotion': 'zReduceMotion',
  'touchDelayMs': 'zTouchDelayMs',
  'bodyLoopEnabled': 'zzBodyLoopEnabled',
  'cuesEnabled': 'zzCuesEnabled',
  'spontaneousSounds': 'zzSpontaneousSounds',
  'motionScale': 'zzzMotionScale',
  'roomHour': 'zzzzRoomHour',
  'emotionQuizDay': 'zzzzzEmotionQuizDay',
  'swapModels': 'zzzzzzSwapModels',
  'companionMode': 'zzzzzzzCompanionMode',
  'adultRow': 'zzzzzzzzAdultRow',
  'routineSpec': 'zzzzzzzzzRoutine',
};

void main() {
  final byId = <int, String>{
    for (final entry in AppSettingsSchema.properties.entries)
      entry.value.id: entry.key,
  };

  group('every shipped property keeps its offset', () {
    for (final entry in _shippedOffsets.entries) {
      // The key is the database name; the label is what a reader recognises.
      final dbName = entry.key;
      final fieldName = _fieldToDbName.entries
          .where((e) => e.value == dbName)
          .map((e) => e.key)
          .followedBy([dbName]).first;
      test('$fieldName stays at ${entry.value}', () {
        final property = AppSettingsSchema.properties[dbName];
        expect(
          property,
          isNotNull,
          reason: 'the property $dbName disappeared from the schema; a phone '
              'holding a row written with it would read garbage',
        );
        expect(
          property!.id,
          entry.value,
          reason: 'the offset of $dbName changed. Isar has no migrations, so '
              'every stored AppSettings would be reinterpreted. Give the new '
              'property an @Name that sorts after the last one instead of '
              'renaming or reordering this one.',
        );
      });
    }
  });

  group('new properties are appended, never inserted', () {
    test('no new property takes an offset that shipped properties use', () {
      for (final entry in AppSettingsSchema.properties.entries) {
        if (_shippedOffsets.containsKey(entry.key)) continue;
        expect(
          _shippedOffsets.containsValue(entry.value.id),
          isFalse,
          reason: '${entry.key} took offset ${entry.value.id}, which already '
              'belongs to ${byId[entry.value.id] == entry.key ? 'another new property' : _shippedOffsets.entries.where((e) => e.value == entry.value.id).map((e) => e.key).join()}',
        );
      }
    });

    test('offsets are contiguous from zero, as Isar requires', () {
      final ids = AppSettingsSchema.properties.values.map((p) => p.id).toList()
        ..sort();
      for (var i = 0; i < ids.length; i++) {
        expect(ids[i], i, reason: 'offset $i is missing from the schema');
      }
    });

    test('the sensory fields exist and are readable', () {
      final settings = AppSettings();
      // Defaults are the behaviour before the settings existed: react at once,
      // draw motion, allow haptics, no dimming.
      expect(settings.touchDelayMs, 0);
      expect(settings.reduceMotion, isFalse);
      expect(settings.dimFlashing, isFalse);
      expect(settings.haptics, isTrue);
    });

    test('every appended field is stored under a name that sorts last', () {
      // The check that would have caught the mistake: an appended property
      // must sort after `windowRain` (offset 14, the last one shipped without
      // an `@Name`), because that is what keeps it at the end of the schema
      // rather than in the middle of it.
      //
      // Read from the mapping rather than a list written here, so a field added
      // later is covered without anyone remembering to add it twice.
      for (final dbName in _fieldToDbName.values) {
        expect(
          AppSettingsSchema.properties.containsKey(dbName),
          isTrue,
          reason: '$dbName is missing; the @Name on the field was removed and '
              'the offset has moved back into the middle of the schema',
        );
        expect(
          dbName.compareTo('windowRain') > 0,
          isTrue,
          reason: '$dbName must sort after windowRain',
        );
      }
    });
  });
}
