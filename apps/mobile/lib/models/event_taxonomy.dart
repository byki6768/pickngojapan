/// Language-independent category IDs (docs/02) plus UX 8-bucket grouping.
/// Storage always uses the 13 taxonomy IDs; the picker shows [uxBucketIds].
abstract final class EventTaxonomy {
  static const ids = <String>[
    'FOOD_DRINK',
    'SHOPPING',
    'ART_CULTURE',
    'MUSIC',
    'ENTERTAINMENT',
    'SPORTS',
    'TECHNOLOGY',
    'NATURE',
    'FESTIVAL',
    'EDUCATION',
    'LIFESTYLE',
    'COMMUNITY',
    'PUBLIC_SERVICE',
  ];

  /// Pilot UX buckets (option B). Each expands to one or more [ids].
  static const uxBucketIds = <String>[
    'UX_SPORTS',
    'UX_WORKSHOPS',
    'UX_ART',
    'UX_PUBLIC',
    'UX_HEALTH',
    'UX_COMMUNITY',
    'UX_SHOPPING',
    'UX_NATURE',
  ];

  static const Map<String, List<String>> uxBucketToCategoryIds = {
    'UX_SPORTS': ['SPORTS'],
    'UX_WORKSHOPS': ['EDUCATION', 'TECHNOLOGY'],
    'UX_ART': ['ART_CULTURE', 'MUSIC', 'ENTERTAINMENT', 'FESTIVAL'],
    'UX_PUBLIC': ['PUBLIC_SERVICE'],
    'UX_HEALTH': ['LIFESTYLE'],
    'UX_COMMUNITY': ['COMMUNITY'],
    'UX_SHOPPING': ['SHOPPING', 'FOOD_DRINK'],
    'UX_NATURE': ['NATURE'],
  };

  static String labelKey(String id) => 'cat_$id';

  static String uxLabelKey(String bucketId) => 'ux_$bucketId';

  /// Expand selected UX buckets into taxonomy IDs for list filtering.
  static List<String> expandUxBuckets(Iterable<String> bucketIds) {
    final out = <String>{};
    for (final bucket in bucketIds) {
      final cats = uxBucketToCategoryIds[bucket];
      if (cats != null) out.addAll(cats);
    }
    return out.toList();
  }

  /// Map a stored taxonomy ID to its UX bucket (or null if unknown).
  static String? uxBucketForCategory(String? categoryId) {
    final id = normalizeCategoryId(categoryId);
    if (id == null || id.isEmpty) return null;
    for (final entry in uxBucketToCategoryIds.entries) {
      if (entry.value.contains(id)) return entry.key;
    }
    return null;
  }

  /// Prefer UX bucket label; fall back to raw taxonomy label key.
  static String displayLabelKey(String? categoryId) {
    final bucket = uxBucketForCategory(categoryId);
    if (bucket != null) return uxLabelKey(bucket);
    if (categoryId != null && categoryId.isNotEmpty) {
      return labelKey(normalizeCategoryId(categoryId) ?? categoryId);
    }
    return 'category';
  }

  /// Legacy Gemini labels → canonical 13 IDs (collector also remaps on write).
  static const Map<String, String> legacyAliases = {
    'SEASONAL': 'NATURE',
    'FAMILY': 'ENTERTAINMENT',
  };

  static String? normalizeCategoryId(String? categoryId) {
    if (categoryId == null) return null;
    final id = categoryId.trim().toUpperCase();
    if (id.isEmpty) return null;
    if (ids.contains(id)) return id;
    return legacyAliases[id];
  }
}
