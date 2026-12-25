import 'dart:async';
import 'dart:developer' as dev;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../models/models.dart';
import '../core/services/storage_service.dart';
import '../core/services/impl/hive_storage_service.dart';
import '../core/utils/date_utils.dart';
import 'service_providers.dart';

// ─── Date / Calendar Providers ─────────────────────────────────────────────

/// Currently selected date shown in the calendar screen.
final selectedDateProvider =
    StateProvider<DateTime>((ref) => MealDateUtils.today);

/// Month being browsed in the calendar.
final calendarMonthProvider =
    StateProvider<DateTime>((ref) => MealDateUtils.today);

// ─── Core Menu Notifier ────────────────────────────────────────────────────

/// The central notifier that owns all CRUD operations on DailyMenus.
/// Screens should call methods on this notifier and read state from the
/// derived FutureProviders below, which watch this notifier and re-read from
/// Hive after each mutation.
final menuNotifierProvider =
    StateNotifierProvider<MenuNotifier, AsyncValue<List<DailyMenu>>>(
  (ref) => MenuNotifier(ref.read(storageServiceProvider), ref),
);

class MenuNotifier extends StateNotifier<AsyncValue<List<DailyMenu>>> {
  final StorageService _storage;
  final Ref _ref;

  MenuNotifier(this._storage, this._ref)
      : super(const AsyncValue.loading()) {
    _load();
  }

  // ── Load ──────────────────────────────────────────────────────────────────

  Future<void> _load() async {
    try {
      final menus = await _storage.getAllDailyMenus();
      if (mounted) state = AsyncValue.data(menus);
    } catch (e, st) {
      dev.log('MenuNotifier._load error: $e', error: e, stackTrace: st);
      if (mounted) state = AsyncValue.error(e, st);
    }
  }

  Future<void> refresh() => _load();

  /// Loads the [DailyMenu] for [date] directly from storage.
  Future<DailyMenu?> getDailyMenu(String date) =>
      _storage.getDailyMenu(date);

  List<DailyMenu> get _current => state.valueOrNull ?? [];

  // ── DailyMenu CRUD ────────────────────────────────────────────────────────

  /// Creates an empty DailyMenu for [date] when none exists.
  Future<DailyMenu> ensureMenuExists(String date) async {
    final existing = await _storage.getDailyMenu(date);
    if (existing != null) return existing;
    final menu = DailyMenu(date: date);
    await _storage.saveDailyMenu(menu);
    _updateStateWith(menu);
    return menu;
  }

  Future<void> saveMenu(DailyMenu menu) async {
    await _storage.saveDailyMenu(menu);
    _updateStateWith(menu);
  }

  Future<void> deleteMenu(String date) async {
    await _storage.deleteDailyMenu(date);
    _syncReminders();
    if (mounted) {
      state = AsyncValue.data(
        _current.where((m) => m.date != date).toList(),
      );
    }
  }

  /// Copies all meals from [fromDate] to [toDate].
  /// Returns the new menu or null if source is empty.
  Future<DailyMenu?> copyDay(String fromDate, String toDate) async {
    final result = await _storage.copyDailyMenu(fromDate, toDate);
    if (result != null) _updateStateWith(result);
    return result;
  }

  // ── Meal CRUD ─────────────────────────────────────────────────────────────

  /// Adds [meal] to the DailyMenu for [meal.date].
  /// Throws [StateError] when a meal of the same type already exists.
  Future<DailyMenu> addMeal(Meal meal) async {
    // Validation
    _validateMeal(meal);
    final updated = await _storage.addMealToDay(meal.date, meal);
    _updateStateWith(updated);
    return updated;
  }

  /// Updates [meal] inside its parent DailyMenu.
  Future<DailyMenu> updateMeal(Meal meal) async {
    _validateMeal(meal);
    final updated = await _storage.updateMealInDay(meal.date, meal);
    _updateStateWith(updated);
    return updated;
  }

