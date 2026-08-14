import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimensions.dart';
import '../../core/theme/app_typography.dart';
import '../../models/meal_type.dart';
import '../../providers/meal_provider.dart';
import '../../providers/service_providers.dart';
import '../../providers/settings_provider.dart';
import '../../providers/theme_provider.dart';
import '../../routes/app_router.dart';
import '../../widgets/common/settings_tile.dart';

/// Full settings screen — notifications, meal timings, reminders, appearance, about.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final themeMode = ref.watch(themeModeProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text('Settings',
            style: AppTypography.textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.w700)),
        centerTitle: false,
      ),
      body: ListView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.only(bottom: AppDimensions.bottomNavHeight + 16),
        children: [
          // ── Dietary Preference ─────────────────────────────────────────────
          const _SectionHeader(label: 'Dietary Preference', icon: Icons.restaurant_menu_rounded),
          _Card(children: [
            SettingsTile(
              icon: Icons.restaurant_rounded,
              iconColor: AppColors.primary,
              iconBgColor: AppColors.primaryContainer,
              title: 'Meal Preference',
              subtitle: 'Current display preference: ${settings.mealPreference}',
              onTap: () => _showMealPreferencePicker(context, ref, settings.mealPreference),
            ),
          ]),

          // ── Notifications ──────────────────────────────────────────────────
          const _SectionHeader(label: 'Notifications', icon: Icons.notifications_outlined),
          _Card(children: [
            SettingsTile(
              icon: settings.notificationsEnabled
                  ? Icons.notifications_active_rounded
                  : Icons.notifications_off_outlined,
              iconColor: settings.notificationsEnabled ? AppColors.primary : AppColors.error,
              iconBgColor: settings.notificationsEnabled ? AppColors.primaryContainer : AppColors.errorContainer,
              title: 'Push Notifications',
              subtitle: settings.notificationsEnabled ? 'Reminders are enabled' : 'All reminders disabled',
              trailing: Switch(
                value: settings.notificationsEnabled,
                onChanged: (_) => ref.read(settingsProvider.notifier).toggleNotifications(),
              ),
              showChevron: false,
            ),
            const Divider(indent: 72, height: 1),
            SettingsTile(
              icon: Icons.vibration_rounded,
              iconColor: AppColors.success,
              iconBgColor: AppColors.successContainer,
              title: 'Vibration',
              subtitle: 'Haptic feedback for reminders',
              trailing: Switch(
                value: settings.reminderSettings.vibrationEnabled,
                onChanged: (val) => ref.read(settingsProvider.notifier).updateReminderSettings(
                      settings.reminderSettings.copyWith(vibrationEnabled: val),
                    ),
              ),
              showChevron: false,
            ),
            const Divider(indent: 72, height: 1),
            SettingsTile(
              icon: Icons.notifications_none_rounded,
              iconColor: AppColors.info,
              iconBgColor: AppColors.infoContainer,
              title: 'Test Immediate Notification',
              subtitle: 'Send an immediate test reminder',
              onTap: () async {
                await ref.read(settingsProvider.notifier).sendTestNotification();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: const Text('🔔 Immediate test notification sent!'),
                      backgroundColor: AppColors.success,
                      behavior: SnackBarBehavior.floating,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  );
                }
              },
            ),
            const Divider(indent: 72, height: 1),
            SettingsTile(
              icon: Icons.timer_outlined,
              iconColor: AppColors.warning,
              iconBgColor: AppColors.warningContainer,
              title: 'Test Scheduled Notification (1 Min)',
              subtitle: 'Schedule reminder to fire in 1 minute',
              onTap: () async {
                await ref.read(settingsProvider.notifier).scheduleTestNotification1Min();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: const Text('⏱️ Scheduled test notification set for 1 minute from now! Check tray.'),
                      backgroundColor: AppColors.success,
                      behavior: SnackBarBehavior.floating,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  );
                }
              },
            ),
            const Divider(indent: 72, height: 1),
            SettingsTile(
              icon: Icons.battery_saver_rounded,
              iconColor: AppColors.primary,
              iconBgColor: AppColors.primaryContainer,
              title: 'Battery & Background Restrictions',
              subtitle: 'Optimization info for OnePlus / Android devices',
              onTap: () => _showBatteryOptimizationDialog(context),
            ),
            const Divider(indent: 72, height: 1),
            SettingsTile(
              icon: Icons.refresh_rounded,
              iconColor: AppColors.accent,
              iconBgColor: AppColors.accent.withValues(alpha: 0.1),
              title: 'Rebuild Schedule',
              subtitle: 'Refresh all scheduled reminders',
              onTap: () async {
                await ref.read(settingsProvider.notifier).rebuildNotificationSchedule();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: const Text('🔄 Schedule rebuilt successfully!'),
                      backgroundColor: AppColors.success,
                      behavior: SnackBarBehavior.floating,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  );
                }
              },
            ),
          ]),

          // ── Meal Timings ───────────────────────────────────────────────────
          const _SectionHeader(label: 'Meal Timings', icon: Icons.access_time_rounded),
          _Card(children: [
            _MealTimingTile(type: MealType.breakfast),
            const Divider(indent: 72, height: 1),
            _MealTimingTile(type: MealType.lunch),
            const Divider(indent: 72, height: 1),
            _MealTimingTile(type: MealType.snacks),
            const Divider(indent: 72, height: 1),
            _MealTimingTile(type: MealType.dinner),
          ]),

          // ── Reminder Settings ──────────────────────────────────────────────
          const _SectionHeader(label: 'Reminder Settings', icon: Icons.alarm_rounded),
          _Card(children: [
            _ReminderOffsetTile(
              type: MealType.breakfast,
              startOffset: settings.reminderSettings.breakfastStartOffset,
              endOffset: settings.reminderSettings.breakfastEndOffset,
              enabled: settings.reminderSettings.breakfastEnabled,
            ),
            const Divider(indent: 72, height: 1),
            _ReminderOffsetTile(
              type: MealType.lunch,
              startOffset: settings.reminderSettings.lunchStartOffset,
              endOffset: settings.reminderSettings.lunchEndOffset,
              enabled: settings.reminderSettings.lunchEnabled,
            ),
            const Divider(indent: 72, height: 1),
            _ReminderOffsetTile(
              type: MealType.snacks,
              startOffset: settings.reminderSettings.snacksStartOffset,
              endOffset: settings.reminderSettings.snacksEndOffset,
              enabled: settings.reminderSettings.snacksEnabled,
            ),
            const Divider(indent: 72, height: 1),
            _ReminderOffsetTile(
              type: MealType.dinner,
              startOffset: settings.reminderSettings.dinnerStartOffset,
              endOffset: settings.reminderSettings.dinnerEndOffset,
              enabled: settings.reminderSettings.dinnerEnabled,
            ),
          ]),

          // ── Appearance ────────────────────────────────────────────────────
          const _SectionHeader(label: 'Appearance', icon: Icons.palette_outlined),
          _Card(children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: const Color(0xFFEDE9FE),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.dark_mode_rounded,
                            color: Color(0xFF7C3AED), size: 20),
                      ),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Theme',
                              style: AppTypography.settingsTile),
                          Text(themeMode.label,
                              style: AppTypography.settingsTileSubtitle),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _ThemeSelector(current: themeMode, ref: ref),
                ],
              ),
            ),
          ]),

          // ── Sound ─────────────────────────────────────────────────────────
          const _SectionHeader(label: 'Sound', icon: Icons.music_note_outlined),
          _Card(children: [
            SettingsTile(
              icon: Icons.volume_up_rounded,
              iconColor: AppColors.info,
              iconBgColor: AppColors.infoContainer,
              title: 'Notification Sound',
              subtitle: 'Default System Sound',
              onTap: () => _showSoundPicker(context),
            ),
          ]),

          // ── About ──────────────────────────────────────────────────────────
          const _SectionHeader(label: 'About', icon: Icons.info_outline_rounded),
          _Card(children: [
            SettingsTile(
              icon: Icons.info_outline_rounded,
              iconColor: AppColors.primary,
              iconBgColor: AppColors.primaryContainer,
              title: 'About MealPulse',
              subtitle: 'Version 1.0.0 (Build 1)',
              onTap: () => context.go(AppRoutes.about),
            ),
            const Divider(indent: 72, height: 1),
            SettingsTile(
              icon: Icons.delete_outline_rounded,
              iconColor: AppColors.error,
              iconBgColor: AppColors.errorContainer,
              title: 'Clear All Data',
              subtitle: 'Remove all imported menus',
              onTap: () => _showClearDialog(context, ref),
            ),
          ]),

          const SizedBox(height: 24),
          Center(
            child: Text(
              'Made with ❤️ for hostel students',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontSize: 12,
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  static void _showMealPreferencePicker(BuildContext context, WidgetRef ref, String current) {
    showDialog(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Select Meal Preference'),
        children: [
          RadioListTile<String>(
            value: 'Veg',
            groupValue: current,
            title: const Text('🥦 Veg'),
            subtitle: const Text('Vegetarian food items'),
            onChanged: (val) {
              if (val != null) {
                ref.read(settingsProvider.notifier).setMealPreference(val);
                Navigator.pop(ctx);
              }
            },
          ),
          RadioListTile<String>(
            value: 'Non-Veg',
            groupValue: current,
            title: const Text('🍗 Non-Veg'),
            subtitle: const Text('Non-Vegetarian food items'),
            onChanged: (val) {
              if (val != null) {
                ref.read(settingsProvider.notifier).setMealPreference(val);
                Navigator.pop(ctx);
              }
            },
          ),
          RadioListTile<String>(
            value: 'Special',
            groupValue: current,
            title: const Text('⭐ Special'),
            subtitle: const Text('Special menu items'),
            onChanged: (val) {
              if (val != null) {
                ref.read(settingsProvider.notifier).setMealPreference(val);
                Navigator.pop(ctx);
              }
            },
          ),
        ],
      ),
    );
  }

  static void _showBatteryOptimizationDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Battery & Background Restrictions'),
        content: const SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'On devices running Android 13+ (such as OnePlus Nord CE / OxygenOS, Xiaomi MIUI, or Samsung OneUI), background battery optimization might restrict scheduled alarms.',
                style: TextStyle(fontSize: 14),
              ),
              SizedBox(height: 12),
              Text('Recommended Steps:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              SizedBox(height: 6),
              Text('1. Go to OS Settings → Apps → MealPulse → Battery.'),
              Text('2. Change setting to "Unrestricted" or "Don\'t optimize".'),
              Text('3. Ensure "Allow background activity" is enabled.'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Got It'),
          ),
        ],
      ),
    );
  }

  static void _showSoundPicker(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => _SoundPickerSheet(),
    );
  }

  static void _showClearDialog(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Clear All Data?'),
        content: const Text(
          'This will remove all imported menus and settings. This action cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () async {
              Navigator.pop(dialogCtx);
              // Clear Hive storage
              final storage = ref.read(storageServiceProvider);
              await storage.clearAll();
              // Invalidate all meal providers so UI refreshes
              ref.invalidate(allMenusProvider);
              ref.invalidate(todayMenuProvider);
              ref.invalidate(monthlyMenuProvider);
              ref.invalidate(nextMealProvider);
              ref.invalidate(todayMealsProvider);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: const Text('All data cleared.'),
                    backgroundColor: AppColors.error,
                    behavior: SnackBarBehavior.floating,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                );
              }
            },
            child: const Text('Clear'),
          ),
        ],
      ),
    );
  }
}

