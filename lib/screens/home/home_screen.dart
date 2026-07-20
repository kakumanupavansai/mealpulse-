import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimensions.dart';
import '../../core/constants/app_strings.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/date_utils.dart';
import '../../core/utils/time_utils.dart';
import '../../models/meal.dart';
import '../../models/meal_type.dart';
import '../../providers/meal_provider.dart';
import '../../providers/service_providers.dart';
import '../../providers/settings_provider.dart';
import '../../routes/app_router.dart';
import '../../widgets/common/section_title.dart';
import '../../widgets/common/stat_card.dart';
import '../../widgets/meal/expandable_meal_card.dart';

/// MealPulse Home Screen — the primary dashboard.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // FutureProvider — use .value for non-null or fall through to null
    final nextMealAsync   = ref.watch(nextMealProvider);
    final todayMealsAsync = ref.watch(todayMealsProvider);

    final nextMeal   = nextMealAsync.value;
    final todayMeals = todayMealsAsync.value ?? [];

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
                _GreetingBanner(),
                const SizedBox(height: 20),

                // ── Next Meal Hero Card ──────────────────────────────────────
                _NextMealHeroCard(meal: nextMeal),
                const SizedBox(height: 28),

                // ── Today's Meals ────────────────────────────────────────────
                SectionTitle(title: "Today's Meals"),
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

                // ── Nutrition Preview ────────────────────────────────────────
                SectionTitle(title: "Today's Nutrition"),
                const SizedBox(height: 12),
                const _NutritionGrid(),
                const SizedBox(height: 28),

                // ── Summary Card ─────────────────────────────────────────────
                const _TodaySummaryCard(),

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
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final greeting = MealDateUtils.greeting();
    final emoji = MealDateUtils.greetingEmoji();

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
        const SizedBox(height: 4),
        Text(
          'Here\'s your meal plan for today',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

// ─── Next Meal Hero Card ───────────────────────────────────────────────────────

class _NextMealHeroCard extends StatefulWidget {
  final Meal? meal;
  const _NextMealHeroCard({this.meal});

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
    final target = DateTime(
        now.year, now.month, now.day, widget.meal!.hour, widget.meal!.minute);
    setState(() {
      _remaining = target.isAfter(now) ? target.difference(now) : Duration.zero;
    });
  }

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
            color: shadowColor.withOpacity(0.35),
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
                        color: Colors.white.withOpacity(0.22),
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
                      meal.displayTime,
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
                              color: Colors.white.withOpacity(0.7),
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
                    const Spacer(),
                    // Items preview
                    if (meal.items.isNotEmpty)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '${meal.items.length} items',
                            style: TextStyle(
                                color: Colors.white.withOpacity(0.7),
                                fontSize: 11),
                          ),
                          const SizedBox(height: 4),
                          ...meal.items.take(2).map(
                                (f) => Text(
                                  f.name,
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
                                  color: Colors.white.withOpacity(0.7),
                                  fontSize: 11),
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
          color: Colors.white.withOpacity(opacity),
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
            color: AppColors.primary.withOpacity(0.3),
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
                  color: Colors.white.withOpacity(0.2),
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
                TextStyle(color: Colors.white.withOpacity(0.8), fontSize: 13),
          ),
        ],
      ),
    );
  }
}

// ─── Nutrition Grid ───────────────────────────────────────────────────────────

/// Per-meal estimated nutrition (calories, protein g, carbs g, fat g).
const Map<MealType, List<int>> _kNutrition = {
  MealType.breakfast: [350, 12, 55, 8],
  MealType.lunch:     [650, 22, 85, 18],
  MealType.snacks:    [210, 5,  28, 9],
  MealType.dinner:    [520, 18, 72, 12],
};

class _NutritionGrid extends ConsumerWidget {
  const _NutritionGrid();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final meals = ref.watch(todayMealsProvider).value ?? [];

    // Aggregate nutrition from meals that actually have items
    int totalCal = 0, totalProt = 0, totalCarbs = 0, totalFat = 0;
    for (final m in meals) {
      if (m.items.isEmpty) continue;
      final n = _kNutrition[m.type]!;
      totalCal   += n[0];
      totalProt  += n[1];
      totalCarbs += n[2];
      totalFat   += n[3];
    }
    // Fall back to full-day estimate when no live data
    if (totalCal == 0) {
      totalCal = 1730; totalProt = 57; totalCarbs = 240; totalFat = 47;
    }

    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: 1.4,
      children: [
        StatCard(
          label: 'Calories',
          value: '$totalCal',
          unit: 'kcal',
          icon: Icons.local_fire_department_rounded,
          color: AppColors.breakfastColor,
        ),
        StatCard(
          label: 'Protein',
          value: '$totalProt',
          unit: 'g',
          icon: Icons.fitness_center_rounded,
          color: AppColors.primary,
        ),
        StatCard(
          label: 'Carbs',
          value: '$totalCarbs',
          unit: 'g',
          icon: Icons.grain_rounded,
          color: AppColors.success,
        ),
        StatCard(
          label: 'Fat',
          value: '$totalFat',
          unit: 'g',
          icon: Icons.opacity_rounded,
          color: AppColors.snacksColor,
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
                  color: Colors.black.withOpacity(0.04),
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
