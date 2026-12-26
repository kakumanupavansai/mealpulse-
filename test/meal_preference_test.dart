import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mealpulse/models/food_item.dart';
import 'package:mealpulse/models/meal.dart';
import 'package:mealpulse/models/meal_type.dart';
import 'package:mealpulse/providers/meal_preference_provider.dart';
import 'package:mealpulse/widgets/meal/expandable_meal_card.dart';

FoodItem dish(String name, String category) => FoodItem(
      id: name,
      name: name,
      category: category,
      isVegetarian: category != 'Non-Veg',
    );

// Breakfast of 26 December in the VIT-AP menu, shortened.
final breakfast = [
  dish('Vegetable Poha', 'Veg'),
  dish('Boiled Egg (Non-veg)', 'Non-Veg'),
  dish('Chocos', 'Special'),
];

Future<void> showCard(
  WidgetTester tester,
  String preference,
  List<FoodItem> items,
) =>
    tester.pumpWidget(ProviderScope(
      key: UniqueKey(),
      overrides: [mealPreferenceProvider.overrideWithValue(preference)],
      child: MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ExpandableMealCard(
              initiallyExpanded: true,
              meal: Meal(
                id: 'm',
                type: MealType.breakfast,
                date: '2026-12-26',
                hour: 8,
                minute: 0,
                items: items,
              ),
            ),
          ),
        ),
      ),
    ));

void main() {
  List<String> names(String preference) =>
      breakfast.dishesFor(preference).map((d) => d.name).toList();

  test('each menu lists only its own dishes', () {
    expect(names('Veg'), ['Vegetable Poha']);
    expect(names('Non-Veg'), ['Vegetable Poha', 'Boiled Egg (Non-veg)']);
    expect(names('Special'),
        ['Vegetable Poha', 'Boiled Egg (Non-veg)', 'Chocos']);
  });

  test('a dish marked non-vegetarian is never on the Veg menu', () {
    const egg = FoodItem(id: 'e', name: 'Omelette', isVegetarian: false);
    expect([egg].dishesFor('Veg'), isEmpty);
    expect([egg].dishesFor('Non-Veg'), [egg]);
  });

  testWidgets('the meal card follows the chosen menu', (tester) async {
    await showCard(tester, 'Veg', breakfast);
    expect(find.text('Vegetable Poha'), findsOneWidget);
    expect(find.text('Boiled Egg (Non-veg)'), findsNothing);
    expect(find.text('Chocos'), findsNothing);

    await showCard(tester, 'Non-Veg', breakfast);
    expect(find.text('Boiled Egg (Non-veg)'), findsOneWidget);
    expect(find.text('Chocos'), findsNothing);

    await showCard(tester, 'Special', breakfast);
    expect(find.text('Chocos'), findsOneWidget);
  });

  testWidgets('a meal without dishes for the chosen menu says so',
      (tester) async {
    await showCard(tester, 'Veg', [breakfast[1]]);
    expect(find.text('No Veg dishes in this meal'), findsOneWidget);
  });
}
