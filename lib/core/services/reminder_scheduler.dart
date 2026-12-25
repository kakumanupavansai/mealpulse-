import 'dart:developer' as dev;

import 'notification_service.dart';
import 'storage_service.dart';

/// Keeps scheduled reminders in step with the saved menus and settings.
///
/// Call [sync] after anything that can affect reminders. It always rebuilds
/// the whole schedule from storage, so callers never need to work out which
/// reminders changed.
class ReminderScheduler {
  final StorageService _storage;
  final NotificationService _notification;

  ReminderScheduler(this._storage, this._notification);

  Future<void>? _running;
  bool _again = false;

  /// Rebuilds the schedule. Calls made while one is running are combined into
  /// a single extra rebuild, so saving a month of menus stays fast.
  Future<void> sync() {
    final running = _running;
    if (running != null) {
      _again = true;
      return running;
    }
    return _running = _run();
  }

  Future<void> _run() async {
    do {
      _again = false;
      try {
        final settings = await _storage.getSettings();
        if (settings.notificationsEnabled) {
          await _notification.rescheduleAll(
            settings: settings.reminderSettings,
            menus: await _storage.getAllDailyMenus(),
            userPreference: settings.mealPreference,
          );
        } else {
          await _notification.cancelAllReminders();
        }
      } catch (e, st) {
        dev.log('ReminderScheduler.sync error: $e', error: e, stackTrace: st);
      }
    } while (_again);
    _running = null;
  }
}
