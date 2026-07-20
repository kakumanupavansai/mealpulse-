import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/models.dart';
import '../core/data/dummy_data.dart';
import '../core/utils/date_utils.dart';
import 'service_providers.dart';

// ─── Date / Calendar Providers ─────────────────────────────────────────────

/// Currently selected date shown in the calendar screen.
final selectedDateProvider =
    StateProvider<DateTime>((ref) => MealDateUtils.today);

/// Month being browsed in the calendar.
final calendarMonthProvider =
    StateProvider<DateTime>((ref) => MealDateUtils.today);

// ─── Hive-Backed Menu Providers ────────────────────────────────────────────

/// All [DailyMenu] entries loaded from Hive (or empty if none).
/// Refreshes whenever the upload pipeline invalidates it.
final allMenusProvider = FutureProvider<List<DailyMenu>>((ref) async {
  final storage = ref.watch(storageServiceProvider);
  final persisted = await storage.getAllDailyMenus();
  if (persisted.isNotEmpty) return persisted;
  // Fall back to dummy data on first launch
  return DummyData.buildMonthlyMenus(MealDateUtils.today).values.toList();
});

/// Today's [DailyMenu] — first looks in Hive, falls back to dummy data.
final todayMenuProvider = FutureProvider<DailyMenu?>((ref) async {
  final today   = MealDateUtils.toIso(MealDateUtils.today);
  final storage = ref.watch(storageServiceProvider);

  // Try persisted data first
  final persisted = await storage.getDailyMenu(today);
  if (persisted != null) return persisted;

  // Fallback: dummy data
  return DummyData.buildMonthlyMenus(MealDateUtils.today)[today];
});

/// Monthly menus for the calendar display.
/// Uses Hive data when available, otherwise dummy data for the given month.
final monthlyMenuProvider =
    FutureProvider<Map<String, DailyMenu>>((ref) async {
  final month   = ref.watch(calendarMonthProvider);
  final storage = ref.watch(storageServiceProvider);

  final all = await storage.getAllDailyMenus();
  if (all.isNotEmpty) {
    // Filter to the selected month
    final monthKey = '${month.year}-${month.month.toString().padLeft(2, '0')}';
    final map = <String, DailyMenu>{
      for (final m in all) if (m.date.startsWith(monthKey)) m.date: m,
    };
    if (map.isNotEmpty) return map;
  }
  // Fallback: dummy data
  return DummyData.buildMonthlyMenus(month);
});

/// The next upcoming meal based on current time.
/// Reads from Hive when available.
final nextMealProvider = FutureProvider<Meal?>((ref) async {
  final storage = ref.watch(storageServiceProvider);
  final today   = MealDateUtils.toIso(MealDateUtils.today);
  final menu    = await storage.getDailyMenu(today);

  if (menu != null) {
    final now = DateTime.now();
    for (final meal in menu.meals) {
      if (meal.scheduledDateTime.isAfter(now)) return meal;
    }
    return null;
  }
  // Fallback
  return DummyData.getNextMeal();
});

/// Today's meals (all 4 types) as a flat list.
final todayMealsProvider = FutureProvider<List<Meal>>((ref) async {
  final storage = ref.watch(storageServiceProvider);
  final today   = MealDateUtils.toIso(MealDateUtils.today);
  final menu    = await storage.getDailyMenu(today);
  return menu?.meals ?? DummyData.buildTodayMeals();
});

// ─── Favorites (Hive-Persisted) ────────────────────────────────────────────

/// Persisted set of favourite meal IDs, loaded from Hive.
final favoritesProvider =
    StateNotifierProvider<FavoritesNotifier, Set<String>>((ref) {
  final storage = ref.watch(storageServiceProvider);
  return FavoritesNotifier(storage);
});

class FavoritesNotifier extends StateNotifier<Set<String>> {
  final dynamic _storage; // StorageService

