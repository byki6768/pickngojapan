import 'package:flutter_test/flutter_test.dart';
import 'package:pickngo_tokyo/models/event_summary.dart';
import 'package:pickngo_tokyo/models/route_candidate.dart';
import 'package:pickngo_tokyo/models/tokyo_area.dart';
import 'package:pickngo_tokyo/services/route_planner_service.dart';

void main() {
  const area = TokyoArea(
    code: 'Shibuya-ku',
    areaType: 'ward',
    nameJa: '渋谷区',
    nameEn: 'Shibuya',
    nameKo: '시부야구',
    latitude: 35.6636,
    longitude: 139.6977,
  );

  List<EventSummary> samplePool() {
    return [
      for (var i = 0; i < 8; i++)
        EventSummary(
          id: 'e$i',
          titleJa: i.isEven ? '講座 $i' : '展示 $i',
          categoryId: i.isEven ? 'EDUCATION' : 'ART_CULTURE',
          isParticipatory: i.isEven,
          startDate: DateTime(2026, 12, 7 + (i % 5)),
          endDate: DateTime(2026, 12, 10 + (i % 5)),
          sourceUrl: 'https://example.com/$i',
          latitude: 35.66 + i * 0.001,
          longitude: 139.69 + i * 0.001,
        ),
    ];
  }

  test('builds up to five distinct theme candidates', () {
    final planner = RoutePlannerService();
    final pool = samplePool();
    final used = <RouteThemeProfile>[];
    final built = <RouteCandidate>[];
    for (var i = 0; i < 6; i++) {
      final next = planner.buildNextCandidate(
        pool: pool,
        area: area,
        startDate: DateTime(2026, 12, 7),
        endDate: DateTime(2026, 12, 12),
        alreadyUsed: used,
        transport: TransportMode.transit,
        interestQuery: '講座',
      );
      if (next == null) break;
      built.add(next);
      used.add(next.theme);
    }
    expect(built.length, RoutePlannerService.maxCandidates);
    expect(built.map((c) => c.theme).toSet().length, 5);
    expect(built.first.stops, isNotEmpty);
  });

  test('google maps URL includes travelmode and origin', () {
    final uri = RoutePlannerService.googleMapsDirectionsUrl(
      dayStops: [
        RouteStop(
          event: samplePool().first,
          dayIndex: 0,
          orderInDay: 0,
          latitude: 35.66,
          longitude: 139.70,
          usesAreaCentroid: false,
        ),
        RouteStop(
          event: samplePool()[1],
          dayIndex: 0,
          orderInDay: 1,
          latitude: 35.67,
          longitude: 139.71,
          usesAreaCentroid: false,
        ),
      ],
      transport: TransportMode.walking,
    );
    expect(uri.host, 'www.google.com');
    expect(uri.queryParameters['travelmode'], 'walking');
    expect(uri.queryParameters['origin'], contains('35.66'));
  });
}
