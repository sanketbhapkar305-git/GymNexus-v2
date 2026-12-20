// Daily due-alert notification (flutter_local_notifications 22.x + timezone).
import 'dart:io';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

class NotificationService {
  NotificationService._();
  static final instance = NotificationService._();
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;
  static const _dailyId = 9001;

  Future<void> init() async {
    if (_ready) return;
    try {
      tzdata.initializeTimeZones();
      _setLocalZone();
      const settings = InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      );
      await _plugin.initialize(settings: settings);
      _ready = true;
    } catch (_) {
      _ready = false;
    }
  }

  /// Picks a tz location matching the device's current UTC offset (prefers Asia/Kolkata for +5:30).
  void _setLocalZone() {
    final offset = DateTime.now().timeZoneOffset.inMilliseconds;
    if (offset == 19800000) { // +05:30
      tz.setLocalLocation(tz.getLocation('Asia/Kolkata'));
      return;
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    for (final loc in tz.timeZoneDatabase.locations.values) {
      if (loc.timeZone(now).offset.inMilliseconds == offset) {
        tz.setLocalLocation(loc);
        return;
      }
    }
  }

  Future<bool> requestPermission() async {
    await init();
    if (Platform.isAndroid) {
      final a = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      return await a?.requestNotificationsPermission() ?? false;
    }
    if (Platform.isIOS) {
      final i = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
      return await i?.requestPermissions(alert: true, badge: true, sound: true) ?? false;
    }
    return false;
  }

  /// Schedules (or replaces) the daily summary at [hour]:[minute]. Content reflects
  /// the counts at the time it is scheduled (re-scheduled on every app start / change).
  Future<void> scheduleDaily({required int hour, required int minute, required int overdue, required int expiring}) async {
    await init();
    if (!_ready) return;
    await _plugin.cancel(id: _dailyId);
    final now = tz.TZDateTime.now(tz.local);
    var when = tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, minute);
    if (!when.isAfter(now)) when = when.add(const Duration(days: 1));
    const details = NotificationDetails(
      android: AndroidNotificationDetails('due_alerts', 'Daily due alerts',
          channelDescription: 'Daily summary of overdue and expiring memberships',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority),
      iOS: DarwinNotificationDetails(),
    );
    await _plugin.zonedSchedule(
      id: _dailyId,
      scheduledDate: when,
      notificationDetails: details,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      title: 'GymNexus · today\'s dues',
      body: overdue == 0 && expiring == 0
          ? 'No overdue or expiring memberships. Great job!'
          : '$overdue overdue · $expiring expiring in 7 days across all locations',
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  Future<void> cancelDaily() async {
    await init();
    if (_ready) await _plugin.cancel(id: _dailyId);
  }
}
