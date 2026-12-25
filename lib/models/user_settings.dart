import 'package:flutter/material.dart';
import 'package:hive/hive.dart';
import 'package:equatable/equatable.dart';
import 'meal_type.dart';
import 'reminder_settings.dart';

part 'user_settings.g.dart';

/// Persisted user preferences for MealPulse.
@HiveType(typeId: 7)
class UserSettings extends Equatable {
  @HiveField(0)
  final String themeMode; // 'light' | 'dark' | 'system'

  @HiveField(1)
  final bool notificationsEnabled;

  @HiveField(2)
  final ReminderSettings reminderSettings;

  /// Meal times stored as "HH:MM" strings keyed by meal type name.
  @HiveField(3)
  final Map<String, String> mealTimes;

  @HiveField(4)
  final bool is24HourFormat;

  @HiveField(5)
  final bool showNutritionInfo;

  @HiveField(6)
  final String languageCode;

  /// Preferred category: 'Veg', 'Non-Veg', or 'Special'.
  @HiveField(7)
  final String mealPreference;

  /// Whether the user has explicitly selected a meal preference.
  @HiveField(8)
  final bool hasSelectedPreference;

  const UserSettings({
    this.themeMode = 'system',
    this.notificationsEnabled = true,
    this.reminderSettings = const ReminderSettings(),
    this.mealTimes = const {
      'Breakfast': '07:30',
      'Lunch': '12:30',
      'Snacks': '17:00',
      'Dinner': '20:00',
    },
    this.is24HourFormat = false,
    this.showNutritionInfo = false,
    this.languageCode = 'en',
    this.mealPreference = 'Veg',
    this.hasSelectedPreference = false,
  });

  /// Default settings factory.
  factory UserSettings.defaults() => const UserSettings();

  /// Maps the [themeMode] string to a Flutter [ThemeMode].
  ThemeMode get flutterThemeMode => switch (themeMode) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };

  /// The usual time of [type], or its default when none is saved.
  ({int hour, int minute}) timeFor(MealType type) {
    final parts = (mealTimes[type.displayName] ?? '').split(':');
    final hour = int.tryParse(parts.first);
    final minute = parts.length > 1 ? int.tryParse(parts[1]) : null;
    if (hour == null || minute == null) {
      return (hour: type.defaultHour, minute: type.defaultMinute);
    }
    return (hour: hour, minute: minute);
  }

  UserSettings copyWith({
    String? themeMode,
    bool? notificationsEnabled,
    ReminderSettings? reminderSettings,
    Map<String, String>? mealTimes,
    bool? is24HourFormat,
    bool? showNutritionInfo,
    String? languageCode,
    String? mealPreference,
    bool? hasSelectedPreference,
  }) =>
      UserSettings(
        themeMode: themeMode ?? this.themeMode,
        notificationsEnabled:
            notificationsEnabled ?? this.notificationsEnabled,
        reminderSettings: reminderSettings ?? this.reminderSettings,
        mealTimes: mealTimes ?? this.mealTimes,
        is24HourFormat: is24HourFormat ?? this.is24HourFormat,
        showNutritionInfo: showNutritionInfo ?? this.showNutritionInfo,
        languageCode: languageCode ?? this.languageCode,
        mealPreference: mealPreference ?? this.mealPreference,
        hasSelectedPreference:
            hasSelectedPreference ?? this.hasSelectedPreference,
      );

  @override
  List<Object?> get props => [
        themeMode,
        notificationsEnabled,
        reminderSettings,
        mealTimes,
        is24HourFormat,
        showNutritionInfo,
        languageCode,
        mealPreference,
        hasSelectedPreference,
      ];
}