// ─── Section Header ────────────────────────────────────────────────────────────

class _SectionHeader extends StatelessWidget {
  final String label;
  final IconData icon;
  const _SectionHeader({required this.label, required this.icon});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 16, 6),
      child: Row(
        children: [
          Icon(icon, size: 15, color: AppColors.primary),
          const SizedBox(width: 6),
          Text(
            label.toUpperCase(),
            style: AppTypography.chipLabel.copyWith(
              color: AppColors.primary,
              letterSpacing: 1.2,
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Settings Card Container ───────────────────────────────────────────────────

class _Card extends StatelessWidget {
  final List<Widget> children;
  const _Card({required this.children});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        decoration: BoxDecoration(
          color: isDark ? AppColors.surfaceVariantDark : Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isDark ? AppColors.outlineDark : AppColors.outlineLight,
          ),
        ),
        child: Column(children: children),
      ),
    );
  }
}

// ─── Meal Timing Tile ──────────────────────────────────────────────────────────

class _MealTimingTile extends ConsumerWidget {
  final MealType type;
  const _MealTimingTile({required this.type});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final storedTime = settings.mealTimes[type.displayName] ?? '07:30';
    // Format stored 24h time → user-friendly 12h display
    final timeParts = storedTime.split(':');
    final h = int.tryParse(timeParts[0]) ?? 0;
    final m = int.tryParse(timeParts.length > 1 ? timeParts[1] : '00') ?? 0;
    final tod = TimeOfDay(hour: h, minute: m);
    final displayTime = tod.format(context);

