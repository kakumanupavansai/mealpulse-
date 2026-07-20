import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import '../constants/app_dimensions.dart';

/// Dart extension methods used throughout MealPulse.

// ─── String Extensions ────────────────────────────────────────────────────────
extension StringExtensions on String {
  /// Capitalizes the first letter of the string.
  String get capitalized =>
      isEmpty ? this : '${this[0].toUpperCase()}${substring(1)}';

  /// Capitalizes the first letter of each word.
  String get titleCase => split(' ')
      .map((w) => w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1)}')
      .join(' ');

  /// Returns true if the string is a valid time string "HH:MM".
  bool get isValidTime {
    final regex = RegExp(r'^\d{1,2}:\d{2}$');
    return regex.hasMatch(this);
  }

  /// Trims and returns null if blank, otherwise returns the string.
  String? get blankToNull => trim().isEmpty ? null : this;

  /// Truncates string to [maxLength] characters with "…" suffix.
  String truncate(int maxLength) =>
      length > maxLength ? '${substring(0, maxLength)}…' : this;
}

// ─── DateTime Extensions ──────────────────────────────────────────────────────
extension DateTimeExtensions on DateTime {
  /// Returns true if this date is today.
  bool get isToday {
    final now = DateTime.now();
    return year == now.year && month == now.month && day == now.day;
  }

  /// Returns true if this date is tomorrow.
  bool get isTomorrow {
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    return year == tomorrow.year &&
        month == tomorrow.month &&
        day == tomorrow.day;
  }

  /// Returns this date with time stripped.
  DateTime get dateOnly => DateTime(year, month, day);

  /// Returns a copy of this DateTime with time set to [hour]:[minute].
  DateTime withTime(int hour, int minute) =>
      DateTime(year, month, day, hour, minute);
}

// ─── Duration Extensions ──────────────────────────────────────────────────────
extension DurationExtensions on Duration {
  /// Returns "HH:MM:SS" formatted string.
  String get toCountdown {
    if (isNegative) return '00:00:00';
    final h = inHours.toString().padLeft(2, '0');
    final m = (inMinutes % 60).toString().padLeft(2, '0');
    final s = (inSeconds % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  /// Returns a human-readable string like "2 hours 30 min".
  String get toHuman {
    if (isNegative) return 'Now';
    final h = inHours;
    final m = inMinutes % 60;
    if (h > 0 && m > 0) return '${h}h ${m}m';
    if (h > 0) return '${h}h';
    if (m > 0) return '${m}m';
    return '< 1m';
  }
}

// ─── BuildContext Extensions ───────────────────────────────────────────────────
extension ContextExtensions on BuildContext {
  /// Returns the current [ColorScheme].
  ColorScheme get colorScheme => Theme.of(this).colorScheme;

  /// Returns the current [TextTheme].
  TextTheme get textTheme => Theme.of(this).textTheme;

  /// Returns true if dark mode is active.
  bool get isDark => Theme.of(this).brightness == Brightness.dark;

  /// Returns the screen width.
  double get screenWidth => MediaQuery.sizeOf(this).width;

  /// Returns the screen height.
  double get screenHeight => MediaQuery.sizeOf(this).height;

  /// Returns true if the screen is tablet-width or wider.
  bool get isTablet =>
      MediaQuery.sizeOf(this).width >= AppDimensions.breakpointTablet;

  /// Returns the bottom padding (safe area).
  double get bottomPadding => MediaQuery.paddingOf(this).bottom;

  /// Returns the top padding (safe area / status bar).
  double get topPadding => MediaQuery.paddingOf(this).top;

  /// Displays a SnackBar with [message].
  void showSnackBar(
    String message, {
    Color? backgroundColor,
    Duration duration = const Duration(seconds: 3),
  }) {
    ScaffoldMessenger.of(this).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: backgroundColor,
        duration: duration,
      ),
    );
  }

  /// Displays a success SnackBar.
  void showSuccess(String message) =>
      showSnackBar(message, backgroundColor: AppColors.success);

  /// Displays an error SnackBar.
  void showError(String message) =>
      showSnackBar(message, backgroundColor: AppColors.error);
}

// ─── List Extensions ──────────────────────────────────────────────────────────
extension ListExtensions<T> on List<T> {
  /// Returns the element at [index] or [fallback] if out of range.
  T getOrElse(int index, T fallback) =>
      index >= 0 && index < length ? this[index] : fallback;

  /// Returns null if empty, otherwise returns the first element.
  T? get firstOrNull => isEmpty ? null : first;

  /// Returns null if empty, otherwise returns the last element.
  T? get lastOrNull => isEmpty ? null : last;
}

// ─── Color Extensions ─────────────────────────────────────────────────────────
extension ColorExtensions on Color {
  /// Returns a lighter version of this color.
  Color lighten([double amount = 0.1]) {
    final hsl = HSLColor.fromColor(this);
    return hsl
        .withLightness((hsl.lightness + amount).clamp(0.0, 1.0))
        .toColor();
  }

  /// Returns a darker version of this color.
  Color darken([double amount = 0.1]) {
    final hsl = HSLColor.fromColor(this);
    return hsl
        .withLightness((hsl.lightness - amount).clamp(0.0, 1.0))
        .toColor();
  }
}
