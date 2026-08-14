import 'dart:developer' as dev;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest_all.dart' as tz_data;
import '../../../models/models.dart';
import '../notification_service.dart';

/// Concrete implementation of [NotificationService] using
/// `flutter_local_notifications` and the `timezone` package.
class LocalNotificationService implements NotificationService {
  static const _channelId   = 'mealpulse_reminders';
  static const _channelName = 'Meal Reminders';
  static const _channelDesc = 'Timely reminders before each meal';

  static const _idBreakfast = 100;
  static const _idLunch     = 200;
  static const _idSnacks    = 300;
  static const _idDinner    = 400;
  static const _idTest      = 999;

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

    // Create high-importance notification channel on Android
    final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (androidPlugin != null) {
      const channel = AndroidNotificationChannel(
        _channelId,
        _channelName,
        description: _channelDesc,
        importance: Importance.high,
        playSound: true,
        enableVibration: true,
      );
      await androidPlugin.createNotificationChannel(channel);
    }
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
  Future<void> scheduleMealReminder({
    required Meal meal,
    required int offsetMinutes,
    bool isEndReminder = false,
    String userPreference = 'Veg',
  }) async {
    _ensureInit();
    final scheduledTime = meal.scheduledDateTime
        .subtract(Duration(minutes: offsetMinutes));

    if (scheduledTime.isBefore(DateTime.now())) return;

    final tzScheduled = tz.TZDateTime.from(scheduledTime, tz.local);
    final notifId     = _notifIdFor(meal, isEnd: isEndReminder);
    final mealName    = meal.type.displayName;
    final emoji       = meal.type.emoji;

    final title = isEndReminder 
        ? '$emoji $mealName ends in ${offsetMinutes}min'
        : '$emoji $mealName in ${offsetMinutes}min';

    final body = _buildBody(meal, preference: userPreference);
    final mode = await _getScheduleMode();

    dev.log('Scheduling reminder ID $notifId for $mealName at $tzScheduled (mode: $mode)');

    await _plugin.zonedSchedule(
      notifId,
      title,
      body,
      tzScheduled,
      _buildDetails(),
      androidScheduleMode: mode,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
    );
  }

  @override
  Future<void> cancelMealReminder(String mealId) async {
    _ensureInit();
    final pending = await _plugin.pendingNotificationRequests();
    for (final n in pending) {
      if (n.payload == mealId) {
        await _plugin.cancel(n.id);
      }
    }
  }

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
    String userPreference = 'Veg',
  }) async {
    _ensureInit();
    await cancelAllReminders();

    final now = DateTime.now();

    for (final menu in menus) {
      for (final meal in menu.meals) {
        final enabled = _isMealTypeEnabled(meal.type, settings);
        if (!enabled) continue;

        if (meal.scheduledDateTime.isBefore(now)) continue;

        final startOffset = _getStartOffset(meal.type, settings);
        final endOffset = _getEndOffset(meal.type, settings);

        if (startOffset >= 0) {
          await scheduleMealReminder(
            meal: meal,
            offsetMinutes: startOffset,
            isEndReminder: false,
            userPreference: userPreference,
          );
        }

        if (endOffset >= 0) {
          final endScheduledTime = meal.scheduledDateTime.add(const Duration(minutes: 60));
          final remindTime = endScheduledTime.subtract(Duration(minutes: endOffset));
          
          if (remindTime.isAfter(now)) {
            final tzScheduled = tz.TZDateTime.from(remindTime, tz.local);
            final notifId     = _notifIdFor(meal, isEnd: true);
            final mealName    = meal.type.displayName;
            final emoji       = meal.type.emoji;
            final mode        = await _getScheduleMode();

            final title = '$emoji $mealName ends in ${endOffset}min';

            await _plugin.zonedSchedule(
              notifId,
              title,
              _buildBody(meal, preference: userPreference),
              tzScheduled,
              _buildDetails(),
              androidScheduleMode: mode,
              uiLocalNotificationDateInterpretation:
                  UILocalNotificationDateInterpretation.absoluteTime,
            );
          }
        }
      }
    }
  }

  @override
  Future<void> showTestNotification() async {
    _ensureInit();
    await requestPermission();
    await _plugin.show(
      _idTest,
      '🍽️ MealPulse Test Notification',
      'Notification system is active and working properly!',
      _buildDetails(),
    );
  }

  @override
  Future<void> scheduleTestNotificationIn(Duration duration) async {
    _ensureInit();
    await requestPermission();
    final scheduledTime = DateTime.now().add(duration);
    final tzScheduled = tz.TZDateTime.from(scheduledTime, tz.local);
    final mode = await _getScheduleMode();

    await _plugin.zonedSchedule(
      _idTest + 1,
      '🔔 Scheduled Test Reminder',
      'Test notification delivered after ${duration.inMinutes} minute(s)!',
      tzScheduled,
      _buildDetails(),
      androidScheduleMode: mode,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
    );
  }

  // ─── Helpers ─────────────────────────────────────────────────────────────

  int _notifIdFor(Meal meal, {bool isEnd = false}) {
    final dt = meal.scheduledDateTime;
    final dayOfYear = dt.difference(DateTime(dt.year)).inDays;
    final base = switch (meal.type) {
      MealType.breakfast => _idBreakfast,
      MealType.lunch     => _idLunch,
      MealType.snacks    => _idSnacks,
      MealType.dinner    => _idDinner,
    };
    return base + (isEnd ? 500 : 0) + (dayOfYear % 100);
  }

  String _buildBody(Meal meal, {String preference = 'Veg'}) {
    final matching = meal.items.where((i) => i.category == preference).toList();
    final itemsToDisplay = matching.isNotEmpty ? matching : meal.items;
    final itemsText = itemsToDisplay.take(3).map((i) => i.name).join(', ');
    return itemsText.isNotEmpty ? '$itemsText (${preference})' : meal.type.displayName;
  }

  NotificationDetails _buildDetails() {
    const android = AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: _channelDesc,
      importance: Importance.max,
      priority: Priority.high,
      icon: '@mipmap/ic_launcher',
      playSound: true,
      enableVibration: true,
    );
    const ios = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );
    return const NotificationDetails(android: android, iOS: ios);
  }

  bool _isMealTypeEnabled(MealType type, ReminderSettings settings) =>
      switch (type) {
        MealType.breakfast => settings.breakfastEnabled,
        MealType.lunch     => settings.lunchEnabled,
        MealType.snacks    => settings.snacksEnabled,
        MealType.dinner    => settings.dinnerEnabled,
      };

  int _getStartOffset(MealType type, ReminderSettings settings) =>
      switch (type) {
        MealType.breakfast => settings.breakfastStartOffset,
        MealType.lunch     => settings.lunchStartOffset,
        MealType.snacks    => settings.snacksStartOffset,
        MealType.dinner    => settings.dinnerStartOffset,
      };

  int _getEndOffset(MealType type, ReminderSettings settings) =>
      switch (type) {
        MealType.breakfast => settings.breakfastEndOffset,
        MealType.lunch     => settings.lunchEndOffset,
        MealType.snacks    => settings.snacksEndOffset,
        MealType.dinner    => settings.dinnerEndOffset,
      };

  void _ensureInit() {
    if (!_initialized) {
      throw StateError(
        'LocalNotificationService.initialize() must be called before use.',
      );
    }
  }
}
