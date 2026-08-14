import '../../models/models.dart';

/// Abstract storage interface for all MealPulse local persistence.
/// Concrete implementation: [HiveStorageService].
abstract class StorageService {
  // ─── Initialization ──────────────────────────────────────────────────────

  Future<void> initialize();
  Future<void> clearAll();

  // ─── Daily Menu ───────────────────────────────────────────────────────────

  Future<void> saveDailyMenu(DailyMenu menu);
  Future<void> saveDailyMenuBatch(List<DailyMenu> menus);
  Future<DailyMenu?> getDailyMenu(String date);
  Future<List<DailyMenu>> getAllDailyMenus();
  Future<List<DailyMenu>> getDailyMenusInRange(DateTime start, DateTime end);
  Future<void> deleteDailyMenu(String date);
  Future<void> deleteDailyMenuBatch(List<String> dates);

  /// Copies all meals from [fromDate] into [toDate], creating [toDate]
  /// if it does not exist.  Returns the updated DailyMenu for [toDate],
  /// or null when [fromDate] has no stored menu.
  Future<DailyMenu?> copyDailyMenu(String fromDate, String toDate);

  // ─── Meal CRUD ────────────────────────────────────────────────────────────

  /// Adds [meal] to the DailyMenu for [date].
  /// Creates an empty DailyMenu when one does not exist.
  Future<DailyMenu> addMealToDay(String date, Meal meal);

  /// Replaces the existing meal (matched by id) in the DailyMenu for [date].
  Future<DailyMenu> updateMealInDay(String date, Meal meal);

  /// Removes [mealId] from the DailyMenu for [date].
  Future<DailyMenu> deleteMealFromDay(String date, String mealId);

  /// Legacy: finds the parent DailyMenu by [meal.date] and updates in-place.
  Future<void> saveMeal(Meal meal);

  Future<Meal?> getMealById(String id);
  Future<List<Meal>> getFavoriteMeals();
  Future<void> toggleFavorite(String mealId);

  // ─── Search ───────────────────────────────────────────────────────────────

  /// Returns [MealSearchResult] entries whose food-item name or description
  /// contains [query] (case-insensitive), sorted by date descending.
  Future<List<MealSearchResult>> searchMeals(String query);

  // ─── User Settings ────────────────────────────────────────────────────────

  Future<void> saveSettings(UserSettings settings);
  Future<UserSettings> getSettings();

  // ─── Import Metadata ──────────────────────────────────────────────────────

  Future<void> saveLastImportDate(DateTime date);
  Future<DateTime?> getLastImportDate();

  /// Prepends [record] to the import history list.
  Future<void> saveImportRecord(ImportRecord record);

  /// Returns the full import history, newest first.
  Future<List<ImportRecord>> getImportHistory();
}

// ─── Search Result ────────────────────────────────────────────────────────────

class MealSearchResult {
  final FoodItem foodItem;
  final Meal meal;
  final String date; // ISO "yyyy-MM-dd"

  const MealSearchResult({
    required this.foodItem,
    required this.meal,
    required this.date,
  });
}

// ─── Import Record ────────────────────────────────────────────────────────────

class ImportRecord {
  final String id;
  final String fileName;
  final String fileType; // 'excel' | 'pdf' | 'image'
  final DateTime importedAt;
  final int daysImported;
  final String monthYear;
  final bool isSuccess;

  const ImportRecord({
    required this.id,
    required this.fileName,
    required this.fileType,
    required this.importedAt,
    required this.daysImported,
    required this.monthYear,
    this.isSuccess = true,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'fileName': fileName,
        'fileType': fileType,
        'importedAt': importedAt.toIso8601String(),
        'daysImported': daysImported,
        'monthYear': monthYear,
        'isSuccess': isSuccess,
      };

  factory ImportRecord.fromJson(Map<String, dynamic> j) => ImportRecord(
        id: j['id'] as String,
        fileName: j['fileName'] as String,
        fileType: j['fileType'] as String,
        importedAt: DateTime.parse(j['importedAt'] as String),
        daysImported: (j['daysImported'] as num).toInt(),
        monthYear: j['monthYear'] as String,
        isSuccess: (j['isSuccess'] as bool?) ?? true,
      );

  String get daysAgoLabel {
    final days = DateTime.now().difference(importedAt).inDays;
    if (days == 0) return 'Today';
    if (days == 1) return 'Yesterday';
    return '$days days ago';
  }

  String get formattedDate {
    final d = importedAt;
    final day = d.day.toString().padLeft(2, '0');
    const months = [
      '', 'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    final mon = months[d.month];
    final h = d.hour > 12 ? d.hour - 12 : (d.hour == 0 ? 12 : d.hour);
    final m = d.minute.toString().padLeft(2, '0');
    final period = d.hour < 12 ? 'AM' : 'PM';
    return '$day $mon · $h:$m $period';
  }
}
