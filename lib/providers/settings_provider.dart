import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/models.dart';
import '../core/services/notification_service.dart';
import '../core/services/storage_service.dart';
import 'meal_provider.dart';
import 'service_providers.dart';

/// Provides the current [UserSettings], backed by Hive storage.
final settingsProvider =
    StateNotifierProvider<SettingsNotifier, UserSettings>((ref) {
  final storage      = ref.watch(storageServiceProvider);
  final notification = ref.watch(notificationServiceProvider);
  return SettingsNotifier(storage, notification, ref);
});

class SettingsNotifier extends StateNotifier<UserSettings> {
  final StorageService _storage;
  final NotificationService _notification;
  final Ref _ref;

  SettingsNotifier(this._storage, this._notification, this._ref)
      : super(UserSettings.defaults()) {
    _loadFromHive();
  }

  Future<void> _loadFromHive() async {
    try {
      final saved = await _storage.getSettings();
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
    await _ref.read(reminderSchedulerProvider).sync();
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

  /// Updates the usual time of [type] and moves upcoming meals to it.
  Future<void> updateMealTime(MealType type, int hour, int minute) async {
    final previous = state.timeFor(type);
    final hh = hour.toString().padLeft(2, '0');
    final mm = minute.toString().padLeft(2, '0');
    await _persist(state.copyWith(
      mealTimes: {...state.mealTimes, type.displayName: '$hh:$mm'},
    ));
    await _ref.read(menuNotifierProvider.notifier).moveUpcomingMeals(
          type,
          from: previous,
          to: (hour: hour, minute: minute),
        );
  }

  /// Updates reminder offset and per-meal toggles, then reschedules.
  Future<void> updateReminderSettings(ReminderSettings settings) async {
    await _persistAndReschedule(state.copyWith(reminderSettings: settings));
  }

  /// Sends an immediate test notification.
  Future<void> sendTestNotification() async {
    try {
      await _notification.showTestNotification(state.reminderSettings);
    } catch (_) {}
  }

  /// Schedules a 1-minute test notification for physical verification.
  Future<void> scheduleTestNotification1Min() async {
    try {
      await _notification.scheduleTestNotificationIn(
          const Duration(minutes: 1), state.reminderSettings);
    } catch (_) {}
  }

  /// Requests notification permission from the OS.
  Future<bool> requestNotificationPermission() async {
    try {
      return await _notification.requestPermission();
    } catch (_) {
      return false;
    }
  }

  /// Manually rebuilds the entire notification schedule
  Future<void> rebuildNotificationSchedule() =>
      _ref.read(reminderSchedulerProvider).sync();

  /// Gets a list of currently scheduled notification IDs
  Future<List<int>> getScheduledNotificationIds() async {
    try {
      return await _notification.getScheduledNotificationIds();
    } catch (_) {
      return [];
    }
  }

  /// Clears all local data, restores defaults, and cancels notifications.
  Future<void> clearAllData() async {
    await _storage.clearAll();
    state = UserSettings.defaults();
    await _notification.cancelAllReminders();
    await _ref.read(menuNotifierProvider.notifier).refresh();
    _ref.invalidate(favoritesProvider);
    _ref.invalidate(importHistoryProvider);
    _ref.invalidate(uploadStateProvider);
  }
}
