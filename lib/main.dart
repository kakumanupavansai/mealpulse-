import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'core/services/impl/hive_storage_service.dart';
import 'core/services/impl/local_notification_service.dart';
import 'core/services/reminder_scheduler.dart';
import 'core/theme/app_theme.dart';
import 'models/daily_menu.dart';
import 'models/food_item.dart';
import 'models/meal.dart';
import 'models/meal_type.dart';
import 'models/nutrition_info.dart';
import 'models/reminder_settings.dart';
import 'models/user_settings.dart';
import 'providers/service_providers.dart';
import 'providers/theme_provider.dart';
import 'routes/app_router.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // ── System UI ───────────────────────────────────────────────────────────
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      statusBarBrightness: Brightness.light,
    ),
  );

  // ── Hive Initialization ─────────────────────────────────────────────────
  await Hive.initFlutter();
  _registerHiveAdapters();

  // ── Service Initialization ──────────────────────────────────────────────
  // Create instances and initialise before the widget tree is built so that
  // Hive boxes are open and the notification plugin is ready.
  final storage      = HiveStorageService();
  final notification = LocalNotificationService();

  await Future.wait([
    storage.initialize(),
    notification.initialize(),
  ]);

  // Adds reminders for days that have come into range since the last launch.
  final reminders = ReminderScheduler(storage, notification);
  unawaited(reminders.sync());

  // ── Run App ─────────────────────────────────────────────────────────────
  runApp(
    ProviderScope(
      overrides: [
        // Override the abstract providers with pre-initialised instances
        storageServiceProvider.overrideWithValue(storage),
        notificationServiceProvider.overrideWithValue(notification),
        reminderSchedulerProvider.overrideWithValue(reminders),
      ],
      child: const MealPulseApp(),
    ),
  );
}

/// Registers all Hive type adapters for MealPulse models.
void _registerHiveAdapters() {
  Hive
    ..registerAdapter(MealTypeAdapter())
    ..registerAdapter(FoodItemAdapter())
    ..registerAdapter(MealAdapter())
    ..registerAdapter(DailyMenuAdapter())
    ..registerAdapter(ReminderOffsetAdapter())
    ..registerAdapter(ReminderSettingsAdapter())
    ..registerAdapter(NutritionInfoAdapter())
    ..registerAdapter(UserSettingsAdapter());
}

/// Root widget of MealPulse.
class MealPulseApp extends ConsumerWidget {
  const MealPulseApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    final themeMode = ref.watch(themeModeProvider);

    return MaterialApp.router(
      title: 'MealPulse',
      debugShowCheckedModeBanner: false,

      // ── Routing ──────────────────────────────────────────────────────────
      routerConfig: router,

      // ── Theming ──────────────────────────────────────────────────────────
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: themeMode,

      // ── Localization ─────────────────────────────────────────────────────
      supportedLocales: const [Locale('en', 'US')],
      locale: const Locale('en', 'US'),

      // ── Builder ──────────────────────────────────────────────────────────
      builder: (context, child) {
        // Enforce text scale limits for accessibility without breaking layout
        final mediaQueryData = MediaQuery.of(context);
        final constrainedTextScaleFactor =
            mediaQueryData.textScaler.clamp(
          minScaleFactor: 0.85,
          maxScaleFactor: 1.3,
        );
        return MediaQuery(
          data: mediaQueryData.copyWith(
            textScaler: constrainedTextScaleFactor,
          ),
          child: child!,
        );
      },
    );
  }
}
