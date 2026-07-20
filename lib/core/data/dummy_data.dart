import '../../models/models.dart';
import '../utils/date_utils.dart';

/// Centralised dummy data for MealPulse UI development.
/// Replace with real StorageService/OCR results in Phase 2.
class DummyData {
  DummyData._();

  // ─── Food Item Pools ───────────────────────────────────────────────────────

  static final List<FoodItem> breakfastItems = [
    FoodItem(id: 'b1', name: 'Idli', isVegetarian: true, isVegan: false, description: 'Soft steamed rice cakes'),
    FoodItem(id: 'b2', name: 'Sambar', isVegetarian: true, isVegan: true, description: 'Lentil-vegetable stew'),
    FoodItem(id: 'b3', name: 'Coconut Chutney', isVegetarian: true, isVegan: true),
    FoodItem(id: 'b4', name: 'Masala Chai', isVegetarian: true, isVegan: false, description: 'Spiced milk tea'),
    FoodItem(id: 'b5', name: 'Banana', isVegetarian: true, isVegan: true),
  ];

  static final List<FoodItem> lunchItems = [
    FoodItem(id: 'l1', name: 'Steamed Rice', isVegetarian: true, isVegan: true),
    FoodItem(id: 'l2', name: 'Dal Tadka', isVegetarian: true, isVegan: true, description: 'Tempered yellow lentils'),
    FoodItem(id: 'l3', name: 'Paneer Butter Masala', isVegetarian: true, isVegan: false, description: 'Cottage cheese in rich gravy'),
    FoodItem(id: 'l4', name: 'Chapati', isVegetarian: true, isVegan: true, description: '2 pieces'),
    FoodItem(id: 'l5', name: 'Kachumber Salad', isVegetarian: true, isVegan: true),
    FoodItem(id: 'l6', name: 'Papad', isVegetarian: true, isVegan: true),
  ];

  static final List<FoodItem> snacksItems = [
    FoodItem(id: 's1', name: 'Bread Pakora', isVegetarian: true, isVegan: false, description: 'Fried bread fritters'),
    FoodItem(id: 's2', name: 'Masala Chai', isVegetarian: true, isVegan: false),
    FoodItem(id: 's3', name: 'Cream Biscuits', isVegetarian: true, isVegan: false),
    FoodItem(id: 's4', name: 'Banana Chips', isVegetarian: true, isVegan: true),
  ];

  static final List<FoodItem> dinnerItems = [
    FoodItem(id: 'd1', name: 'Roti', isVegetarian: true, isVegan: true, description: '3 pieces'),
    FoodItem(id: 'd2', name: 'Mix Veg Sabzi', isVegetarian: true, isVegan: true, description: 'Seasonal vegetables'),
    FoodItem(id: 'd3', name: 'Dal Makhani', isVegetarian: true, isVegan: false, description: 'Creamy black lentils'),
    FoodItem(id: 'd4', name: 'Jeera Rice', isVegetarian: true, isVegan: true),
    FoodItem(id: 'd5', name: 'Curd', isVegetarian: true, isVegan: false),
    FoodItem(id: 'd6', name: 'Gulab Jamun', isVegetarian: true, isVegan: false, description: 'Sweet dessert - 2 pieces'),
  ];

  // ─── Today's Meals ─────────────────────────────────────────────────────────

  static List<Meal> buildTodayMeals() {
    final today = MealDateUtils.toIso(MealDateUtils.today);
    return [
      Meal(id: 'today-breakfast', type: MealType.breakfast, date: today, hour: 7, minute: 30, items: breakfastItems, isReminderEnabled: true),
      Meal(id: 'today-lunch', type: MealType.lunch, date: today, hour: 12, minute: 30, items: lunchItems, isReminderEnabled: true),
      Meal(id: 'today-snacks', type: MealType.snacks, date: today, hour: 17, minute: 0, items: snacksItems, isReminderEnabled: true),
      Meal(id: 'today-dinner', type: MealType.dinner, date: today, hour: 20, minute: 0, items: dinnerItems, isReminderEnabled: true),
    ];
  }

  /// Returns the next upcoming meal based on current time.
  /// Returns null if all meals for today have passed.
  static Meal? getNextMeal() {
    final now = DateTime.now();
    for (final meal in buildTodayMeals()) {
      final mealTime = DateTime(now.year, now.month, now.day, meal.hour, meal.minute);
      if (mealTime.isAfter(now)) return meal;
    }
    return null;
  }

  // ─── Monthly Menu (July 2026) ──────────────────────────────────────────────

