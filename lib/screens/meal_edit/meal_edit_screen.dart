import 'dart:developer' as dev;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimensions.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/date_utils.dart';
import '../../models/food_item.dart';
import '../../models/meal.dart';
import '../../models/meal_type.dart';
import '../../providers/meal_provider.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/common/custom_button.dart';

/// Full-page create / edit screen for a single [Meal].
///
/// Pass [existingMeal] to edit; leave null to create a new one.
/// [date] is required for create mode (ISO "yyyy-MM-dd").
class MealEditScreen extends ConsumerStatefulWidget {
  final Meal? existingMeal;
  final String? date; // required when existingMeal == null

  const MealEditScreen({super.key, this.existingMeal, this.date});

  @override
  ConsumerState<MealEditScreen> createState() => _MealEditScreenState();
}

class _MealEditScreenState extends ConsumerState<MealEditScreen> {
  late MealType _type;
  late int _hour;
  late int _minute;
  late bool _reminderEnabled;
  late String _date;
  late List<FoodItem> _items;
  late TextEditingController _notesCtrl;

  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final m = widget.existingMeal;
    _type            = m?.type ?? MealType.breakfast;
    final usual      = ref.read(settingsProvider).timeFor(_type);
    _hour            = m?.hour ?? usual.hour;
    _minute          = m?.minute ?? usual.minute;
    _reminderEnabled = m?.isReminderEnabled ?? true;
    _date            = m?.date ?? widget.date ?? MealDateUtils.toIso(MealDateUtils.today);
    _items           = List<FoodItem>.from(m?.items ?? []);
    _notesCtrl       = TextEditingController(text: m?.notes ?? '');
  }

  @override
  void dispose() {
    _notesCtrl.dispose();
    super.dispose();
  }

  bool get _isEditing => widget.existingMeal != null;

  // ── Time Picker ──────────────────────────────────────────────────────────

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: _hour, minute: _minute),
    );
    if (picked != null) {
      setState(() {
        _hour   = picked.hour;
        _minute = picked.minute;
      });
    }
  }

  // ── Food Item CRUD ────────────────────────────────────────────────────────

  Future<void> _addFoodItem() async {
    final item = await _showFoodItemEditor(context, null);
    if (item == null) return;
    // Duplicate check
    final isDup = _items.any(
      (i) => i.name.trim().toLowerCase() == item.name.trim().toLowerCase(),
    );
    if (isDup) {
      _showError('"${item.name}" is already in this meal.');
      return;
    }
    setState(() => _items.add(item));
  }

  Future<void> _editFoodItem(int index) async {
    final item = await _showFoodItemEditor(context, _items[index]);
    if (item == null) return;
    setState(() => _items[index] = item);
  }

  void _deleteFoodItem(int index) {
    setState(() => _items.removeAt(index));
  }

  // ── Save ──────────────────────────────────────────────────────────────────

  Future<void> _save() async {
    // Validation
    if (_items.isEmpty) {
      _showError('Add at least one food item before saving.');
      return;
    }

    setState(() => _isSaving = true);
    try {
      final notifier = ref.read(menuNotifierProvider.notifier);
      if (_isEditing) {
        final updated = widget.existingMeal!.copyWith(
          type:               _type,
          hour:               _hour,
          minute:             _minute,
          items:              _items,
          isReminderEnabled:  _reminderEnabled,
          notes:              _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
        );
        await notifier.updateMeal(updated);
      } else {
        final meal = Meal(
          id:                const Uuid().v4(),
          type:              _type,
          date:              _date,
          hour:              _hour,
          minute:            _minute,
          items:             _items,
          isReminderEnabled: _reminderEnabled,
          notes:             _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
        );
        await notifier.addMeal(meal);
      }
      if (mounted) Navigator.pop(context, true);
    } on StateError catch (e) {
      _showError(e.message);
    } on ArgumentError catch (e) {
      _showError(e.message.toString());
    } catch (e, st) {
      dev.log('MealEditScreen._save error: $e', error: e, stackTrace: st);
      _showError('An unexpected error occurred. Please try again.');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _showError(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: AppColors.error,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  // ── UI ────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = _accentFor(_type);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _isEditing ? 'Edit ${widget.existingMeal!.type.displayName}' : 'Add Meal',
          style: AppTypography.textTheme.titleLarge
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        actions: [
          if (_isEditing)
            IconButton(
              icon: const Icon(Icons.delete_outline_rounded),
              color: AppColors.error,
              tooltip: 'Delete meal',
              onPressed: _confirmDelete,
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
        children: [
          // ── Type Selector ────────────────────────────────────────────────
          _SectionLabel(label: 'Meal Type'),
          const SizedBox(height: 8),
          _TypeSelector(
            selected: _type,
            onChanged: _isEditing
                ? null // can't change type of an existing meal
                : (t) => setState(() {
                      final usual = ref.read(settingsProvider).timeFor(t);
                      _type   = t;
                      _hour   = usual.hour;
                      _minute = usual.minute;
                    }),
          ),
          const SizedBox(height: 20),

          // ── Time ─────────────────────────────────────────────────────────
          _SectionLabel(label: 'Start Time'),
          const SizedBox(height: 8),
          _TimeTile(
            hour: _hour,
            minute: _minute,
            accent: accent,
            onTap: _pickTime,
          ),
          const SizedBox(height: 20),

          // ── Food Items ────────────────────────────────────────────────────
          Row(
            children: [
              Expanded(child: _SectionLabel(label: 'Food Items')),
              TextButton.icon(
                onPressed: _addFoodItem,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Add'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (_items.isEmpty)
            _EmptyFoodItems(onAdd: _addFoodItem)
          else
            ReorderableListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _items.length,
              onReorder: (oldIdx, newIdx) {
                setState(() {
                  if (newIdx > oldIdx) newIdx--;
                  final item = _items.removeAt(oldIdx);
                  _items.insert(newIdx, item);
                });
              },
              itemBuilder: (_, i) => _FoodItemTile(
                key: ValueKey(_items[i].id),
                item: _items[i],
                onEdit: () => _editFoodItem(i),
                onDelete: () => _deleteFoodItem(i),
              ),
            ),
          const SizedBox(height: 20),

          // ── Reminder ──────────────────────────────────────────────────────
          _SectionLabel(label: 'Reminder'),
          const SizedBox(height: 8),
          _ReminderTile(
            enabled: _reminderEnabled,
            onChanged: (v) => setState(() => _reminderEnabled = v),
            accent: accent,
          ),
          const SizedBox(height: 20),

          // ── Notes ─────────────────────────────────────────────────────────
          _SectionLabel(label: 'Notes (optional)'),
          const SizedBox(height: 8),
          TextField(
            controller: _notesCtrl,
            maxLines: 3,
            decoration: InputDecoration(
              hintText: 'Special instructions, allergies…',
              filled: true,
              fillColor: theme.colorScheme.surfaceContainerHighest,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 32),

          // ── Save ──────────────────────────────────────────────────────────
          AppFilledButton(
            label: _isEditing ? 'Save Changes' : 'Add Meal',
            icon: _isEditing ? Icons.save_rounded : Icons.add_rounded,
            isLoading: _isSaving,
            onTap: _isSaving ? null : _save,
          ),
        ],
      ),
    );
  }

  void _confirmDelete() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Meal?'),
        content: Text(
          'Remove ${widget.existingMeal!.type.displayName} from '
          '${MealDateUtils.formatFull(MealDateUtils.fromIso(widget.existingMeal!.date))}?',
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
                await ref.read(menuNotifierProvider.notifier).deleteMeal(
                      widget.existingMeal!.date,
                      widget.existingMeal!.id,
                    );
                if (mounted) Navigator.pop(context, true);
              } on StateError catch (e) {
                _showError(e.message);
              } catch (e, st) {
                dev.log('MealEditScreen._confirmDelete error: $e',
                    error: e, stackTrace: st);
                _showError('Delete failed. Please try again.');
              }
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  Color _accentFor(MealType t) => switch (t) {
        MealType.breakfast => AppColors.breakfastColor,
        MealType.lunch     => AppColors.lunchColor,
        MealType.snacks    => AppColors.snacksColor,
        MealType.dinner    => AppColors.dinnerColor,
      };
}

// ─── Sub-widgets ─────────────────────────────────────────────────────────────

class _SectionLabel extends StatelessWidget {
  final String label;
  const _SectionLabel({required this.label});

  @override
  Widget build(BuildContext context) => Text(
        label,
        style: AppTypography.textTheme.labelLarge?.copyWith(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
          fontWeight: FontWeight.w600,
        ),
      );
}

class _TypeSelector extends StatelessWidget {
  final MealType selected;
  final ValueChanged<MealType>? onChanged;
  const _TypeSelector({required this.selected, this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: MealType.values.map((t) {
        final isSelected = t == selected;
        final Color accent = switch (t) {
          MealType.breakfast => AppColors.breakfastColor,
          MealType.lunch     => AppColors.lunchColor,
          MealType.snacks    => AppColors.snacksColor,
          MealType.dinner    => AppColors.dinnerColor,
        };
        return Expanded(
          child: GestureDetector(
            onTap: onChanged == null ? null : () => onChanged!(t),
            child: AnimatedContainer(
              duration: AppDimensions.animFast,
              margin: const EdgeInsets.symmetric(horizontal: 4),
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                color: isSelected ? accent.withValues(alpha: 0.15) : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isSelected ? accent : AppColors.outlineLight,
                  width: isSelected ? 2 : 1,
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(t.emoji, style: const TextStyle(fontSize: 20)),
                  const SizedBox(height: 4),
                  Text(
                    t.displayName,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: isSelected
                          ? accent
                          : Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

class _TimeTile extends StatelessWidget {
  final int hour;
  final int minute;
  final Color accent;
  final VoidCallback onTap;
  const _TimeTile({
    required this.hour,
    required this.minute,
    required this.accent,
    required this.onTap,
  });

  String _format() {
    final period = hour < 12 ? 'AM' : 'PM';
    final h = hour == 0 ? 12 : (hour > 12 ? hour - 12 : hour);
    final m = minute.toString().padLeft(2, '0');
    return '$h:$m $period';
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: accent.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: accent.withValues(alpha: 0.3)),
        ),
        child: Row(
          children: [
            Icon(Icons.access_time_rounded, color: accent, size: 22),
            const SizedBox(width: 12),
            Text(
              _format(),
              style: AppTypography.textTheme.titleMedium?.copyWith(
                color: accent,
                fontWeight: FontWeight.w700,
              ),
            ),
            const Spacer(),
            Icon(Icons.edit_rounded, color: accent, size: 18),
          ],
        ),
      ),
    );
  }
}

class _ReminderTile extends StatelessWidget {
  final bool enabled;
  final ValueChanged<bool> onChanged;
  final Color accent;
  const _ReminderTile({
    required this.enabled,
    required this.onChanged,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(
            enabled ? Icons.notifications_active_rounded : Icons.notifications_off_outlined,
            color: enabled ? accent : Theme.of(context).colorScheme.onSurfaceVariant,
            size: 22,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              enabled ? 'Reminder enabled' : 'Reminder disabled',
              style: AppTypography.textTheme.bodyMedium,
            ),
          ),
          Switch(value: enabled, onChanged: onChanged),
        ],
      ),
    );
  }
}

class _FoodItemTile extends StatelessWidget {
  final FoodItem item;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  const _FoodItemTile({
    super.key,
    required this.item,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          const Icon(Icons.drag_handle_rounded, size: 20, color: AppColors.outlineLight),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.name,
                    style: AppTypography.textTheme.bodyMedium
                        ?.copyWith(fontWeight: FontWeight.w600)),
                if (item.description != null)
                  Text(item.description!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      )),
              ],
            ),
          ),
          if (item.isVegetarian)
            Container(
              margin: const EdgeInsets.only(right: 8),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.successContainer,
                borderRadius: BorderRadius.circular(100),
              ),
              child: const Text('Veg',
                  style: TextStyle(
                      color: AppColors.success,
                      fontSize: 10,
                      fontWeight: FontWeight.w600)),
            ),
          IconButton(
            icon: const Icon(Icons.edit_rounded, size: 18),
            onPressed: onEdit,
            visualDensity: VisualDensity.compact,
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline_rounded, size: 18),
            color: AppColors.error,
            onPressed: onDelete,
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }
}

class _EmptyFoodItems extends StatelessWidget {
  final VoidCallback onAdd;
  const _EmptyFoodItems({required this.onAdd});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onAdd,
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: AppColors.primaryContainer.withValues(alpha: 0.4),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: AppColors.primary.withValues(alpha: 0.2),
            style: BorderStyle.solid,
          ),
        ),
        child: Column(
          children: [
            const Icon(Icons.restaurant_menu_rounded,
                color: AppColors.primary, size: 36),
            const SizedBox(height: 8),
            Text(
              'Tap to add food items',
              style: AppTypography.textTheme.bodyMedium?.copyWith(
                color: AppColors.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Food Item Editor (bottom sheet) ─────────────────────────────────────────

Future<FoodItem?> _showFoodItemEditor(
    BuildContext context, FoodItem? existing) async {
  return showModalBottomSheet<FoodItem>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _FoodItemEditorSheet(existing: existing),
  );
}

class _FoodItemEditorSheet extends StatefulWidget {
  final FoodItem? existing;
  const _FoodItemEditorSheet({this.existing});

  @override
  State<_FoodItemEditorSheet> createState() => _FoodItemEditorSheetState();
}

class _FoodItemEditorSheetState extends State<_FoodItemEditorSheet> {
  late TextEditingController _nameCtrl;
  late TextEditingController _descCtrl;
  late bool _isVeg;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.existing?.name ?? '');
    _descCtrl = TextEditingController(text: widget.existing?.description ?? '');
    _isVeg    = widget.existing?.isVegetarian ?? true;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Name is required.'),
        backgroundColor: AppColors.error,
      ));
      return;
    }
    final item = FoodItem(
      id: widget.existing?.id ?? const Uuid().v4(),
      name: name,
      description: _descCtrl.text.trim().isEmpty ? null : _descCtrl.text.trim(),
      isVegetarian: _isVeg,
      category: widget.existing?.category == 'Special'
          ? 'Special'
          : (_isVeg ? 'Veg' : 'Non-Veg'),
    );
    Navigator.pop(context, item);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottom = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      margin: const EdgeInsets.all(16),
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + bottom),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Handle
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: theme.colorScheme.outlineVariant,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            widget.existing == null ? 'Add Food Item' : 'Edit Food Item',
            style: AppTypography.textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _nameCtrl,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            inputFormatters: [LengthLimitingTextInputFormatter(80)],
            decoration: InputDecoration(
              labelText: 'Name *',
              filled: true,
              fillColor: theme.colorScheme.surfaceContainerHighest,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _descCtrl,
            textCapitalization: TextCapitalization.sentences,
            inputFormatters: [LengthLimitingTextInputFormatter(120)],
            decoration: InputDecoration(
              labelText: 'Description (optional)',
              filled: true,
              fillColor: theme.colorScheme.surfaceContainerHighest,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 12),
          SwitchListTile.adaptive(
            value: _isVeg,
            onChanged: (v) => setState(() => _isVeg = v),
            title: const Text('Vegetarian'),
            contentPadding: EdgeInsets.zero,
          ),
          const SizedBox(height: 16),
          AppFilledButton(label: 'Save', onTap: _submit),
        ],
      ),
    );
  }
}
