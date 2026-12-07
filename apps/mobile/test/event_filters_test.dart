import 'package:flutter_test/flutter_test.dart';
import 'package:pickngo_tokyo/models/event_filters.dart';
import 'package:pickngo_tokyo/models/event_summary.dart';

EventSummary _event(String id, String? categoryId, {String title = 't'}) {
  return EventSummary(
    id: id,
    titleJa: title,
    categoryId: categoryId,
    isParticipatory: true,
    startDate: DateTime(2026, 12, 8),
    endDate: DateTime(2026, 12, 8),
  );
}

void main() {
  test('resolveTaxonomyIds expands UX buckets and keeps raw taxonomy ids', () {
    expect(
      EventFilters.resolveTaxonomyIds(const ['UX_SPORTS', 'EDUCATION']),
      {'SPORTS', 'EDUCATION'},
    );
  });

  test('apply keeps only matching category_id when categories selected', () {
    final rows = [
      _event('1', 'SPORTS'),
      _event('2', 'EDUCATION'),
      _event('3', 'PUBLIC_SERVICE'),
      _event('4', null),
    ];
    final filtered = EventFilters.apply(
      rows: rows,
      categoryIds: const ['UX_SPORTS'],
    );
    expect(filtered.map((e) => e.id).toList(), ['1']);
  });

  test('apply with multiple UX buckets unions taxonomy ids', () {
    final rows = [
      _event('1', 'SPORTS'),
      _event('2', 'LIFESTYLE'),
      _event('3', 'COMMUNITY'),
    ];
    final filtered = EventFilters.apply(
      rows: rows,
      categoryIds: const ['UX_SPORTS', 'UX_HEALTH'],
    );
    expect(filtered.map((e) => e.id).toSet(), {'1', '2'});
  });

  test('null category never matches when filter active', () {
    final rows = [_event('1', null), _event('2', 'NATURE')];
    final filtered = EventFilters.apply(
      rows: rows,
      categoryIds: const ['UX_NATURE'],
    );
    expect(filtered.map((e) => e.id).toList(), ['2']);
  });

  test('empty category filter returns all rows', () {
    final rows = [_event('1', 'SPORTS'), _event('2', null)];
    expect(EventFilters.apply(rows: rows).length, 2);
  });
}
