import 'package:flutter_overlay_window/flutter_overlay_window.dart';

class FloatingService {
  /// The overlay window is opaque to touches: every point inside it is a point
  /// the user cannot reach on the app behind. It is therefore sized to the pet
  /// plus room to shuffle and speak, not to a stage.
  static const double windowSide = 140;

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
      height: windowSide.toInt(),
      width: windowSide.toInt(),
      alignment: OverlayAlignment.center,
      visibility: NotificationVisibility.visibilityPublic,
      flag: OverlayFlag.defaultFlag,
      enableDrag: true,
      overlayTitle: 'Rafiq',
      overlayContent: 'Your companion',
    );
  }

  static Future<void> hidePet() async {
    if (await FlutterOverlayWindow.isActive()) {
      await FlutterOverlayWindow.closeOverlay();
    }
  }

  static Future<bool> isActive() => FlutterOverlayWindow.isActive();
}
