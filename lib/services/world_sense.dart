import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';

enum SenseKind {
  /// The phone was shaken.
  shake,

  /// The phone is tilted: [SenseEvent.value] is -1 (left side down) .. 1.
  tilt,

  /// The room went dark / the light came back.
  dark,
  light,

  /// The charger was plugged in / out.
  charging,
  unplugged,

  /// The battery is getting low.
  batteryLow,

  /// Headphones with music playing / music stopped.
  music,
  musicStopped,
}

class SenseEvent {
  const SenseEvent(this.kind, [this.value = 0]);
  final SenseKind kind;
  final double value;
}

/// Turns raw readings into the moments the pet reacts to. Pure logic, fed by
/// [WorldSense] on the phone and directly in tests.
class SenseInterpreter {
  SenseInterpreter({DateTime Function()? clock})
      : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;

  final List<DateTime> _peaks = <DateTime>[];
  DateTime? _lastShake;
  double _tiltSmooth = 0;
  int _tiltSign = 0;
  DateTime? _tiltSince;
  DateTime? _darkSince;
  bool _dark = false;
  bool? _charging;
  bool _lowSaid = false;
  bool _music = false;

  static const double shakeThreshold = 13; // m/s² above gravity
  static const Duration shakeWindow = Duration(milliseconds: 900);
  static const Duration shakeCooldown = Duration(seconds: 6);
  static const double tiltThreshold = 0.45;
  static const Duration tiltHold = Duration(milliseconds: 500);
  static const double darkLux = 4;
  static const double brightLux = 30;
  static const Duration darkHold = Duration(seconds: 5);
  static const int lowBattery = 15;

  /// Feeds one reading; returns the events it completes.
  List<SenseEvent> feed(Map<Object?, Object?> e) {
    final now = _clock();
    final out = <SenseEvent>[];
    switch (e['type']) {
      case 'accel':
        final x = (e['x'] as num?)?.toDouble() ?? 0;
        final y = (e['y'] as num?)?.toDouble() ?? 0;
        final z = (e['z'] as num?)?.toDouble() ?? 0;
        final g = math.sqrt(x * x + y * y + z * z);
        if ((g - 9.81).abs() > shakeThreshold) {
          _peaks.add(now);
          _peaks.removeWhere((t) => now.difference(t) > shakeWindow);
          final cooled =
              _lastShake == null || now.difference(_lastShake!) > shakeCooldown;
          if (_peaks.length >= 3 && cooled) {
            _lastShake = now;
            _peaks.clear();
            out.add(const SenseEvent(SenseKind.shake));
          }
        }
        // Gravity along the screen's x axis, smoothed: positive x means the
        // left side is down when the phone is held upright.
        _tiltSmooth = _tiltSmooth * 0.8 + (-x / 9.81).clamp(-1.0, 1.0) * 0.2;
        final sign = _tiltSmooth > tiltThreshold
            ? 1
            : _tiltSmooth < -tiltThreshold
                ? -1
                : 0;
        if (sign != _tiltSign) {
          _tiltSign = sign;
          _tiltSince = sign == 0 ? null : now;
        } else if (sign != 0 &&
            _tiltSince != null &&
            now.difference(_tiltSince!) >= tiltHold) {
          _tiltSince = null; // one event per tilt
          out.add(SenseEvent(SenseKind.tilt, sign.toDouble()));
        }
      case 'light':
        final lux = (e['lux'] as num?)?.toDouble() ?? 100;
        if (lux < darkLux) {
          _darkSince ??= now;
          if (!_dark && now.difference(_darkSince!) >= darkHold) {
            _dark = true;
            out.add(const SenseEvent(SenseKind.dark));
          }
        } else {
          _darkSince = null;
          if (_dark && lux > brightLux) {
            _dark = false;
            out.add(const SenseEvent(SenseKind.light));
          }
        }
      case 'battery':
        final charging = e['charging'] == true;
        final level = (e['level'] as num?)?.toInt() ?? -1;
        if (_charging != null && charging != _charging) {
          out.add(
              SenseEvent(charging ? SenseKind.charging : SenseKind.unplugged));
        }
        _charging = charging;
        if (!charging && level >= 0 && level <= lowBattery && !_lowSaid) {
          _lowSaid = true;
          out.add(SenseEvent(SenseKind.batteryLow, level.toDouble()));
        }
        if (charging || level > lowBattery + 5) _lowSaid = false;
      case 'headphones':
        final music = e['on'] == true && e['music'] == true;
        if (music != _music) {
          _music = music;
          out.add(SenseEvent(music ? SenseKind.music : SenseKind.musicStopped));
        }
    }
    return out;
  }
}

/// The phone's senses as a stream, live only while someone listens.
class WorldSense {
  WorldSense._();

  static const EventChannel _channel = EventChannel('rafiq/sense');

  static Stream<SenseEvent> events() {
    final interpreter = SenseInterpreter();
    return _channel
        .receiveBroadcastStream()
        .where((e) => e is Map)
        .expand((e) => interpreter.feed(e as Map<Object?, Object?>))
        .handleError((Object _) {});
  }
}
