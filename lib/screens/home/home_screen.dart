import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_strings.dart';
import '../../core/theme/app_typography.dart';
import '../../core/services/nutrition_estimator.dart';
import '../../core/utils/date_utils.dart';
import '../../models/meal.dart';
import '../../models/meal_type.dart';
import '../../providers/meal_preference_provider.dart';
import '../../providers/meal_provider.dart';
import '../../providers/service_providers.dart';
import '../../providers/settings_provider.dart';
import '../../routes/app_router.dart';
import '../../widgets/common/section_title.dart';
import '../../widgets/common/stat_card.dart';
import '../../widgets/common/custom_button.dart';
import '../../widgets/meal/expandable_meal_card.dart';

/// MealPulse Home Screen — the primary dashboard.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nextMealAsync   = ref.watch(nextMealProvider);
    final todayMealsAsync = ref.watch(todayMealsProvider);

    final preference = ref.watch(mealPreferenceProvider);
    final upcoming   = nextMealAsync.value;
    // For display only: the stored meal keeps all of its dishes.
    final nextMeal   =
        upcoming?.copyWith(items: upcoming.items.dishesFor(preference));
    final todayMeals = todayMealsAsync.value ?? [];
    final isLoading  = todayMealsAsync.isLoading;
    final hasData    = todayMeals.isNotEmpty;

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          _HomeAppBar(),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                // ── Greeting ────────────────────────────────────────────────
                _GreetingBanner(nextMeal: nextMeal, hasData: hasData),
                const SizedBox(height: 20),

                if (isLoading) ...[
                  const Center(child: CircularProgressIndicator()),
                  const SizedBox(height: 40),
                ] else if (!hasData) ...[
                  // ── No Menu Empty State ──────────────────────────────────
                  _NoMenuImportedCard(
                    onUpload: () => context.go(AppRoutes.upload),
                  ),
                  const SizedBox(height: 40),
                ] else ...[
                  // ── Next Meal Hero Card ────────────────────────────────────
                  _NextMealHeroCard(
                    meal: nextMeal,
                    onMealStarted: () {
                      ref.invalidate(nextMealProvider);
                      ref.invalidate(todayMealsProvider);
                    },
                  ),
                  const SizedBox(height: 24),

                  // ── Quick Actions ──────────────────────────────────────────
                  const _QuickActionsRow(),
                  const SizedBox(height: 28),

                  // ── Today's Meals ──────────────────────────────────────────
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      SectionTitle(title: "Today's Meals"),
                      Consumer(
                        builder: (context, ref, _) {
                          final pref = ref.watch(settingsProvider).mealPreference;
                          return Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              pref == 'Non-Veg' ? '🍗 Non-Veg' : pref == 'Special' ? '⭐ Special' : '🥦 Veg',
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.primary),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Consumer(
                    builder: (context, ref, _) {
                      final pref = ref.watch(settingsProvider).mealPreference;
                      return Wrap(
                        spacing: 8,
                        children: [
                          ChoiceChip(
                            label: const Text('🥦 Veg', style: TextStyle(fontSize: 12)),
                            selected: pref == 'Veg',
                            onSelected: (_) => ref.read(settingsProvider.notifier).setMealPreference('Veg'),
                          ),
                          ChoiceChip(
                            label: const Text('🍗 Non-Veg', style: TextStyle(fontSize: 12)),
                            selected: pref == 'Non-Veg',
                            onSelected: (_) => ref.read(settingsProvider.notifier).setMealPreference('Non-Veg'),
                          ),
                          ChoiceChip(
                            label: const Text('⭐ Special', style: TextStyle(fontSize: 12)),
                            selected: pref == 'Special',
                            onSelected: (_) => ref.read(settingsProvider.notifier).setMealPreference('Special'),
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 12),
                  ...todayMeals.map(
                    (m) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: ExpandableMealCard(
                        key: ValueKey(m.id),
                        meal: m,
                        initiallyExpanded: m.type == MealType.breakfast,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // ── Nutrition Preview ────────────────────────────────────
                  SectionTitle(title: "Today's Nutrition"),
                  const SizedBox(height: 12),
                  const _NutritionGrid(),
                  const SizedBox(height: 28),

                  // ── Summary Card ─────────────────────────────────────────
                  const _TodaySummaryCard(),
                ],

                // Bottom space for FAB + nav bar
                const SizedBox(height: 100),
              ]),
            ),
          ),
        ],
      ),
      floatingActionButton: _UploadFAB(),
    );
  }
}

