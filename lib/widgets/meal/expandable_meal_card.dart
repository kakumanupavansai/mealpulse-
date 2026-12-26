import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimensions.dart';
import '../../core/theme/app_typography.dart';
import '../../core/services/nutrition_estimator.dart';
import '../../models/food_item.dart';
import '../../models/meal.dart';
import '../../models/meal_type.dart';
import '../../providers/meal_preference_provider.dart';
import '../../providers/meal_provider.dart';
import '../../providers/settings_provider.dart';

/// A beautiful, expandable meal card showing meal info and food items.
/// Supports favorite toggling (in-memory) and notification icon.
class ExpandableMealCard extends ConsumerStatefulWidget {
  final Meal meal;
  final bool initiallyExpanded;

  const ExpandableMealCard({
    super.key,
    required this.meal,
    this.initiallyExpanded = false,
  });

  @override
  ConsumerState<ExpandableMealCard> createState() => _ExpandableMealCardState();
}

class _ExpandableMealCardState extends ConsumerState<ExpandableMealCard>
    with SingleTickerProviderStateMixin {
  late bool _expanded;
  late AnimationController _chevronCtrl;
  late Animation<double> _chevronAnim;

  @override
  void initState() {
    super.initState();
    _expanded = widget.initiallyExpanded;
    _chevronCtrl = AnimationController(
      vsync: this,
      duration: AppDimensions.animMedium,
      value: _expanded ? 1.0 : 0.0,
    );
    _chevronAnim = Tween<double>(begin: 0, end: 0.5).animate(
      CurvedAnimation(parent: _chevronCtrl, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _chevronCtrl.dispose();
    super.dispose();
  }

  void _toggle() {
    setState(() => _expanded = !_expanded);
    _expanded ? _chevronCtrl.forward() : _chevronCtrl.reverse();
  }

  LinearGradient get _headerGradient => switch (widget.meal.type) {
        MealType.breakfast => AppColors.breakfastGradient,
        MealType.lunch => AppColors.lunchGradient,
        MealType.snacks => AppColors.snacksGradient,
        MealType.dinner => AppColors.dinnerGradient,
      };

  Color get _accentColor => switch (widget.meal.type) {
        MealType.breakfast => AppColors.breakfastColor,
        MealType.lunch => AppColors.lunchColor,
        MealType.snacks => AppColors.snacksColor,
        MealType.dinner => AppColors.dinnerColor,
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final favorites = ref.watch(favoritesProvider);
    final isFav = favorites.contains(widget.meal.id);

    return AnimatedContainer(
      duration: AppDimensions.animMedium,
      curve: Curves.easeInOut,
      decoration: BoxDecoration(
        color: isDark ? AppColors.surfaceVariantDark : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: _expanded
              ? _accentColor.withValues(alpha: 0.4)
              : (isDark ? AppColors.outlineDark : AppColors.outlineLight),
          width: _expanded ? 1.5 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: _accentColor.withValues(alpha: _expanded ? 0.12 : 0.05),
            blurRadius: _expanded ? 20 : 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Gradient Header ─────────────────────────────────────────────
            GestureDetector(
              onTap: _toggle,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                decoration: BoxDecoration(gradient: _headerGradient),
                child: Row(
                  children: [
                    // Meal emoji in circle
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.22),
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Text(
                          widget.meal.type.emoji,
                          style: const TextStyle(fontSize: 22),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),

                    // Name + time
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.meal.type.displayName,
                            style: AppTypography.mealCardTitle.copyWith(
                              color: Colors.white,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              const Icon(
                                Icons.schedule_rounded,
                                color: Colors.white70,
                                size: 12,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                widget.meal.displayTime,
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w400,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    // ── Action Icons ───────────────────────────────────────
                    _HeaderIconBtn(
                      icon: isFav
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      tooltip: isFav ? 'Remove favourite' : 'Add to favourites',
                      onTap: () => ref
                          .read(favoritesProvider.notifier)
                          .toggle(widget.meal.id),
                    ),
                    _HeaderIconBtn(
                      icon: widget.meal.isReminderEnabled
                          ? Icons.notifications_active_rounded
                          : Icons.notifications_off_outlined,
                      tooltip: widget.meal.isReminderEnabled
                          ? 'Turn off this reminder'
                          : 'Turn on this reminder',
                      onTap: () => ref
                          .read(menuNotifierProvider.notifier)
                          .updateMeal(widget.meal.copyWith(
                            isReminderEnabled: !widget.meal.isReminderEnabled,
                          )),
                    ),
                    // Expand chevron
                    RotationTransition(
                      turns: _chevronAnim,
                      child: const _HeaderIconBtn(
                        icon: Icons.keyboard_arrow_down_rounded,
                        tooltip: 'Expand',
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // ── Expandable Body ─────────────────────────────────────────────
            AnimatedSize(
              duration: AppDimensions.animMedium,
              curve: Curves.easeInOut,
              child: _expanded
                  ? _ExpandedBody(meal: widget.meal, accentColor: _accentColor)
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Subwidgets ────────────────────────────────────────────────────────────────

class _HeaderIconBtn extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;

  const _HeaderIconBtn({
    required this.icon,
    required this.tooltip,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(100),
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Icon(icon, color: Colors.white, size: 20),
        ),
      ),
    );
  }
}

class _ExpandedBody extends ConsumerWidget {
  final Meal meal;
  final Color accentColor;

  const _ExpandedBody({required this.meal, required this.accentColor});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final preference = ref.watch(mealPreferenceProvider);
    final dishes = meal.items.dishesFor(preference);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Food Items ────────────────────────────────────────────────────
          if (dishes.isNotEmpty) ...[
            Text(
              'Menu Items',
              style: AppTypography.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                letterSpacing: 0.8,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 10),
            ...dishes.map(
              (item) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      margin: const EdgeInsets.only(right: 10, top: 1),
                      decoration: BoxDecoration(
                        color: item.category == 'Non-Veg'
                            ? AppColors.error
                            : item.category == 'Special'
                                ? AppColors.accent
                                : accentColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    Expanded(
                      child: Text(
                        item.name,
                        style: AppTypography.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurface,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    if (item.description != null)
                      Text(
                        item.description!,
                        style: AppTypography.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: (item.category == 'Non-Veg'
                                ? AppColors.error
                                : item.category == 'Special'
                                    ? AppColors.accent
                                    : AppColors.success)
                            .withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        item.category == 'Non-Veg'
                            ? '🍗 Non-Veg'
                            : item.category == 'Special'
                                ? '⭐ Special'
                                : '🥦 Veg',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: item.category == 'Non-Veg'
                              ? AppColors.error
                              : item.category == 'Special'
                                  ? AppColors.accent
                                  : AppColors.success,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ] else
            _EmptyItems(
              message: meal.items.isEmpty
                  ? 'No menu items yet'
                  : 'No $preference dishes in this meal',
            ),

          // ── Divider ───────────────────────────────────────────────────────
          const SizedBox(height: 12),
          Divider(height: 1, color: theme.colorScheme.outlineVariant),
          const SizedBox(height: 12),

          // ── Quick Nutrition ───────────────────────────────────────────────
          _NutritionRow(items: meal.items),
        ],
      ),
    );
  }
}

class _EmptyItems extends StatelessWidget {
  final String message;

  const _EmptyItems({required this.message});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(Icons.restaurant_menu_outlined,
            size: 20,
            color:
                Theme.of(context).colorScheme.onSurfaceVariant.withValues(alpha: 0.4)),
        const SizedBox(width: 8),
        Text(
          message,
          style: TextStyle(
            color:
                Theme.of(context).colorScheme.onSurfaceVariant.withValues(alpha: 0.6),
            fontStyle: FontStyle.italic,
            fontSize: 13,
          ),
        ),
      ],
    );
  }
}

class _NutritionRow extends ConsumerWidget {
  final List<FoodItem> items;

  const _NutritionRow({required this.items});

  static const _labels = ['Cal', 'Protein', 'Carbs', 'Fat'];
  static const _colors = [
    AppColors.breakfastColor,
    AppColors.primary,
    AppColors.success,
    AppColors.snacksColor,
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final preference = ref.watch(settingsProvider).mealPreference;
    final estimate = NutritionEstimator.estimate(items, preference);
    if (estimate == null) return const SizedBox.shrink();

    String grams(double? value) => '${(value ?? 0).round()} g';
    final values = [
      '${(estimate.calories ?? 0).round()} kcal',
      grams(estimate.proteinGrams),
      grams(estimate.carbsGrams),
      grams(estimate.fatGrams),
    ];
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: List.generate(
        4,
        (i) => Expanded(
          child: _NutritionChip(
            label: _labels[i],
            value: values[i],
            color: _colors[i],
          ),
        ),
      ),
    );
  }
}

class _NutritionChip extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _NutritionChip({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: color,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontSize: 11,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}
