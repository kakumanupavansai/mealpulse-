import 'package:hive/hive.dart';
import 'package:equatable/equatable.dart';
import 'meal.dart';

part 'daily_menu.g.dart';

/// Represents a full day's meal schedule.
/// Contains all meals (breakfast, lunch, snacks, dinner) for one calendar date.
@HiveType(typeId: 3)
class DailyMenu extends Equatable {
  /// ISO date string "yyyy-MM-dd".
  @HiveField(0)
  final String date;

  @HiveField(1)
  final List<Meal> meals;

  @HiveField(2)
  final bool isHoliday;

  @HiveField(3)
  final String? holidayName;

  @HiveField(4)
  final String? specialNote;

  const DailyMenu({
    required this.date,
    this.meals = const [],
    this.isHoliday = false,
    this.holidayName,
    this.specialNote,
  });

  /// Returns true if there are any meals for this day.
  bool get hasMeals => meals.isNotEmpty;

  /// Returns the number of meals with food items defined.
  int get populatedMealCount =>
      meals.where((m) => m.items.isNotEmpty).length;

  /// Returns the [DateTime] for this day (midnight).
  DateTime get dateTime {
    final parts = date.split('-');
    return DateTime(
      int.parse(parts[0]),
      int.parse(parts[1]),
      int.parse(parts[2]),
    );
  }

  DailyMenu copyWith({
    List<Meal>? meals,
    bool? isHoliday,
    String? holidayName,
    String? specialNote,
  }) =>
      DailyMenu(
        date: date,
        meals: meals ?? this.meals,
        isHoliday: isHoliday ?? this.isHoliday,
        holidayName: holidayName ?? this.holidayName,
        specialNote: specialNote ?? this.specialNote,
      );

  @override
  List<Object?> get props =>
      [date, meals, isHoliday, holidayName, specialNote];

  @override
  String toString() =>
      'DailyMenu(date: $date, meals: ${meals.length}, isHoliday: $isHoliday)';
}
