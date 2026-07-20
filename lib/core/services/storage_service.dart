import '../../models/models.dart';

/// Stub service for all local Hive-backed storage operations.
/// Full implementation persists data using Hive boxes.
abstract class StorageService {
  // ─── Initialization ──────────────────────────────────────────────────────

  /// Opens and registers all Hive boxes. Must be called before any other method.
  Future<void> initialize();

  /// Clears all stored data from all boxes.
  Future<void> clearAll();

  // ─── Daily Menu ───────────────────────────────────────────────────────────

  /// Saves or updates a [DailyMenu] entry.
  Future<void> saveDailyMenu(DailyMenu menu);

  /// Saves a list of [DailyMenu] entries in batch.
  Future<void> saveDailyMenuBatch(List<DailyMenu> menus);

  /// Returns the [DailyMenu] for [date] (ISO "yyyy-MM-dd"), or null if absent.
  Future<DailyMenu?> getDailyMenu(String date);

  /// Returns all stored [DailyMenu] entries.
  Future<List<DailyMenu>> getAllDailyMenus();

  /// Returns [DailyMenu] entries within [start] and [end] dates (inclusive).
  Future<List<DailyMenu>> getDailyMenusInRange(DateTime start, DateTime end);

  /// Deletes the [DailyMenu] for [date].
  Future<void> deleteDailyMenu(String date);

  // ─── Meal Operations ──────────────────────────────────────────────────────

  /// Saves or updates a single [Meal].
  Future<void> saveMeal(Meal meal);

  /// Returns a [Meal] by its [id], or null if absent.
  Future<Meal?> getMealById(String id);

  /// Returns all favorite meals.
  Future<List<Meal>> getFavoriteMeals();

  /// Toggles the favorite status of a [Meal] by [id].
  Future<void> toggleFavorite(String mealId);

  // ─── User Settings ────────────────────────────────────────────────────────

  /// Saves [UserSettings] to persistent storage.
  Future<void> saveSettings(UserSettings settings);

  /// Returns the stored [UserSettings], or [UserSettings.defaults()] if absent.
  Future<UserSettings> getSettings();

  // ─── Import Metadata ──────────────────────────────────────────────────────

  /// Saves the date of the last successful menu import.
  Future<void> saveLastImportDate(DateTime date);

  /// Returns the date of the last menu import, or null if never imported.
  Future<DateTime?> getLastImportDate();
}
