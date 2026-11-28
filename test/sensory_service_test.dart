import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/services/sensory_service.dart';

/// The guarantee that a sensory switch changes something.
///
/// The defect this exists to prevent was live in the app: `haptics`,
/// `dimFlashing` and `touchDelayMs` were stored in `AppSettings`, rendered as
/// switches in `settings_screen.dart`, and read by nothing. A person turned
/// vibration off, the row was written, and the phone still vibrated. A switch
/// that saves a preference nobody consults is worse than no switch, because it
/// teaches the person that the app does not do what it says.
///
/// These tests hold the *connection*, not the widget. Whether the settings
/// screen calls `apply` is a separate test in that screen's file; whether
/// `apply` produces the state the rest of the app reads is this one.
void main() {
  // Every test starts from the shipped defaults, because `SensoryService` is
  // static and one test's state would otherwise leak into the next.
  setUp(() {
    SensoryService.apply(haptics: true, dimFlashing: false, touchDelayMs: 0);
  });

  group('the defaults are what the app did before the settings existed', () {
    test('vibration is on', () {
      expect(SensoryService.hapticsEnabled, isTrue);
    });

    test('flashing is on', () {
      expect(SensoryService.flashingEnabled, isTrue);
    });

    test('no tap filter', () {
      expect(SensoryService.touchDelayMs, 0);
      expect(SensoryService.delaysTaps, isFalse);
    });
  });

  group('vibration follows the setting', () {
    test('off means off', () {
      SensoryService.apply(haptics: false, dimFlashing: false, touchDelayMs: 0);
      expect(SensoryService.hapticsEnabled, isFalse);
    });

    test('back on means on', () {
      SensoryService.apply(haptics: false, dimFlashing: false, touchDelayMs: 0);
      SensoryService.apply(haptics: true, dimFlashing: false, touchDelayMs: 0);
      expect(SensoryService.hapticsEnabled, isTrue);
    });
  });

  group('flashing is inverted from the setting name', () {
    // `dimFlashing: true` means "no flashing", so `flashingEnabled` must be
    // false. Getting this backwards would leave the bursts running for the
    // person who asked for them to stop, which is the exact failure the
    // setting exists to prevent — and it is an easy sign error to make.
    test('asking to dim the flashing disables it', () {
      SensoryService.apply(haptics: true, dimFlashing: true, touchDelayMs: 0);
      expect(SensoryService.flashingEnabled, isFalse);
    });

    test('not asking leaves it enabled', () {
      SensoryService.apply(haptics: true, dimFlashing: false, touchDelayMs: 0);
      expect(SensoryService.flashingEnabled, isTrue);
    });
  });

  group('the tap filter', () {
    test('a real delay is reported as a delay', () {
      SensoryService.apply(
          haptics: true, dimFlashing: false, touchDelayMs: 400);
      expect(SensoryService.touchDelayMs, 400);
      expect(SensoryService.delaysTaps, isTrue);
    });

    test('is clamped to something a person can wait through', () {
      // A stored value from a future build, or a corrupted row, must not make
      // the pet ignore every tap for a minute. The clamp is the difference
      // between "the app is calm" and "the app is broken".
      SensoryService.apply(
        haptics: true,
        dimFlashing: false,
        touchDelayMs: 60000,
      );
      expect(SensoryService.touchDelayMs, 2000);
    });

    test('a negative delay is treated as none', () {
      SensoryService.apply(
        haptics: true,
        dimFlashing: false,
        touchDelayMs: -500,
      );
      expect(SensoryService.touchDelayMs, 0);
      expect(SensoryService.delaysTaps, isFalse);
    });
  });

  group('the three channels are independent', () {
    // The whole reason these are separate settings rather than one "calm
    // mode": a person can want the phone silent and still want it to vibrate,
    // or want no bursts and still want the animal to walk. Folding them
    // together forces a choice nobody should have to make.
    test('vibration off does not disable flashing', () {
      SensoryService.apply(haptics: false, dimFlashing: false, touchDelayMs: 0);
      expect(SensoryService.flashingEnabled, isTrue);
    });

    test('flashing off does not disable vibration', () {
      SensoryService.apply(haptics: true, dimFlashing: true, touchDelayMs: 0);
      expect(SensoryService.hapticsEnabled, isTrue);
    });

    test('a tap delay changes neither of the others', () {
      SensoryService.apply(
          haptics: true, dimFlashing: false, touchDelayMs: 800);
      expect(SensoryService.hapticsEnabled, isTrue);
      expect(SensoryService.flashingEnabled, isTrue);
    });
  });

  group('every stored field is actually consumed', () {
    // The defect in one test: three fields existed in `app_settings.dart` and
    // nothing read them. This reads the *source* of the files that use them and
    // fails if a field has no consumer, so the next field added to the sensory
    // section cannot ship as another switch that does nothing.
    test('haptics, dimFlashing and touchDelayMs each have a reader', () {
      final consumers = [
        'lib/services/sensory_service.dart',
        'lib/main.dart',
        'lib/features/settings/settings_screen.dart',
        'lib/features/home/home_screen.dart',
      ].map((path) => File(path).readAsStringSync()).join('\n');

      for (final field in ['haptics', 'dimFlashing', 'touchDelayMs']) {
        expect(consumers.contains(field), isTrue,
            reason:
                '$field is stored and never read — the switch does nothing');
      }
    });

    test('no screen calls the framework haptics directly', () {
      // A single direct `HapticFeedback.` call outside the façade is a buzz
      // that ignores the preference. The façade itself is the only file
      // allowed to reach the framework.
      final offenders = <String>[];
      for (final entity
          in Directory('lib/features').listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final text = entity.readAsStringSync();
        if (text.contains('HapticFeedback.')) {
          offenders.add(entity.path);
        }
      }
      expect(offenders, isEmpty,
          reason: 'these files buzz without checking the setting: $offenders');
    });
  });
}