  FavoritesNotifier(this._storage) : super({}) {
    _loadFromHive();
  }

  Future<void> _loadFromHive() async {
    try {
      // HiveStorageService exposes getAllFavoriteIds()
      final ids = await (_storage as dynamic).getAllFavoriteIds() as Set<String>;
      if (mounted) state = ids;
    } catch (_) {
      // Swallow — storage might not yet have the helper method
    }
  }

  Future<void> toggle(String mealId) async {
    state = Set.from(state)..toggle(mealId);
    // Persist asynchronously
    try {
      await _storage.toggleFavorite(mealId);
    } catch (_) {}
  }

  bool isFavorite(String mealId) => state.contains(mealId);
}

extension _SetToggle<T> on Set<T> {
  void toggle(T item) => contains(item) ? remove(item) : add(item);
}

// ─── Upload State ──────────────────────────────────────────────────────────

enum UploadStatus { idle, selecting, processing, success, failure }

class UploadState {
  final UploadStatus status;
  final String? selectedFilePath;
  final String? selectedFileName;
  final bool isPdf;
  final String? errorMessage;
  final List<DailyMenu> parsedMenus;

  const UploadState({
    this.status = UploadStatus.idle,
    this.selectedFilePath,
    this.selectedFileName,
    this.isPdf = false,
    this.errorMessage,
    this.parsedMenus = const [],
  });

  UploadState copyWith({
    UploadStatus? status,
    String? selectedFilePath,
    String? selectedFileName,
    bool? isPdf,
    String? errorMessage,
    List<DailyMenu>? parsedMenus,
  }) =>
      UploadState(
        status:           status           ?? this.status,
        selectedFilePath: selectedFilePath ?? this.selectedFilePath,
        selectedFileName: selectedFileName ?? this.selectedFileName,
        isPdf:            isPdf            ?? this.isPdf,
        errorMessage:     errorMessage     ?? this.errorMessage,
        parsedMenus:      parsedMenus      ?? this.parsedMenus,
      );
}

final uploadStateProvider =
    StateNotifierProvider<UploadStateNotifier, UploadState>((ref) {
  return UploadStateNotifier(ref);
});

class UploadStateNotifier extends StateNotifier<UploadState> {
  final Ref _ref;
  UploadStateNotifier(this._ref) : super(const UploadState());

  void reset() => state = const UploadState();

  void setFile({
    required String path,
    required String name,
    required bool isPdf,
  }) {
    state = state.copyWith(
      status:           UploadStatus.selecting,
      selectedFilePath: path,
      selectedFileName: name,
      isPdf:            isPdf,
      errorMessage:     null,
    );
  }

  void setProcessing() =>
      state = state.copyWith(status: UploadStatus.processing);

  /// Called by the upload pipeline after OCR succeeds.
  /// Saves all parsed menus to Hive and invalidates menu providers.
  Future<void> setSuccess(List<DailyMenu> menus) async {
    state = state.copyWith(status: UploadStatus.success, parsedMenus: menus);

    // Persist to Hive
    final storage = _ref.read(storageServiceProvider);
    await storage.saveDailyMenuBatch(menus);
    await storage.saveLastImportDate(DateTime.now());

    // Invalidate cached providers so screens refresh with new data
    _ref.invalidate(allMenusProvider);
    _ref.invalidate(todayMenuProvider);
    _ref.invalidate(monthlyMenuProvider);
    _ref.invalidate(nextMealProvider);
    _ref.invalidate(todayMealsProvider);

    // Reschedule all notifications for the new menus
    try {
      final settings     = await storage.getSettings();
      final notification = _ref.read(notificationServiceProvider);
      await notification.rescheduleAll(
        settings: settings.reminderSettings,
        menus:    menus,
      );
    } catch (_) {
      // Non-fatal: notifications best-effort
    }
  }

  void setFailure(String message) =>
      state = state.copyWith(status: UploadStatus.failure, errorMessage: message);
}
