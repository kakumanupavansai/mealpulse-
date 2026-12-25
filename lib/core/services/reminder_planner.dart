import '../../models/models.dart';

/// One reminder that should be scheduled with the operating system.
class PlannedReminder {
  final int id;
  final String mealId;
  final String title;
  final String body;
  final DateTime time;

  const PlannedReminder({
    required this.id,
    required this.mealId,
    required this.title,
    required this.body,
    required this.time,
  });
}

/// Decides which reminders should exist. Has no side effects, so the rules can
/// be tested without a device.
abstract final class ReminderPlanner {
  /// How far ahead reminders are scheduled. Android allows an app 500 pending
  /// alarms, and 60 days with 8 reminders a day stays below that. The schedule
  /// is rebuilt every time the app opens, so later days are added in time.
  static const horizon = Duration(days: 60);

  /// Assumed length of a meal, used for the "ends in" reminder.
  static const mealDuration = Duration(minutes: 60);

  static List<PlannedReminder> plan({
    required ReminderSettings settings,
    required List<DailyMenu> menus,
    required String preference,
    required DateTime now,
  }) {
    final reminders = <PlannedReminder>[];
    final latest = now.add(horizon);

    for (final meal in menus.expand((m) => m.meals)) {
      if (!meal.isReminderEnabled) continue;
      if (!_isEnabled(meal.type, settings)) continue;

      final start = meal.scheduledDateTime;
      if (start.isAfter(latest)) continue;

      final name = '${meal.type.emoji} ${meal.type.displayName}';

      final startOffset = _startOffset(meal.type, settings);
      if (startOffset >= 0) {
        final time = start.subtract(Duration(minutes: startOffset));
        if (time.isAfter(now)) {
          reminders.add(PlannedReminder(
            id: _idFor(meal, isEnd: false),
            mealId: meal.id,
            title: startOffset == 0
                ? '$name starts now'
                : '$name in ${startOffset}min',
            body: _body(meal, preference),
            time: time,
          ));
        }
      }

      final endOffset = _endOffset(meal.type, settings);
      if (endOffset >= 0) {
        final time =
            start.add(mealDuration).subtract(Duration(minutes: endOffset));
        if (time.isAfter(now)) {
          reminders.add(PlannedReminder(
            id: _idFor(meal, isEnd: true),
            mealId: meal.id,
            title: endOffset == 0
                ? '$name ends now'
                : '$name ends in ${endOffset}min',
            body: _body(meal, preference),
            time: time,
          ));
        }
      }
    }

    reminders.sort((a, b) => a.time.compareTo(b.time));
    return reminders;
  }

  /// Unique within [horizon]: day (0-99), meal type (0-3) and start or end.
  static int _idFor(Meal meal, {required bool isEnd}) {
    final d = meal.scheduledDateTime;
    final day =
        DateTime.utc(d.year, d.month, d.day).millisecondsSinceEpoch ~/
            Duration.millisecondsPerDay;
    return 1000 + (day % 100) * 8 + meal.type.index * 2 + (isEnd ? 1 : 0);
  }

  static String _body(Meal meal, String preference) {
    final matching =
        meal.items.where((i) => i.category == preference).toList();
    final shown = matching.isNotEmpty ? matching : meal.items;
    if (shown.isEmpty) return meal.type.displayName;
    final names = shown.take(3).map((i) => i.name).join(', ');
    return matching.isNotEmpty ? '$names ($preference)' : names;
  }

  static bool _isEnabled(MealType type, ReminderSettings s) => switch (type) {
        MealType.breakfast => s.breakfastEnabled,
        MealType.lunch => s.lunchEnabled,
        MealType.snacks => s.snacksEnabled,
        MealType.dinner => s.dinnerEnabled,
      };

  static int _startOffset(MealType type, ReminderSettings s) => switch (type) {
        MealType.breakfast => s.breakfastStartOffset,
        MealType.lunch => s.lunchStartOffset,
        MealType.snacks => s.snacksStartOffset,
        MealType.dinner => s.dinnerStartOffset,
      };

  static int _endOffset(MealType type, ReminderSettings s) => switch (type) {
        MealType.breakfast => s.breakfastEndOffset,
        MealType.lunch => s.lunchEndOffset,
        MealType.snacks => s.snacksEndOffset,
        MealType.dinner => s.dinnerEndOffset,
      };
}
