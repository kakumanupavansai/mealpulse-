import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/services/storage_service.dart';
import 'service_providers.dart';
import 'meal_provider.dart';

/// Search query string.
final searchQueryProvider = StateProvider<String>((ref) => '');

/// In-memory recent searches
final recentSearchesProvider = StateProvider<List<String>>((ref) => []);

/// Live Hive-backed search results.
/// Re-runs whenever the query or the menu data changes.
final searchResultsProvider =
    FutureProvider<List<MealSearchResult>>((ref) async {
  final query = ref.watch(searchQueryProvider).trim();
  if (query.isEmpty) return [];
  // Watch the notifier so results refresh when menus change.
  ref.watch(menuNotifierProvider);
  final storage = ref.read(storageServiceProvider);
  return storage.searchMeals(query);
});
