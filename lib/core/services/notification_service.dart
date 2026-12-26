import '../../models/models.dart';

/// Schedules and manages local notifications.
///
/// To update meal reminders, call `ReminderScheduler.sync` instead of using
/// this service directly.
abstract class NotificationService {
  /// Initializes the notification service.
  Future<void> initialize();

  /// Returns true if the user has granted notification permission.
  Future<bool> hasPermission();

  /// Requests notification permission from the user.
  Future<bool> requestPermission();

  /// Cancels all scheduled meal reminders.
  Future<void> cancelAllReminders();

  /// Returns a list of all currently scheduled notification IDs.
  Future<List<int>> getScheduledNotificationIds();

  /// Replaces all scheduled reminders with the ones for [menus].
  Future<void> rescheduleAll({
    required ReminderSettings settings,
    required List<DailyMenu> menus,
    required String userPreference,
  });

  /// Shows an immediate test notification.
  Future<void> showTestNotification(ReminderSettings settings);

  /// Schedules a test notification to fire after [duration] (e.g. 1 minute).
  Future<void> scheduleTestNotificationIn(
    Duration duration,
    ReminderSettings settings,
  );
}
