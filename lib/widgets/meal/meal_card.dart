import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimensions.dart';
import '../../core/constants/app_strings.dart';
import '../../core/theme/app_typography.dart';
import '../../models/meal.dart';
import '../../models/meal_type.dart';

/// A card displaying a single meal (Breakfast / Lunch / Snacks / Dinner).
///
/// Shows the meal type, time, food items list, and action icons.
class MealCard extends StatelessWidget {
  final Meal? meal;
  final MealType mealType;
  final VoidCallback? onFavoriteTap;
  final VoidCallback? onNotificationTap;
  final VoidCallback? onTap;

  const MealCard({
    super.key,
    this.meal,
    required this.mealType,
    this.onFavoriteTap,
    this.onNotificationTap,
    this.onTap,
  });

  LinearGradient get _gradient => switch (mealType) {
        MealType.breakfast => AppColors.breakfastGradient,
        MealType.lunch => AppColors.lunchGradient,
        MealType.snacks => AppColors.snacksGradient,
        MealType.dinner => AppColors.dinnerGradient,
      };

  Color get _accentColor => switch (mealType) {
        MealType.breakfast => AppColors.breakfastColor,
        MealType.lunch => AppColors.lunchColor,
        MealType.snacks => AppColors.snacksColor,
        MealType.dinner => AppColors.dinnerColor,
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final hasMenu = meal != null && meal!.items.isNotEmpty;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: isDark
              ? AppColors.surfaceVariantDark
              : theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(AppDimensions.radiusLG),
          border: Border.all(
            color: isDark ? AppColors.outlineDark : AppColors.outlineLight,
          ),
          boxShadow: isDark
              ? null
              : [
                  BoxShadow(
                    color: _accentColor.withValues(alpha: 0.08),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Colored Header ─────────────────────────────────────────────
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppDimensions.spaceLG,
                vertical: AppDimensions.spaceMD,
              ),
              decoration: BoxDecoration(
                gradient: _gradient,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(AppDimensions.radiusLG),
                  topRight: Radius.circular(AppDimensions.radiusLG),
                ),
              ),
              child: Row(
                children: [
                  Text(
                    mealType.emoji,
                    style: const TextStyle(fontSize: 20),
                  ),
                  const SizedBox(width: AppDimensions.spaceSM),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          mealType.displayName,
                          style: AppTypography.mealCardTitle.copyWith(
                            color: Colors.white,
                          ),
                        ),
                        Text(
                          meal?.displayTime ?? _defaultTime,
                          style: AppTypography.mealCardSubtitle.copyWith(
                            color: Colors.white.withValues(alpha: 0.85),
                          ),
                        ),
                      ],
                    ),
                  ),
                  // ── Action Icons ──────────────────────────────────────────
                  _ActionIcon(
                    icon: meal?.isReminderEnabled == true
                        ? Icons.notifications_active_rounded
                        : Icons.notifications_off_outlined,
                    color: Colors.white,
                    onTap: onNotificationTap,
                    tooltip: AppStrings.enableReminder,
                  ),
                  const SizedBox(width: AppDimensions.spaceXS),
                  _ActionIcon(
                    icon: meal?.isFavorite == true
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    color: Colors.white,
                    onTap: onFavoriteTap,
                    tooltip: AppStrings.markFavorite,
                  ),
                ],
              ),
            ),

            // ── Menu Items ─────────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.all(AppDimensions.spaceLG),
              child: hasMenu
                  ? _MenuItemsList(meal: meal!)
                  : const _EmptyMenuPlaceholder(),
            ),
          ],
        ),
      ),
    );
  }

  String get _defaultTime => switch (mealType) {
        MealType.breakfast => '7:30 AM',
        MealType.lunch => '12:30 PM',
        MealType.snacks => '5:00 PM',
        MealType.dinner => '8:00 PM',
      };
}

class _ActionIcon extends StatelessWidget {
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;
  final String tooltip;

  const _ActionIcon({
    required this.icon,
    required this.color,
    this.onTap,
    required this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppDimensions.radiusFull),
        child: Padding(
          padding: const EdgeInsets.all(AppDimensions.spaceXS),
          child: Icon(icon, color: color, size: AppDimensions.iconSM),
        ),
      ),
    );
  }
}

class _MenuItemsList extends StatelessWidget {
  final Meal meal;

  const _MenuItemsList({required this.meal});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final displayItems = meal.items.take(4).toList();
    final remaining = meal.items.length - displayItems.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ...displayItems.map(
          (item) => Padding(
            padding: const EdgeInsets.only(bottom: AppDimensions.spaceXS),
            child: Row(
              children: [
                Container(
                  width: 6,
                  height: 6,
                  margin:
                      const EdgeInsets.only(right: AppDimensions.spaceXS + 2),
                  decoration: const BoxDecoration(
                    color: AppColors.primary,
                    shape: BoxShape.circle,
                  ),
                ),
                Expanded(
                  child: Text(
                    item.name,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurface,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 4),
                Text(
                  item.category == 'Non-Veg'
                      ? '🍗'
                      : item.category == 'Special'
                          ? '⭐'
                          : '🥦',
                  style: const TextStyle(fontSize: 11),
                ),
              ],
            ),
          ),
        ),
        if (remaining > 0)
          Padding(
            padding: const EdgeInsets.only(top: AppDimensions.spaceXS),
            child: Text(
              '+$remaining more items',
              style: theme.textTheme.labelSmall?.copyWith(
                color: AppColors.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
      ],
    );
  }
}

class _EmptyMenuPlaceholder extends StatelessWidget {
  const _EmptyMenuPlaceholder();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Icon(
          Icons.restaurant_menu_outlined,
          size: AppDimensions.iconMD,
          color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.4),
        ),
        const SizedBox(width: AppDimensions.spaceSM),
        Text(
          AppStrings.menuNotImported,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.6),
            fontStyle: FontStyle.italic,
          ),
        ),
      ],
    );
  }
}