  /// Removes meal [mealId] from the DailyMenu for [date].
  Future<DailyMenu> deleteMeal(String date, String mealId) async {
    final updated = await _storage.deleteMealFromDay(date, mealId);
    _updateStateWith(updated);
    return updated;
  }

  /// Duplicates [meal] on the same date with a fresh ID.
  /// If the same meal type already exists, picks the next available type.
  /// If all 4 types are used, throws [StateError] with a user-friendly message.
  Future<DailyMenu> duplicateMeal(Meal meal) async {
    final existing = await _storage.getDailyMenu(meal.date);
    final usedTypes = (existing?.meals ?? []).map((m) => m.type).toSet();

    // Try to find an available type (prioritise same type, then others)
    MealType? targetType;
    if (!usedTypes.contains(meal.type)) {
      targetType = meal.type;
    } else {
      for (final t in MealType.values) {
        if (!usedTypes.contains(t)) {
          targetType = t;
          break;
        }
      }
    }

    if (targetType == null) {
      throw StateError(
        'All meal types are already defined for ${meal.date}. '
        'Delete one before duplicating.',
      );
    }

    final time = (await _storage.getSettings()).timeFor(targetType);
    final copy = Meal(
      id: const Uuid().v4(),
      type: targetType,
      date: meal.date,
      hour: time.hour,
      minute: time.minute,
      items: List<FoodItem>.from(meal.items),
      isReminderEnabled: meal.isReminderEnabled,
      notes: meal.notes != null ? '${meal.notes} (copy)' : null,
    );
    return addMeal(copy);
  }

  /// Moves today's and later meals of [type] to a new usual time.
  ///
  /// Only meals still at the previous usual time or the built-in default are
  /// moved, so a time that was set by hand on one meal is kept.
  Future<void> moveUpcomingMeals(
    MealType type, {
    required ({int hour, int minute}) from,
    required ({int hour, int minute}) to,
  }) async {
    final today = MealDateUtils.toIso(MealDateUtils.today);
    final builtIn = (hour: type.defaultHour, minute: type.defaultMinute);
    final changed = <DailyMenu>[];
    for (final menu in await _storage.getAllDailyMenus()) {
      if (menu.date.compareTo(today) < 0) continue;
      final updated = _retime(menu, (meal) {
        final time = (hour: meal.hour, minute: meal.minute);
        return meal.type == type && (time == from || time == builtIn)
            ? to
            : null;
      });
      if (updated != null) changed.add(updated);
    }
    if (changed.isNotEmpty) await _storage.saveDailyMenuBatch(changed);
    await _load();
    _syncReminders();
  }

  /// Gives freshly imported [menus] the usual meal times from Settings.
  ///
  /// The importers use built-in default times. A meal with any other time got
  /// it from the menu file or from the user, and keeps it.
  Future<void> applyUsualTimes(List<DailyMenu> menus) async {
    final settings = await _storage.getSettings();
    final changed = menus
        .map((menu) => _retime(menu, (meal) {
              final isDefault = meal.hour == meal.type.defaultHour &&
                  meal.minute == meal.type.defaultMinute;
              return isDefault ? settings.timeFor(meal.type) : null;
            }))
        .whereType<DailyMenu>()
        .toList();
    if (changed.isEmpty) return;
    await _storage.saveDailyMenuBatch(changed);
    await _load();
  }

  /// Copy of [menu] with the times from [timeFor], or null if none changed.
  DailyMenu? _retime(
    DailyMenu menu,
    ({int hour, int minute})? Function(Meal) timeFor,
  ) {
    var changed = false;
    final meals = menu.meals.map((meal) {
      final time = timeFor(meal);
      if (time == null ||
          (time.hour == meal.hour && time.minute == meal.minute)) {
        return meal;
      }
      changed = true;
      return meal.copyWith(hour: time.hour, minute: time.minute);
    }).toList();
    return changed ? menu.copyWith(meals: meals) : null;
  }

