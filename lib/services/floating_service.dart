import 'dart:ui' as ui;

import 'package:flutter_overlay_window/flutter_overlay_window.dart';

import '../render/pet_2d/floating_pet_view.dart';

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
    await FlutterOverlayWindow.showOverlay(
      height: (windowHeight * _pixelRatio).round(),
      width: (windowWidth * _pixelRatio).round(),
      alignment: OverlayAlignment.topLeft,
      visibility: NotificationVisibility.visibilityPublic,
      flag: OverlayFlag.defaultFlag,
      positionGravity: PositionGravity.none,
      startPosition: const OverlayPosition(40, 420),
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

  static Future<void> share(String json) async {
    try {
      if (await FlutterOverlayWindow.isActive()) {
        await FlutterOverlayWindow.shareData(json);
      }
    } catch (_) {}
  }
}
