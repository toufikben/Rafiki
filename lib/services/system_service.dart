import 'dart:ui' as ui;

import 'package:flutter/services.dart';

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
