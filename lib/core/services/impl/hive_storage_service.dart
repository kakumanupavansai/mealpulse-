import 'dart:convert';
import 'dart:developer' as dev;

import 'package:hive_flutter/hive_flutter.dart';
import 'package:uuid/uuid.dart';

import '../../../models/models.dart';
import '../../utils/date_utils.dart';
import '../storage_service.dart';

/// Concrete Hive-backed implementation of [StorageService].
///
/// Boxes:
///   `daily_menus`      — Box<DailyMenu>   keyed by ISO date
///   `user_settings`    — Box<UserSettings> keyed by [_kSettingsKey]
///   `favorites`        — Box<bool>         keyed by meal ID
///   `import_meta`      — Box<String>       (last_import, import_history JSON)
class HiveStorageService implements StorageService {
  static const _kMenuBox       = 'daily_menus';
  static const _kSettingsBox   = 'user_settings';
  static const _kFavBox        = 'favorites';
  static const _kMetaBox       = 'import_meta';
  static const _kSettingsKey   = 'settings';
  static const _kLastImportKey = 'last_import';
  static const _kHistoryKey    = 'import_history';

  late Box<DailyMenu>    _menus;
  late Box<UserSettings> _settings;
  late Box<bool>         _favs;
  late Box<String>       _meta;

  bool _initialized = false;

  // ─── Initialization ──────────────────────────────────────────────────────

  @override
  Future<void> initialize() async {
    if (_initialized) return;
    try {
      _menus    = await Hive.openBox<DailyMenu>(_kMenuBox);
      _settings = await Hive.openBox<UserSettings>(_kSettingsBox);
      _favs     = await Hive.openBox<bool>(_kFavBox);
      _meta     = await Hive.openBox<String>(_kMetaBox);
      _initialized = true;
    } catch (e, st) {
      dev.log('HiveStorageService.initialize failed: $e', error: e, stackTrace: st);
      rethrow;
    }
  }

  @override
  Future<void> clearAll() async {
    _ensureInit();
    await Future.wait([
      _menus.clear(),
      _settings.clear(),
      _favs.clear(),
      _meta.clear(),
    ]);
  }

  // ─── Daily Menu ───────────────────────────────────────────────────────────

  @override
  Future<void> saveDailyMenu(DailyMenu menu) async {
    _ensureInit();
    await _menus.put(menu.date, menu);
  }

  @override
  Future<void> saveDailyMenuBatch(List<DailyMenu> menus) async {
    _ensureInit();
    await _menus.putAll({for (final m in menus) m.date: m});
  }

  @override
  Future<DailyMenu?> getDailyMenu(String date) async {
    _ensureInit();
    return _menus.get(date);
  }

  @override
  Future<List<DailyMenu>> getAllDailyMenus() async {
    _ensureInit();
    return _menus.values.toList();
  }

  @override
  Future<List<DailyMenu>> getDailyMenusInRange(
    DateTime start,
    DateTime end,
  ) async {
    _ensureInit();
    final s = DateTime(start.year, start.month, start.day);
    final e = DateTime(end.year, end.month, end.day);
    return _menus.values.where((m) {
      final d = DateTime.tryParse(m.date);
      if (d == null) return false;
      final dn = DateTime(d.year, d.month, d.day);
      return !dn.isBefore(s) && !dn.isAfter(e);
    }).toList();
  }

  @override
  Future<void> deleteDailyMenu(String date) async {
    _ensureInit();
    await _menus.delete(date);
  }

  @override
  Future<void> deleteDailyMenuBatch(List<String> dates) async {
    _ensureInit();
    await _menus.deleteAll(dates);
  }

  @override
  Future<DailyMenu?> copyDailyMenu(String fromDate, String toDate) async {
    _ensureInit();
    final source = _menus.get(fromDate);
    if (source == null) return null;
    // Re-create meals with new IDs so they don't clash with originals
    final copiedMeals = source.meals.map((m) {
      return m._setId(const Uuid().v4()).copyWith(date: toDate);
    }).toList();
    final target = DailyMenu(
      date: toDate,
      meals: copiedMeals,
      specialNote: source.specialNote,
    );
    await _menus.put(toDate, target);
    return target;
  }

  // ─── Meal CRUD ────────────────────────────────────────────────────────────

  @override
  Future<DailyMenu> addMealToDay(String date, Meal meal) async {
    _ensureInit();
    final existing = _menus.get(date) ?? DailyMenu(date: date);
    // Guard: no duplicate meal type on same day
    final hasSameType = existing.meals.any((m) => m.type == meal.type);
    if (hasSameType) {
      throw StateError(
        'A ${meal.type.displayName} already exists for $date. '
        'Edit the existing meal instead.',
      );
    }
    // Sort meals by their scheduled time
    final allMeals = [...existing.meals, meal]
      ..sort((a, b) {
        final aMinutes = a.hour * 60 + a.minute;
        final bMinutes = b.hour * 60 + b.minute;
        return aMinutes.compareTo(bMinutes);
      });
    final updated = existing.copyWith(meals: allMeals);
    await _menus.put(date, updated);
    return updated;
  }

  @override
  Future<DailyMenu> updateMealInDay(String date, Meal meal) async {
    _ensureInit();
    final menu = _menus.get(date);
    if (menu == null) {
      throw StateError('No DailyMenu found for date $date.');
    }
    final idx = menu.meals.indexWhere((m) => m.id == meal.id);
    if (idx == -1) {
      throw StateError('Meal ${meal.id} not found in menu for $date.');
    }
    final newMeals = List<Meal>.from(menu.meals)..[idx] = meal;
    final updated  = menu.copyWith(meals: newMeals);
    await _menus.put(date, updated);
    return updated;
  }

