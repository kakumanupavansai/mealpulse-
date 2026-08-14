import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimensions.dart';
import '../../core/constants/app_strings.dart';
import '../../core/theme/app_typography.dart';

/// Professional About screen for MealPulse.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          // ── Hero App Bar ────────────────────────────────────────────────
          SliverAppBar(
            expandedHeight: 260,
            pinned: true,
            leading: const BackButton(),
            backgroundColor: Colors.transparent,
            flexibleSpace: FlexibleSpaceBar(
              background: _HeroBanner(),
              collapseMode: CollapseMode.parallax,
            ),
          ),

          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 100),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                // ── App Info ──────────────────────────────────────────────
                _InfoGroup(
                  title: 'App Information',
                  rows: [
                    _InfoRow('Version', '1.0.0'),
                    _InfoRow('Build', '1'),
                    _InfoRow('Platform', 'Android & iOS'),
                    _InfoRow('Framework', 'Flutter (Dart 3)'),
                    _InfoRow('Architecture', 'Clean Architecture + Riverpod'),
                  ],
                ),
                const SizedBox(height: 20),

                // ── Description ───────────────────────────────────────────
                _InfoGroup(
                  title: 'About',
                  rows: [],
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                    child: Text(
                      AppStrings.appDescription,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        height: 1.7,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                // ── Developer ─────────────────────────────────────────────
                _InfoGroup(
                  title: 'Developer',
                  rows: [
                    _InfoRow('Name', AppStrings.developerName),
                    _InfoRow('Email', AppStrings.developerEmail),
                    _InfoRow('GitHub', 'github.com/mealpulse'),
                  ],
                ),
                const SizedBox(height: 20),

                // ── Features ──────────────────────────────────────────────
                _FeaturesCard(),
                const SizedBox(height: 20),

                // ── Legal ─────────────────────────────────────────────────
                _InfoGroup(
                  title: 'Legal & Support',
                  rows: [],
                  child: Column(
                    children: [
                      _LinkTile(
                        icon: Icons.privacy_tip_outlined,
                        label: 'Privacy Policy',
                        onTap: () {},
                      ),
                      Divider(height: 1, indent: 56),
                      _LinkTile(
                        icon: Icons.description_outlined,
                        label: 'Terms of Service',
                        onTap: () {},
                      ),
                      Divider(height: 1, indent: 56),
                      _LinkTile(
                        icon: Icons.code_rounded,
                        label: 'Open Source Licenses',
                        onTap: () => showLicensePage(context: context),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // ── Actions ───────────────────────────────────────────────
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {},
                        icon: const Icon(Icons.share_rounded, size: 18),
                        label: const Text('Share App'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.primary,
                          side: const BorderSide(color: AppColors.primary),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () {},
                        icon: const Icon(Icons.star_rounded, size: 18),
                        label: const Text('Rate App'),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.accent,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 28),

                Center(
                  child: Column(
                    children: [
                      Text(
                        AppStrings.madeWithLove,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '© 2025 MealPulse. All rights reserved.',
                        style: TextStyle(
                          color: Theme.of(context)
                              .colorScheme
                              .onSurfaceVariant
                              .withValues(alpha: 0.5),
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Hero Banner ──────────────────────────────────────────────────────────────

class _HeroBanner extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(gradient: AppColors.splashGradient),
      child: Stack(
        children: [
          Positioned(right: -30, top: -30,
              child: _Circ(160, 0.07)),
          Positioned(left: -20, bottom: 0,
              child: _Circ(120, 0.05)),
          SafeArea(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const SizedBox(height: AppDimensions.spaceLG),
                Container(
                  width: 90,
                  height: 90,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.15),
                        blurRadius: 24,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: const Icon(Icons.restaurant_rounded,
                      color: AppColors.primary, size: 44),
                ),
                const SizedBox(height: 16),
                Text(
                  AppStrings.appName,
                  style: AppTypography.splashAppName,
                ),
                const SizedBox(height: 6),
                Text(
                  AppStrings.tagline,
                  style: AppTypography.tagline.copyWith(
                    color: Colors.white.withValues(alpha: 0.85),
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 5),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(100),
                  ),
                  child: const Text(
                    'Version 1.0.0 • Build 1',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w500),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Circ extends StatelessWidget {
  final double size;
  final double opacity;
  const _Circ(this.size, this.opacity);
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

// ─── Info Group ───────────────────────────────────────────────────────────────

class _InfoGroup extends StatelessWidget {
  final String title;
  final List<_InfoRow> rows;
  final Widget? child;

  const _InfoGroup({required this.title, required this.rows, this.child});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            title.toUpperCase(),
            style: AppTypography.chipLabel.copyWith(
              color: AppColors.primary,
              letterSpacing: 1.2,
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: isDark ? AppColors.surfaceVariantDark : Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isDark ? AppColors.outlineDark : AppColors.outlineLight,
            ),
          ),
          child: child ??
              Column(
                children: rows.indexed.map((e) {
                  final (i, row) = e;
                  return Column(
                    children: [
                      if (i > 0) const Divider(height: 1, indent: 16),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 12),
                        child: Row(
                          children: [
                            Text(
                              row.label,
                              style: TextStyle(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                                fontSize: 14,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              row.value,
                              style: TextStyle(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurface,
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                }).toList(),
              ),
        ),
      ],
    );
  }
}

class _InfoRow {
  final String label;
  final String value;
  const _InfoRow(this.label, this.value);
}

// ─── Features Card ────────────────────────────────────────────────────────────

class _FeaturesCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final features = [
      (Icons.document_scanner_rounded, 'OCR Scanning', AppColors.primary),
      (Icons.notifications_active_rounded, 'Smart Reminders', AppColors.accent),
      (Icons.wifi_off_rounded, '100% Offline', AppColors.success),
      (Icons.calendar_month_rounded, 'Monthly Calendar', AppColors.info),
      (Icons.favorite_rounded, 'Favourite Meals', AppColors.error),
      (Icons.dark_mode_rounded, 'Dark Mode', const Color(0xFF7C3AED)),
    ];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.surfaceVariantDark : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark ? AppColors.outlineDark : AppColors.outlineLight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 14),
            child: Text(
              'FEATURES',
              style: AppTypography.chipLabel.copyWith(
                color: AppColors.primary,
                letterSpacing: 1.2,
              ),
            ),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: features
                .map(
                  (f) => Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: f.$3.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(100),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(f.$1, size: 13, color: f.$3),
                        const SizedBox(width: 5),
                        Text(
                          f.$2,
                          style: TextStyle(
                            color: f.$3,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
                .toList(),
          ),
        ],
      ),
    );
  }
}

// ─── Link Tile ────────────────────────────────────────────────────────────────

class _LinkTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _LinkTile({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon,
          color: Theme.of(context).colorScheme.onSurfaceVariant, size: 22),
      title: Text(label, style: AppTypography.settingsTile),
      trailing: Icon(Icons.chevron_right_rounded,
          color: Theme.of(context).colorScheme.onSurfaceVariant),
      onTap: onTap,
    );
  }
}
