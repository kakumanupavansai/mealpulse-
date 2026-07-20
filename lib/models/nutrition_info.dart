import 'package:hive/hive.dart';
import 'package:equatable/equatable.dart';

part 'nutrition_info.g.dart';

/// Nutritional information for a food item.
@HiveType(typeId: 6)
class NutritionInfo extends Equatable {
  @HiveField(0)
  final String id;

  /// Serving size description, e.g. "1 plate" or "100g".
  @HiveField(1)
  final String servingSize;

  @HiveField(2)
  final double? calories;

  @HiveField(3)
  final double? proteinGrams;

  @HiveField(4)
  final double? carbsGrams;

  @HiveField(5)
  final double? fatGrams;

  @HiveField(6)
  final double? fiberGrams;

  @HiveField(7)
  final double? sodiumMg;

  const NutritionInfo({
    required this.id,
    this.servingSize = '1 serving',
    this.calories,
    this.proteinGrams,
    this.carbsGrams,
    this.fatGrams,
    this.fiberGrams,
    this.sodiumMg,
  });

  NutritionInfo copyWith({
    String? servingSize,
    double? calories,
    double? proteinGrams,
    double? carbsGrams,
    double? fatGrams,
    double? fiberGrams,
    double? sodiumMg,
  }) =>
      NutritionInfo(
        id: id,
        servingSize: servingSize ?? this.servingSize,
        calories: calories ?? this.calories,
        proteinGrams: proteinGrams ?? this.proteinGrams,
        carbsGrams: carbsGrams ?? this.carbsGrams,
        fatGrams: fatGrams ?? this.fatGrams,
        fiberGrams: fiberGrams ?? this.fiberGrams,
        sodiumMg: sodiumMg ?? this.sodiumMg,
      );

  @override
  List<Object?> get props => [
        id,
        servingSize,
        calories,
        proteinGrams,
        carbsGrams,
        fatGrams,
        fiberGrams,
        sodiumMg,
      ];

  @override
  String toString() => 'NutritionInfo(id: $id, calories: $calories kcal)';
}
