import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/render/pet_2d/room_light.dart';

/// `AT-04`: the room's light can be made to stop moving.
///
/// The window's pool of light travels across the floor as the day passes, and
/// the wall colour shifts with it. That is the feature that makes the room feel
/// like a place rather than a picture — and it is also a stimulus that arrives
/// on a schedule the child cannot see, caused by nothing they did. For a child
/// who needs the room to stay the same, the light moving is the environment
/// changing under them.
void main() {
  group('the light is pure arithmetic on the hour it is given', () {
    test('the same hour always produces the same light', () {
      // The reason a pin works at all: nothing in `RoomLight` reads a clock.
      // If it did, pinning the hour at the call site would not stop the room
      // changing, and the switch would be a lie.
      const morning = RoomLight(hour: 10, minute: 0);
      const again = RoomLight(hour: 10, minute: 0);
      expect(morning.dayFraction, again.dayFraction);
      expect(morning.isDaylight, again.isDaylight);
    });

    test('the source contains no clock read', () {
      // Asserted on the source rather than inferred: `DateTime.now()` inside
      // this class would make every value here depend on when the test ran.
      final source =
          File('lib/render/pet_2d/room_light.dart').readAsStringSync();
      expect(
        source.contains('DateTime.now()'),
        isFalse,
        reason: 'the light reads the wall clock, so pinning the hour at the '
            'call site cannot stop the room changing',
      );
    });

    test('different hours produce different light', () {
      // The other half of the contract: a pin is only meaningful if the hour
      // actually matters. If every hour drew the same room, there would be
      // nothing to pin and the switch would do nothing.
      const dawn = RoomLight(hour: 6, minute: 0);
      const noon = RoomLight(hour: 12, minute: 0);
      const dusk = RoomLight(hour: 18, minute: 0);
      expect(dawn.dayFraction, lessThan(noon.dayFraction));
      expect(noon.dayFraction, lessThan(dusk.dayFraction));
    });

    test('night is not day', () {
      expect(const RoomLight(hour: 2, minute: 0).isDaylight, isFalse);
      expect(const RoomLight(hour: 23, minute: 0).isDaylight, isFalse);
      expect(const RoomLight(hour: 10, minute: 0).isDaylight, isTrue);
    });
  });

  group('the pin reaches the floor from the saved row', () {
    final home = File('lib/features/home/home_screen.dart').readAsStringSync();

    test('the floor takes a pinned hour and falls back to the clock', () {
      expect(
        home.contains('final hour = pinnedHour ?? DateTime.now().hour;'),
        isTrue,
        reason: 'the pin is not applied where the hour is read',
      );
    });

    test('a pinned hour does not also read the clock for minutes', () {
      // A pinned hour with live minutes would creep through the pinned hour —
      // the light would still move, just more slowly, which is worse than not
      // offering the setting at all.
      expect(
        home.contains('minute: pinnedHour == null ? DateTime.now().minute : 0'),
        isTrue,
      );
    });

    test('the saved row is read once, not per frame', () {
      expect(home.contains('_roomHour = s.roomHour >= 0 ? s.roomHour : null'),
          isTrue);
      expect(home.contains('pinnedHour: _roomHour'), isTrue);
    });

    test('the sentinel is -1, so an unpinned row survives the round trip', () {
      // Isar stores a plain int. A 0 sentinel would mean "midnight" and the
      // room would freeze at night for everyone who never touched the switch.
      final settings =
          File('lib/core/models/app_settings.dart').readAsStringSync();
      expect(settings.contains('int roomHour = -1'), isTrue);
      final screen =
          File('lib/features/settings/settings_screen.dart').readAsStringSync();
      expect(screen.contains('s.roomHour = v ? 10 : -1'), isTrue,
          reason: 'turning the switch off must restore -1, not 0');
    });

    test('the switch renders', () {
      final screen =
          File('lib/features/settings/settings_screen.dart').readAsStringSync();
      expect(screen.contains('l10n.fixedRoomLight'), isTrue);
    });
  });

  group('the schema offsets are still the shipped ones', () {
    test('the new fields are appended, never inserted', () {
      final generated =
          File('lib/core/models/app_settings.g.dart').readAsStringSync();
      // The two oldest values on people's phones, unchanged.
      expect(generated.contains('offsets[11], object.soundEnabled'), isTrue);
      expect(generated.contains('offsets[17], object.reduceMotion'), isTrue);
    });
  });
}
