import 'dart:developer' as dev;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/date_utils.dart';
import '../../models/daily_menu.dart';
import '../../models/meal_type.dart';
import '../../providers/meal_provider.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/common/custom_button.dart';

class OcrReviewScreen extends ConsumerStatefulWidget {
  final List<DailyMenu> parsedMenus;

  const OcrReviewScreen({super.key, required this.parsedMenus});

  @override
  ConsumerState<OcrReviewScreen> createState() => _OcrReviewScreenState();
}

class _OcrReviewScreenState extends ConsumerState<OcrReviewScreen> {
  late List<bool> _selected;
  bool _isSaving = false;
  Map<String, DailyMenu> _existingMenus = {};
  bool _isLoadingExisting = true;

  @override
  void initState() {
    super.initState();
    _selected = List<bool>.filled(widget.parsedMenus.length, true);
    _loadExistingMenus();
  }

  Future<void> _loadExistingMenus() async {
    final notifier = ref.read(menuNotifierProvider.notifier);
    final map = <String, DailyMenu>{};
    for (final menu in widget.parsedMenus) {
      final existing = await notifier.getDailyMenu(menu.date);
      if (existing != null) {
        map[menu.date] = existing;
      }
    }
    if (mounted) {
      setState(() {
        _existingMenus = map;
        _isLoadingExisting = false;
      });
    }
  }

  void _toggleAll(bool value) {
    setState(() {
      for (int i = 0; i < _selected.length; i++) {
        _selected[i] = value;
      }
    });
  }