    final accent = switch (type) {
      MealType.breakfast => AppColors.breakfastColor,
      MealType.lunch => AppColors.lunchColor,
      MealType.snacks => AppColors.snacksColor,
      MealType.dinner => AppColors.dinnerColor,
    };
    return ListTile(
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: accent.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Center(child: Text(type.emoji, style: const TextStyle(fontSize: 20))),
      ),
      title: Text(type.displayName, style: AppTypography.settingsTile),
      subtitle: Text(displayTime, style: AppTypography.settingsTileSubtitle),
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: accent.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(100),
        ),
        child: Text(
          'Edit',
          style: TextStyle(color: accent, fontSize: 12, fontWeight: FontWeight.w600),
        ),
      ),
      onTap: () => _showTimePicker(context, type, ref),
    );
  }

  static void _showTimePicker(
    BuildContext context,
    MealType type,
    WidgetRef ref,
  ) async {
    final settings = ref.read(settingsProvider);
    final stored = settings.mealTimes[type.displayName] ?? '07:30';
    final parts = stored.split(':');
    final initialTime = TimeOfDay(
      hour: int.tryParse(parts[0]) ?? 7,
      minute: int.tryParse(parts.length > 1 ? parts[1] : '0') ?? 30,
    );

    if (!context.mounted) return;
    final picked = await showTimePicker(
      context: context,
      initialTime: initialTime,
      helpText: 'Set ${type.displayName} time',
      builder: (ctx, child) => MediaQuery(
        data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: false),
        child: child!,
      ),
    );

    if (picked == null) return;
    final formatted =
        '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
    await ref.read(settingsProvider.notifier).updateMealTime(type.displayName, formatted);
  }
}

