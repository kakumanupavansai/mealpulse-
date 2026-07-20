/// Dimension, spacing, and layout constants for MealPulse.
abstract final class AppDimensions {
  // ─── Border Radius ────────────────────────────────────────────────────────
  static const double radiusXS = 4.0;
  static const double radiusSM = 8.0;
  static const double radiusMD = 12.0;
  static const double radiusLG = 16.0;
  static const double radiusXL = 20.0;
  static const double radiusXXL = 24.0;
  static const double radiusFull = 100.0;

  // ─── Spacing ─────────────────────────────────────────────────────────────
  static const double spaceXXS = 2.0;
  static const double spaceXS = 4.0;
  static const double spaceSM = 8.0;
  static const double spaceMD = 12.0;
  static const double spaceLG = 16.0;
  static const double spaceXL = 20.0;
  static const double spaceXXL = 24.0;
  static const double space3XL = 32.0;
  static const double space4XL = 40.0;
  static const double space5XL = 48.0;
  static const double space6XL = 56.0;
  static const double space7XL = 64.0;

  // ─── Icon Sizes ───────────────────────────────────────────────────────────
  static const double iconXS = 14.0;
  static const double iconSM = 18.0;
  static const double iconMD = 24.0;
  static const double iconLG = 32.0;
  static const double iconXL = 40.0;
  static const double iconXXL = 48.0;
  static const double iconSplash = 80.0;

  // ─── Card Dimensions ──────────────────────────────────────────────────────
  static const double cardElevation = 0.0;
  static const double cardPaddingH = 16.0;
  static const double cardPaddingV = 12.0;
  static const double mealCardHeight = 120.0;
  static const double nextMealCardHeight = 180.0;
  static const double calendarCellSize = 40.0;

  // ─── Bottom Navigation ────────────────────────────────────────────────────
  static const double bottomNavHeight = 72.0;
  static const double bottomNavIconSize = 24.0;

  // ─── App Bar ──────────────────────────────────────────────────────────────
  static const double appBarHeight = 60.0;
  static const double appBarElevation = 0.0;

  // ─── Input Fields ─────────────────────────────────────────────────────────
  static const double inputBorderRadius = 12.0;
  static const double inputHeight = 52.0;

  // ─── Splash ───────────────────────────────────────────────────────────────
  static const double splashLogoSize = 120.0;
  static const Duration splashDuration = Duration(seconds: 2);

  // ─── Responsive Breakpoints ───────────────────────────────────────────────
  static const double breakpointMobile = 480.0;
  static const double breakpointTablet = 768.0;
  static const double breakpointDesktop = 1024.0;

  // ─── Animation Durations ──────────────────────────────────────────────────
  static const Duration animFast = Duration(milliseconds: 200);
  static const Duration animMedium = Duration(milliseconds: 350);
  static const Duration animSlow = Duration(milliseconds: 500);
  static const Duration animVerySlow = Duration(milliseconds: 800);

  // ─── Opacity ──────────────────────────────────────────────────────────────
  static const double opacityDisabled = 0.38;
  static const double opacitySubtle = 0.60;
  static const double opacityMedium = 0.80;
}