// ─── App Bar ──────────────────────────────────────────────────────────────────

class _HomeAppBar extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final now = DateTime.now();

    return SliverAppBar(
      floating: true,
      snap: true,
      pinned: false,
      expandedHeight: 0,
      backgroundColor: theme.colorScheme.surface,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleSpacing: 16,
      title: Row(
        children: [
          // Logo mark
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              gradient: AppColors.primaryGradient,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.restaurant_rounded,
                color: Colors.white, size: 20),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppStrings.appName,
                style: AppTypography.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.onSurface,
                  height: 1,
                ),
              ),
              Text(
                '${MealDateUtils.weekdayName(now)}, ${MealDateUtils.formatShort(now)}',
                style: TextStyle(
                  fontSize: 11,
                  color: theme.colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ],
          ),
        ],
      ),
      actions: [
        IconButton(
          icon: const Icon(Icons.search_rounded),
          tooltip: 'Search food',
          onPressed: () => context.push(AppRoutes.search),
        ),
        IconButton(
          icon: const Icon(Icons.settings_outlined),
          tooltip: 'Settings',
          onPressed: () => context.go(AppRoutes.settings),
        ),
        const SizedBox(width: 4),
      ],
    );
  }
}

// ─── Greeting ─────────────────────────────────────────────────────────────────

class _GreetingBanner extends StatelessWidget {
  final Meal? nextMeal;
  final bool hasData;

  const _GreetingBanner({this.nextMeal, required this.hasData});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final greeting = MealDateUtils.greeting();
    final emoji = MealDateUtils.greetingEmoji();