// ─── Reminder Offset Tile ──────────────────────────────────────────────────────

class _ReminderOffsetTile extends ConsumerWidget {
  final MealType type;
  final int startOffset;
  final int endOffset;
  final bool enabled;

  const _ReminderOffsetTile({
    required this.type,
    required this.startOffset,
    required this.endOffset,
    required this.enabled,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final accent = switch (type) {
      MealType.breakfast => AppColors.breakfastColor,
      MealType.lunch => AppColors.lunchColor,
      MealType.snacks => AppColors.snacksColor,
      MealType.dinner => AppColors.dinnerColor,
    };
    
    final startStr = startOffset < 0 ? 'Disabled' : '${startOffset}m before';
    final endStr = endOffset < 0 ? 'Disabled' : '${endOffset}m before end';

    return InkWell(
      onTap: () {
        showModalBottomSheet(
          context: context,
          backgroundColor: Colors.transparent,
          isScrollControlled: true,
          builder: (_) => _ReminderOffsetPickerSheet(
            type: type,
            initialStart: startOffset,
            initialEnd: endOffset,
            initialEnabled: enabled,
          ),
        );
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: enabled ? accent.withValues(alpha: 0.1) : theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Center(
                child: Text(type.emoji, style: TextStyle(fontSize: 20, color: enabled ? null : Colors.grey)),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(type.displayName, style: AppTypography.settingsTile.copyWith(
                    color: enabled ? null : theme.colorScheme.onSurfaceVariant,
                  )),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      _OffsetChip(label: 'Start', value: startStr, color: enabled ? AppColors.primary : Colors.grey),
                      const SizedBox(width: 8),
                      _OffsetChip(label: 'End', value: endStr, color: enabled ? AppColors.accent : Colors.grey),
                    ],
                  ),
                ],
              ),
            ),
            Switch(
              value: enabled,
              onChanged: (val) {
                final settings = ref.read(settingsProvider);
                var rs = settings.reminderSettings;
                rs = switch (type) {
                  MealType.breakfast => rs.copyWith(breakfastEnabled: val),
                  MealType.lunch => rs.copyWith(lunchEnabled: val),
                  MealType.snacks => rs.copyWith(snacksEnabled: val),
                  MealType.dinner => rs.copyWith(dinnerEnabled: val),
                };
                ref.read(settingsProvider.notifier).updateReminderSettings(rs);
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _OffsetChip extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _OffsetChip({required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: TextStyle(color: color, fontSize: 9, fontWeight: FontWeight.w600)),
          Text(value,
              style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                  fontSize: 11,
                  fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

// ─── Theme Selector ────────────────────────────────────────────────────────────

class _ThemeSelector extends StatelessWidget {
  final ThemeMode current;
  final WidgetRef ref;

  const _ThemeSelector({required this.current, required this.ref});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _ThemeChip(
          label: '☀️  Light',
          selected: current == ThemeMode.light,
          onTap: () => ref.read(themeModeProvider.notifier).setTheme(ThemeMode.light),
        ),
        const SizedBox(width: 8),
        _ThemeChip(
          label: '🌙  Dark',
          selected: current == ThemeMode.dark,
          onTap: () => ref.read(themeModeProvider.notifier).setTheme(ThemeMode.dark),
        ),
        const SizedBox(width: 8),
        _ThemeChip(
          label: '⚙️  System',
          selected: current == ThemeMode.system,
          onTap: () => ref.read(themeModeProvider.notifier).setTheme(ThemeMode.system),
        ),
      ],
    );
  }
}

class _ThemeChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ThemeChip({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: AppDimensions.animFast,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : AppColors.primary.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : AppColors.primary,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

// ─── Sound Picker Sheet ────────────────────────────────────────────────────────

class _SoundPickerSheet extends StatefulWidget {
  @override
  State<_SoundPickerSheet> createState() => _SoundPickerSheetState();
}

class _SoundPickerSheetState extends State<_SoundPickerSheet> {
  int _selected = 0;

  static const _sounds = [
    'Default System Sound',
    'Chime',
    'Bell',
    'Ding',
    'Notification Tone',
    'Silent (Vibrate Only)',
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.surfaceDark : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 12, bottom: 16),
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: theme.colorScheme.outlineVariant,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Text('Notification Sound',
                    style: AppTypography.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700)),
                const Spacer(),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Done'),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          ListView.builder(
            shrinkWrap: true,
            itemCount: _sounds.length,
            itemBuilder: (_, i) => RadioListTile<int>(
              value: i,
              groupValue: _selected,
              title: Text(_sounds[i]),
              onChanged: (v) => setState(() => _selected = v!),
              activeColor: AppColors.primary,
            ),
          ),
          const SizedBox(height: AppDimensions.bottomNavHeight),
        ],
      ),
    );
  }
}

