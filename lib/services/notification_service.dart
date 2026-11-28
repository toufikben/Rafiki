import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// A reminder the pet wants to send later, already translated.
class CareReminder {
  const CareReminder({
    required this.id,
    required this.at,
    required this.title,
    required this.body,
  });

  final int id;
  final DateTime at;
  final String title;
  final String body;
}

class NotificationService {
  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static bool _initialized = false;

  /// Reminder ids 10..19 belong to the care scheduler.
  static const int _careIdBase = 10;
  static const int _careIdCount = 10;

  /// No reminder is delivered between these local hours; it waits for morning.
  static const int quietStartHour = 22;
  static const int quietEndHour = 8;

  /// Called with the payload when the user taps a notification (or an alarm
  /// opens the app full screen).
  static void Function(String? payload)? onTap;

  static Future<void> init() async {
    if (_initialized) return;
    tzdata.initializeTimeZones();
    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosInit = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    const init = InitializationSettings(android: androidInit, iOS: iosInit);
    await _plugin.initialize(
      settings: init,
      onDidReceiveNotificationResponse: (response) =>
          onTap?.call(response.payload),
    );
    _initialized = true;
  }

  /// The payload of the notification that launched the app, if any.
  static Future<String?> launchPayload() async {
    try {
      await init();
      final details = await _plugin.getNotificationAppLaunchDetails();
      if (details?.didNotificationLaunchApp != true) return null;
      return details?.notificationResponse?.payload;
    } catch (_) {
      return null;
    }
  }

  static AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

  /// A wall-clock moment in the phone's own timezone.
  ///
  /// This used to be `tz.TZDateTime.from(at.toUtc(), tz.UTC)`, which is the
  /// right instant but the wrong zone: a reminder repeating with
  /// [DateTimeComponents.time] is pinned to the zone it was scheduled in, so
  /// every daily alarm drifted by an hour the moment daylight saving changed.
  /// The zone database is loaded in [init]; an unknown zone name falls back
  /// to UTC rather than throwing.
  @visibleForTesting
  static tz.TZDateTime localTime(DateTime at) {
    final zone = _zone();
    return tz.TZDateTime.from(at, zone);
  }

  static tz.Location _zone() {
    final name = _deviceZoneName();
    try {
      return tz.getLocation(name);
    } catch (_) {
      return tz.UTC;
    }
  }

  /// The IANA name the platform reports ("Europe/Paris"), or "UTC" when the
  /// platform offers nothing better.
  static String _deviceZoneName() {
    try {
      final name = DateTime.now().timeZoneName;
      // Android reports an abbreviation ("CET") on some builds, which the
      // zone database does not accept. Only an IANA-style name is usable.
      if (name.contains('/')) return name;
    } catch (_) {}
    return 'UTC';
  }

  /// Exact alarms need a special permission on Android 12+; without it the
  /// alarm still rings, only a few minutes late.
  static Future<bool> canRingExactly() async {
    try {
      await init();
      return await _android?.canScheduleExactNotifications() ?? true;
    } catch (_) {
      return false;
    }
  }

  static Future<void> requestExactAlarms() async {
    try {
      await init();
      await _android?.requestExactAlarmsPermission();
    } catch (_) {}
  }

  static const int alarmId = 40;
  static const int snoozeId = 41;
  static const String alarmPayload = 'alarm';
  static const String storyPayload = 'story';

