# MealPulse 🍽️

> **"Never Miss a Meal."** — Smart Hostel Meal Reminder Application

[![Flutter](https://img.shields.io/badge/Flutter-3.x-blue?logo=flutter)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-3.x-blue?logo=dart)](https://dart.dev)
[![License](https://img.shields.io/badge/License-MIT-green)](LICENSE)

## Overview

MealPulse reads your hostel's monthly menu (PDF or image) using on-device OCR, stores it locally with Hive, and sends timely push notifications before each meal. Everything works **100% offline** — no login, no backend, no Firebase.

---

## Tech Stack

| Layer | Technology |
|---|---|
| Framework | Flutter (latest stable) |
| State Management | Riverpod |
| Routing | GoRouter |
| Local Database | Hive + HiveFlutter |
| Notifications | flutter_local_notifications |
| OCR | google_mlkit_text_recognition |
| File Import | file_picker + image_picker |
| PDF Viewer | syncfusion_flutter_pdfviewer |
| Fonts | Google Fonts (Poppins) |
| Preferences | shared_preferences |

---

## Project Structure

```
mealpulse/
├── lib/
│   ├── main.dart                          # App entry point, Hive init
│   ├── core/
│   │   ├── constants/
│   │   │   ├── app_colors.dart            # Brand color palette + gradients
│   │   │   ├── app_dimensions.dart        # Spacing, radius, animation consts
│   │   │   ├── app_strings.dart           # All UI strings
│   │   │   └── constants.dart             # Barrel export
│   │   ├── theme/
│   │   │   ├── app_theme.dart             # Material 3 light + dark themes
│   │   │   ├── app_typography.dart        # Poppins text styles
│   │   │   └── theme.dart                 # Barrel export
│   │   ├── services/
│   │   │   ├── notification_service.dart  # Abstract notification interface
│   │   │   ├── ocr_service.dart           # Abstract OCR interface
│   │   │   ├── nutrition_service.dart     # Abstract nutrition interface
│   │   │   ├── storage_service.dart       # Abstract Hive storage interface
│   │   │   └── services.dart              # Barrel export
│   │   └── utils/
│   │       ├── date_utils.dart            # Calendar, formatting helpers
│   │       ├── time_utils.dart            # Countdown, meal time helpers
│   │       ├── extensions.dart            # Dart extension methods
│   │       └── utils.dart                 # Barrel export
│   ├── models/
│   │   ├── meal_type.dart                 # MealType enum (Hive typeId: 0)
│   │   ├── food_item.dart                 # FoodItem model (typeId: 1)
│   │   ├── meal.dart                      # Meal model (typeId: 2)
│   │   ├── daily_menu.dart                # DailyMenu model (typeId: 3)
│   │   ├── reminder_settings.dart         # ReminderOffset + Settings (typeId: 4,5)
│   │   ├── nutrition_info.dart            # NutritionInfo model (typeId: 6)
│   │   ├── user_settings.dart             # UserSettings model (typeId: 7)
│   │   ├── *.g.dart                       # Pre-generated Hive adapters
│   │   └── models.dart                    # Barrel export
│   ├── providers/
│   │   ├── theme_provider.dart            # ThemeModeNotifier (SharedPrefs)
│   │   ├── meal_provider.dart             # Meal + Upload state providers
│   │   ├── settings_provider.dart         # SettingsNotifier
│   │   └── providers.dart                 # Barrel export
│   ├── routes/
│   │   └── app_router.dart                # GoRouter with ShellRoute
│   ├── screens/
│   │   ├── splash/splash_screen.dart      # Animated 2s splash
│   │   ├── home/home_screen.dart          # Dashboard with meal cards
│   │   ├── calendar/calendar_screen.dart  # Monthly calendar grid
│   │   ├── upload/upload_screen.dart      # PDF / image import UI
│   │   ├── settings/settings_screen.dart  # Settings grouped tiles
│   │   └── about/about_screen.dart        # Professional about page
│   ├── widgets/
│   │   ├── shell/main_shell.dart          # Bottom navigation shell
│   │   ├── meal/
│   │   │   ├── meal_card.dart             # Single meal display card
│   │   │   └── next_meal_card.dart        # Hero next-meal card
│   │   └── common/
│   │       ├── empty_state_widget.dart    # Reusable empty state
│   │       └── settings_tile.dart         # Settings list tile
│   └── l10n/
│       └── app_en.arb                     # English localization strings
├── assets/
│   ├── images/                            # App images (add your files)
│   ├── icons/
│   │   └── APP_ICON_SPEC.md               # Launcher icon design spec
│   ├── animations/                        # Lottie JSON files
│   └── fonts/                             # Optional: Poppins TTFs
├── android/app/src/main/AndroidManifest.xml
├── ios/Runner/Info.plist
├── pubspec.yaml
└── l10n.yaml
```

---

## Quick Start

### Prerequisites
- Flutter SDK >= 3.3.0
- Android Studio / Xcode
- Android SDK 21+ / iOS 13+

### Setup

```bash
# 1. Open the project
cd mealpulse

# 2. Install dependencies
flutter pub get

# 3. Run on device/emulator
flutter run

# 4. Run on specific platform
flutter run -d android
flutter run -d ios
```

### Build for Release

```bash
# Android APK
flutter build apk --release

# Android App Bundle (Play Store)
flutter build appbundle --release

# iOS
flutter build ios --release
```

---

## Hive Type IDs

| Model | Type ID |
|---|---|
| MealType | 0 |
| FoodItem | 1 |
| Meal | 2 |
| DailyMenu | 3 |
| ReminderOffset | 4 |
| ReminderSettings | 5 |
| NutritionInfo | 6 |
| UserSettings | 7 |

---

## Routes

| Route | Path | Description |
|---|---|---|
| Splash | `/splash` | 2s animated splash |
| Home | `/` | Daily dashboard |
| Calendar | `/calendar` | Monthly meal calendar |
| Upload | `/upload` | Menu import screen |
| Settings | `/settings` | App preferences |
| About | `/settings/about` | App info page |

---

## Phase Roadmap

- **Phase 1** ✅ — Project foundation (this PR)
- **Phase 2** — OCR implementation + Hive persistence
- **Phase 3** — Notification scheduling + meal timers
- **Phase 4** — Widget support, advanced settings
- **Phase 5** — Polish, accessibility, testing

---

## Setup Steps Before Continuing

1. **Flutter SDK**: Install from https://flutter.dev/docs/get-started/install
2. **Dependencies**: Run `flutter pub get`
3. **Android**: Configure `local.properties` with your SDK path
4. **iOS**: Run `cd ios && pod install` (macOS only)
5. **Fonts**: The `google_fonts` package auto-downloads Poppins at runtime
6. **App Icon**: Follow `assets/icons/APP_ICON_SPEC.md` to generate launcher icons

---

*MealPulse — Built with Flutter & ❤️ for hostel students*
