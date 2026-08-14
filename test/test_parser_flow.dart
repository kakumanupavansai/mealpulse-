import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:mealpulse/core/services/impl/mlkit_ocr_service.dart';
import 'package:mealpulse/models/models.dart';

void main() {
  test('Trace OCR to Hive flow with Categories and Multi-date', () async {
    final testDir = Directory('${Directory.current.path}/test_hive');
    if (!testDir.existsSync()) {
      testDir.createSync();
    }
    Hive.init(testDir.path);
    
    try {
      Hive.registerAdapter(FoodItemAdapter());
      Hive.registerAdapter(MealAdapter());
      Hive.registerAdapter(DailyMenuAdapter());
      Hive.registerAdapter(MealTypeAdapter());
    } catch (_) {}

    final ocr = MlKitOcrService();
    final rawText = '''
SAT 01, 15, 29 Jul 2026
Breakfast
VEG: Idly, Sambar, Coconut Chutney
NON-VEG: Boiled Egg
SPECIAL: Masala Dosa
Lunch
VEG: Rice, Dal, Chapati
NON-VEG: Chicken Curry
SPECIAL: Paneer Tikka
Snacks
VEG: Samosa, Tea
SPECIAL: Sweet Corn
Dinner
VEG: Roti, Mix Veg, Curd
NON-VEG: Egg Curry
SPECIAL: Gulab Jamun
''';

    final menus = await ocr.parseMenuText(rawText);
    expect(menus.length, equals(3));
    expect(menus.map((m) => m.date).toList(), containsAll(['2026-07-01', '2026-07-15', '2026-07-29']));

    final firstMenu = menus.first;
    expect(firstMenu.meals.length, equals(4));

    final b = firstMenu.meals.firstWhere((m) => m.type == MealType.breakfast);
    expect(b.items.where((i) => i.category == 'Veg').map((i) => i.name), containsAll(['Idly', 'Sambar', 'Coconut Chutney']));
    expect(b.items.where((i) => i.category == 'Non-Veg').map((i) => i.name), contains('Boiled Egg'));
    expect(b.items.where((i) => i.category == 'Special').map((i) => i.name), contains('Masala Dosa'));

    // Save and load from Hive to ensure persistence works
    final box = await Hive.openBox<DailyMenu>('menus_test');
    await box.put(firstMenu.date, firstMenu);

    final loaded = box.get(firstMenu.date);
    expect(loaded, isNotNull);
    expect(loaded!.meals.length, equals(4));
    final loadedB = loaded.meals.firstWhere((m) => m.type == MealType.breakfast);
    expect(loadedB.items.where((i) => i.category == 'Non-Veg').first.name, equals('Boiled Egg'));
  });
}