  static Map<String, DailyMenu> buildMonthlyMenus(DateTime month) {
    final result = <String, DailyMenu>{};
    final daysCount = MealDateUtils.daysInMonth(month);
    for (int d = 1; d <= daysCount; d++) {
      final date = DateTime(month.year, month.month, d);
      final iso = MealDateUtils.toIso(date);
      // Sundays are lighter menu
      final isSunday = date.weekday == DateTime.sunday;
      result[iso] = DailyMenu(
        date: iso,
        meals: [
          Meal(id: '$iso-b', type: MealType.breakfast, date: iso, hour: 7, minute: 30, items: breakfastItems, isReminderEnabled: true),
          Meal(id: '$iso-l', type: MealType.lunch, date: iso, hour: 12, minute: 30, items: isSunday ? _sundayLunch : lunchItems, isReminderEnabled: true),
          if (!isSunday) Meal(id: '$iso-s', type: MealType.snacks, date: iso, hour: 17, minute: 0, items: snacksItems, isReminderEnabled: true),
          Meal(id: '$iso-d', type: MealType.dinner, date: iso, hour: 20, minute: 0, items: dinnerItems, isReminderEnabled: true),
        ],
        specialNote: isSunday ? '🎉 Special Sunday Menu' : null,
      );
    }
    return result;
  }

  static final List<FoodItem> _sundayLunch = [
    FoodItem(id: 'sl1', name: 'Biryani', isVegetarian: true, isVegan: false, description: 'Special Sunday Veg Biryani'),
    FoodItem(id: 'sl2', name: 'Raita', isVegetarian: true, isVegan: false),
    FoodItem(id: 'sl3', name: 'Mirchi ka Salan', isVegetarian: true, isVegan: true),
    FoodItem(id: 'sl4', name: 'Shahi Tukda', isVegetarian: true, isVegan: false, description: 'Rich bread dessert'),
    FoodItem(id: 'sl5', name: 'Salad', isVegetarian: true, isVegan: true),
  ];

  // ─── Nutrition Data ────────────────────────────────────────────────────────

  static const Map<MealType, _NutritionEntry> nutritionByMeal = {
    MealType.breakfast: _NutritionEntry(calories: 350, protein: 12, carbs: 55, fat: 8),
    MealType.lunch: _NutritionEntry(calories: 650, protein: 22, carbs: 85, fat: 18),
    MealType.snacks: _NutritionEntry(calories: 210, protein: 5, carbs: 28, fat: 9),
    MealType.dinner: _NutritionEntry(calories: 520, protein: 18, carbs: 72, fat: 12),
  };

  static const _NutritionEntry dailyTotal = _NutritionEntry(
    calories: 1730,
    protein: 57,
    carbs: 240,
    fat: 47,
  );

  // ─── Recent Uploads ────────────────────────────────────────────────────────

  static final List<RecentUpload> recentUploads = [
    RecentUpload(
      id: 'ru1',
      fileName: 'July_Hostel_Menu_2026.pdf',
      type: UploadFileType.pdf,
      importedAt: DateTime(2026, 7, 9),
      mealsCount: 31 * 4,
      isSuccess: true,
      monthYear: 'July 2026',
    ),
    RecentUpload(
      id: 'ru2',
      fileName: 'June_Menu_2026.jpg',
      type: UploadFileType.image,
      importedAt: DateTime(2026, 6, 5),
      mealsCount: 30 * 4,
      isSuccess: true,
      monthYear: 'June 2026',
    ),
    RecentUpload(
      id: 'ru3',
      fileName: 'May_Hostel_Menu_2026.pdf',
      type: UploadFileType.pdf,
      importedAt: DateTime(2026, 5, 2),
      mealsCount: 31 * 4,
      isSuccess: true,
      monthYear: 'May 2026',
    ),
  ];

  // ─── Search Pool ──────────────────────────────────────────────────────────

  static List<SearchFoodResult> get allSearchItems => [
    ...breakfastItems.map((f) => SearchFoodResult(food: f, mealType: MealType.breakfast)),
    ...lunchItems.map((f) => SearchFoodResult(food: f, mealType: MealType.lunch)),
    ...snacksItems.map((f) => SearchFoodResult(food: f, mealType: MealType.snacks)),
    ...dinnerItems.map((f) => SearchFoodResult(food: f, mealType: MealType.dinner)),
    ..._sundayLunch.map((f) => SearchFoodResult(food: f, mealType: MealType.lunch)),
  ];
}

// ─── Supporting Types ──────────────────────────────────────────────────────────

/// Lightweight nutrition data for dummy display.
class _NutritionEntry {
  final int calories;
  final int protein;
  final int carbs;
  final int fat;
  const _NutritionEntry({
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
  });
}

extension NutritionEntryRead on Object? {
  // Accessed via DummyData.nutritionByMeal[type]
}

enum UploadFileType { pdf, image }

class RecentUpload {
  final String id;
  final String fileName;
  final UploadFileType type;
  final DateTime importedAt;
  final int mealsCount;
  final bool isSuccess;
  final String monthYear;

  const RecentUpload({
    required this.id,
    required this.fileName,
    required this.type,
    required this.importedAt,
    required this.mealsCount,
    required this.isSuccess,
    required this.monthYear,
  });

  String get daysAgoLabel {
    final days = DateTime.now().difference(importedAt).inDays;
    if (days == 0) return 'Today';
    if (days == 1) return 'Yesterday';
    return '$days days ago';
  }
}

class SearchFoodResult {
  final FoodItem food;
  final MealType mealType;
  const SearchFoodResult({required this.food, required this.mealType});
}
