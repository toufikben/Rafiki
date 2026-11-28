import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/core/models/app_settings.dart';
import 'package:rafiq/features/settings/sensory_profile.dart';

/// `AT-16`: the sensory settings as one file the parent can keep.
///
/// The settings *are* the accessibility configuration. Losing them on a
/// reinstall is not an inconvenience, it is the child meeting a different app.
void main() {
  group('a profile round-trips', () {
    test('every sensory field survives export and import', () {
      final original = AppSettings()
        ..motionScale = 0.5
        ..reduceMotion = false
        ..spontaneousSounds = false
        ..cuesEnabled = false
        ..bodyLoopEnabled = false
        ..roomHour = 18
        ..dimFlashing = true
        ..haptics = false
        ..touchDelayMs = 900
        ..soundEnabled = false;

      final text = SensoryProfile.fromSettings(original).encode();
      final result = decodeProfile(text);
      expect(result.isOk, isTrue, reason: result.detail);

      final restored = result.profile!.applyTo(AppSettings());
      expect(restored.motionScale, 0.5);
      expect(restored.spontaneousSounds, isFalse);
      expect(restored.cuesEnabled, isFalse);
      expect(restored.bodyLoopEnabled, isFalse);
      expect(restored.roomHour, 18);
      expect(restored.dimFlashing, isTrue);
      expect(restored.haptics, isFalse);
      expect(restored.touchDelayMs, 900);
      expect(restored.soundEnabled, isFalse);
    });

    test('the room hour sentinel survives', () {
      // -1 means "follow the clock". A profile that turned it into 0 would pin
      // the room to midnight, which is the exact bug the sentinel exists to
      // avoid.
      final original = AppSettings()..roomHour = -1;
      final text = SensoryProfile.fromSettings(original).encode();
      final restored = decodeProfile(text).profile!.applyTo(AppSettings());
      expect(restored.roomHour, -1);
    });

    test('a stilled profile restores as stilled', () {
      final original = AppSettings()
        ..motionScale = 0.0
        ..reduceMotion = true;
      final restored =
          decodeProfile(SensoryProfile.fromSettings(original).encode())
              .profile!
              .applyTo(AppSettings());
      expect(restored.motionScale, 0.0);
      expect(restored.reduceMotion, isTrue);
    });

    test('the file is readable text, not a blob', () {
      // A parent comparing two exports should be able to see what changed.
      final text = SensoryProfile.fromSettings(AppSettings()).encode();
      expect(text.contains('\n'), isTrue);
      expect(text.contains('"motionScale"'), isTrue);
      expect(text.contains('"roomHour"'), isTrue);
    });
  });

  group('the file carries nothing secret', () {
    test('no PIN hash is exported', () {
      // A profile file is something a parent will put in cloud storage, send to
      // a grandparent, or paste into a support email. A PIN hash in any of
      // those is a real leak, and a `toJson` over the whole row would have put
      // it there.
      final settings = AppSettings()
        ..parentPinHash = 'deadbeef0123456789abcdef'
        ..kidsMinutes = 47
        ..kidsDay = '2026-11-27';
      final text = SensoryProfile.fromSettings(settings).encode();
      expect(text.contains('deadbeef'), isFalse);
      expect(text.contains('parentPin'), isFalse);
    });

    test('kids usage is not exported', () {
      final settings = AppSettings()..kidsMinutes = 47;
      final text = SensoryProfile.fromSettings(settings).encode();
      expect(text.contains('47'), isFalse,
          reason: 'the minutes used today leaked into the profile');
    });

    test('importing a profile does not clear the PIN or the pet', () {
      // The other half of the same rule: restoring sensory settings must not
      // reset anything that is not in the file.
      final target = AppSettings()
        ..parentPinHash = 'keepme'
        ..kidsMinutes = 33
        ..kidsDay = '2026-11-27'
        ..jokeLevel = 'sarcastic';
      final text = SensoryProfile.fromSettings(AppSettings()).encode();
      decodeProfile(text).profile!.applyTo(target);
      expect(target.parentPinHash, 'keepme');
      expect(target.kidsMinutes, 33);
      expect(target.kidsDay, '2026-11-27');
      expect(target.jokeLevel, 'sarcastic');
    });
  });

  group('every bad file says what is wrong', () {
    test('text that is not JSON', () {
      final r = decodeProfile('this is not json');
      expect(r.error, ProfileError.notJson);
    });

    test('JSON from somewhere else', () {
      final r = decodeProfile('{"app":"other","kind":"backup"}');
      expect(r.error, ProfileError.notProfile);
    });

    test('a JSON array is not a profile', () {
      final r = decodeProfile('[1,2,3]');
      expect(r.error, ProfileError.notProfile);
    });

    test('a newer format version is refused, not half-applied', () {
      // Half a sensory profile is worse than none: the parent cannot tell
      // which half took.
      final map = SensoryProfile.fromSettings(AppSettings()).toJson()
        ..['version'] = SensoryProfile.currentVersion + 1;
      final r = decodeProfile(jsonEncode(map));
      expect(r.error, ProfileError.wrongVersion);
      expect(r.detail.contains('newer'), isTrue);
    });

    test('a missing field is named', () {
      final map = SensoryProfile.fromSettings(AppSettings()).toJson()
        ..remove('motionScale');
      final r = decodeProfile(jsonEncode(map));
      expect(r.error, ProfileError.malformed);
      expect(r.detail.contains('motionScale'), isTrue);
    });

    test('a field of the wrong type is named', () {
      final map = SensoryProfile.fromSettings(AppSettings()).toJson()
        ..['roomHour'] = 'evening';
      final r = decodeProfile(jsonEncode(map));
      expect(r.error, ProfileError.malformed);
      expect(r.detail.contains('roomHour'), isTrue);
    });

    test('a failed read returns no profile at all', () {
      // The dangerous shape: a partial profile that the caller applies anyway.
      final r = decodeProfile('{"app":"rafiq","kind":"sensory-profile"}');
      expect(r.profile, isNull);
      expect(r.isOk, isFalse);
    });
  });

  group('the version is written, not assumed', () {
    test('a fresh export carries the current version', () {
      final text = SensoryProfile.fromSettings(AppSettings()).encode();
      expect(
          text.contains('"version": ${SensoryProfile.currentVersion}'), isTrue);
    });
  });
}