    String subtitle = "Here's your meal plan for today";
    if (!hasData) {
      subtitle = "No meals scheduled for today.";
    } else if (nextMeal == null) {
      subtitle = "All meals finished for today! 🎉";
    } else {
      final day = MealDateUtils.isToday(nextMeal!.scheduledDateTime)
          ? ''
          : 'tomorrow ';
      subtitle =
          "Next: ${nextMeal!.type.displayName} ${day}at ${nextMeal!.displayTime}";
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RichText(
          text: TextSpan(
            children: [
              TextSpan(
                text: '$greeting ',
                style: AppTypography.greeting.copyWith(
                  color: theme.colorScheme.onSurface,
                  fontSize: 24,
                ),
              ),
              TextSpan(
                text: emoji,
                style: const TextStyle(fontSize: 22),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: theme.colorScheme.primaryContainer.withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.info_outline_rounded,
                size: 14,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(width: 8),
              Text(
                subtitle,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ─── Quick Actions ──────────────────────────────────────────────────────────────

class _QuickActionsRow extends StatelessWidget {
  const _QuickActionsRow();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        _QuickAction(
          icon: Icons.search_rounded,
          label: 'Search',
          color: AppColors.primary,
          onTap: () => context.push(AppRoutes.search),
        ),
        _QuickAction(
          icon: Icons.camera_alt_rounded,
          label: 'Scan Menu',
          color: AppColors.accent,
          onTap: () => context.go(AppRoutes.upload),
        ),
        _QuickAction(
          icon: Icons.calendar_month_rounded,
          label: 'Calendar',
          color: AppColors.success,
          onTap: () => context.go(AppRoutes.calendar),
        ),
      ],
    );
  }
}

class _QuickAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _QuickAction({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 24),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: theme.colorScheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Next Meal Hero Card ───────────────────────────────────────────────────────

class _NextMealHeroCard extends StatefulWidget {
  final Meal? meal;

  /// Called once when the countdown reaches zero.
  final VoidCallback onMealStarted;

  const _NextMealHeroCard({this.meal, required this.onMealStarted});

  @override
  State<_NextMealHeroCard> createState() => _NextMealHeroCardState();
}

class _NextMealHeroCardState extends State<_NextMealHeroCard> {
  late Timer _timer;
  Duration _remaining = Duration.zero;

  @override
  void initState() {
    super.initState();
    _updateRemaining();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _updateRemaining());
  }

  void _updateRemaining() {
    if (!mounted) return;
    if (widget.meal == null) return;
    final now = DateTime.now();
    final target = widget.meal!.scheduledDateTime;
    final wasRunning = _remaining > Duration.zero;
    setState(() {
      _remaining = target.isAfter(now) ? target.difference(now) : Duration.zero;
    });
    if (wasRunning && _remaining == Duration.zero) widget.onMealStarted();
  }

  bool get _isTomorrow =>
      !MealDateUtils.isToday(widget.meal!.scheduledDateTime);

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.meal == null) return _NoMealCard();

    final meal = widget.meal!;
    final gradient = switch (meal.type) {
      MealType.breakfast => AppColors.breakfastGradient,
      MealType.lunch => AppColors.lunchGradient,
      MealType.snacks => AppColors.snacksGradient,
      MealType.dinner => AppColors.dinnerGradient,
    };
    final shadowColor = switch (meal.type) {
      MealType.breakfast => AppColors.breakfastColor,
      MealType.lunch => AppColors.lunchColor,
      MealType.snacks => AppColors.snacksColor,
      MealType.dinner => AppColors.dinnerColor,
    };

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: shadowColor.withValues(alpha: 0.35),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        children: [
          // Decorative circles
          Positioned(
            right: -24,
            top: -24,
            child: _Circle(120, 0.08),
          ),
          Positioned(
            right: 50,
            bottom: -32,
            child: _Circle(90, 0.06),
          ),
          Positioned(
            left: -16,
            bottom: 10,
            child: _Circle(60, 0.05),
          ),

          Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Badge + emoji
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(100),
                      ),
                      child: Text(
                        'NEXT MEAL',
                        style: AppTypography.chipLabel.copyWith(
                          color: Colors.white,
                          letterSpacing: 1.5,
                          fontSize: 10,
                        ),
                      ),
                    ),
                    const Spacer(),
                    Text(meal.type.emoji, style: const TextStyle(fontSize: 32)),
                  ],
                ),
                const SizedBox(height: 14),

                // Meal name
                Text(
                  meal.type.displayName,
                  style: AppTypography.textTheme.headlineMedium?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    height: 1,
                  ),
                ),
                const SizedBox(height: 6),

                // Time
                Row(
                  children: [
                    const Icon(Icons.access_time_rounded,
                        color: Colors.white70, size: 14),
                    const SizedBox(width: 4),
                    Text(
                      _isTomorrow
                          ? 'Tomorrow, ${meal.displayTime}'
                          : meal.displayTime,
                      style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 13,
                          fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                // Countdown
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Starts in',
                          style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.7),
                              fontSize: 11,
                              fontWeight: FontWeight.w500),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _remaining == Duration.zero
                              ? 'Starting now!'
                              : _remaining.toCountdown,
                          style: AppTypography.countdownTimer.copyWith(
                            color: Colors.white,
                            fontSize: 34,
                            shadows: [
                              Shadow(
                                  color: Colors.black26, blurRadius: 4),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(width: 12),
                    // Items preview
                    if (meal.items.isNotEmpty)
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              '${meal.items.length} items',
                              style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.7),
                                  fontSize: 11),
                            ),
                            const SizedBox(height: 4),
                            ...meal.items.take(2).map(
                                  (f) => Text(
                                    f.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600),
                                  ),
                                ),
                            if (meal.items.length > 2)
                              Text(
                                '+${meal.items.length - 2} more',
                                style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.7),
                                    fontSize: 11),
                              ),
                          ],
                        ),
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
}

