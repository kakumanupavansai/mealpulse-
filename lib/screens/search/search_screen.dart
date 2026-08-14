import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../providers/search_provider.dart';
import '../../core/services/storage_service.dart';
import '../../models/meal_type.dart';
import '../../widgets/common/empty_state_widget.dart';

/// Full-page search screen accessible from the home app bar.
class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  late final TextEditingController _ctrl;
  late final FocusNode _focus;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController();
    _focus = FocusNode();
    WidgetsBinding.instance.addPostFrameCallback((_) => _focus.requestFocus());
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = ref.watch(searchQueryProvider);
    final results = ref.watch(searchResultsProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () {
            ref.read(searchQueryProvider.notifier).state = '';
            Navigator.pop(context);
          },
        ),
        title: Padding(
          padding: const EdgeInsets.only(right: 12),
          child: Container(
            height: 44,
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(14),
            ),
            child: TextField(
              controller: _ctrl,
              focusNode: _focus,
              onChanged: (v) =>
                  ref.read(searchQueryProvider.notifier).state = v,
              onSubmitted: (v) {
                if (v.trim().isNotEmpty) {
                  final recents = ref.read(recentSearchesProvider);
                  if (!recents.contains(v.trim())) {
                    ref.read(recentSearchesProvider.notifier).state = [v.trim(), ...recents].take(5).toList();
                  }
                }
              },
              style: AppTypography.textTheme.bodyLarge?.copyWith(
                color: theme.colorScheme.onSurface,
              ),
              decoration: InputDecoration(
                hintText: 'Search meals, food items…',
                hintStyle: TextStyle(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontSize: 14,
                ),
                border: InputBorder.none,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                prefixIcon: Icon(Icons.search_rounded,
                    color: AppColors.primary, size: 20),
                suffixIcon: query.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.close_rounded, size: 18),
                        onPressed: () {
                          _ctrl.clear();
                          ref.read(searchQueryProvider.notifier).state = '';
                        },
                      )
                    : null,
              ),
            ),
          ),
        ),
      ),
      body: query.isEmpty
          ? _SearchIdleState(onSuggestionTap: (s) {
              _ctrl.text = s;
              ref.read(searchQueryProvider.notifier).state = s;
              final recents = ref.read(recentSearchesProvider);
              if (!recents.contains(s)) {
                ref.read(recentSearchesProvider.notifier).state = [s, ...recents].take(5).toList();
              }
            })
          : results.when(
              data: (data) => data.isEmpty
                  ? _SearchEmptyState(query: query)
                  : _SearchResults(results: data),
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, st) => Center(child: Text('Error: $err')),
            ),
    );
  }
}

// ─── Idle State ───────────────────────────────────────────────────────────────