  // ── Food Item CRUD ────────────────────────────────────────────────────────

  /// Adds [item] to [meal] inside the DailyMenu for [date].
  Future<DailyMenu> addFoodItem(String date, Meal meal, FoodItem item) async {
    if (item.name.trim().isEmpty) {
      throw ArgumentError('Food item name must not be empty.');
    }
    // Prevent exact-name duplicates within the same meal
    final duplicate = meal.items
        .any((i) => i.name.trim().toLowerCase() == item.name.trim().toLowerCase());
    if (duplicate) {
      throw StateError(
        '"${item.name}" is already in this ${meal.type.displayName}.',
      );
    }
    final updatedMeal = meal.copyWith(items: [...meal.items, item]);
    return updateMeal(updatedMeal);
  }

  /// Updates [item] inside [meal].
  Future<DailyMenu> updateFoodItem(
      String date, Meal meal, FoodItem item) async {
    if (item.name.trim().isEmpty) {
      throw ArgumentError('Food item name must not be empty.');
    }
    final updatedItems = meal.items
        .map((i) => i.id == item.id ? item : i)
        .toList();
    final updatedMeal = meal.copyWith(items: updatedItems);
    return updateMeal(updatedMeal);
  }

  /// Removes food item [itemId] from [meal].
  Future<DailyMenu> deleteFoodItem(
      String date, Meal meal, String itemId) async {
    final updatedItems = meal.items.where((i) => i.id != itemId).toList();
    final updatedMeal  = meal.copyWith(items: updatedItems);
    return updateMeal(updatedMeal);
  }

  // ── Internals ─────────────────────────────────────────────────────────────

  void _validateMeal(Meal meal) {
    if (meal.date.isEmpty) {
      throw ArgumentError('Meal date is required.');
    }
    // Validate date format (must be parseable ISO date)
    final parsedDate = DateTime.tryParse(meal.date);
    if (parsedDate == null) {
      throw ArgumentError('Meal date "${meal.date}" is not a valid ISO date.');
    }
    // Validate time fields
    if (meal.hour < 0 || meal.hour > 23) {
      throw ArgumentError('Meal hour must be between 0 and 23, got ${meal.hour}.');
    }
    if (meal.minute < 0 || meal.minute > 59) {
      throw ArgumentError('Meal minute must be between 0 and 59, got ${meal.minute}.');
    }
  }

  void _updateStateWith(DailyMenu menu) {
    _syncReminders();
    if (!mounted) return;
    final current = List<DailyMenu>.from(_current);
    final idx = current.indexWhere((m) => m.date == menu.date);
    if (idx == -1) {
      current.add(menu);
    } else {
      current[idx] = menu;
    }
    state = AsyncValue.data(current);
  }

  /// Rebuilds reminders in the background after the saved menus change.
  void _syncReminders() =>
      unawaited(_ref.read(reminderSchedulerProvider).sync());
}

// ─── Derived FutureProviders ───────────────────────────────────────────────

/// All [DailyMenu] entries loaded from Hive.
/// Returns an empty list (not dummy data) when nothing is stored.
final allMenusProvider = FutureProvider<List<DailyMenu>>((ref) async {
  // Re-run whenever menuNotifier refreshes its state.
  ref.watch(menuNotifierProvider);
  final storage = ref.watch(storageServiceProvider);
  return storage.getAllDailyMenus();
});

/// Today's [DailyMenu], or null when nothing is imported.
final todayMenuProvider = FutureProvider<DailyMenu?>((ref) async {
  ref.watch(menuNotifierProvider);
  final today   = MealDateUtils.toIso(MealDateUtils.today);
  final storage = ref.watch(storageServiceProvider);
  return storage.getDailyMenu(today);
});

