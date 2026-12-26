import 'dart:developer' as dev;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest_all.dart' as tz_data;
import '../../../models/models.dart';
import '../notification_service.dart';
import '../reminder_planner.dart';

/// Concrete implementation of [NotificationService] using
/// `flutter_local_notifications` and the `timezone` package.
class LocalNotificationService implements NotificationService {
  static const _channelDesc = 'Timely reminders before each meal';
  static const _idTest = 1;

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;

  // ─── Initialization ──────────────────────────────────────────────────────

  @override
  Future<void> initialize() async {
    if (_initialized) return;

    // Init timezone database
    tz_data.initializeTimeZones();
    _configureLocalTimezone();

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosInit = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    const initSettings = InitializationSettings(
      android: androidInit,
      iOS: iosInit,
    );

    await _plugin.initialize(initSettings);
    _initialized = true;
  }

  void _configureLocalTimezone() {
    try {
      final offset = DateTime.now().timeZoneOffset;
      final locations = tz.timeZoneDatabase.locations;
      tz.Location? matchedLoc;
      for (final loc in locations.values) {
        if (loc.currentTimeZone.offset == offset.inMilliseconds) {
          matchedLoc = loc;
          break;
        }
      }
      if (matchedLoc != null) {
        tz.setLocalLocation(matchedLoc);
      } else {
        tz.setLocalLocation(tz.getLocation('Asia/Kolkata'));
      }
    } catch (e) {
      try {
        tz.setLocalLocation(tz.getLocation('Asia/Kolkata'));
      } catch (_) {}
    }
  }

  Future<AndroidScheduleMode> _getScheduleMode() async {
    try {
      final isExactGranted = await Permission.scheduleExactAlarm.isGranted;
      if (isExactGranted) {
        return AndroidScheduleMode.exactAllowWhileIdle;
      }
    } catch (_) {}
    return AndroidScheduleMode.inexactAllowWhileIdle;
  }

  // ─── Permissions ─────────────────────────────────────────────────────────

  @override
  Future<bool> hasPermission() async {
    final androidPlugin =
        _plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    final iosPlugin =
        _plugin.resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin>();

    if (androidPlugin != null) {
      return await androidPlugin.areNotificationsEnabled() ?? false;
    }
    if (iosPlugin != null) {
      final granted = await iosPlugin.requestPermissions(alert: false, badge: false, sound: false);
      return granted ?? false;
    }
    return false;
  }

  @override
  Future<bool> requestPermission() async {
    final androidPlugin =
        _plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    final iosPlugin =
        _plugin.resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin>();

    if (androidPlugin != null) {
      final granted = await androidPlugin.requestNotificationsPermission();
      return granted ?? false;
    }
    if (iosPlugin != null) {
      final granted = await iosPlugin.requestPermissions(
        alert: true,
        badge: true,
        sound: true,
      );
      return granted ?? false;
    }
    return false;
  }

  // ─── Scheduling ───────────────────────────────────────────────────────────

  @override
  Future<void> cancelAllReminders() async {
    _ensureInit();
    await _plugin.cancelAll();
  }

  @override
  Future<List<int>> getScheduledNotificationIds() async {
    _ensureInit();
    final pending = await _plugin.pendingNotificationRequests();
    return pending.map((n) => n.id).toList();
  }

  @override
  Future<void> rescheduleAll({
    required ReminderSettings settings,
    required List<DailyMenu> menus,
    required String userPreference,
  }) async {
    _ensureInit();
    await cancelAllReminders();

    final reminders = ReminderPlanner.plan(
      settings: settings,
      menus: menus,
      preference: userPreference,
      now: DateTime.now(),
    );
    final mode = await _getScheduleMode();
    final details = _buildDetails(settings);
    for (final r in reminders) {
      await _schedule(r.id, r.title, r.body, r.time, details, mode,
          payload: r.mealId);
    }
    dev.log('Scheduled ${reminders.length} reminders (mode: $mode)');
  }

  @override
  Future<void> showTestNotification(ReminderSettings settings) async {
    _ensureInit();
    await requestPermission();
    await _plugin.show(
      _idTest,
      '🍽️ MealPulse Test Notification',
      'Notification system is active and working properly!',
      _buildDetails(settings),
    );
  }

  @override
  Future<void> scheduleTestNotificationIn(
    Duration duration,
    ReminderSettings settings,
  ) async {
    _ensureInit();
    await requestPermission();
    await _schedule(
      _idTest + 1,
      '🔔 Scheduled Test Reminder',
      'Test notification delivered after ${duration.inMinutes} minute(s)!',
      DateTime.now().add(duration),
      _buildDetails(settings),
      await _getScheduleMode(),
    );
  }

  // ─── Helpers ─────────────────────────────────────────────────────────────

  Future<void> _schedule(
    int id,
    String title,
    String body,
    DateTime time,
    NotificationDetails details,
    AndroidScheduleMode mode, {
    String? payload,
  }) =>
      _plugin.zonedSchedule(
        id,
        title,
        body,
        tz.TZDateTime.from(time, tz.local),
        details,
        androidScheduleMode: mode,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        payload: payload,
      );

  /// Android fixes a channel's sound and vibration when the channel is first
  /// created, so each combination needs a channel of its own.
  NotificationDetails _buildDetails(ReminderSettings settings) {
    final sound = ReminderSound.fromId(settings.soundName);
    final silent = sound == ReminderSound.silent;
    final vibrate = settings.vibrationEnabled || silent;
    final rawName = sound.androidResource;

    final android = AndroidNotificationDetails(
      'mealpulse_${sound.id}_${vibrate ? 'vibrate' : 'still'}',
      'Meal Reminders (${sound.label}${vibrate || silent ? '' : ', no vibration'})',
      channelDescription: _channelDesc,
      importance: Importance.max,
      priority: Priority.high,
      icon: '@mipmap/ic_launcher',
      playSound: !silent,
      sound: rawName == null
          ? null
          : RawResourceAndroidNotificationSound(rawName),
      enableVibration: vibrate,
    );
    final ios = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: !silent,
    );
    return NotificationDetails(android: android, iOS: ios);
  }

  void _ensureInit() {
    if (!_initialized) {
      throw StateError(
        'LocalNotificationService.initialize() must be called before use.',
      );
    }
  }
}
