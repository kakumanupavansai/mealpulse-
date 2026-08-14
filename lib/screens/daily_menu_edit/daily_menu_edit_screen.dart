import 'dart:developer' as dev;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/constants/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/date_utils.dart';
import '../../models/daily_menu.dart';
import '../../models/meal.dart';
import '../../models/meal_type.dart';
import '../../providers/meal_provider.dart';
import '../../routes/app_router.dart';
import '../../widgets/common/custom_button.dart';

/// Full-page create / edit screen for a [DailyMenu].
///
/// Pass [date] (ISO "yyyy-MM-dd") to edit the menu for that day.
/// If no menu exists yet, one is auto-created on save.
class DailyMenuEditScreen extends ConsumerStatefulWidget {
  final String date; // ISO "yyyy-MM-dd"
  final DailyMenu? initialMenu;

  const DailyMenuEditScreen({super.key, required this.date, this.initialMenu});

  @override
  ConsumerState<DailyMenuEditScreen> createState() =>
      _DailyMenuEditScreenState();
}

class _DailyMenuEditScreenState
    extends ConsumerState<DailyMenuEditScreen> {
  late TextEditingController _noteCtrl;
  late TextEditingController _holidayNameCtrl;
  bool _isHoliday    = false;
  bool _isSaving     = false;
  DailyMenu?  _menu;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _noteCtrl = TextEditingController();
    _holidayNameCtrl = TextEditingController();
    _loadMenu();
  }

  @override
  void dispose() {
    _noteCtrl.dispose();
    _holidayNameCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadMenu() async {
    try {
      final menu = widget.initialMenu ??
          await ref.read(menuNotifierProvider.notifier).getDailyMenu(widget.date);
      if (!mounted) return;
      setState(() {
        _menu       = menu;
        _isHoliday  = menu?.isHoliday ?? false;
        _holidayNameCtrl.text = menu?.holidayName ?? '';
        _noteCtrl.text = menu?.specialNote ?? '';
        _loaded     = true;
      });
    } catch (e, st) {
      dev.log('DailyMenuEditScreen._loadMenu error: $e',
          error: e, stackTrace: st);
      if (mounted) {
        setState(() => _loaded = true);
        _showError('Failed to load menu: $e');
      }
    }
  }

  // ── Copy Day ──────────────────────────────────────────────────────────────

  Future<void> _copyFromDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: MealDateUtils.today,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
      helpText: 'Copy meals from date',
    );
    if (picked == null) return;
    final fromDate = MealDateUtils.toIso(picked);
    if (fromDate == widget.date) {
      _showError('Cannot copy from the same date.');
      return;
    }
    setState(() => _isSaving = true);
    try {
      final result = await ref
          .read(menuNotifierProvider.notifier)
          .copyDay(fromDate, widget.date);
      if (result == null) {
        _showError('No menu found for ${MealDateUtils.formatFull(picked)}.');
      } else {
        setState(() => _menu = result);
        _showSuccess('Meals copied from ${MealDateUtils.formatFull(picked)}.');
      }
    } catch (e, st) {
      dev.log('DailyMenuEditScreen._copyFromDate error: $e',
          error: e, stackTrace: st);
      _showError('Copy failed: $e');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _copyPreviousDay() async {
    final prev = MealDateUtils.fromIso(widget.date).subtract(const Duration(days: 1));
    final fromDate = MealDateUtils.toIso(prev);
    setState(() => _isSaving = true);
    try {
      final result = await ref
          .read(menuNotifierProvider.notifier)
          .copyDay(fromDate, widget.date);
      if (result == null) {
        _showError('No menu for the previous day (${MealDateUtils.formatFull(prev)}).');
      } else {
        setState(() => _menu = result);
        _showSuccess('Meals copied from ${MealDateUtils.formatFull(prev)}.');
      }
    } catch (e, st) {
      dev.log('DailyMenuEditScreen._copyPreviousDay error: $e',
          error: e, stackTrace: st);
      _showError('Copy failed: $e');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  // ── Save ──────────────────────────────────────────────────────────────────

  Future<void> _save() async {
    setState(() => _isSaving = true);
    try {
      final holidayName = _holidayNameCtrl.text.trim();
      final updated = (_menu ?? DailyMenu(date: widget.date)).copyWith(
        isHoliday:   _isHoliday,
        holidayName: _isHoliday
            ? (holidayName.isNotEmpty ? holidayName : 'Holiday')
            : null,
        specialNote: _noteCtrl.text.trim().isEmpty ? null : _noteCtrl.text.trim(),
      );
      await ref.read(menuNotifierProvider.notifier).saveMenu(updated);
      if (mounted) Navigator.pop(context, true);
    } catch (e, st) {
      dev.log('DailyMenuEditScreen._save error: $e', error: e, stackTrace: st);
      _showError('Save failed: $e');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  // ── Delete ────────────────────────────────────────────────────────────────

  void _confirmDelete() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Menu?'),
        content: Text(
          'Remove the entire menu for ${MealDateUtils.formatFull(MealDateUtils.fromIso(widget.date))}?',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () async {
              Navigator.pop(ctx);
              try {
                await ref
                    .read(menuNotifierProvider.notifier)
                    .deleteMenu(widget.date);
                if (mounted) Navigator.pop(context, true);
              } catch (e, st) {
                dev.log('DailyMenuEditScreen._confirmDelete error: $e',
                    error: e, stackTrace: st);
                _showError('Delete failed: $e');
              }
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  // ── Add Meal ──────────────────────────────────────────────────────────────

  Future<void> _addMeal() async {
    final result = await context.push<bool>(
      AppRoutes.mealEdit,
      extra: <String, dynamic>{'date': widget.date},
    );
    if (result == true) _loadMenu();
  }

  Future<void> _editMeal(Meal meal) async {
    final result = await context.push<bool>(
      AppRoutes.mealEdit,
      extra: <String, dynamic>{'date': widget.date, 'meal': meal},
    );
    if (result == true) _loadMenu();
  }

  Future<void> _duplicateMeal(Meal meal) async {
    setState(() => _isSaving = true);
    try {
      await ref.read(menuNotifierProvider.notifier).duplicateMeal(meal);
      _showSuccess('Meal duplicated successfully.');
      _loadMenu();
    } on StateError catch (e) {
      _showError(e.message);
    } catch (e, st) {
      dev.log('DailyMenuEditScreen._duplicateMeal error: $e',
          error: e, stackTrace: st);
      _showError('Duplicate failed: $e');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  // ── Helpers ───────────────────────────────────────────────────────────────

  void _showError(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: AppColors.error,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ));
  }

  void _showSuccess(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: AppColors.success,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ));
  }

  // ── UI ────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final theme  = Theme.of(context);
    final date   = MealDateUtils.fromIso(widget.date);
    final title  = DateFormat('EEE, dd MMM yyyy').format(date);

    return Scaffold(
      appBar: AppBar(
        title: Text(title,
            style: AppTypography.textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.w700)),
        actions: [
          if (_menu != null)
            IconButton(
              icon: const Icon(Icons.delete_outline_rounded),
              color: AppColors.error,
              tooltip: 'Delete menu for this day',
              onPressed: _confirmDelete,
            ),
        ],
      ),
      body: !_loaded
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
              children: [
                // ── Copy Actions ─────────────────────────────────────────
                _CopyActionsRow(
                  onCopyPrev: _copyPreviousDay,
                  onCopyDate: _copyFromDate,
                  isLoading: _isSaving,
                ),
                const SizedBox(height: 20),

                // ── Holiday toggle ──────────────────────────────────
                SwitchListTile.adaptive(
                  value: _isHoliday,
                  onChanged: (v) => setState(() => _isHoliday = v),
                  title: const Text('Mark as Holiday'),
                  subtitle: const Text('No meals will be scheduled'),
                  contentPadding: EdgeInsets.zero,
                ),
                if (_isHoliday) ...[
                  const SizedBox(height: 8),
                  TextField(
                    controller: _holidayNameCtrl,
                    textCapitalization: TextCapitalization.words,
                    inputFormatters: [LengthLimitingTextInputFormatter(60)],
                    decoration: InputDecoration(
                      labelText: 'Holiday name (optional)',
                      hintText: 'e.g. Diwali, Christmas…',
                      filled: true,
                      fillColor: theme.colorScheme.surfaceContainerHighest,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ],
                const Divider(),

                // ── Special Note ─────────────────────────────────────────
                const SizedBox(height: 12),
                TextField(
                  controller: _noteCtrl,
                  maxLines: 2,
                  decoration: InputDecoration(
                    labelText: 'Special note (optional)',
                    filled: true,
                    fillColor: theme.colorScheme.surfaceContainerHighest,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                // ── Meals ────────────────────────────────────────────────
                Row(
                  children: [
                    Expanded(
                      child: Text('Meals',
                          style: AppTypography.textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700)),
                    ),
                    TextButton.icon(
                      onPressed: _addMeal,
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('Add Meal'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (_menu == null || _menu!.meals.isEmpty)
                  _EmptyMealsCard(onAdd: _addMeal)
                else
                  ..._menu!.meals.map(
                    (m) => _MealRow(
                      meal: m,
                      onEdit: () => _editMeal(m),
                      onDuplicate: () => _duplicateMeal(m),
                      onDelete: () {
                        showDialog(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: const Text('Delete Meal?'),
                            content: Text('Remove ${m.type.displayName} from this menu?'),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(ctx),
                                child: const Text('Cancel'),
                              ),
                              FilledButton(
                                style: FilledButton.styleFrom(backgroundColor: AppColors.error),
                                onPressed: () async {
                                  Navigator.pop(ctx);
                                  try {
                                    await ref
                                        .read(menuNotifierProvider.notifier)
                                        .deleteMeal(widget.date, m.id);
                                    _loadMenu();
                                  } catch (e, st) {
                                    dev.log('DailyMenuEditScreen.deleteMeal error: $e', error: e, stackTrace: st);
                                    _showError('Delete failed: $e');
                                  }
                                },
                                child: const Text('Delete'),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                const SizedBox(height: 32),

                // ── Save ─────────────────────────────────────────────────
                AppFilledButton(
                  label: 'Save Changes',
                  icon: Icons.save_rounded,
                  isLoading: _isSaving,
                  onTap: _isSaving ? null : _save,
                ),
              ],
            ),
    );
  }
}

// ─── Copy Actions Row ─────────────────────────────────────────────────────────

class _CopyActionsRow extends StatelessWidget {
  final VoidCallback onCopyPrev;
  final VoidCallback onCopyDate;
  final bool isLoading;
  const _CopyActionsRow({
    required this.onCopyPrev,
    required this.onCopyDate,
    required this.isLoading,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: isLoading ? null : onCopyPrev,
            icon: const Icon(Icons.arrow_back_rounded, size: 18),
            label: const Text('Copy Prev Day'),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: isLoading ? null : onCopyDate,
            icon: const Icon(Icons.calendar_today_rounded, size: 18),
            label: const Text('Copy From Date'),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
            ),
          ),
        ),
      ],
    );
  }
}

// ─── Meal Row ─────────────────────────────────────────────────────────────────

class _MealRow extends StatelessWidget {
  final Meal meal;
  final VoidCallback onEdit;
  final VoidCallback onDuplicate;
  final VoidCallback onDelete;
  const _MealRow({
    required this.meal,
    required this.onEdit,
    required this.onDuplicate,
    required this.onDelete,
  });

  Color get _accent => switch (meal.type) {
        MealType.breakfast => AppColors.breakfastColor,
        MealType.lunch     => AppColors.lunchColor,
        MealType.snacks    => AppColors.snacksColor,
        MealType.dinner    => AppColors.dinnerColor,
      };

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _accent.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _accent.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          Text(meal.type.emoji, style: const TextStyle(fontSize: 24)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(meal.type.displayName,
                    style: AppTypography.textTheme.bodyLarge
                        ?.copyWith(fontWeight: FontWeight.w700, color: _accent)),
                Text('${meal.items.length} items · ${meal.displayTime}',
                    style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.edit_rounded, size: 20),
            onPressed: onEdit,
            visualDensity: VisualDensity.compact,
            tooltip: 'Edit meal',
          ),
          IconButton(
            icon: const Icon(Icons.copy_rounded, size: 20),
            onPressed: onDuplicate,
            visualDensity: VisualDensity.compact,
            tooltip: 'Duplicate meal',
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline_rounded, size: 20),
            color: AppColors.error,
            onPressed: onDelete,
            visualDensity: VisualDensity.compact,
            tooltip: 'Delete meal',
          ),
        ],
      ),
    );
  }
}

class _EmptyMealsCard extends StatelessWidget {
  final VoidCallback onAdd;
  const _EmptyMealsCard({required this.onAdd});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onAdd,
      child: Container(
        padding: const EdgeInsets.all(28),
        decoration: BoxDecoration(
          color: AppColors.primaryContainer.withValues(alpha: 0.35),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
        ),
        child: Column(
          children: [
            const Icon(Icons.restaurant_menu_rounded,
                color: AppColors.primary, size: 38),
            const SizedBox(height: 10),
            Text('No meals yet — tap to add',
                style: AppTypography.textTheme.bodyMedium?.copyWith(
                    color: AppColors.primary, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}