/// Monthly menus for the calendar display — real Hive data only.
final monthlyMenuProvider =
    Provider<AsyncValue<Map<String, DailyMenu>>>((ref) {
  final month = ref.watch(calendarMonthProvider);
  final allMenusAsync = ref.watch(allMenusProvider);
  
  return allMenusAsync.whenData((all) {
    final monthKey = '${month.year}-${month.month.toString().padLeft(2, '0')}';
    return {
      for (final m in all) if (m.date.startsWith(monthKey)) m.date: m,
    };
  });
});

/// The next meal today, or tomorrow once today's meals are over.
final nextMealProvider = FutureProvider<Meal?>((ref) async {
  ref.watch(menuNotifierProvider);
  final storage = ref.watch(storageServiceProvider);
  final now = DateTime.now();
  for (final day in [now, DateTime(now.year, now.month, now.day + 1)]) {
    final menu = await storage.getDailyMenu(MealDateUtils.toIso(day));
    final upcoming = (menu?.meals ?? <Meal>[])
        .where((m) => m.scheduledDateTime.isAfter(now))
        .toList()
      ..sort((a, b) => a.scheduledDateTime.compareTo(b.scheduledDateTime));
    if (upcoming.isNotEmpty) return upcoming.first;
  }
  return null;
});

/// Today's meals as a flat list; empty list when no menu imported.
final todayMealsProvider = FutureProvider<List<Meal>>((ref) async {
  ref.watch(menuNotifierProvider);
  final storage = ref.watch(storageServiceProvider);
  final today   = MealDateUtils.toIso(MealDateUtils.today);
  final menu    = await storage.getDailyMenu(today);
  return menu?.meals ?? [];
});

/// Menu for the currently selected date (used by Calendar detail sheet).
final selectedDayMenuProvider = FutureProvider<DailyMenu?>((ref) async {
  ref.watch(menuNotifierProvider);
  final date    = ref.watch(selectedDateProvider);
  final storage = ref.watch(storageServiceProvider);
  return storage.getDailyMenu(MealDateUtils.toIso(date));
});

// ─── Favorites ─────────────────────────────────────────────────────────────

final favoritesProvider =
    StateNotifierProvider<FavoritesNotifier, Set<String>>((ref) {
  final storage = ref.watch(storageServiceProvider);
  return FavoritesNotifier(storage);
});

class FavoritesNotifier extends StateNotifier<Set<String>> {
  final StorageService _storage;

  FavoritesNotifier(this._storage) : super({}) {
    _loadFromStorage();
  }

  Future<void> _loadFromStorage() async {
    try {
      // HiveStorageService exposes getAllFavoriteIds(); other impls may not.
      Set<String> ids = {};
      if (_storage is HiveStorageService) {
        ids = await (_storage).getAllFavoriteIds();
      }
      if (mounted) state = ids;
    } catch (e, st) {
      dev.log('FavoritesNotifier._loadFromStorage error: $e',
          error: e, stackTrace: st);
    }
  }

  Future<void> toggle(String mealId) async {
    final next = Set<String>.from(state);
    if (next.contains(mealId)) {
      next.remove(mealId);
    } else {
      next.add(mealId);
    }
    state = next;
    try {
      await _storage.toggleFavorite(mealId);
    } catch (e, st) {
      dev.log('FavoritesNotifier.toggle error: $e', error: e, stackTrace: st);
      // Revert optimistic update on failure
      final reverted = Set<String>.from(state);
      if (next.contains(mealId) && !state.contains(mealId)) {
        reverted.add(mealId);
      } else {
        reverted.remove(mealId);
      }
      if (mounted) state = reverted;
    }
  }

  bool isFavorite(String mealId) => state.contains(mealId);
}

// ─── Upload State ──────────────────────────────────────────────────────────

enum UploadStatus { idle, selecting, processing, success, failure }

class UploadState {
  final UploadStatus status;
  final List<String>? selectedFilePaths;
  final String? selectedFileName;
  final bool isPdf;
  final String? errorMessage;
  final String? progressMessage;
  final List<DailyMenu> parsedMenus;