// ─── Reminder Offset Picker Sheet ──────────────────────────────────────────────

class _ReminderOffsetPickerSheet extends ConsumerStatefulWidget {
  final MealType type;
  final int initialStart;
  final int initialEnd;
  final bool initialEnabled;

  const _ReminderOffsetPickerSheet({
    required this.type,
    required this.initialStart,
    required this.initialEnd,
    required this.initialEnabled,
  });

  @override
  ConsumerState<_ReminderOffsetPickerSheet> createState() => _ReminderOffsetPickerSheetState();
}

class _ReminderOffsetPickerSheetState extends ConsumerState<_ReminderOffsetPickerSheet> {
  late int _start;
  late int _end;

  static const _options = [
    (-1, 'Disabled'),
    (0, 'At meal time'),
    (5, '5 minutes before'),
    (10, '10 minutes before'),
    (15, '15 minutes before'),
    (30, '30 minutes before'),
    (60, '1 hour before'),
  ];

  @override
  void initState() {
    super.initState();
    _start = widget.initialStart;
    _end = widget.initialEnd;
  }

  void _save() {
    final settings = ref.read(settingsProvider);
    var rs = settings.reminderSettings;
    rs = switch (widget.type) {
      MealType.breakfast => rs.copyWith(breakfastStartOffset: _start, breakfastEndOffset: _end),
      MealType.lunch => rs.copyWith(lunchStartOffset: _start, lunchEndOffset: _end),
      MealType.snacks => rs.copyWith(snacksStartOffset: _start, snacksEndOffset: _end),
      MealType.dinner => rs.copyWith(dinnerStartOffset: _start, dinnerEndOffset: _end),
    };
    ref.read(settingsProvider.notifier).updateReminderSettings(rs);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.surfaceDark : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 12, bottom: 16),
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: theme.colorScheme.outlineVariant,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Text('${widget.type.displayName} Reminders',
                    style: AppTypography.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700)),
                const Spacer(),
                TextButton(
                  onPressed: _save,
                  child: const Text('Save'),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Start Reminder', style: AppTypography.sectionHeader.copyWith(fontSize: 14)),
                const SizedBox(height: 8),
                DropdownButtonFormField<int>(
                  value: _start,
                  decoration: InputDecoration(
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  ),
                  items: _options.map((e) => DropdownMenuItem(value: e.$1, child: Text(e.$2))).toList(),
                  onChanged: (v) => setState(() => _start = v!),
                ),
                
                const SizedBox(height: 24),
                
                Text('End Reminder (Before meal ends)', style: AppTypography.sectionHeader.copyWith(fontSize: 14)),
                const SizedBox(height: 8),
                DropdownButtonFormField<int>(
                  value: _end,
                  decoration: InputDecoration(
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  ),
                  items: _options.map((e) => DropdownMenuItem(value: e.$1, child: Text(e.$2))).toList(),
                  onChanged: (v) => setState(() => _end = v!),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppDimensions.bottomNavHeight),
        ],
      ),
    );
  }
}
