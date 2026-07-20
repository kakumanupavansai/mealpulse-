import 'package:hive_flutter/hive_flutter.dart';
import '../../../models/models.dart';
import '../storage_service.dart';

/// Concrete Hive-backed implementation of [StorageService].
///
/// Uses four typed Hive boxes:
///   • `daily_menus`   — Box<DailyMenu>   keyed by ISO date string
///   • `user_settings` — Box<UserSettings> keyed by [_kSettingsKey]
///   • `favorites`     — Box<bool>         keyed by meal ID
///   • `import_meta`   — Box<String>       keyed by [_kLastImportKey]
class HiveStorageService implements StorageService {
  static const _kMenuBox       = 'daily_menus';
  static const _kSettingsBox   = 'user_settings';
  static const _kFavBox        = 'favorites';
  static const _kMetaBox       = 'import_meta';
  static const _kSettingsKey   = 'settings';
  static const _kLastImportKey = 'last_import';

  late Box<DailyMenu>    _menus;
  late Box<UserSettings> _settings;
  late Box<bool>         _favs;
  late Box<String>       _meta;

  bool _initialized = false;

  // ─── Initialization ──────────────────────────────────────────────────────

  @override
  Future<void> initialize() async {
    if (_initialized) return;
    _menus    = await Hive.openBox<DailyMenu>(_kMenuBox);
    _settings = await Hive.openBox<UserSettings>(_kSettingsBox);
    _favs     = await Hive.openBox<bool>(_kFavBox);
    _meta     = await Hive.openBox<String>(_kMetaBox);
    _initialized = true;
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
    final startNorm = DateTime(start.year, start.month, start.day);
    final endNorm   = DateTime(end.year,   end.month,   end.day);
    return _menus.values.where((m) {
      final d = DateTime.tryParse(m.date);
      if (d == null) return false;
      final dn = DateTime(d.year, d.month, d.day);
      return !dn.isBefore(startNorm) && !dn.isAfter(endNorm);
    }).toList();
  }

  @override
  Future<void> deleteDailyMenu(String date) async {
    _ensureInit();
    await _menus.delete(date);
  }

  // ─── Meal Operations ──────────────────────────────────────────────────────

  @override
  Future<void> saveMeal(Meal meal) async {
    _ensureInit();
    final menu = _menus.get(meal.date);
    if (menu == null) return;
    final updated = menu.meals.map((m) => m.id == meal.id ? meal : m).toList();
    await _menus.put(meal.date, menu.copyWith(meals: updated));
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

  // ─── Internals ────────────────────────────────────────────────────────────

  void _ensureInit() {
    if (!_initialized) {
      throw StateError(
        'HiveStorageService.initialize() must be called before use.',
      );
    }
  }
}
