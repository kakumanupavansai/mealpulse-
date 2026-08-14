import 'package:go_router/go_router.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/meal.dart';
import '../models/daily_menu.dart';
import '../screens/splash/splash_screen.dart';
import '../screens/home/home_screen.dart';
import '../screens/calendar/calendar_screen.dart';
import '../screens/upload/upload_screen.dart';
import '../screens/settings/settings_screen.dart';
import '../screens/about/about_screen.dart';
import '../screens/search/search_screen.dart';
import '../screens/meal_edit/meal_edit_screen.dart';
import '../screens/daily_menu_edit/daily_menu_edit_screen.dart';
import '../screens/upload/ocr_review_screen.dart';
import '../widgets/shell/main_shell.dart';
import '../core/utils/date_utils.dart';

/// Route path constants for type-safe navigation.
abstract final class AppRoutes {
  static const String splash        = '/splash';
  static const String home          = '/';
  static const String calendar      = '/calendar';
  static const String upload        = '/upload';
  static const String settings      = '/settings';
  static const String about         = '/settings/about';
  static const String search        = '/search';
  static const String mealEdit      = '/meal-edit';
  static const String dailyMenuEdit = '/daily-menu-edit';
  static const String ocrReview = '/ocr-review';
}

/// Riverpod provider exposing the [GoRouter] instance.
final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: AppRoutes.splash,
    debugLogDiagnostics: false,
    routes: [
      // ── Splash (no shell, no bottom nav) ──────────────────────────────
      GoRoute(
        path: AppRoutes.splash,
        name: 'splash',
        pageBuilder: (context, state) => CustomTransitionPage(
          child: const SplashScreen(),
          transitionsBuilder: (_, anim, __, child) =>
              FadeTransition(opacity: anim, child: child),
        ),
      ),

      // ── Search (no shell, pushed on top) ──────────────────────────────
      GoRoute(
        path: AppRoutes.search,
        name: 'search',
        pageBuilder: (context, state) => CustomTransitionPage(
          child: const SearchScreen(),
          transitionsBuilder: (_, anim, __, child) => SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, -0.1),
              end: Offset.zero,
            ).animate(CurvedAnimation(parent: anim, curve: Curves.easeOut)),
            child: FadeTransition(opacity: anim, child: child),
          ),
        ),
      ),

      // ── Meal Edit (full-page, no shell) ───────────────────────────────
      GoRoute(
        path: AppRoutes.mealEdit,
        name: 'mealEdit',
        pageBuilder: (context, state) {
          final extra = state.extra as Map<String, dynamic>?;
          return MaterialPage(
            child: MealEditScreen(
              date: extra?['date'] as String?,
              existingMeal: extra?['meal'] as Meal?,
            ),
          );
        },
      ),

      // ── Daily Menu Edit (full-page, no shell) ─────────────────────────
      GoRoute(
        path: AppRoutes.dailyMenuEdit,
        name: 'dailyMenuEdit',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>?;
          final date  = extra?['date'] as String? ?? MealDateUtils.toIso(MealDateUtils.today);
          final menu  = extra?['menu'] as DailyMenu?;
          return DailyMenuEditScreen(date: date, initialMenu: menu);
        },
      ),

      GoRoute(
        path: AppRoutes.ocrReview,
        name: 'ocrReview',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>?;
          final menus = extra?['menus'] as List<DailyMenu>? ?? [];
          return OcrReviewScreen(parsedMenus: menus);
        },
      ),

      // ── Main Shell (Bottom Navigation) ─────────────────────────────────
      ShellRoute(
        builder: (context, state, child) => MainShell(child: child),
        routes: [
          GoRoute(
            path: AppRoutes.home,
            name: 'home',
            pageBuilder: (context, state) => const NoTransitionPage(
              child: HomeScreen(),
            ),
          ),
          GoRoute(
            path: AppRoutes.calendar,
            name: 'calendar',
            pageBuilder: (context, state) => const NoTransitionPage(
              child: CalendarScreen(),
            ),
          ),
          GoRoute(
            path: AppRoutes.upload,
            name: 'upload',
            pageBuilder: (context, state) => const NoTransitionPage(
              child: UploadScreen(),
            ),
          ),
          GoRoute(
            path: AppRoutes.settings,
            name: 'settings',
            pageBuilder: (context, state) => const NoTransitionPage(
              child: SettingsScreen(),
            ),
            routes: [
              GoRoute(
                path: 'about',
                name: 'about',
                pageBuilder: (context, state) => CustomTransitionPage(
                  child: const AboutScreen(),
                  transitionsBuilder: (_, anim, __, child) => SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(1, 0),
                      end: Offset.zero,
                    ).animate(
                        CurvedAnimation(parent: anim, curve: Curves.easeOut)),
                    child: child,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    ],
  );
});
