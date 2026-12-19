import 'package:flutter/services.dart';

/// The phone's IANA time-zone id ("Asia/Riyadh"), read once from Android.
///
/// Dart's own `DateTime.now().timeZoneName` returns an abbreviation on Android
/// ("CET", "GMT+03"), which the tz database does not accept as a location, so
/// the scheduler used to fall back to UTC and shift every daily reminder by the
/// device's offset. The JVM knows the real id; this is the smallest bridge that
/// asks it.
///
/// Failure is not fatal: [name] stays null and the scheduler keeps its previous
/// fallback, which is still better than throwing on a reminder.
class TimeZoneStore {
  TimeZoneStore._();

  static const MethodChannel _channel = MethodChannel('rafiq/system');

  /// The id last read from the platform, or null when it could not be read.
  static String? name;

  /// Reads the zone. Safe to call more than once; the last answer wins.
  static Future<void> load() async {
    try {
      final value = await _channel.invokeMethod<String>('timeZone');
      if (value != null && value.contains('/')) name = value;
    } catch (_) {
      // Desktop, tests, or a platform that does not answer: keep the fallback.
    }
  }
}