class _SearchIdleState extends ConsumerWidget {
  final void Function(String) onSuggestionTap;
  const _SearchIdleState({required this.onSuggestionTap});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final recents = ref.watch(recentSearchesProvider);
    final suggestions = [
      'Idli', 'Sambar', 'Biryani', 'Dal', 'Chapati', 'Paneer', 'Chai', 'Rice'
    ];

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (recents.isNotEmpty) ...[
            Text(
              'Recent Searches',
              style: AppTypography.sectionHeader.copyWith(
                color: theme.colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: recents
                  .map(
                    (s) => GestureDetector(
                      onTap: () => onSuggestionTap(s),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(100),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.history_rounded, size: 14, color: theme.colorScheme.onSurfaceVariant),
                            const SizedBox(width: 6),
                            Text(
                              s,
                              style: TextStyle(
                                color: theme.colorScheme.onSurfaceVariant,
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 28),
          ],
          Text(
            'Popular Items',
            style: AppTypography.sectionHeader.copyWith(
              color: theme.colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: suggestions
                .map(
                  (s) => GestureDetector(
                    onTap: () => onSuggestionTap(s),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: AppColors.primaryContainer,
                        borderRadius: BorderRadius.circular(100),
                        border: Border.all(
                            color: AppColors.primary.withValues(alpha: 0.2)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.search_rounded,
                              size: 14, color: AppColors.primary),
                          const SizedBox(width: 4),
                          Text(
                            s,
                            style: const TextStyle(
                              color: AppColors.primary,
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 28),
          Text(
            'Browse by Meal',
            style: AppTypography.sectionHeader.copyWith(
              color: theme.colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 12),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 2.2,
            children: MealType.values
                .map((t) => _MealTypeChip(
                      type: t,
                      onTap: () => onSuggestionTap(t.displayName),
                    ))
                .toList(),
          ),
        ],
      ),
    );
  }
}

class _MealTypeChip extends StatelessWidget {
  final MealType type;
  final VoidCallback onTap;

  const _MealTypeChip({required this.type, required this.onTap});

  Color get _accent => switch (type) {
        MealType.breakfast => AppColors.breakfastColor,
        MealType.lunch => AppColors.lunchColor,
        MealType.snacks => AppColors.snacksColor,
        MealType.dinner => AppColors.dinnerColor,
      };

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: _accent.withValues(alpha: isDark ? 0.15 : 0.1),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _accent.withValues(alpha: 0.25)),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            Text(type.emoji, style: const TextStyle(fontSize: 22)),
            const SizedBox(width: 8),
            Text(
              type.displayName,
              style: TextStyle(
                color: _accent,
                fontWeight: FontWeight.w700,
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Results ──────────────────────────────────────────────────────────────────

class _SearchResults extends StatelessWidget {
  final List<MealSearchResult> results;
  const _SearchResults({required this.results});

  @override
  Widget build(BuildContext context) {
    // Group by meal type
    final grouped = <MealType, List<MealSearchResult>>{};
    for (final r in results) {
      grouped.putIfAbsent(r.meal.type, () => []).add(r);
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 80),
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(
            '${results.length} result${results.length == 1 ? '' : 's'} found',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 13,
            ),
          ),
        ),
        ...grouped.entries.map((entry) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _GroupHeader(type: entry.key),
                const SizedBox(height: 8),
                ...entry.value.map((r) => _ResultTile(result: r)),
                const SizedBox(height: 16),
              ],
            )),
      ],
    );
  }
}

class _GroupHeader extends StatelessWidget {
  final MealType type;
  const _GroupHeader({required this.type});

  Color get _accent => switch (type) {
        MealType.breakfast => AppColors.breakfastColor,
        MealType.lunch => AppColors.lunchColor,
        MealType.snacks => AppColors.snacksColor,
        MealType.dinner => AppColors.dinnerColor,
      };

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(type.emoji),
        const SizedBox(width: 6),
        Text(
          type.displayName,
          style: TextStyle(
            color: _accent,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _ResultTile extends StatelessWidget {
  final MealSearchResult result;
  const _ResultTile({required this.result});

  Color get _accent => switch (result.meal.type) {
        MealType.breakfast => AppColors.breakfastColor,
        MealType.lunch => AppColors.lunchColor,
        MealType.snacks => AppColors.snacksColor,
        MealType.dinner => AppColors.dinnerColor,
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final food = result.foodItem;
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? AppColors.surfaceVariantDark : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark ? AppColors.outlineDark : AppColors.outlineLight,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: _accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Center(
                child: Icon(Icons.restaurant_rounded, color: _accent, size: 20)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  food.name,
                  style: AppTypography.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
                if (food.description != null)
                  Text(
                    food.description!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: (food.category == 'Non-Veg'
                      ? AppColors.error
                      : food.category == 'Special'
                          ? AppColors.accent
                          : AppColors.success)
                  .withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(100),
            ),
            child: Text(
              food.category == 'Non-Veg'
                  ? '🍗 Non-Veg'
                  : food.category == 'Special'
                      ? '⭐ Special'
                      : '🥦 Veg',
              style: TextStyle(
                color: food.category == 'Non-Veg'
                    ? AppColors.error
                    : food.category == 'Special'
                        ? AppColors.accent
                        : AppColors.success,
                fontSize: 10,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Empty State ──────────────────────────────────────────────────────────────

class _SearchEmptyState extends StatelessWidget {
  final String query;
  const _SearchEmptyState({required this.query});

  @override
  Widget build(BuildContext context) {
    return EmptyStateWidget(
      icon: Icons.search_off_rounded,
      title: 'No results for "$query"',
      subtitle: 'Try a different keyword or browse by meal type.',
    );
  }
}