  const UploadState({
    this.status = UploadStatus.idle,
    this.selectedFilePaths,
    this.selectedFileName,
    this.isPdf = false,
    this.errorMessage,
    this.progressMessage,
    this.parsedMenus = const [],
  });

  UploadState copyWith({
    UploadStatus? status,
    List<String>? selectedFilePaths,
    String? selectedFileName,
    bool? isPdf,
    String? errorMessage,
    String? progressMessage,
    List<DailyMenu>? parsedMenus,
  }) =>
      UploadState(
        status:            status            ?? this.status,
        selectedFilePaths: selectedFilePaths ?? this.selectedFilePaths,
        selectedFileName:  selectedFileName  ?? this.selectedFileName,
        isPdf:             isPdf             ?? this.isPdf,
        errorMessage:      errorMessage      ?? this.errorMessage,
        progressMessage:   progressMessage   ?? this.progressMessage,
        parsedMenus:       parsedMenus       ?? this.parsedMenus,
      );
}

final uploadStateProvider =
    StateNotifierProvider<UploadStateNotifier, UploadState>(
  (ref) => UploadStateNotifier(ref),
);

class UploadStateNotifier extends StateNotifier<UploadState> {
  final Ref _ref;
  UploadStateNotifier(this._ref) : super(const UploadState());

  void reset() => state = const UploadState();

  void setIdle() => state = state.copyWith(status: UploadStatus.idle);

  void setProgress(String message) => state = state.copyWith(progressMessage: message);

  void setFiles({
    required List<String> paths,
    required String name,
    required bool isPdf,
  }) {
    state = state.copyWith(
      status:            UploadStatus.selecting,
      selectedFilePaths: paths,
      selectedFileName:  name,
      isPdf:             isPdf,
      errorMessage:      null,
      progressMessage:   null,
    );
  }

  void setProcessing() =>
      state = state.copyWith(status: UploadStatus.processing, errorMessage: null, progressMessage: null);

  Future<void> setSuccess(List<DailyMenu> menus) async {
    state = state.copyWith(status: UploadStatus.success, parsedMenus: menus);

    final storage = _ref.read(storageServiceProvider);
    await storage.saveLastImportDate(DateTime.now());

    // Persist import record
    if (state.selectedFileName != null) {
      final ext = (state.selectedFileName ?? '').split('.').last.toLowerCase();
      final fileType = state.isPdf
          ? 'pdf'
          : (['xlsx', 'xls'].contains(ext) ? 'excel' : 'image');
      final month = menus.isNotEmpty ? menus.first.date : '';
      String monthYear = '';
      if (month.isNotEmpty) {
        final dt = DateTime.tryParse(month);
        if (dt != null) {
          const months = [
            '', 'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
            'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
          ];
          monthYear = '${months[dt.month]} ${dt.year}';
        }
      }
      try {
        await storage.saveImportRecord(ImportRecord(
          id: const Uuid().v4(),
          fileName: state.selectedFileName!,
          fileType: fileType,
          importedAt: DateTime.now(),
          daysImported: menus.length,
          monthYear: monthYear,
        ));
        _ref.invalidate(importHistoryProvider);
      } catch (e) {
        dev.log('setSuccess: saveImportRecord error: $e');
      }
    }

    await _ref.read(menuNotifierProvider.notifier).applyUsualTimes(menus);
    await _ref.read(reminderSchedulerProvider).sync();
  }

  void setFailure(String message) =>
      state = state.copyWith(
        status: UploadStatus.failure,
        errorMessage: message,
      );
}

// ─── Import History Provider ───────────────────────────────────────────────

final importHistoryProvider = FutureProvider<List<ImportRecord>>((ref) async {
  final storage = ref.watch(storageServiceProvider);
  return storage.getImportHistory();
});
