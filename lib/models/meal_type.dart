import 'package:hive/hive.dart';

part 'meal_type.g.dart';

/// Enum representing the four daily meal types in a hostel schedule.
@HiveType(typeId: 0)
enum MealType {
  @HiveField(0)
  breakfast,

  @HiveField(1)
  lunch,

  @HiveField(2)
  snacks,

  @HiveField(3)
  dinner;

  /// Returns the display name of this meal type.
  String get displayName => switch (this) {
        MealType.breakfast => 'Breakfast',
        MealType.lunch => 'Lunch',
        MealType.snacks => 'Snacks',
        MealType.dinner => 'Dinner',
      };

  /// Returns the emoji associated with this meal type.
  String get emoji => switch (this) {
        MealType.breakfast => '🌅',
        MealType.lunch => '🍱',
        MealType.snacks => '🍿',
        MealType.dinner => '🍽️',
      };

  /// Returns the default hour for this meal.
  int get defaultHour => switch (this) {
        MealType.breakfast => 7,
        MealType.lunch => 12,
        MealType.snacks => 17,
        MealType.dinner => 20,
      };

  /// Returns the default minute for this meal.
  int get defaultMinute => switch (this) {
        MealType.breakfast => 30,
        MealType.lunch => 30,
        MealType.snacks => 0,
        MealType.dinner => 0,
      };

  /// Returns the icon codepoint (Material Symbols) for this meal type.
  int get iconCodePoint => switch (this) {
        MealType.breakfast => 0xe56c, // free_breakfast
        MealType.lunch => 0xf7e4,     // lunch_dining
        MealType.snacks => 0xe8ed,    // restaurant_menu
        MealType.dinner => 0xf7e5,    // dinner_dining
      };
}
