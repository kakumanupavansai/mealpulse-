# MealPulse - Implementation Plan

## Phase 1: Project Foundation
- pubspec.yaml with all dependencies
- main.dart with Riverpod + GoRouter bootstrap
- Hive initialization

## Phase 2: Core Layer
- constants/ (app colors, strings, dimensions)
- theme/ (Material 3 light/dark themes, typography)
- utils/ (DateUtils, TimeUtils, extensions)
- services/ (NotificationService, OCRService, NutritionService, StorageService stubs)

## Phase 3: Models
- MealType enum
- Meal, FoodItem, DailyMenu, ReminderSettings, NutritionInfo, UserSettings
- Hive adapters (type IDs allocated)

## Phase 4: Routing & Navigation
- GoRouter configuration (5 routes)
- Bottom navigation shell

## Phase 5: Screens
- SplashScreen
- HomeScreen
- CalendarScreen
- UploadScreen
- SettingsScreen
- AboutScreen

## Phase 6: Providers
- ThemeProvider
- MealProvider (stub)
- SettingsProvider (stub)

## File Count: ~45+ files