class _Circle extends StatelessWidget {
  final double size;
  final double opacity;
  const _Circle(this.size, this.opacity);

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: opacity),
          shape: BoxShape.circle,
        ),
      );
}

class _NoMealCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: AppColors.splashGradient,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.3),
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
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(100),
                ),
                child: Text(
                  'ALL MEALS DONE',
                  style: AppTypography.chipLabel
                      .copyWith(color: Colors.white, letterSpacing: 1.5),
                ),
              ),
              const Spacer(),
              const Text('🌙', style: TextStyle(fontSize: 28)),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            'Great job today! 🎉',
            style: AppTypography.textTheme.headlineSmall?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'You\'ve tracked all your meals. See you tomorrow!',
            style:
                TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 13),
          ),
        ],
      ),
    );
  }
}

// ─── No Menu Imported Card ────────────────────────────────────────────────────

class _NoMenuImportedCard extends StatelessWidget {
  final VoidCallback onUpload;
  const _NoMenuImportedCard({required this.onUpload});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark
              ? [const Color(0xFF1E3A5F), const Color(0xFF1A2F4A)]
              : [const Color(0xFFEFF6FF), const Color(0xFFDBEAFE)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
      ),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              gradient: AppColors.primaryGradient,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.3),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: const Icon(Icons.upload_file_rounded,
                color: Colors.white, size: 32),
          ),
          const SizedBox(height: 16),
          Text(
            'No Meals Scheduled',
            style: AppTypography.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w700,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Add your meals for today to see your schedule,\n'
            'get smart reminders, and track nutrition.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.primary.withValues(alpha: 0.7),
              fontSize: 13,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 20),
          AppFilledButton(
            label: 'Import Menu',
            icon: Icons.upload_rounded,
            width: 180,
            height: 46,
            onTap: onUpload,
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Expanded(
                child: Divider(
                  color: AppColors.primary.withValues(alpha: 0.2),
                  thickness: 1,
                  endIndent: 12,
                ),
              ),
              Text(
                'OR',
                style: TextStyle(
                  color: AppColors.primary.withValues(alpha: 0.5),
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
              Expanded(
                child: Divider(
                  color: AppColors.primary.withValues(alpha: 0.2),
                  thickness: 1,
                  indent: 12,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          TextButton.icon(
            onPressed: () {
              context.push(
                AppRoutes.dailyMenuEdit,
                extra: {'date': MealDateUtils.toIso(DateTime.now())},
              );
            },
            icon: const Icon(Icons.edit_calendar_rounded, size: 20),
            label: const Text('Create Menu Manually'),
            style: TextButton.styleFrom(
              foregroundColor: AppColors.primary,
              textStyle: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Nutrition Grid ───────────────────────────────────────────────────────────

class _NutritionGrid extends ConsumerWidget {
  const _NutritionGrid();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final meals = ref.watch(todayMealsProvider).value ?? [];
    final preference = ref.watch(settingsProvider).mealPreference;
    final total = NutritionEstimator.estimateDay(meals, preference);

    if (total == null) {
      return Text(
        'No nutrition estimate is available for these dishes.',
        style: AppTypography.textTheme.bodySmall?.copyWith(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      );
    }

    String format(double? value) => (value ?? 0).round().toString();

    final cards = [
      StatCard(
        label: 'Calories',
        value: format(total.calories),
        unit: 'kcal',
        icon: Icons.local_fire_department_rounded,
        color: AppColors.breakfastColor,
      ),
      StatCard(
        label: 'Protein',
        value: format(total.proteinGrams),
        unit: 'g',
        icon: Icons.fitness_center_rounded,
        color: AppColors.primary,
      ),
      StatCard(
        label: 'Carbs',
        value: format(total.carbsGrams),
        unit: 'g',
        icon: Icons.grain_rounded,
        color: AppColors.success,
      ),
      StatCard(
        label: 'Fat',
        value: format(total.fatGrams),
        unit: 'g',
        icon: Icons.opacity_rounded,
        color: AppColors.snacksColor,
      ),
    ];

    // Rows size themselves to the cards. A grid with a fixed aspect ratio
    // overflowed on narrow phones and with large text.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < cards.length; i += 2) ...[
          Row(
            children: [
              Expanded(child: cards[i]),
              const SizedBox(width: 12),
              Expanded(child: cards[i + 1]),
            ],
          ),
          const SizedBox(height: 12),
        ],
        Text(
          'Estimate for a typical $preference plate at each meal.',
          style: AppTypography.textTheme.bodySmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

// ─── Today Summary ────────────────────────────────────────────────────────────

class _TodaySummaryCard extends ConsumerWidget {
  const _TodaySummaryCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final meals = ref.watch(todayMealsProvider).value ?? [];
    final settings = ref.watch(settingsProvider);
    // Async: fetch last import date from storage
    final storage = ref.watch(storageServiceProvider);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? AppColors.surfaceVariantDark : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark ? AppColors.outlineDark : AppColors.outlineLight,
        ),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.primaryContainer,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.summarize_rounded,
                    color: AppColors.primary, size: 18),
              ),
              const SizedBox(width: 10),
              Text(
                "Today's Summary",
                style: AppTypography.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.onSurface,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _SummaryItem(
                  icon: Icons.restaurant_rounded,
                  label: 'Meals Today',
                  value: meals.isEmpty ? '4' : '${meals.length}',
                  color: AppColors.primary,
                ),
              ),
              Container(width: 1, height: 48, color: theme.colorScheme.outlineVariant),
              Expanded(
                child: FutureBuilder<DateTime?>(
                  future: storage.getLastImportDate(),
                  builder: (ctx, snap) {
                    final dt = snap.data;
                    final label = dt != null
                        ? MealDateUtils.monthYear(dt)
                        : 'Not yet';
                    return _SummaryItem(
                      icon: Icons.file_present_rounded,
                      label: 'Imported Menu',
                      value: label,
                      color: AppColors.success,
                    );
                  },
                ),
              ),
              Container(width: 1, height: 48, color: theme.colorScheme.outlineVariant),
              Expanded(
                child: _SummaryItem(
                  icon: settings.notificationsEnabled
                      ? Icons.notifications_active_rounded
                      : Icons.notifications_off_outlined,
                  label: 'Reminders',
                  value: settings.notificationsEnabled ? 'On' : 'Off',
                  color: settings.notificationsEnabled ? AppColors.accent : AppColors.error,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SummaryItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;

  const _SummaryItem({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Icon(icon, color: color, size: 22),
        const SizedBox(height: 6),
        Text(
          value,
          style: TextStyle(
            color: theme.colorScheme.onSurface,
            fontWeight: FontWeight.w700,
            fontSize: 13,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(
            color: theme.colorScheme.onSurfaceVariant,
            fontSize: 10,
            fontWeight: FontWeight.w400,
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

// ─── FAB ──────────────────────────────────────────────────────────────────────

class _UploadFAB extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return FloatingActionButton.extended(
      heroTag: 'home_fab',
      onPressed: () => context.go(AppRoutes.upload),
      backgroundColor: AppColors.primary,
      foregroundColor: Colors.white,
      elevation: 4,
      icon: const Icon(Icons.add_rounded),
      label: Text(
        'Upload Menu',
        style: AppTypography.textTheme.labelLarge?.copyWith(
          color: Colors.white,
          fontWeight: FontWeight.w600,
        ),
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    );
  }
}

// Extension used for countdown display
extension _DurationCountdown on Duration {
  String get toCountdown {
    if (isNegative) return '00:00:00';
    final h = inHours.toString().padLeft(2, '0');
    final m = (inMinutes % 60).toString().padLeft(2, '0');
    final s = (inSeconds % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }
}
