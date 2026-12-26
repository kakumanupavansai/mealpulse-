import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimensions.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/date_utils.dart';
import '../../models/daily_menu.dart';
import '../../models/meal.dart';
import '../../models/meal_type.dart';
import '../../providers/meal_preference_provider.dart';
import '../../providers/meal_provider.dart';
import 'package:go_router/go_router.dart';
import '../../routes/app_router.dart';

/// Calendar screen with a monthly grid and bottom-sheet day detail.
class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  late DateTime _focusedMonth;
  late DateTime _selectedDate;

  static const _weekLabels = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];

  @override
  void initState() {
    super.initState();
    _focusedMonth = MealDateUtils.today;
    _selectedDate = MealDateUtils.today;
  }

  void _prevMonth() {
    final next = DateTime(_focusedMonth.year, _focusedMonth.month - 1);
    setState(() => _focusedMonth = next);
    ref.read(calendarMonthProvider.notifier).state = next;
  }
  
  void _nextMonth() {
    final next = DateTime(_focusedMonth.year, _focusedMonth.month + 1);
    setState(() => _focusedMonth = next);
    ref.read(calendarMonthProvider.notifier).state = next;
  }

  void _onDayTap(DateTime date, Map<String, DailyMenu> menus) {
    setState(() => _selectedDate = date);
    ref.read(selectedDateProvider.notifier).state = date;
    final iso = MealDateUtils.toIso(date);
    final menu = menus[iso];
    _showDaySheet(date, menu);
  }

  void _showDaySheet(DateTime date, DailyMenu? menu) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _DayBottomSheet(date: date, menu: menu),
    );
  }

  @override
  Widget build(BuildContext context) {
    // FutureProvider — fall back to empty map while loading
    final menus = ref.watch(monthlyMenuProvider).value ?? {};
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final leading = MealDateUtils.leadingDaysForMonth(_focusedMonth);
    final days = MealDateUtils.daysOfMonth(_focusedMonth);
    final trailing = MealDateUtils.trailingDaysForMonth(_focusedMonth);
    final cells = [...leading, ...days, ...trailing];

    return Scaffold(
      appBar: AppBar(
        title: Text('Meal Calendar',
            style: AppTypography.textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.w700)),
        centerTitle: false,
        actions: [
          IconButton(
            onPressed: () {
              final today = MealDateUtils.today;
              setState(() {
                _focusedMonth = today;
                _selectedDate = today;
              });
              ref.read(calendarMonthProvider.notifier).state = today;
              ref.read(selectedDateProvider.notifier).state = today;
            },
            icon: const Icon(Icons.today_rounded),
            tooltip: 'Go to today',
          ),
        ],
      ),
      body: Column(
        children: [
          // ── Month Header ─────────────────────────────────────────────────
          _MonthNavRow(
            month: _focusedMonth,
            onPrev: _prevMonth,
            onNext: _nextMonth,
          ),

          // ── Weekday row ───────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: _weekLabels.map((d) => Expanded(
                child: Center(
                  child: Text(
                    d,
                    style: AppTypography.calendarDayHeader.copyWith(
                      color: d == 'Sun'
                          ? AppColors.error
                          : theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              )).toList(),
            ),
          ),

          const Divider(height: 1),

          // ── Grid ─────────────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              child: GridView.builder(
                key: ValueKey(_focusedMonth.toIso8601String()),
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 7,
                  childAspectRatio: 1.0,
                  mainAxisSpacing: 2,
                  crossAxisSpacing: 2,
                ),
                itemCount: cells.length,
                itemBuilder: (ctx, i) {
                  final date = cells[i];
                  final isCurrent = date.month == _focusedMonth.month;
                  final isToday = MealDateUtils.isToday(date);
                  final isSelected = MealDateUtils.isSameDay(date, _selectedDate);
                  final iso = MealDateUtils.toIso(date);
                  final hasMeals = menus.containsKey(iso) && isCurrent;
                  final isSunday = date.weekday == DateTime.sunday;

                  return _CalendarDayTile(
                    date: date,
                    isCurrent: isCurrent,
                    isToday: isToday,
                    isSelected: isSelected,
                    hasMeals: hasMeals,
                    isSunday: isSunday,
                    onTap: isCurrent ? () => _onDayTap(date, menus) : null,
                  );
                },
              ),
            ),
          ),

          const Divider(height: AppDimensions.spaceXXL),

          // ── Legend ───────────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                _Legend(color: AppColors.primary, label: 'Today'),
                const SizedBox(width: 16),
                _Legend(color: AppColors.accent, label: 'Has Menu'),
                const SizedBox(width: 16),
                _Legend(color: AppColors.primaryContainer, label: 'Selected'),
                const SizedBox(width: 16),
                _Legend(color: AppColors.successContainer, label: 'Sunday Special'),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // ── Hint ─────────────────────────────────────────────────────────
          Text(
            'Tap any date to see its meals',
            style: TextStyle(
              color: theme.colorScheme.onSurfaceVariant,
              fontSize: 12,
            ),
          ),

          const SizedBox(height: AppDimensions.bottomNavHeight),
        ],
      ),
    );
  }
}

