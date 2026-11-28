import 'dart:async';

import 'package:flutter/services.dart';
import 'package:pedometer/pedometer.dart';

/// The phone's own step counter (a low-power hardware sensor), used to turn
/// the user's real walks into walks with the pet.
class StepsService {
  static const MethodChannel _permissions = MethodChannel('rafiq/permissions');

  /// Asks for ACTIVITY_RECOGNITION (Android 10+). True when granted.
  static Future<bool> requestPermission() async {
    try {
      return await _permissions.invokeMethod<bool>('activityRecognition') ??
          false;
    } catch (_) {
      return false;
    }
  }

  /// Listens to the counter (steps since the phone booted). Null when the
  /// phone has no step sensor.
  static StreamSubscription<StepCount>? listen(
      void Function(int counter) onCounter) {
    try {
      return Pedometer.stepCountStream.listen(
        (event) => onCounter(event.steps),
        onError: (Object _) {},
        cancelOnError: false,
      );
    } catch (_) {
      return null;
    }
  }
}
