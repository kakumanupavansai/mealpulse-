import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest_all.dart' as tz_data;
import '../../../models/models.dart';
import '../notification_service.dart';

/// Concrete implementation of [NotificationService] using
/// `flutter_local_notifications` and the `timezone` package.
///
/// Notification IDs are deterministically assigned per meal type so that
/// existing reminders can be cleanly cancelled and rescheduled.
class LocalNotificationService implements NotificationService {
  static const _channelId   = 'mealpulse_reminders';
  static const _channelName = 'Meal Reminders';
  static const _channelDesc = 'Timely reminders before each meal';

  // Stable base IDs per meal type (offset by day-of-year to avoid collisions)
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
      // On iOS, check by attempting a permission request (returns current state)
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
  }) async {
    _ensureInit();
    final scheduledTime = meal.scheduledDateTime
        .subtract(Duration(minutes: offsetMinutes));

    // Skip meals in the past
    if (scheduledTime.isBefore(DateTime.now())) return;

    final tzScheduled = tz.TZDateTime.from(scheduledTime, tz.local);
    final notifId     = _notifIdFor(meal);
    final mealName    = meal.type.displayName;
    final emoji       = meal.type.emoji;

    await _plugin.zonedSchedule(
      notifId,
      '$emoji $mealName in ${offsetMinutes}min',
      _buildBody(meal),
      tzScheduled,
      _buildDetails(),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
    );
  }

  @override
  Future<void> cancelMealReminder(String mealId) async {
    _ensureInit();
    // Cancel by iterating over possible type-based IDs derived from the mealId
    // (Since we can't reverse-map, cancel all four base IDs that fall within
    //  a reasonable date range — or keep a persistent ID→mealId registry.)
    // Simpler: encode day-of-year in the ID during scheduling.
    // For now, cancel pending notifications whose tag matches mealId.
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
  }) async {
    _ensureInit();
    await cancelAllReminders();

    final offset = settings.offset.minutes;
    final now    = DateTime.now();

    for (final menu in menus) {
      for (final meal in menu.meals) {
        // Skip if notifications are disabled for this meal type
        final enabled = _isMealTypeEnabled(meal.type, settings);
        if (!enabled) continue;

        // Skip past meals
        if (meal.scheduledDateTime.isBefore(now)) continue;

        await scheduleMealReminder(meal: meal, offsetMinutes: offset);
      }
    }
  }

  @override
  Future<void> showTestNotification() async {
    _ensureInit();
    await _plugin.show(
      _idTest,
      '🍽️ MealPulse is ready!',
      'You will receive meal reminders before each meal.',
      _buildDetails(),
    );
  }

  // ─── Helpers ─────────────────────────────────────────────────────────────

  /// Derives a stable notification ID from the [meal] using its scheduled
  /// date (day-of-year) and meal type, giving IDs in the range 100–431.
  int _notifIdFor(Meal meal) {
    final dt = meal.scheduledDateTime;
    final dayOfYear = dt.difference(DateTime(dt.year)).inDays;
    final base = switch (meal.type) {
      MealType.breakfast => _idBreakfast,
      MealType.lunch     => _idLunch,
      MealType.snacks    => _idSnacks,
      MealType.dinner    => _idDinner,
    };
    return base + (dayOfYear % 100);
  }

  String _buildBody(Meal meal) {
    final items = meal.items.take(3).map((i) => i.name).join(', ');
    return items.isNotEmpty ? items : meal.type.displayName;
  }

  NotificationDetails _buildDetails() {
    const android = AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: _channelDesc,
      importance: Importance.high,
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

  void _ensureInit() {
    if (!_initialized) {
      throw StateError(
        'LocalNotificationService.initialize() must be called before use.',
      );
    }
  }
}
