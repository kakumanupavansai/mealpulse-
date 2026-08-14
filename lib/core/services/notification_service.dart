import '../../models/models.dart';

/// Stub service for scheduling and managing local push notifications.
/// Full implementation will use flutter_local_notifications + timezone.
abstract class NotificationService {
  /// Initializes the notification service and requests permissions.
  Future<void> initialize();

  /// Returns true if the user has granted notification permission.
  Future<bool> hasPermission();

  /// Requests notification permission from the user.
  Future<bool> requestPermission();

  /// Schedules a reminder notification [offsetMinutes] before the [meal].
  Future<void> scheduleMealReminder({
    required Meal meal,
    required int offsetMinutes,
    bool isEndReminder = false,
  });

  /// Cancels the reminder for a specific [mealId].
  Future<void> cancelMealReminder(String mealId);

  /// Cancels all scheduled meal reminders.
  Future<void> cancelAllReminders();

  /// Returns a list of all currently scheduled notification IDs.
  Future<List<int>> getScheduledNotificationIds();

  /// Reschedules all reminders based on updated [settings] and [menus].
  Future<void> rescheduleAll({
    required ReminderSettings settings,
    required List<DailyMenu> menus,
  });

  /// Shows an immediate test notification.
  Future<void> showTestNotification();

  /// Schedules a test notification to fire after [duration] (e.g. 1 minute).
  Future<void> scheduleTestNotificationIn(Duration duration);
}
