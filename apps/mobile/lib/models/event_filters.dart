import 'event_summary.dart';
import 'event_taxonomy.dart';

/// Strict interest / category filtering for event lists and route pools.
abstract final class EventFilters {
  /// Accepts UX bucket IDs (`UX_SPORTS`) and/or raw taxonomy IDs (`SPORTS`).
  static Set<String> resolveTaxonomyIds(Iterable<String> selected) {
    final out = <String>{};
    for (final raw in selected) {
      final id = raw.trim();
      if (id.isEmpty) continue;
      final fromBucket = EventTaxonomy.uxBucketToCategoryIds[id];
      if (fromBucket != null) {
        out.addAll(fromBucket);
        continue;
      }
      if (EventTaxonomy.ids.contains(id)) {
        out.add(id);
      }
    }
    return out;
  }

  static bool matchesCategory(EventSummary event, Set<String> allowedTaxonomyIds) {
    if (allowedTaxonomyIds.isEmpty) return true;
    final id = EventTaxonomy.normalizeCategoryId(event.categoryId);
    if (id == null || id.isEmpty) return false;
    return allowedTaxonomyIds.contains(id);
  }

  static bool matchesInterest(EventSummary event, String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    final hay = [
      event.titleJa,
      event.titleEn ?? '',
      event.titleKo ?? '',
      event.venueNameJa ?? '',
      event.categoryId ?? '',
    ].join(' ').toLowerCase();
    return hay.contains(q);
  }

  /// When [categoryIds] is non-empty, only events whose `category_id` is in the
  /// resolved taxonomy set are kept. Interest query is AND-combined.
  static List<EventSummary> apply({
    required List<EventSummary> rows,
    List<String> categoryIds = const [],
    String interestQuery = '',
  }) {
    final allowed = resolveTaxonomyIds(categoryIds);
    final q = interestQuery.trim();
    if (allowed.isEmpty && q.isEmpty) return rows;

    return rows
        .where(
          (e) => matchesCategory(e, allowed) && matchesInterest(e, q),
        )
        .toList();
  }
}
