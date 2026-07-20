import 'package:hive/hive.dart';
import 'package:equatable/equatable.dart';
import 'package:uuid/uuid.dart';

part 'food_item.g.dart';

/// Represents a single food item within a meal.
/// e.g. "Idli", "Sambar", "Coconut Chutney"
@HiveType(typeId: 1)
class FoodItem extends Equatable {
  @HiveField(0)
  final String id;

  @HiveField(1)
  final String name;

  @HiveField(2)
  final String? description;

  @HiveField(3)
  final bool isVegetarian;

  @HiveField(4)
  final bool isVegan;

  @HiveField(5)
  final bool isGlutenFree;

  @HiveField(6)
  final String? allergenInfo;

  @HiveField(7)
  final String? nutritionInfoId;

  const FoodItem({
    required this.id,
    required this.name,
    this.description,
    this.isVegetarian = true,
    this.isVegan = false,
    this.isGlutenFree = false,
    this.allergenInfo,
    this.nutritionInfoId,
  });

  /// Creates a new [FoodItem] with a generated unique ID.
  factory FoodItem.create({
    required String name,
    String? description,
    bool isVegetarian = true,
    bool isVegan = false,
    bool isGlutenFree = false,
    String? allergenInfo,
    String? nutritionInfoId,
  }) =>
      FoodItem(
        id: const Uuid().v4(),
        name: name,
        description: description,
        isVegetarian: isVegetarian,
        isVegan: isVegan,
        isGlutenFree: isGlutenFree,
        allergenInfo: allergenInfo,
        nutritionInfoId: nutritionInfoId,
      );

  FoodItem copyWith({
    String? name,
    String? description,
    bool? isVegetarian,
    bool? isVegan,
    bool? isGlutenFree,
    String? allergenInfo,
    String? nutritionInfoId,
  }) =>
      FoodItem(
        id: id,
        name: name ?? this.name,
        description: description ?? this.description,
        isVegetarian: isVegetarian ?? this.isVegetarian,
        isVegan: isVegan ?? this.isVegan,
        isGlutenFree: isGlutenFree ?? this.isGlutenFree,
        allergenInfo: allergenInfo ?? this.allergenInfo,
        nutritionInfoId: nutritionInfoId ?? this.nutritionInfoId,
      );

  @override
  List<Object?> get props => [
        id,
        name,
        description,
        isVegetarian,
        isVegan,
        isGlutenFree,
        allergenInfo,
        nutritionInfoId,
      ];

  @override
  String toString() => 'FoodItem(id: $id, name: $name)';
}
