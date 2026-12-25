import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:mealpulse/core/services/impl/hive_storage_service.dart';
import 'package:mealpulse/core/services/notification_service.dart';
import 'package:mealpulse/core/services/reminder_planner.dart';
import 'package:mealpulse/core/utils/date_utils.dart';
import 'package:mealpulse/models/models.dart';
import 'package:mealpulse/providers/meal_provider.dart';
import 'package:mealpulse/providers/service_providers.dart';
import 'package:mealpulse/providers/settings_provider.dart';

/// Plans reminders with the real rules, but keeps them in memory.
class _FakeNotifications implements NotificationService {
  List<PlannedReminder> scheduled = [];

  @override
  Future<void> rescheduleAll({
    required ReminderSettings settings,
    required List<DailyMenu> menus,
    required String userPreference,
  }) async {
    scheduled = ReminderPlanner.plan(
      settings: settings,
      menus: menus,
      preference: userPreference,
      now: DateTime.now(),
    );
  }

  @override
  Future<void> cancelAllReminders() async => scheduled = [];

  @override
  Future<List<int>> getScheduledNotificationIds() async =>
      scheduled.map((r) => r.id).toList();

  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

String _day(int offset) {
  final now = DateTime.now();
  return MealDateUtils.toIso(DateTime(now.year, now.month, now.day + offset));
}

Meal _meal(int day, MealType type, {int? hour, int? minute}) => Meal(
      id: '${_day(day)}_${type.name}',
      type: type,
      date: _day(day),
      hour: hour ?? type.defaultHour,
      minute: minute ?? type.defaultMinute,
      items: const [
        FoodItem(id: 'v', name: 'Paneer Curry'),
        FoodItem(id: 'n', name: 'Chicken Curry', category: 'Non-Veg'),
      ],
    );

DailyMenu _menu(int day) => DailyMenu(
      date: _day(day),
      meals: [for (final t in MealType.values) _meal(day, t)],
    );

void main() {
  late Directory dir;
  late HiveStorageService storage;
  late _FakeNotifications notifications;
  late ProviderContainer container;

  setUpAll(() {
    Hive
      ..registerAdapter(MealTypeAdapter())
      ..registerAdapter(FoodItemAdapter())
      ..registerAdapter(MealAdapter())
      ..registerAdapter(DailyMenuAdapter())
      ..registerAdapter(ReminderOffsetAdapter())
      ..registerAdapter(ReminderSettingsAdapter())
      ..registerAdapter(NutritionInfoAdapter())
      ..registerAdapter(UserSettingsAdapter());
  });

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('mealpulse_test');
    Hive.init(dir.path);
    storage = HiveStorageService();
    await storage.initialize();
    notifications = _FakeNotifications();
    container = ProviderContainer(overrides: [
      storageServiceProvider.overrideWithValue(storage),
      notificationServiceProvider.overrideWithValue(notifications),
    ]);
    // Let the notifiers finish loading, as they have by the time of a tap.
    container.read(settingsProvider);
    container.read(menuNotifierProvider);
    await pumpEventQueue();
  });

  tearDown(() async {
    container.dispose();
    await Hive.close();
    dir.deleteSync(recursive: true);
  });

  Future<void> settle() => container.read(reminderSchedulerProvider).sync();
  MenuNotifier menus() => container.read(menuNotifierProvider.notifier);
  SettingsNotifier settings() => container.read(settingsProvider.notifier);

  test('turning notifications off removes every reminder, on restores them',
      () async {
    await menus().saveMenu(_menu(1));
    await settle();
    expect(notifications.scheduled, hasLength(4));

    await settings().toggleNotifications();
    expect(notifications.scheduled, isEmpty);

    // Changing the menu while they are off must not bring them back.
    await menus().saveMenu(_menu(2));
    await settle();
    expect(notifications.scheduled, isEmpty);

    await settings().toggleNotifications();
    expect(notifications.scheduled, hasLength(8));
  });

  test('a meal with its reminder turned off gets none', () async {
    await menus().saveMenu(_menu(1));
    await menus().updateMeal(
        _meal(1, MealType.lunch).copyWith(isReminderEnabled: false));
    await settle();
    expect(notifications.scheduled.map((r) => r.mealId),
        isNot(contains('${_day(1)}_lunch')));
    expect(notifications.scheduled, hasLength(3));
  });

  test('a new meal time moves upcoming meals but keeps hand-set times',
      () async {
    await menus().saveMenu(_menu(-1));
    await menus().saveMenu(_menu(1));
    await menus().saveMenu(_menu(2));
    await menus()
        .updateMeal(_meal(2, MealType.breakfast, hour: 9, minute: 15));

    await settings().updateMealTime(MealType.breakfast, 8, 0);
    await settle();

    Future<String> breakfast(int day) async =>
        (await storage.getDailyMenu(_day(day)))!.meals.first.displayTime;
    expect(await breakfast(-1), '7:30 AM');
    expect(await breakfast(1), '8:00 AM');
    expect(await breakfast(2), '9:15 AM');

    final reminder = notifications.scheduled
        .firstWhere((r) => r.mealId == '${_day(1)}_breakfast');
    expect((reminder.time.hour, reminder.time.minute), (7, 45));
  });

  test('adding, editing and deleting a meal updates its reminder', () async {
    await menus().addMeal(_meal(1, MealType.dinner));
    await settle();
    expect(notifications.scheduled.single.time.hour, 19);

    await menus().updateMeal(_meal(1, MealType.dinner, hour: 21, minute: 30));
    await settle();
    expect(notifications.scheduled.single.time.hour, 21);

    await menus().deleteMeal(_day(1), '${_day(1)}_dinner');
    await settle();
    expect(notifications.scheduled, isEmpty);
  });

  test('an import keeps other days and uses the preference and meal times',
      () async {
    await menus().saveMenu(_menu(1));
    await settings().setMealPreference('Non-Veg');
    await settings().updateMealTime(MealType.dinner, 19, 0);

    final imported = _menu(2);
    await menus().saveMenu(imported);
    final upload = container.read(uploadStateProvider.notifier);
    upload.setFiles(paths: ['a.xlsx'], name: 'a.xlsx', isPdf: false);
    await upload.setSuccess([imported]);

    expect(notifications.scheduled, hasLength(8));
    expect(notifications.scheduled.first.body, 'Chicken Curry (Non-Veg)');
    expect((await storage.getDailyMenu(_day(2)))!.meals.last.hour, 19);

    final history = await container.read(importHistoryProvider.future);
    expect(history.single.fileName, 'a.xlsx');
  });

  test('clearing all data cancels reminders and resets settings', () async {
    await menus().saveMenu(_menu(1));
    await settings().setMealPreference('Non-Veg');
    expect(notifications.scheduled, isNotEmpty);

    await settings().clearAllData();
    await settle();
    expect(notifications.scheduled, isEmpty);
    expect(container.read(settingsProvider).mealPreference, 'Veg');
    expect(container.read(menuNotifierProvider).value, isEmpty);
  });

  test("tomorrow's first meal is next once today's are over", () async {
    await menus().saveMenu(_menu(1));
    final next = await container.read(nextMealProvider.future);
    expect(next?.id, '${_day(1)}_breakfast');
  });

  test('reminder ids are unique and stay below the Android alarm limit', () {
    final now = DateTime.now();
    const everyReminder = ReminderSettings(
      breakfastEndOffset: 10,
      lunchEndOffset: 10,
      snacksEndOffset: 10,
      dinnerEndOffset: 10,
    );
    final reminders = ReminderPlanner.plan(
      settings: everyReminder,
      menus: [for (var d = 0; d < 120; d++) _menu(d)],
      preference: 'Veg',
      now: now,
    );
    expect(reminders.map((r) => r.id).toSet(), hasLength(reminders.length));
    expect(reminders.length, lessThan(500));
  });
}
