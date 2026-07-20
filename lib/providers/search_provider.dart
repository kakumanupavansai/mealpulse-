import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/data/dummy_data.dart';

/// Search query string.
final searchQueryProvider = StateProvider<String>((ref) => '');

/// Filtered search results based on the current query.
final searchResultsProvider = Provider<List<SearchFoodResult>>((ref) {
  final query = ref.watch(searchQueryProvider).trim().toLowerCase();
  if (query.isEmpty) return [];
  return DummyData.allSearchItems
      .where((r) =>
          r.food.name.toLowerCase().contains(query) ||
          (r.food.description?.toLowerCase().contains(query) ?? false))
      .toList();
});
