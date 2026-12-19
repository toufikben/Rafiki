import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

/// Small bridges to Android: open the dialer with a number, open a web page,
/// and the phone's region for local help lines.
class SystemService {
  SystemService._();

  static const MethodChannel _channel = MethodChannel('rafiq/system');

  /// Opens the dialer with [number] typed in; the user presses call.
  static Future<bool> dial(String number) async {
    try {
      return await _channel.invokeMethod<bool>(
            'dial',
            {'number': number.replaceAll(' ', '')},
          ) ??
          false;
    } catch (_) {
      return false;
    }
  }

  /// Shares a PNG image (and a line of text) through the share sheet.
  static Future<bool> shareImage(List<int> png, {String? text}) async {
    try {
      final dir = Directory('${(await getTemporaryDirectory()).path}/share');
      await dir.create(recursive: true);
      final file = File(
          '${dir.path}/rafiq_${DateTime.now().millisecondsSinceEpoch}.png');
      await file.writeAsBytes(png);
      return await _channel.invokeMethod<bool>(
            'shareImage',
            {'path': file.path, 'text': text},
          ) ??
          false;
    } catch (_) {
      return false;
    }
  }

  /// Opens a file the person found in their own storage with the app that
  /// handles its type.
  ///
  /// [raw] is the URI the archive walk reported: a `content://` URI from a
  /// granted folder is handed over as it is, and a `file://` path must already
  /// point at the cache copy the archive made, because no other app can be
  /// granted a raw path outside it. Returns false when no app claimed it.
  static Future<bool> openFile(String raw) async {
    try {
      return await _channel.invokeMethod<bool>('openFile', {'raw': raw}) ??
          false;
    } catch (_) {
      return false;
    }
  }

  /// Sends a file the person found in their own storage to another app.
  ///
  /// Same [raw] contract as [openFile].
  static Future<bool> shareFile(String raw, {String? text}) async {
    try {
      return await _channel.invokeMethod<bool>(
            'shareFile',
            {'raw': raw, if (text != null) 'text': text},
          ) ??
          false;
    } catch (_) {
      return false;
    }
  }

  /// A link (animai://visit…, rafiq://feed) that opened the app, once.
  static Future<String?> takeLink() async {
    try {
      return await _channel.invokeMethod<String>('takeLink');
    } catch (_) {
      return null;
    }
  }

  /// Links that arrive while the app is already open.
  static void listenForLinks(void Function(String link) onLink) {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'link' && call.arguments is String) {
        onLink(call.arguments as String);
      }
      return null;
    });
  }

  static Future<bool> shareText(String text) async {
    try {
      return await _channel.invokeMethod<bool>('shareText', {'text': text}) ??
          false;
    } catch (_) {
      return false;
    }
  }

  /// Minutes the phone was used today, or null without usage access.
  static Future<int?> screenTimeToday() async {
    try {
      final m = await _channel.invokeMethod<int>('screenTimeToday');
      return m == null || m < 0 ? null : m;
    } catch (_) {
      return null;
    }
  }

  static Future<void> openUsageAccess() async {
    try {
      await _channel.invokeMethod<bool>('openUsageAccess');
    } catch (_) {}
  }

  static Future<bool> openUrl(String url) async {
    try {
      return await _channel.invokeMethod<bool>('openUrl', {'url': url}) ??
          false;
    } catch (_) {
      return false;
    }
  }

  /// Lets the alarm be seen on a sleeping, locked phone while it rings, and
  /// puts the window back to normal after. Deliberately not in the manifest:
  /// those attributes applied the flags to every screen for the whole session.
  static Future<void> wakeScreen(bool on) async {
    try {
      await _channel.invokeMethod<void>('wakeScreen', {'on': on});
    } catch (_) {}
  }

  /// ISO country of the phone's region setting (not the app language).
  static String? get country {
    final code = ui.PlatformDispatcher.instance.locale.countryCode;
    return code == null || code.isEmpty ? null : code.toUpperCase();
  }
}
