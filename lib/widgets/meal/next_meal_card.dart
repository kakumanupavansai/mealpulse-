import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimensions.dart';
import '../../core/theme/app_typography.dart';
import '../../models/meal.dart';
import '../../models/meal_type.dart';

/// The prominent "Next Meal" card shown at the top of the Home screen.
/// Displays the upcoming meal with a large gradient banner and countdown.
class NextMealCard extends StatelessWidget {
  final Meal? nextMeal;
  final String countdownText;

  const NextMealCard({
    super.key,
    this.nextMeal,
    this.countdownText = '--:--:--',
  });

  @override
  Widget build(BuildContext context) {
    if (nextMeal == null) return _NoNextMealCard();

    final meal = nextMeal!;
    final gradient = switch (meal.type) {
      MealType.breakfast => AppColors.breakfastGradient,
      MealType.lunch => AppColors.lunchGradient,
      MealType.snacks => AppColors.snacksGradient,
      MealType.dinner => AppColors.dinnerGradient,
    };

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: BorderRadius.circular(AppDimensions.radiusXXL),
        boxShadow: [
          BoxShadow(
            color: _shadowColor(meal.type).withValues(alpha: 0.3),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        children: [
          // ── Decorative Circles ─────────────────────────────────────────
          Positioned(
            right: -20,
            top: -20,
            child: Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.08),
                shape: BoxShape.circle,
              ),
            ),
          ),
          Positioned(
            right: 40,
            bottom: -30,
            child: Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.06),
                shape: BoxShape.circle,
              ),
            ),
          ),

          // ── Content ───────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.all(AppDimensions.spaceXXL),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppDimensions.spaceMD,
                        vertical: AppDimensions.spaceXS,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius:
                            BorderRadius.circular(AppDimensions.radiusFull),
                      ),
                      child: Text(
                        'NEXT MEAL',
                        style: AppTypography.chipLabel.copyWith(
                          color: Colors.white,
                          letterSpacing: 1.2,
                        ),
                      ),
                    ),
                    const Spacer(),
                    Text(
                      meal.type.emoji,
                      style: const TextStyle(fontSize: 28),
                    ),
                  ],
                ),
                const SizedBox(height: AppDimensions.spaceLG),
                Text(
                  meal.type.displayName,
                  style: AppTypography.textTheme.headlineMedium?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: AppDimensions.spaceXS),
                Row(
                  children: [
                    const Icon(
                      Icons.access_time_rounded,
                      color: Colors.white70,
                      size: AppDimensions.iconSM,
                    ),
                    const SizedBox(width: AppDimensions.spaceXS),
                    Text(
                      meal.displayTime,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.85),
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppDimensions.spaceXL),

                // ── Countdown ─────────────────────────────────────────────
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Starts in',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.75),
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: AppDimensions.spaceXXS),
                        Text(
                          countdownText,
                          style: AppTypography.countdownTimer.copyWith(
                            color: Colors.white,
                            shadows: [
                              Shadow(
                                color: Colors.black.withValues(alpha: 0.15),
                                blurRadius: 4,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (meal.items.isNotEmpty)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '${meal.items.length} items',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.75),
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: AppDimensions.spaceXXS),
                          Text(
                            meal.items
                                .take(2)
                                .map((e) => e.name)
                                .join(', '),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                            textAlign: TextAlign.end,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Color _shadowColor(MealType type) => switch (type) {
        MealType.breakfast => AppColors.breakfastColor,
        MealType.lunch => AppColors.lunchColor,
        MealType.snacks => AppColors.snacksColor,
        MealType.dinner => AppColors.dinnerColor,
      };
}

class _NoNextMealCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppDimensions.spaceXXL),
      decoration: BoxDecoration(
        gradient: AppColors.splashGradient,
        borderRadius: BorderRadius.circular(AppDimensions.radiusXXL),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.25),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppDimensions.spaceMD,
                  vertical: AppDimensions.spaceXS,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(AppDimensions.radiusFull),
                ),
                child: Text(
                  'NEXT MEAL',
                  style: AppTypography.chipLabel.copyWith(
                    color: Colors.white,
                    letterSpacing: 1.2,
                  ),
                ),
              ),
              const Spacer(),
              const Text('🍽️', style: TextStyle(fontSize: 28)),
            ],
          ),
          const SizedBox(height: AppDimensions.spaceLG),
          Text(
            'No Menu Imported',
            style: AppTypography.textTheme.headlineSmall?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppDimensions.spaceXS),
          Text(
            'Tap Upload to import your hostel menu and start getting meal reminders.',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.80),
              fontSize: 13,
            ),
          ),
          const SizedBox(height: AppDimensions.spaceXL),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppDimensions.spaceXL,
              vertical: AppDimensions.spaceMD,
            ),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
            ),
            child: Text(
              'Import Menu →',
              style: TextStyle(
                color: AppColors.primary,
                fontWeight: FontWeight.w700,
                fontSize: 14,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
