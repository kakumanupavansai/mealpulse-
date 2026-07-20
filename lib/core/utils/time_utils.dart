import 'package:intl/intl.dart';

/// Time-related utility functions for MealPulse.
abstract final class MealTimeUtils {
  // ─── Formatters ───────────────────────────────────────────────────────────
  static final DateFormat _time12h = DateFormat('h:mm a');
  static final DateFormat _time24h = DateFormat('HH:mm');
  static final DateFormat _timeHour = DateFormat('h a');

  /// Formats [hour] and [minute] to 12-hour time, e.g. "8:30 AM".
  static String format12h(int hour, int minute) {
    final dt = DateTime(2000, 1, 1, hour, minute);
    return _time12h.format(dt);
  }

  /// Formats [hour] and [minute] to 24-hour time, e.g. "08:30".
  static String format24h(int hour, int minute) {
    final dt = DateTime(2000, 1, 1, hour, minute);
    return _time24h.format(dt);
  }

  /// Returns the current time as a 12-hour formatted string.
  static String currentTime12h() => _time12h.format(DateTime.now());

  /// Returns the current time as a 24-hour formatted string.
  static String currentTime24h() => _time24h.format(DateTime.now());

  /// Converts a [TimeOfDay] to a [DateTime] today at that time.
  static DateTime todayAt(int hour, int minute) {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day, hour, minute);
  }

  /// Returns the [Duration] from now until the next occurrence of [hour]:[minute].
  /// If the time has already passed today, returns the duration until tomorrow.
  static Duration durationUntil(int hour, int minute) {
    final now = DateTime.now();
    var target = DateTime(now.year, now.month, now.day, hour, minute);
    if (target.isBefore(now)) {
      target = target.add(const Duration(days: 1));
    }
    return target.difference(now);
  }

  /// Formats a [Duration] as a countdown string "HH:MM:SS".
  static String formatCountdown(Duration duration) {
    if (duration.isNegative) return '00:00:00';
    final hours = duration.inHours.toString().padLeft(2, '0');
    final minutes = (duration.inMinutes % 60).toString().padLeft(2, '0');
    final seconds = (duration.inSeconds % 60).toString().padLeft(2, '0');
    return '$hours:$minutes:$seconds';
  }

  /// Returns a human-readable relative time, e.g. "in 2 hours 30 minutes".
  static String relativeCountdown(Duration duration) {
    if (duration.isNegative) return 'Now';
    final hours = duration.inHours;
    final minutes = duration.inMinutes % 60;
    if (hours > 0 && minutes > 0) {
      return 'in ${hours}h ${minutes}m';
    } else if (hours > 0) {
      return 'in ${hours}h';
    } else if (minutes > 0) {
      return 'in ${minutes}m';
    } else {
      return 'Now';
    }
  }

  /// Returns true if the time represented by [hour]:[minute] has passed today.
  static bool hasPassed(int hour, int minute) {
    final now = DateTime.now();
    final target = DateTime(now.year, now.month, now.day, hour, minute);
    return now.isAfter(target);
  }

  /// Parses a "HH:MM" or "H:MM" string into (hour, minute) pair.
  static ({int hour, int minute}) parse(String time) {
    final parts = time.split(':');
    return (
      hour: int.parse(parts[0]),
      minute: int.parse(parts[1]),
    );
  }

  /// Returns a list of default meal times.
  static Map<String, ({int hour, int minute})> get defaultMealTimes => {
        'Breakfast': (hour: 7, minute: 30),
        'Lunch': (hour: 12, minute: 30),
        'Snacks': (hour: 17, minute: 0),
        'Dinner': (hour: 20, minute: 0),
      };
}
