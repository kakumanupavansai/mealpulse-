import '../../models/models.dart';

/// Nutritional lookup result.
class NutritionLookupResult {
  final NutritionInfo? info;
  final bool found;
  final String? source;

  const NutritionLookupResult({
    this.info,
    required this.found,
    this.source,
  });
}

/// Stub service for nutritional information lookup.
/// Full implementation will use a local nutrition database.
abstract class NutritionService {
  /// Looks up nutrition info for a food item by [name].
  Future<NutritionLookupResult> lookup(String name);

  /// Looks up nutrition info for multiple items in batch.
  Future<Map<String, NutritionInfo?>> lookupBatch(List<String> names);

  /// Calculates the total nutrition for a list of [items].
  NutritionInfo? aggregateNutrition(List<NutritionInfo> items);

  /// Returns an estimated calorie count for a [mealType].
  double estimateCaloriesForMealType(MealType mealType);

  /// Returns true if the local nutrition database is available.
  Future<bool> isDatabaseAvailable();
}
