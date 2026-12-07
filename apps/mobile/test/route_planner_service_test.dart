import 'package:flutter_test/flutter_test.dart';
import 'package:pickngo_tokyo/models/event_summary.dart';
import 'package:pickngo_tokyo/models/route_candidate.dart';
import 'package:pickngo_tokyo/models/tokyo_area.dart';
import 'package:pickngo_tokyo/services/route_planner_service.dart';

void main() {
  const shibuya = TokyoArea(
    code: 'Shibuya-ku',
    areaType: 'ward',
    nameJa: '渋谷区',
    nameEn: 'Shibuya',
    nameKo: '시부야구',
    latitude: 35.6636,
    longitude: 139.6977,
  );
  const shinjuku = TokyoArea(
    code: 'Shinjuku-ku',
    areaType: 'ward',
    nameJa: '新宿区',
    nameEn: 'Shinjuku',
    nameKo: '신주쿠구',
    latitude: 35.6938,
    longitude: 139.7034,
  );
  const hachioji = TokyoArea(
    code: 'Hachioji-shi',
    areaType: 'city',
    nameJa: '八王子市',
    nameEn: 'Hachioji',
    nameKo: '하치오지시',
    latitude: 35.6664,
    longitude: 139.3160,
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
          tokyoAreaEn: 'Shibuya-ku',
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
        areas: const [shibuya],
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
    expect(built.first.lodging.options, isNotEmpty);
  });

  test('excludeEventIds does not fall back to a duplicate lead', () {
    final planner = RoutePlannerService();
    final pool = [
      for (var i = 0; i < 4; i++)
        EventSummary(
          id: 'dup-pool-$i',
          titleJa: 'イベント$i',
          isParticipatory: true,
          startDate: DateTime(2026, 12, 7),
          endDate: DateTime(2026, 12, 20),
          sourceUrl: 'https://example.com/$i',
          latitude: shinjuku.latitude,
          longitude: shinjuku.longitude,
          tokyoAreaEn: 'Shinjuku-ku',
        ),
    ];
    final used = <RouteThemeProfile>[];
    final usedIds = <String>{};
    final leads = <String>[];
    for (var i = 0; i < 3; i++) {
      final next = planner.buildNextCandidate(
        pool: pool,
        areas: const [shinjuku],
        startDate: DateTime(2026, 12, 7),
        endDate: DateTime(2026, 12, 8),
        alreadyUsed: used,
        transport: TransportMode.transit,
        excludeEventIds: usedIds,
      );
      if (next == null) break;
      used.add(next.theme);
      usedIds.addAll(next.stops.map((s) => s.event.id));
      leads.add(next.stops.first.event.id);
    }
    expect(leads, isNotEmpty);
    expect(leads.toSet().length, leads.length);
  });

  test('diverse builder keeps distinct leads on a tiny same-coordinate pool', () {
    final planner = RoutePlannerService();
    final pool = [
      for (var i = 0; i < 4; i++)
        EventSummary(
          id: 'tiny-$i',
          titleJa: '小さなイベント$i',
          categoryId: 'SHOPPING',
          isParticipatory: true,
          startDate: DateTime(2026, 12, 7),
          endDate: DateTime(2026, 12, 20),
          sourceUrl: 'https://example.com/t$i',
          latitude: shinjuku.latitude,
          longitude: shinjuku.longitude,
          tokyoAreaEn: 'Shinjuku-ku',
        ),
    ];
    final cards = planner.buildDiverseThemeCandidates(
      pool: pool,
      areas: const [shinjuku],
      startDate: DateTime(2026, 12, 8),
      endDate: DateTime(2026, 12, 9),
      transport: TransportMode.transit,
      interestQuery: 'グルメ',
      count: 3,
    );
    expect(cards.length, 3);
    final leadTitles = cards.map((c) => c.stops.first.event.titleJa).toSet();
    expect(leadTitles.length, 3);
  });

  test('diverse builder prefers disjoint companion titles across cards', () {
    final planner = RoutePlannerService();
    final pool = [
      for (var i = 0; i < 12; i++)
        EventSummary(
          id: 'wide-$i',
          titleJa: '広域イベント$i',
          isParticipatory: true,
          startDate: DateTime(2026, 12, 7),
          endDate: DateTime(2026, 12, 20),
          sourceUrl: 'https://example.com/w$i',
          latitude: shinjuku.latitude + i * 0.001,
          longitude: shinjuku.longitude + i * 0.001,
          tokyoAreaEn: 'Shinjuku-ku',
        ),
    ];
    final cards = planner.buildDiverseThemeCandidates(
      pool: pool,
      areas: const [shinjuku],
      startDate: DateTime(2026, 12, 8),
      endDate: DateTime(2026, 12, 9),
      transport: TransportMode.transit,
      count: 3,
    );
    expect(cards.length, 3);
    final allTitles = <String>{};
    for (final card in cards) {
      for (final stop in card.stops) {
        expect(allTitles.add(stop.event.titleJa), isTrue);
      }
    }
  });

  test('multi-area candidate includes stops from each selected city', () {
    final planner = RoutePlannerService();
    final pool = <EventSummary>[
      for (var i = 0; i < 4; i++)
        EventSummary(
          id: 'shinjuku-$i',
          titleJa: '新宿イベント$i',
          isParticipatory: true,
          startDate: DateTime(2026, 12, 7),
          endDate: DateTime(2026, 12, 20),
          sourceUrl: 'https://example.com/s$i',
          latitude: shinjuku.latitude,
          longitude: shinjuku.longitude,
          tokyoAreaEn: 'Shinjuku-ku',
        ),
      for (var i = 0; i < 4; i++)
        EventSummary(
          id: 'shibuya-$i',
          titleJa: '渋谷イベント$i',
          isParticipatory: true,
          startDate: DateTime(2026, 12, 7),
          endDate: DateTime(2026, 12, 20),
          sourceUrl: 'https://example.com/b$i',
          latitude: shibuya.latitude,
          longitude: shibuya.longitude,
          tokyoAreaEn: 'Shibuya-ku',
        ),
      for (var i = 0; i < 4; i++)
        EventSummary(
          id: 'hachioji-$i',
          titleJa: '八王子イベント$i',
          isParticipatory: true,
          startDate: DateTime(2026, 12, 7),
          endDate: DateTime(2026, 12, 20),
          sourceUrl: 'https://example.com/h$i',
          latitude: hachioji.latitude,
          longitude: hachioji.longitude,
          tokyoAreaEn: 'Hachioji-shi',
        ),
    ];

    final candidate = planner.buildNextCandidate(
      pool: pool,
      areas: const [shinjuku, shibuya, hachioji],
      startDate: DateTime(2026, 12, 7),
      endDate: DateTime(2026, 12, 9),
      alreadyUsed: const [],
      transport: TransportMode.transit,
    );

    expect(candidate, isNotNull);
    final areasInStops =
        candidate!.stops.map((s) => s.event.tokyoAreaEn).toSet();
    expect(areasInStops, containsAll(['Shinjuku-ku', 'Shibuya-ku', 'Hachioji-shi']));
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
