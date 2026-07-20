import 'package:hive/hive.dart';
import 'package:equatable/equatable.dart';
import 'package:uuid/uuid.dart';
import 'meal_type.dart';
import 'food_item.dart';

part 'meal.g.dart';

/// Represents a single meal (e.g., Breakfast on a specific day).
@HiveType(typeId: 2)
class Meal extends Equatable {
  @HiveField(0)
  final String id;

  @HiveField(1)
  final MealType type;

  /// ISO date string "yyyy-MM-dd" for the day this meal belongs to.
  @HiveField(2)
  final String date;

  /// Hour (0–23) when the meal is served.
  @HiveField(3)
  final int hour;

  /// Minute (0–59) when the meal is served.
  @HiveField(4)
  final int minute;

  @HiveField(5)
  final List<FoodItem> items;

  @HiveField(6)
  final bool isFavorite;

  @HiveField(7)
  final bool isReminderEnabled;

  @HiveField(8)
  final String? notes;

  const Meal({
    required this.id,
    required this.type,
    required this.date,
    required this.hour,
    required this.minute,
    this.items = const [],
    this.isFavorite = false,
    this.isReminderEnabled = true,
    this.notes,
  });

  /// Creates a new [Meal] with a generated unique ID and default time.
  factory Meal.create({
    required MealType type,
    required String date,
    int? hour,
    int? minute,
    List<FoodItem>? items,
    bool isReminderEnabled = true,
    String? notes,
  }) =>
      Meal(
        id: const Uuid().v4(),
        type: type,
        date: date,
        hour: hour ?? type.defaultHour,
        minute: minute ?? type.defaultMinute,
        items: items ?? [],
        isReminderEnabled: isReminderEnabled,
        notes: notes,
      );

  /// Returns the display time as "7:30 AM" format.
  String get displayTime {
    final period = hour < 12 ? 'AM' : 'PM';
    final h = hour == 0
        ? 12
        : hour > 12
            ? hour - 12
            : hour;
    final m = minute.toString().padLeft(2, '0');
    return '$h:$m $period';
  }

  /// Returns the [DateTime] for this meal on its scheduled day.
  DateTime get scheduledDateTime {
    final parts = date.split('-');
    return DateTime(
      int.parse(parts[0]),
      int.parse(parts[1]),
      int.parse(parts[2]),
      hour,
      minute,
    );
  }

  Meal copyWith({
    MealType? type,
    String? date,
    int? hour,
    int? minute,
    List<FoodItem>? items,
    bool? isFavorite,
    bool? isReminderEnabled,
    String? notes,
  }) =>
      Meal(
        id: id,
        type: type ?? this.type,
        date: date ?? this.date,
        hour: hour ?? this.hour,
        minute: minute ?? this.minute,
        items: items ?? this.items,
        isFavorite: isFavorite ?? this.isFavorite,
        isReminderEnabled: isReminderEnabled ?? this.isReminderEnabled,
        notes: notes ?? this.notes,
      );

  @override
  List<Object?> get props =>
      [id, type, date, hour, minute, items, isFavorite, isReminderEnabled, notes];

  @override
  String toString() =>
      'Meal(id: $id, type: ${type.displayName}, date: $date, time: $displayTime)';
}
