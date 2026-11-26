/// Vibration, with the preference respected.
///
/// Every call site in the app said `HapticFeedback.selectionClick()` directly,
/// which meant the `haptics` setting was a switch that did nothing. This file
/// is a drop-in for the framework's class with the same method names, so the
/// call sites read the same and the preference is checked in exactly one place.
///
/// Not a class with instances: `HapticFeedback` is a static façade over a
/// platform channel, and matching that shape means the replacement is a
/// mechanical one, with no `BuildContext` to thread through twenty files.
library;

import 'package:flutter/services.dart';

import 'sensory_service.dart';

/// The framework's haptic calls, gated by the person's preference.
abstract final class Sense {
  /// A tick for a choice made: selecting a tile, moving a slider notch.
  static Future<void> selectionClick() async {
    if (!SensoryService.hapticsEnabled) return;
    await HapticFeedback.selectionClick();
  }

  /// A small confirmation: a word spoken, a card turned.
  static Future<void> lightImpact() async {
    if (!SensoryService.hapticsEnabled) return;
    await HapticFeedback.lightImpact();
  }

  /// A clear answer: a tile added to a sentence, the pet answering a tap.
  static Future<void> mediumImpact() async {
    if (!SensoryService.hapticsEnabled) return;
    await HapticFeedback.mediumImpact();
  }

  /// Reserved for the two moments that are genuinely loud: an alarm, and a
  /// boundary the app refuses to cross.
  static Future<void> heavyImpact() async {
    if (!SensoryService.hapticsEnabled) return;
    await HapticFeedback.heavyImpact();
  }

  /// The system's own pattern, for a long press that the app does not model
  /// itself.
  static Future<void> vibrate() async {
    if (!SensoryService.hapticsEnabled) return;
    await HapticFeedback.vibrate();
  }
}