// ─── Month Navigation Row ──────────────────────────────────────────────────────

class _MonthNavRow extends StatelessWidget {
  final DateTime month;
  final VoidCallback onPrev;
  final VoidCallback onNext;

  const _MonthNavRow({required this.month, required this.onPrev, required this.onNext});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Text(
              MealDateUtils.monthYear(month),
              style: AppTypography.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: theme.colorScheme.onSurface,
              ),
            ),
          ),
          _NavBtn(icon: Icons.chevron_left_rounded, onTap: onPrev),
          const SizedBox(width: 8),
          _NavBtn(icon: Icons.chevron_right_rounded, onTap: onNext),
        ],
      ),
    );
  }
}

class _NavBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const _NavBtn({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Icon(icon, size: 22),
        ),
      ),
    );
  }
}

// ─── Calendar Day Tile ────────────────────────────────────────────────────────

class _CalendarDayTile extends StatelessWidget {
  final DateTime date;
  final bool isCurrent;
  final bool isToday;
  final bool isSelected;
  final bool hasMeals;
  final bool isSunday;
  final VoidCallback? onTap;

  const _CalendarDayTile({
    required this.date,
    required this.isCurrent,
    required this.isToday,
    required this.isSelected,
    required this.hasMeals,
    required this.isSunday,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Color? bg;
    Color textColor;
    FontWeight fontWeight;

    if (isSelected && isToday) {
      bg = AppColors.primary;
      textColor = Colors.white;
      fontWeight = FontWeight.w700;
    } else if (isSelected) {
      bg = AppColors.primaryContainer;
      textColor = AppColors.primaryDark;
      fontWeight = FontWeight.w700;
    } else if (isToday) {
      bg = AppColors.primary;
      textColor = Colors.white;
      fontWeight = FontWeight.w700;
    } else if (isSunday && isCurrent) {
      bg = AppColors.successContainer.withValues(alpha: 0.5);
      textColor = AppColors.success;
      fontWeight = FontWeight.w600;
    } else {
      bg = null;
      textColor = isCurrent
          ? theme.colorScheme.onSurface
          : theme.colorScheme.onSurface.withValues(alpha: 0.2);
      fontWeight = FontWeight.w400;
    }

    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Text(
              '${date.day}',
              style: TextStyle(
                color: textColor,
                fontWeight: fontWeight,
                fontSize: 13,
              ),
            ),
            if (hasMeals && !isSelected && !isToday)
              Positioned(
                bottom: 3,
                child: Container(
                  width: 4,
                  height: 4,
                  decoration: const BoxDecoration(
                    color: AppColors.accent,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ─── Legend ───────────────────────────────────────────────────────────────────

class _Legend extends StatelessWidget {
  final Color color;
  final String label;
  const _Legend({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(label,
            style: TextStyle(
                fontSize: 10,
                color: Theme.of(context).colorScheme.onSurfaceVariant)),
      ],
    );
  }
}

// ─── Day Bottom Sheet ──────────────────────────────────────────────────────────

class _DayBottomSheet extends StatelessWidget {
  final DateTime date;
  final DailyMenu? menu;

  const _DayBottomSheet({required this.date, this.menu});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final meals = menu?.meals ?? [];
    final specialNote = menu?.specialNote;

    return DraggableScrollableSheet(
      initialChildSize: 0.55,
      minChildSize: 0.4,
      maxChildSize: 0.92,
      builder: (_, controller) => Container(
        decoration: BoxDecoration(
          color: isDark ? AppColors.surfaceDark : Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.15),
              blurRadius: 24,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: Column(
          children: [
            // Handle
            Container(
              margin: const EdgeInsets.only(top: 12, bottom: 8),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: theme.colorScheme.outlineVariant,
                borderRadius: BorderRadius.circular(2),
              ),
            ),

            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
              child: Row(
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        MealDateUtils.weekdayName(date),
                        style: AppTypography.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                      Text(
                        MealDateUtils.formatFull(date),
                        style: TextStyle(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  if (meals.isNotEmpty)
                    IconButton(
                      icon: const Icon(Icons.edit_calendar_rounded, size: 20),
                      color: theme.colorScheme.primary,
                      tooltip: 'Edit Menu',
                      onPressed: () {
                        context.pop(); // close bottom sheet
                        context.push(AppRoutes.dailyMenuEdit, extra: {'date': MealDateUtils.toIso(date)});
                      },
                    ),
                  if (MealDateUtils.isToday(date))
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 5),
                      decoration: BoxDecoration(
                        color: AppColors.primaryContainer,
                        borderRadius: BorderRadius.circular(100),
                      ),
                      child: Text(
                        'Today',
                        style: TextStyle(
                          color: AppColors.primary,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ),
            ),

            if (specialNote != null)
              Container(
                margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                padding: const EdgeInsets.symmetric(
                    horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.successContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Text('🎉', style: TextStyle(fontSize: 16)),
                    const SizedBox(width: 8),
                    Text(
                      specialNote,
                      style: TextStyle(
                        color: AppColors.success,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),

            const SizedBox(height: 12),
            const Divider(height: 1),

            // Meals list
            Expanded(
              child: meals.isEmpty
                  ? _NoMealsState(date: date)
                  : ListView.separated(
                      controller: controller,
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 80),
                      itemCount: meals.length,
                      separatorBuilder: (_, __) =>
                          const SizedBox(height: 10),
                      itemBuilder: (_, i) =>
                          _SheetMealRow(meal: meals[i]),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SheetMealRow extends ConsumerWidget {
  final Meal meal;
  const _SheetMealRow({required this.meal});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final preference = ref.watch(mealPreferenceProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final accent = switch (meal.type) {
      MealType.breakfast => AppColors.breakfastColor,
      MealType.lunch => AppColors.lunchColor,
      MealType.snacks => AppColors.snacksColor,
      MealType.dinner => AppColors.dinnerColor,
    };

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? AppColors.surfaceVariantDark : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? AppColors.outlineDark : AppColors.outlineLight,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Center(
              child: Text(meal.type.emoji, style: const TextStyle(fontSize: 22)),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  meal.type.displayName,
                  style: AppTypography.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
                Text(
                  meal.displayTime,
                  style: TextStyle(
                    color: accent,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: meal.items
                      .dishesFor(preference)
                      .map(
                        (f) => Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: (f.category == 'Non-Veg'
                                    ? AppColors.error
                                    : f.category == 'Special'
                                        ? AppColors.accent
                                        : accent)
                                .withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(100),
                          ),
                          child: Text(
                            '${f.category == 'Non-Veg' ? '🍗 ' : f.category == 'Special' ? '⭐ ' : '🥦 '}${f.name}',
                            style: TextStyle(
                              color: f.category == 'Non-Veg'
                                  ? AppColors.error
                                  : f.category == 'Special'
                                      ? AppColors.accent
                                      : accent,
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      )
                      .toList(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NoMealsState extends StatelessWidget {
  final DateTime date;
  const _NoMealsState({required this.date});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.no_meals_rounded,
              size: 48,
              color: Theme.of(context)
                  .colorScheme
                  .onSurfaceVariant
                  .withValues(alpha: 0.3)),
          const SizedBox(height: 12),
          Text(
            'No menu found for this date.',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 20),
          TextButton.icon(
            onPressed: () {
              context.pop();
              context.push(AppRoutes.dailyMenuEdit, extra: {'date': MealDateUtils.toIso(date)});
            },
            icon: const Icon(Icons.add_rounded, size: 20),
            label: const Text('Create Menu'),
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
