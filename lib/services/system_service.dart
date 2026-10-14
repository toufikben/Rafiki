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
      final file = File('${dir.path}/rafiq_${DateTime.now().millisecondsSinceEpoch}.png');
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

  /// A visit link (animai://…) that opened the app, once.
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

  /// Google Play's in-app review sheet (Play may decide not to show it).
  static Future<bool> requestReview() async {
    try {
      return await _channel.invokeMethod<bool>('requestReview') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Opens the app's page in Google Play.
  static Future<bool> openStore() async {
    try {
      return await _channel.invokeMethod<bool>('openStore') ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> shareText(String text) async {
    try {
      return await _channel.invokeMethod<bool>('shareText', {'text': text}) ?? false;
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
      return await _channel.invokeMethod<bool>('openUrl', {'url': url}) ?? false;
    } catch (_) {
      return false;
    }
  }

  /// ISO country of the phone's region setting (not the app language).
  static String? get country {
    final code = ui.PlatformDispatcher.instance.locale.countryCode;
    return code == null || code.isEmpty ? null : code.toUpperCase();
  }
}
