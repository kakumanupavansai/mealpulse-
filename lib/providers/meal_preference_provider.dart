import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/food_item.dart';
import 'settings_provider.dart';

/// The menu picked with the Veg, Non-Veg and Special buttons.
final mealPreferenceProvider = Provider<String>(
  (ref) => ref.watch(settingsProvider.select((s) => s.mealPreference)),
);

extension DishesForPreference on Iterable<FoodItem> {
  /// The dishes served to somebody who picked [preference], in menu order.
  ///
  /// * Veg: only the vegetarian dishes of the regular menu.
  /// * Non-Veg: the same dishes plus the non-vegetarian ones.
  /// * Special: every dish. A special mess menu repeats the regular one, egg
  ///   and meat included, and adds its own dishes.
  List<FoodItem> dishesFor(String preference) => where((dish) {
        final isNonVeg = dish.category == 'Non-Veg' || !dish.isVegetarian;
        final isSpecial = dish.category == 'Special';
        return switch (preference) {
          'Special' => true,
          'Non-Veg' => !isSpecial,
          _ => !isSpecial && !isNonVeg,
        };
      }).toList();
}
