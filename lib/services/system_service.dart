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
