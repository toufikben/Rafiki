import 'dart:ui' as ui;

import 'package:flutter_overlay_window/flutter_overlay_window.dart';

import '../data/database.dart';
import '../render/pet_2d/floating_pet_view.dart';
import 'notification_service.dart';

class FloatingService {
  /// The overlay window is opaque to touches: every point inside it is a point
  /// the user cannot reach on the app behind. It is therefore sized to the pet,
  /// the room it shuffles in, and the line it says above its own head — and to
  /// nothing else. At the old 140 points the companion was a speck nobody could
  /// see, so the stamp grows until the animal is readable and stops there.
  static const double windowWidth = FloatingPetView.windowWidth;
  static const double windowHeight = FloatingPetView.windowHeight;

  /// The plugin takes the window size in physical pixels (but positions in
  /// dp): at 170 "pixels" the stamp was half the size it was designed at.
  static double get _pixelRatio {
    final views = ui.PlatformDispatcher.instance.views;
    return views.isEmpty ? 2.0 : views.first.devicePixelRatio;
  }

  static Future<bool> hasPermission() async {
    return await FlutterOverlayWindow.isPermissionGranted();
  }

  static Future<bool> requestPermission() async {
    final granted = await FlutterOverlayWindow.isPermissionGranted();
    if (granted) return true;
    return await FlutterOverlayWindow.requestPermission() ?? false;
  }

  static Future<void> showPet() async {
    if (await FlutterOverlayWindow.isActive()) return;
    // The overlay runs a foreground service, which on Android 13+ shows a
    // notification. Without POST_NOTIFICATIONS the service starts but its
    // notification is suppressed, and some OEM builds then kill the service.
    // Asking here is the only moment the request has context.
    try {
      await NotificationService.requestPermission();
    } catch (_) {
      // A denied notification permission does not forbid the overlay.
    }
    await FlutterOverlayWindow.showOverlay(
      height: (windowHeight * _pixelRatio).round(),
      width: (windowWidth * _pixelRatio).round(),
      alignment: OverlayAlignment.topLeft,
      visibility: NotificationVisibility.visibilityPublic,
      flag: OverlayFlag.defaultFlag,
      positionGravity: PositionGravity.none,
      // The window size above is physical pixels, but the position is dp. A
      // fixed 40x420 raw number put the pet off the right edge on a phone with
      // a 3x density; dividing by the ratio keeps it in the top-left room it
      // was designed for on every screen.
      startPosition: OverlayPosition(
        (40 / _pixelRatio).roundToDouble(),
        (420 / _pixelRatio).roundToDouble(),
      ),
      enableDrag: true,
      overlayTitle: 'AnimAi',
      overlayContent: 'Your companion',
    );
  }

  static Future<void> hidePet() async {
    if (await FlutterOverlayWindow.isActive()) {
      await FlutterOverlayWindow.closeOverlay();
    }
  }

  static Future<bool> isActive() => FlutterOverlayWindow.isActive();

  /// Whether the user wants the floating pet (persisted).
  static Future<bool> isEnabled() async {
    try {
      return (await Database.getSettings()).floatingPet;
    } catch (_) {
      return false;
    }
  }

  static Future<void> setEnabled(bool value) async {
    try {
      final s = await Database.getSettings();
      s.floatingPet = value;
      await Database.saveSettings(s);
    } catch (_) {}
    if (!value) await hidePet();
  }

  /// The app came to the front: the pet is already on screen inside it, so
  /// the floating copy steps aside instead of covering buttons.
  static Future<void> onAppForeground() async {
    try {
      await hidePet();
    } catch (_) {}
  }

  /// The app went to the background: the pet follows the user out, if they
  /// turned that on and the permission is still granted.
  static Future<void> onAppBackground(String? snapshot) async {
    try {
      if (!await isEnabled() || !await hasPermission()) return;
      await showPet();
      if (snapshot != null) {
        await Future<void>.delayed(const Duration(milliseconds: 1500));
        await share(snapshot);
      }
    } catch (_) {}
  }

  static Future<void> share(String json) async {
    try {
      if (await FlutterOverlayWindow.isActive()) {
        await FlutterOverlayWindow.shareData(json);
      }
    } catch (_) {}
  }
}