  static const _alarmDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      'rafiq_alarm',
      'Alarm',
      channelDescription: 'Your pet wakes you up',
      importance: Importance.max,
      priority: Priority.max,
      category: AndroidNotificationCategory.alarm,
      fullScreenIntent: true,
      audioAttributesUsage: AudioAttributesUsage.alarm,
      playSound: true,
      enableVibration: true,
    ),
    iOS: DarwinNotificationDetails(),
  );

  /// The daily wake-up alarm (or, with [snooze], a one-off in a few minutes).
  /// A null [at] cancels it.
  static Future<void> scheduleAlarm({
    required DateTime? at,
    required String title,
    required String body,
    bool snooze = false,
  }) async {
    try {
      await init();
      final id = snooze ? snoozeId : alarmId;
      await _plugin.cancel(id: id);
      if (at == null) return;
      final exact = await canRingExactly();
      await _plugin.zonedSchedule(
        id: id,
        scheduledDate: localTime(at),
        notificationDetails: _alarmDetails,
        androidScheduleMode: exact
            ? AndroidScheduleMode.alarmClock
            : AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: snooze ? null : DateTimeComponents.time,
        title: title,
        body: body,
        payload: alarmPayload,
      );
    } catch (error) {
      debugPrint('Alarm failed: $error');
    }
  }

  /// Asks for the notification permission. Called in context (after the
  /// user has met the pet), never at first launch.
  static Future<bool> requestPermission() async {
    await init();
    final granted = await _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
    return granted ?? false;
  }

  static const _careDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      'rafiq_missing',
      'Missing You',
      channelDescription: 'Gentle reminders from your pet',
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
    ),
    iOS: DarwinNotificationDetails(),
  );

  /// Moves a time out of the quiet hours to the next morning.
  @visibleForTesting
  static DateTime outOfQuietHours(DateTime at) {
    if (at.hour >= quietStartHour) {
      final next = at.add(const Duration(days: 1));
      return DateTime(next.year, next.month, next.day, quietEndHour);
    }
    if (at.hour < quietEndHour) {
      return DateTime(at.year, at.month, at.day, quietEndHour);
    }
    return at;
  }

  /// Replaces every pending care reminder with [reminders].
  static Future<void> scheduleCare(List<CareReminder> reminders) async {
    try {
      await init();
      for (var i = 0; i < _careIdCount; i++) {
        await _plugin.cancel(id: _careIdBase + i);
      }
      final now = DateTime.now();
      for (final reminder in reminders.take(_careIdCount)) {
        final at = outOfQuietHours(reminder.at);
        if (!at.isAfter(now.add(const Duration(minutes: 5)))) continue;
        await _plugin.zonedSchedule(
          id: _careIdBase + (reminder.id % _careIdCount),
          scheduledDate: localTime(at),
          notificationDetails: _careDetails,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          title: reminder.title,
          body: reminder.body,
        );
      }
    } catch (error) {
      debugPrint('Care reminders failed: $error');
    }
  }

  /// Reminder ids for the daily habits the user set explicitly.
  static const int bedtimeId = 30;
  static const int suhoorId = 31;
  static const int iftarId = 32;

  /// Schedules (or with null [at], cancels) a reminder that repeats every day
  /// at the same time. These are times the user chose, so quiet hours do not
  /// apply: suhoor is before dawn by definition.
  static Future<void> scheduleDaily({
    required int id,
    required DateTime? at,
    required String title,
    required String body,
    String? payload,
  }) async {
    try {
      await init();
      await _plugin.cancel(id: id);
      if (at == null) return;
      await _plugin.zonedSchedule(
        id: id,
        scheduledDate: localTime(at),
        notificationDetails: _careDetails,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
        title: title,
        body: body,
        payload: payload,
      );
    } catch (error) {
      debugPrint('Daily reminder failed: $error');
    }
  }

  static const _reminderDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      'rafiq_reminders',
      'Reminders',
      channelDescription: 'Reminders you asked your pet for',
      importance: Importance.high,
      priority: Priority.high,
    ),
    iOS: DarwinNotificationDetails(),
  );

  /// A one-time reminder the user asked for, at the time they said (quiet
  /// hours do not apply: they chose it).
  static Future<void> scheduleOnce({
    required int id,
    required DateTime at,
    required String title,
    required String body,
  }) async {
    try {
      await init();
      await _plugin.zonedSchedule(
        id: id,
        scheduledDate: localTime(at),
        notificationDetails: _reminderDetails,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        title: title,
        body: body,
      );
    } catch (error) {
      debugPrint('Reminder failed: $error');
    }
  }

  static Future<void> cancel(int id) async {
    try {
      await init();
      await _plugin.cancel(id: id);
    } catch (_) {}
  }

  /// Notification text arrives already translated: callers hold the app
  /// locale, this service only owns channels and ids. Channel names stay
  /// English because Android caches them at first creation.
  static Future<void> showMissingYou({
    required String title,
    required String body,
  }) async {
    await init();
    await _plugin.show(
      id: 0,
      title: title,
      body: body,
      notificationDetails: _careDetails,
    );
  }

  static Future<void> showEvolution({
    required String title,
    required String body,
  }) async {
    await init();
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'rafiq_evolution',
        'Evolution',
        channelDescription: 'Your pet evolved',
        importance: Importance.high,
        priority: Priority.high,
      ),
      iOS: DarwinNotificationDetails(),
    );
    await _plugin.show(
      id: 1,
      title: title,
      body: body,
      notificationDetails: details,
    );
  }

  static Future<void> cancelAll() async {
    if (!_initialized) return;
    await _plugin.cancelAll();
  }
}
