import 'package:flutter_test/flutter_test.dart';
import 'package:pickngo_tokyo/models/event_summary.dart';
import 'package:pickngo_tokyo/models/tokyo_area.dart';

void main() {
  test('TokyoArea localizes name by locale', () {
    const area = TokyoArea(
      code: 'shinjuku',
      areaType: 'ward',
      nameJa: '新宿区',
      nameEn: 'Shinjuku',
      nameKo: '신주쿠구',
      latitude: 35.6938,
      longitude: 139.7034,
    );

    expect(area.localizedName('ja'), '新宿区');
    expect(area.localizedName('en'), 'Shinjuku');
    expect(area.localizedName('ko'), '신주쿠구');
    expect(area.isWard, isTrue);
  });

  test('EventSummary falls back to Japanese title', () {
    final event = EventSummary.fromJson({
      'id': 'e1',
      'title_ja': '祭り',
      'title_en': '',
      'is_participatory': true,
      'start_date': '2026-04-01',
      'end_date': '2026-04-02',
      'distance_meters': 1200,
    });

    expect(event.localizedTitle('en'), '祭り');
    expect(event.isParticipatory, isTrue);
    expect(event.distanceMeters, 1200);
  });
}
