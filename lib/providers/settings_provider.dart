import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/models.dart';
import 'service_providers.dart';

/// Provides the current [UserSettings], backed by Hive storage.
final settingsProvider =
    StateNotifierProvider<SettingsNotifier, UserSettings>((ref) {
  final storage      = ref.watch(storageServiceProvider);
  final notification = ref.watch(notificationServiceProvider);
  return SettingsNotifier(storage, notification, ref);
});

class SettingsNotifier extends StateNotifier<UserSettings> {
  final dynamic _storage;      // StorageService
  final dynamic _notification; // NotificationService
  final Ref     _ref;

  SettingsNotifier(this._storage, this._notification, this._ref)
      : super(UserSettings.defaults()) {
    _loadFromHive();
  }

  Future<void> _loadFromHive() async {
    try {
      final saved = await _storage.getSettings() as UserSettings;
      if (mounted) state = saved;
    } catch (_) {
      // Defaults remain
    }
  }

  // ─── Persist ──────────────────────────────────────────────────────────────

  Future<void> _persist(UserSettings updated) async {
    state = updated;
    try {
      await _storage.saveSettings(updated);
    } catch (_) {}
  }

  Future<void> _persistAndReschedule(UserSettings updated) async {
    await _persist(updated);
    try {
      final allMenus = await _storage.getAllDailyMenus() as List<DailyMenu>;
      if (allMenus.isNotEmpty) {
        await _notification.rescheduleAll(
          settings: updated.reminderSettings,
          menus:    allMenus,
          userPreference: updated.mealPreference,
        );
      }
    } catch (_) {}
  }

  // ─── Public API ───────────────────────────────────────────────────────────

  /// Updates the full settings object.
  Future<void> updateSettings(UserSettings settings) async {
    await _persistAndReschedule(settings);
  }

  /// Updates user preferred meal category ('Veg' | 'Non-Veg' | 'Special').
  Future<void> setMealPreference(String category) async {
    final updated = state.copyWith(
      mealPreference: category,
      hasSelectedPreference: true,
    );
    await _persistAndReschedule(updated);
  }

  /// Updates only the theme mode string ('light' | 'dark' | 'system').
  Future<void> setThemeMode(String mode) async {
    await _persist(state.copyWith(themeMode: mode));
  }

  /// Toggles notifications on or off globally.
  Future<void> toggleNotifications() async {
    final updated = state.copyWith(
      notificationsEnabled: !state.notificationsEnabled,
    );
    await _persistAndReschedule(updated);
  }

  /// Updates meal time for a given meal name (e.g. "Breakfast" → "08:00").
  Future<void> updateMealTime(String mealName, String time) async {
    final updated = Map<String, String>.from(state.mealTimes);
    updated[mealName] = time;
    await _persist(state.copyWith(mealTimes: updated));
  }

  /// Updates reminder offset and per-meal toggles, then reschedules.
  Future<void> updateReminderSettings(ReminderSettings settings) async {
    await _persistAndReschedule(state.copyWith(reminderSettings: settings));
  }

  /// Sends an immediate test notification.
  Future<void> sendTestNotification() async {
    try {
      await _notification.showTestNotification();
    } catch (_) {}
  }

  /// Schedules a 1-minute test notification for physical verification.
  Future<void> scheduleTestNotification1Min() async {
    try {
      await _notification.scheduleTestNotificationIn(const Duration(minutes: 1));
    } catch (_) {}
  }

  /// Requests notification permission from the OS.
  Future<bool> requestNotificationPermission() async {
    try {
      return await _notification.requestPermission() as bool;
    } catch (_) {
      return false;
    }
  }

  /// Manually rebuilds the entire notification schedule
  Future<void> rebuildNotificationSchedule() async {
    try {
      final allMenus = await _storage.getAllDailyMenus() as List<DailyMenu>;
      await _notification.rescheduleAll(
        settings: state.reminderSettings,
        menus: allMenus,
        userPreference: state.mealPreference,
      );
    } catch (_) {}
  }

  /// Gets a list of currently scheduled notification IDs
  Future<List<int>> getScheduledNotificationIds() async {
    try {
      return await _notification.getScheduledNotificationIds() as List<int>;
    } catch (_) {
      return [];
    }
  }

  /// Clears all local data, restores defaults, and cancels notifications
  Future<void> clearAllData() async {
    try {
      await _storage.clearAll();
      await _notification.cancelAllReminders();
      state = UserSettings.defaults();
    } catch (_) {}
  }
}