  Future<void> _handleSave() async {
    final selectedMenus = <DailyMenu>[];
    for (int i = 0; i < widget.parsedMenus.length; i++) {
      if (_selected[i]) {
        selectedMenus.add(widget.parsedMenus[i]);
      }
    }

    if (selectedMenus.isEmpty) {
      _showSnackBar('No dates selected for import.', isError: true);
      return;
    }

    // Validation (Step 8): Check if meals are empty or incomplete
    int totalItems = 0;
    for (final m in selectedMenus) {
      for (final meal in m.meals) {
        totalItems += meal.items.length;
      }
    }

    if (totalItems < selectedMenus.length * 2 && mounted) {
      final proceed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Incomplete Menu Data Warning'),
          content: const Text(
            'Menu dates were detected, but some meal data could not be read correctly. Please review the detected menu before importing.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Review Again'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Import Anyway'),
            ),
          ],
        ),
      );
      if (proceed != true) return;
    }

    setState(() => _isSaving = true);

    try {
      final notifier = ref.read(menuNotifierProvider.notifier);
      final existingDates = selectedMenus.where((m) => _existingMenus.containsKey(m.date)).map((e) => e.date).toList();

      List<DailyMenu> menusToSave = List.from(selectedMenus);

      if (existingDates.isNotEmpty && mounted) {
        final action = await _showCollisionDialog(existingDates);
        if (action == null || action == _CollisionAction.cancel) {
          setState(() => _isSaving = false);
          return;
        }

        if (action == _CollisionAction.skip) {
          menusToSave.removeWhere((m) => existingDates.contains(m.date));
          if (menusToSave.isEmpty) {
            setState(() => _isSaving = false);
            _showSnackBar('All selected dates were skipped. Nothing imported.');
            return;
          }
        } else if (action == _CollisionAction.merge) {
          for (int i = 0; i < menusToSave.length; i++) {
            final menu = menusToSave[i];
            if (existingDates.contains(menu.date)) {
              final existing = _existingMenus[menu.date]!;
              final mergedMeals = List.of(existing.meals);
              
              for (final importedMeal in menu.meals) {
                final hasType = mergedMeals.any((m) => m.type == importedMeal.type);
                if (!hasType) {
                  mergedMeals.add(importedMeal);
                }
              }
              menusToSave[i] = existing.copyWith(meals: mergedMeals);
            }
          }
        }
      }

      for (final menu in menusToSave) {
        await notifier.saveMenu(menu);
      }

      await ref.read(uploadStateProvider.notifier).setSuccess(menusToSave);
      
      final userSettings = ref.read(settingsProvider);
      if (!userSettings.hasSelectedPreference && mounted) {
        await _promptMealPreference();
      }

      if (mounted) {
        _showSnackBar('Successfully imported ${menusToSave.length} days!');
        context.pop();
      }
    } catch (e, st) {
      dev.log('Error saving OCR menus: $e', error: e, stackTrace: st);
      _showSnackBar('Failed to save menus: $e', isError: true);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _promptMealPreference() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      isDismissible: false,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Which meal type do you prefer?',
              style: AppTypography.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              'MealPulse will primarily display items from your preferred category, while keeping all menu options accessible.',
              style: AppTypography.textTheme.bodyMedium?.copyWith(color: AppColors.onSurfaceVariantLight),
            ),
            const SizedBox(height: 20),
            _PrefOptionTile(
              emoji: '🥦',
              title: 'Veg',
              subtitle: 'Vegetarian meals & items',
              onTap: () => Navigator.pop(ctx, 'Veg'),
            ),
            const SizedBox(height: 10),
            _PrefOptionTile(
              emoji: '🍗',
              title: 'Non-Veg',
              subtitle: 'Non-Vegetarian items',
              onTap: () => Navigator.pop(ctx, 'Non-Veg'),
            ),
            const SizedBox(height: 10),
            _PrefOptionTile(
              emoji: '⭐',
              title: 'Special',
              subtitle: 'Special hostel menu items',
              onTap: () => Navigator.pop(ctx, 'Special'),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );

    if (choice != null) {
      await ref.read(settingsProvider.notifier).setMealPreference(choice);
    }
  }

  Future<_CollisionAction?> _showCollisionDialog(List<String> dates) {
    return showDialog<_CollisionAction>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return AlertDialog(
          title: const Text('Existing Menus Found'),
          content: Text('${dates.length} of the selected dates already have menus saved. How would you like to proceed?'),
          actionsAlignment: MainAxisAlignment.end,
          actionsOverflowAlignment: OverflowBarAlignment.end,
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, _CollisionAction.cancel),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, _CollisionAction.skip),
              child: const Text('Skip Existing'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, _CollisionAction.merge),
              child: const Text('Merge Missing Meals'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, _CollisionAction.replace),
              style: FilledButton.styleFrom(backgroundColor: AppColors.error),
              child: const Text('Replace All'),
            ),
          ],
        );
      },
    );
  }

  void _showSnackBar(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? AppColors.error : AppColors.success,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final allSelected = _selected.every((b) => b);

    int countBreakfast = 0;
    int countLunch = 0;
    int countSnacks = 0;
    int countDinner = 0;

    for (final menu in widget.parsedMenus) {
      if (menu.meals.any((m) => m.type == MealType.breakfast)) countBreakfast++;
      if (menu.meals.any((m) => m.type == MealType.lunch)) countLunch++;
      if (menu.meals.any((m) => m.type == MealType.snacks)) countSnacks++;
      if (menu.meals.any((m) => m.type == MealType.dinner)) countDinner++;
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Review Import',
          style: AppTypography.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
        ),
      ),
      body: _isLoadingExisting
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Container(
                  margin: const EdgeInsets.all(16.0),
                  padding: const EdgeInsets.all(16.0),
                  decoration: BoxDecoration(
                    color: AppColors.primaryContainer,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Monthly Import Summary', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold, color: AppColors.primary)),
                      const SizedBox(height: 8),
                      Text('Detected: ${widget.parsedMenus.length} Days'),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Breakfast: $countBreakfast'),
                          Text('Lunch: $countLunch'),
                        ],
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Snacks: $countSnacks'),
                          Text('Dinner: $countDinner'),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text('Duplicate Dates: ${_existingMenus.length}', style: TextStyle(color: _existingMenus.isNotEmpty ? AppColors.error : null, fontWeight: _existingMenus.isNotEmpty ? FontWeight.bold : null)),
                    ],
                  ),
                ),
                CheckboxListTile(
                  title: const Text('Select All', style: TextStyle(fontWeight: FontWeight.bold)),
                  value: allSelected,
                  onChanged: (val) => _toggleAll(val ?? false),
                  controlAffinity: ListTileControlAffinity.leading,
                ),
                const Divider(),
                Expanded(
                  child: ListView.builder(
                    itemCount: widget.parsedMenus.length,
                    itemBuilder: (context, index) {
                      final menu = widget.parsedMenus[index];
                      final dt = MealDateUtils.fromIso(menu.date);
                      final isDuplicate = _existingMenus.containsKey(menu.date);
                      
                      return Card(
                        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(color: isDuplicate ? AppColors.error.withValues(alpha: 0.5) : Colors.grey.withValues(alpha: 0.2)),
                        ),
                        child: ExpansionTile(
                          leading: Checkbox(
                            value: _selected[index],
                            onChanged: (val) {
                              setState(() {
                                _selected[index] = val ?? false;
                              });
                            },
                          ),
                          title: Text(
                            MealDateUtils.formatFull(dt),
                            style: TextStyle(fontWeight: FontWeight.bold, color: isDuplicate ? AppColors.error : null),
                          ),
                          subtitle: Text(
                            menu.meals.map((m) => m.type.displayName).join(' • '),
                            style: theme.textTheme.bodySmall,
                          ),
                          children: menu.meals.map((meal) {
                            final vegItems = meal.items.where((i) => i.category == 'Veg').toList();
                            final nonVegItems = meal.items.where((i) => i.category == 'Non-Veg').toList();
                            final specialItems = meal.items.where((i) => i.category == 'Special').toList();

                            return Container(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                              margin: const EdgeInsets.only(bottom: 6),
                              decoration: BoxDecoration(
                                color: Theme.of(context).colorScheme.surfaceContainerLowest,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${meal.type.emoji} ${meal.type.displayName}',
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                  ),
                                  if (vegItems.isNotEmpty)
                                    Padding(
                                      padding: const EdgeInsets.only(left: 8.0, top: 4.0),
                                      child: Text('🥦 Veg: ${vegItems.map((i) => i.name).join(', ')}', style: const TextStyle(fontSize: 12)),
                                    ),
                                  if (nonVegItems.isNotEmpty)
                                    Padding(
                                      padding: const EdgeInsets.only(left: 8.0, top: 2.0),
                                      child: Text('🍗 Non-Veg: ${nonVegItems.map((i) => i.name).join(', ')}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                                    ),
                                  if (specialItems.isNotEmpty)
                                    Padding(
                                      padding: const EdgeInsets.only(left: 8.0, top: 2.0),
                                      child: Text('⭐ Special: ${specialItems.map((i) => i.name).join(', ')}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                                    ),
                                ],
                              ),
                            );
                          }).toList(),
                        ),
                      );
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: AppFilledButton(
                    label: _isSaving ? 'Saving...' : 'Import Selected',
                    icon: Icons.save_rounded,
                    isLoading: _isSaving,
                    onTap: _isSaving ? null : _handleSave,
                  ),
                ),
              ],
            ),
    );
  }
}

class _PrefOptionTile extends StatelessWidget {
  final String emoji;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _PrefOptionTile({
    required this.emoji,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey.withValues(alpha: 0.3)),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Text(emoji, style: const TextStyle(fontSize: 24)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                  Text(subtitle, style: TextStyle(fontSize: 12, color: AppColors.onSurfaceVariantLight)),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: AppColors.primary),
          ],
        ),
      ),
    );
  }
}

enum _CollisionAction { cancel, skip, merge, replace }