  @override
  Future<DailyMenu> deleteMealFromDay(String date, String mealId) async {
    _ensureInit();
    final menu = _menus.get(date);
    if (menu == null) {
      throw StateError('No DailyMenu found for date $date.');
    }
    final newMeals = menu.meals.where((m) => m.id != mealId).toList();
    final updated  = menu.copyWith(meals: newMeals);
    await _menus.put(date, updated);
    // Also remove from favorites if present
    if (_favs.containsKey(mealId)) await _favs.delete(mealId);
    return updated;
  }

  @override
  Future<void> saveMeal(Meal meal) async {
    _ensureInit();
    final menu = _menus.get(meal.date);
    if (menu == null) {
      dev.log('saveMeal: no DailyMenu for ${meal.date} — skipped.');
      return;
    }
    final newMeals = menu.meals
        .map((m) => m.id == meal.id ? meal : m)
        .toList();
    await _menus.put(meal.date, menu.copyWith(meals: newMeals));
  }

  @override
  Future<Meal?> getMealById(String id) async {
    _ensureInit();
    for (final menu in _menus.values) {
      final found = menu.meals.where((m) => m.id == id).firstOrNull;
      if (found != null) return found;
    }
    return null;
  }

  @override
  Future<List<Meal>> getFavoriteMeals() async {
    _ensureInit();
    final favIds = {
      for (final k in _favs.keys)
        if (_favs.get(k) == true) k as String,
    };
    return _menus.values
        .expand((m) => m.meals)
        .where((meal) => favIds.contains(meal.id))
        .toList();
  }

  @override
  Future<void> toggleFavorite(String mealId) async {
    _ensureInit();
    final current = _favs.get(mealId) ?? false;
    await _favs.put(mealId, !current);
  }

  /// Returns whether [mealId] is currently marked as favourite.
  Future<bool> isFavorite(String mealId) async {
    _ensureInit();
    return _favs.get(mealId) ?? false;
  }

  /// Returns the set of all currently favourite meal IDs.
  Future<Set<String>> getAllFavoriteIds() async {
    _ensureInit();
    return {
      for (final k in _favs.keys)
        if (_favs.get(k) == true) k as String,
    };
  }

  // ─── Search ───────────────────────────────────────────────────────────────

  @override
  Future<List<MealSearchResult>> searchMeals(String query) async {
    _ensureInit();
    if (query.trim().isEmpty) return [];
    final q = query.trim().toLowerCase();
    final results = <MealSearchResult>[];
    // Sorted descending by date
    final sortedMenus = _menus.values.toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    for (final menu in sortedMenus) {
      final dateObj = MealDateUtils.fromIso(menu.date);
      final fullDate = MealDateUtils.formatFull(dateObj).toLowerCase();
      final shortDate = MealDateUtils.formatShort(dateObj).toLowerCase();
      
      final menuMatch = (menu.specialNote?.toLowerCase().contains(q) ?? false) ||
          menu.date.contains(q) ||
          fullDate.contains(q) ||
          shortDate.contains(q);
          
      for (final meal in menu.meals) {
        final mealMatch = meal.type.displayName.toLowerCase().contains(q);
        for (final item in meal.items) {
          if (menuMatch ||
              mealMatch ||
              item.name.toLowerCase().contains(q) ||
              (item.description?.toLowerCase().contains(q) ?? false)) {
            results.add(MealSearchResult(
              foodItem: item,
              meal: meal,
              date: menu.date,
            ));
          }
        }
      }
    }
    return results;
  }

  // ─── User Settings ────────────────────────────────────────────────────────

  @override
  Future<void> saveSettings(UserSettings settings) async {
    _ensureInit();
    await _settings.put(_kSettingsKey, settings);
  }

  @override
  Future<UserSettings> getSettings() async {
    _ensureInit();
    return _settings.get(_kSettingsKey) ?? UserSettings.defaults();
  }

  // ─── Import Metadata ──────────────────────────────────────────────────────

  @override
  Future<void> saveLastImportDate(DateTime date) async {
    _ensureInit();
    await _meta.put(_kLastImportKey, date.toIso8601String());
  }

  @override
  Future<DateTime?> getLastImportDate() async {
    _ensureInit();
    final s = _meta.get(_kLastImportKey);
    return s != null ? DateTime.tryParse(s) : null;
  }

  @override
  Future<void> saveImportRecord(ImportRecord record) async {
    _ensureInit();
    final existing = await getImportHistory();
    existing.insert(0, record); // newest first
    await _meta.put(
      _kHistoryKey,
      jsonEncode(existing.map((r) => r.toJson()).toList()),
    );
  }

  @override
  Future<List<ImportRecord>> getImportHistory() async {
    _ensureInit();
    final raw = _meta.get(_kHistoryKey);
    if (raw == null) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => ImportRecord.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (e, st) {
      dev.log('getImportHistory parse error: $e', error: e, stackTrace: st);
      return [];
    }
  }

  // ─── Internal ────────────────────────────────────────────────────────────

  void _ensureInit() {
    if (!_initialized) {
      throw StateError(
        'HiveStorageService.initialize() must be called before use.',
      );
    }
  }
}

// ---------------------------------------------------------------------------
// Private extension to allow reassigning an ID on a copied Meal.
// Meal.id is final, so we reconstruct via the full constructor.
// ---------------------------------------------------------------------------
extension _MealIdOverride on Meal {
  Meal _setId(String newId) => Meal(
        id: newId,
        type: type,
        date: date,
        hour: hour,
        minute: minute,
        items: List<FoodItem>.from(items),
        isFavorite: isFavorite,
        isReminderEnabled: isReminderEnabled,
        notes: notes,
      );
}
