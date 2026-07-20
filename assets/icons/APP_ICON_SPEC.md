# App Icon Design Specification

## MealPulse Launcher Icon

### Concept
A **plate with fork & knife** overlaid with a **clock face** — communicating "meal timing" at a glance.

### Dimensions
| Platform | Size |
|---|---|
| Android Adaptive (foreground) | 108×108 dp |
| Android Legacy | 48×48 dp |
| iOS App Icon | 1024×1024 px |
| Notification Icon | 24×24 px (white on transparent) |

### Color Scheme
| Element | Color |
|---|---|
| Background | Gradient: `#1D4ED8` → `#2563EB` → `#3B82F6` |
| Plate | White circle with light grey fill |
| Fork (left) | `#2563EB` (Primary Blue) |
| Knife (right) | `#F59E0B` (Accent Amber) |
| Clock face | White circle |
| Clock hands | Hour: `#2563EB` / Minute: `#F59E0B` |
| Plate border | `#2563EB` (3px) |

### Design Notes
- Use rounded corners (radius = 22% of icon width)
- Apply subtle drop shadow `rgba(0,0,0,0.15)` on plate
- Minimum 16px safe zone on all sides for adaptive icon
- Notification icon must be pure white on transparent background

### Tools to Generate
```bash
# Install flutter_launcher_icons
flutter pub add --dev flutter_launcher_icons

# Add to pubspec.yaml under flutter_launcher_icons:
flutter_icons:
  android: true
  ios: true
  image_path: "assets/icons/app_icon.png"
  adaptive_icon_background: "#2563EB"
  adaptive_icon_foreground: "assets/icons/app_icon_foreground.png"
  remove_alpha_ios: true
  web:
    generate: false

# Run generation
flutter pub run flutter_launcher_icons
```
