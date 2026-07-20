import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// Date-related utility functions for MealPulse.
abstract final class MealDateUtils {
  // ─── Formatters ───────────────────────────────────────────────────────────
  static final DateFormat _dayMonthYear = DateFormat('dd MMM yyyy');
  static final DateFormat _dayMonth = DateFormat('dd MMM');
  static final DateFormat _weekdayFull = DateFormat('EEEE');
  static final DateFormat _weekdayShort = DateFormat('EEE');
  static final DateFormat _monthYear = DateFormat('MMMM yyyy');
  static final DateFormat _dayOfMonth = DateFormat('d');
  static final DateFormat _isoDate = DateFormat('yyyy-MM-dd');

  /// Returns today's date with no time component (midnight).
  static DateTime get today {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  /// Returns whether [date] is today.
  static bool isToday(DateTime date) => isSameDay(date, today);

  /// Returns whether [a] and [b] fall on the same calendar day.
  static bool isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  /// Returns whether [date] is in the past.
  static bool isPast(DateTime date) => date.isBefore(today);

  /// Returns whether [date] is in the future.
  static bool isFuture(DateTime date) => date.isAfter(today);

  /// Formats a date as "12 Jul 2025".
  static String formatFull(DateTime date) => _dayMonthYear.format(date);

  /// Formats a date as "12 Jul".
  static String formatShort(DateTime date) => _dayMonth.format(date);

  /// Returns the full weekday name, e.g. "Monday".
  static String weekdayName(DateTime date) => _weekdayFull.format(date);

  /// Returns the short weekday name, e.g. "Mon".
  static String weekdayShort(DateTime date) => _weekdayShort.format(date);

  /// Returns the month and year, e.g. "July 2025".
  static String monthYear(DateTime date) => _monthYear.format(date);

  /// Returns the day of month as a string, e.g. "12".
  static String dayOfMonth(DateTime date) => _dayOfMonth.format(date);

  /// Returns an ISO-format date string, e.g. "2025-07-12".
  static String toIso(DateTime date) => _isoDate.format(date);

  /// Parses an ISO-format date string into a [DateTime].
  static DateTime fromIso(String iso) => _isoDate.parse(iso);

  /// Returns the first day of the month containing [date].
  static DateTime firstDayOfMonth(DateTime date) =>
      DateTime(date.year, date.month, 1);

  /// Returns the last day of the month containing [date].
  static DateTime lastDayOfMonth(DateTime date) =>
      DateTime(date.year, date.month + 1, 0);

  /// Returns the number of days in the month of [date].
  static int daysInMonth(DateTime date) => lastDayOfMonth(date).day;

  /// Returns a list of all days in the month of [date].
  static List<DateTime> daysOfMonth(DateTime date) {
    final int total = daysInMonth(date);
    return List.generate(
      total,
      (i) => DateTime(date.year, date.month, i + 1),
    );
  }

  /// Returns all days from the previous month needed to fill the
  /// first week of the calendar grid.
  static List<DateTime> leadingDaysForMonth(DateTime date) {
    final firstDay = firstDayOfMonth(date);
    final int startWeekday = firstDay.weekday % 7; // Sunday = 0
    return List.generate(
      startWeekday,
      (i) => firstDay.subtract(Duration(days: startWeekday - i)),
    );
  }

  /// Returns all days from the next month needed to fill the
  /// last week of the calendar grid.
  static List<DateTime> trailingDaysForMonth(DateTime date) {
    final lastDay = lastDayOfMonth(date);
    final int endWeekday = lastDay.weekday % 7;
    final int trailing = endWeekday == 6 ? 0 : 6 - endWeekday;
    return List.generate(
      trailing,
      (i) => lastDay.add(Duration(days: i + 1)),
    );
  }

  /// Returns [date] with only year, month, day (strips time).
  static DateTime stripTime(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  /// Returns the greeting string based on current time.
  static String greeting() {
    final hour = DateTime.now().hour;
    if (hour >= 5 && hour < 12) return 'Good Morning';
    if (hour >= 12 && hour < 17) return 'Good Afternoon';
    if (hour >= 17 && hour < 21) return 'Good Evening';
    return 'Good Night';
  }

  /// Returns the greeting emoji based on the current time.
  static String greetingEmoji() {
    final hour = DateTime.now().hour;
    if (hour >= 5 && hour < 12) return '☀️';
    if (hour >= 12 && hour < 17) return '🌤️';
    if (hour >= 17 && hour < 21) return '🌙';
    return '⭐';
  }
}
