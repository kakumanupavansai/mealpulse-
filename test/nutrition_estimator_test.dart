import 'package:flutter_test/flutter_test.dart';
import 'package:mealpulse/core/services/nutrition_estimator.dart';
import 'package:mealpulse/models/models.dart';

FoodItem _item(String name, [String category = 'Veg']) =>
    FoodItem(id: name, name: name, category: category);

void main() {
  final lunch = [
    _item('White Rice'),
    _item('Methi Roti'),
    _item('Amaranthus Dal'),
    _item('Paneer Butter Masala'),
    _item('Chicken Butter Masala', 'Non-Veg'),
    _item('Gulab Jamun', 'Special'),
  ];

  test('Veg, Non-Veg and Special plates differ', () {
    final veg = NutritionEstimator.estimate(lunch, 'Veg')!;
    final nonVeg = NutritionEstimator.estimate(lunch, 'Non-Veg')!;
    final special = NutritionEstimator.estimate(lunch, 'Special')!;

    expect(nonVeg.proteinGrams, greaterThan(veg.proteinGrams!));
    expect(special.calories, greaterThan(veg.calories!));
    expect(nonVeg.calories, isNot(special.calories));
  });

  test('each preference counts the dishes its list shows', () {
    List<String> names(String preference) =>
        NutritionEstimator.itemsFor(lunch, preference)
            .map((i) => i.category)
            .toSet()
            .toList();
    expect(names('Veg'), ['Veg']);
    expect(names('Non-Veg'), ['Veg', 'Non-Veg']);
    expect(names('Special'), ['Veg', 'Non-Veg', 'Special']);
  });

  test('the estimate follows the dishes, not the meal type', () {
    final light = NutritionEstimator.estimate([_item('Carrot Idly')], 'Veg')!;
    final heavy = NutritionEstimator.estimate([_item('Pav Bhaji')], 'Veg')!;
    expect(heavy.calories, greaterThan(light.calories!));
  });

  test('alternatives such as tea, coffee and milk count once', () {
    final tea = NutritionEstimator.estimate([_item('Tea')], 'Veg')!;
    final all = NutritionEstimator.estimate(
        [_item('Tea'), _item('Coffee'), _item('Milk')], 'Veg')!;
    expect(all.calories, tea.calories);
  });

  test('a non-veg plate has the chicken instead of the paneer', () {
    final chicken = NutritionEstimator.estimate(
        [_item('Chicken Butter Masala', 'Non-Veg')], 'Non-Veg')!;
    final both = NutritionEstimator.estimate([
      _item('Paneer Butter Masala'),
      _item('Chicken Butter Masala', 'Non-Veg'),
    ], 'Non-Veg')!;
    expect(both.calories, chicken.calories);
  });

  test('egg-less cake is not counted as egg', () {
    final cake = NutritionEstimator.estimate([_item('Cup Cake (Egg Less)')], 'Veg')!;
    final egg = NutritionEstimator.estimate([_item('Boiled Egg')], 'Veg')!;
    expect(cake.carbsGrams, greaterThan(egg.carbsGrams!));
  });

  test('unknown dishes give no estimate instead of an invented one', () {
    expect(NutritionEstimator.estimate([_item('Xyzzy')], 'Veg'), isNull);
    expect(NutritionEstimator.estimateDay(const [], 'Veg'), isNull);
  });
}
