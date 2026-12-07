import 'package:flutter_test/flutter_test.dart';
import 'package:pickngo_tokyo/models/event_taxonomy.dart';

void main() {
  test('13 taxonomy ids stay intact', () {
    expect(EventTaxonomy.ids, hasLength(13));
    expect(EventTaxonomy.ids.toSet(), hasLength(13));
  });

  test('8 UX buckets cover every taxonomy id exactly once', () {
    expect(EventTaxonomy.uxBucketIds, hasLength(8));
    final covered = <String>[];
    for (final bucket in EventTaxonomy.uxBucketIds) {
      covered.addAll(EventTaxonomy.uxBucketToCategoryIds[bucket]!);
    }
    expect(covered.toSet(), EventTaxonomy.ids.toSet());
    expect(covered, hasLength(EventTaxonomy.ids.length));
  });

  test('expandUxBuckets unions selected taxonomy ids', () {
    final ids = EventTaxonomy.expandUxBuckets(const ['UX_SPORTS', 'UX_SHOPPING']);
    expect(ids.toSet(), {'SPORTS', 'SHOPPING', 'FOOD_DRINK'});
  });

  test('uxBucketForCategory maps storage ids to UX buckets', () {
    expect(EventTaxonomy.uxBucketForCategory('EDUCATION'), 'UX_WORKSHOPS');
    expect(EventTaxonomy.uxBucketForCategory('TECHNOLOGY'), 'UX_WORKSHOPS');
    expect(EventTaxonomy.uxBucketForCategory('PUBLIC_SERVICE'), 'UX_PUBLIC');
    expect(EventTaxonomy.uxBucketForCategory(null), isNull);
  });

  test('displayLabelKey prefers UX label keys', () {
    expect(EventTaxonomy.displayLabelKey('NATURE'), 'ux_UX_NATURE');
    expect(EventTaxonomy.displayLabelKey(null), 'category');
  });

  test('normalizeCategoryId remaps legacy Gemini labels', () {
    expect(EventTaxonomy.normalizeCategoryId('SEASONAL'), 'NATURE');
    expect(EventTaxonomy.normalizeCategoryId('FAMILY'), 'ENTERTAINMENT');
    expect(EventTaxonomy.uxBucketForCategory('SEASONAL'), 'UX_NATURE');
    expect(EventTaxonomy.uxBucketForCategory('FAMILY'), 'UX_ART');
  });
}
