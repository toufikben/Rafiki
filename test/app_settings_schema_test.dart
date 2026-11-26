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
  'dimFlashing': 15,
  'haptics': 16,
  'reduceMotion': 17,
  'touchDelayMs': 18,
  'bodyLoopEnabled': 19,
  'cuesEnabled': 20,
  'spontaneousSounds': 21,
};

void main() {
  final byId = <int, String>{
    for (final entry in AppSettingsSchema.properties.entries)
      entry.value.id: entry.key,
  };

  group('every shipped property keeps its offset', () {
    for (final entry in _shippedOffsets.entries) {
      final name = entry.key;
      test('$name stays at ${entry.value}', () {
        final property = AppSettingsSchema.properties[name];
        expect(
          property,
          isNotNull,
          reason: 'the property $name disappeared from the schema; a phone '
              'holding a row written with it would read garbage',
        );
        expect(
          property!.id,
          entry.value,
          reason: 'the offset of $name changed. Isar has no migrations, so '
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

    test('the sensory fields are stored under names that sort last', () {
      // The check that would have caught the mistake: the four new properties
      // must all sort after `windowRain`, because that is what keeps them at
      // the end of the schema rather than in the middle of it.
      const newNames = <String>[
        'zDimFlashing',
        'zHaptics',
        'zReduceMotion',
        'zTouchDelayMs',
      ];
      for (final name in newNames) {
        expect(
          AppSettingsSchema.properties.containsKey(name),
          isTrue,
          reason: '$name is missing; the @Name on the field was removed and '
              'the offset has moved back into the middle of the schema',
        );
        expect(
          name.compareTo('windowRain') > 0,
          isTrue,
          reason: '$name must sort after windowRain',
        );
      }
    });
  });
}
