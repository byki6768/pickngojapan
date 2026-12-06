import '../models/event_summary.dart';
import '../models/route_candidate.dart';
import '../models/tokyo_area.dart';

/// Deterministic route builder (ADR-007): no invented fees/durations.
/// Themes differentiate selection; travel times are not fabricated.
class RoutePlannerService {
  static const maxCandidates = 5;

  static const themeOrder = <RouteThemeProfile>[
    RouteThemeProfile.minimizeTravel,
    RouteThemeProfile.interestFit,
    RouteThemeProfile.maximizeEvents,
    RouteThemeProfile.leisurelyPace,
    RouteThemeProfile.costEfficient,
  ];

  RouteCandidate? buildNextCandidate({
    required List<EventSummary> pool,
    required TokyoArea area,
    required DateTime startDate,
    required DateTime endDate,
    required List<RouteThemeProfile> alreadyUsed,
    required TransportMode transport,
    String interestQuery = '',
  }) {
    if (alreadyUsed.length >= maxCandidates) return null;

    final theme = themeOrder.firstWhere(
      (t) => !alreadyUsed.contains(t),
      orElse: () => themeOrder.first,
    );

    final routeReady = pool.where((e) {
      final lat = e.latitude ?? area.latitude;
      final lon = e.longitude ?? area.longitude;
      return e.sourceUrl != null && e.sourceUrl!.isNotEmpty && lat != 0 && lon != 0;
    }).toList();

    if (routeReady.isEmpty) return null;

    final ranked = _rank(routeReady, theme: theme, area: area, interestQuery: interestQuery);
    final days = endDate.difference(startDate).inDays + 1;
    final perDayCap = theme == RouteThemeProfile.leisurelyPace
        ? 2
        : theme == RouteThemeProfile.maximizeEvents
            ? 4
            : 3;

    final stops = <RouteStop>[];
    final usedIds = <String>{};
    for (var day = 0; day < days; day++) {
      var order = 0;
      for (final event in ranked) {
        if (usedIds.contains(event.id)) continue;
        if (!_eventOverlapsDay(event, startDate.add(Duration(days: day)))) continue;
        if (order >= perDayCap) break;
        final lat = event.latitude ?? area.latitude;
        final lon = event.longitude ?? area.longitude;
        stops.add(
          RouteStop(
            event: event,
            dayIndex: day,
            orderInDay: order,
            latitude: lat,
            longitude: lon,
            usesAreaCentroid: event.latitude == null || event.longitude == null,
          ),
        );
        usedIds.add(event.id);
        order++;
      }
    }

    if (stops.isEmpty) {
      // Fallback: pack top events across days without day-overlap filter miss.
      var day = 0;
      var order = 0;
      for (final event in ranked.take(perDayCap * days.clamp(1, 7))) {
        final lat = event.latitude ?? area.latitude;
        final lon = event.longitude ?? area.longitude;
        stops.add(
          RouteStop(
            event: event,
            dayIndex: day,
            orderInDay: order,
            latitude: lat,
            longitude: lon,
            usesAreaCentroid: event.latitude == null || event.longitude == null,
          ),
        );
        order++;
        if (order >= perDayCap) {
          order = 0;
          day++;
          if (day >= days) break;
        }
      }
    }

    if (stops.isEmpty) return null;

    return RouteCandidate(
      index: alreadyUsed.length + 1,
      theme: theme,
      stops: stops,
      transport: transport,
      lodging: LodgingSuggestion(
        areaLabel: area.nameJa,
        guideNote:
            'Recommend lodging near ${area.nameEn} station / area center. '
            'Live inventory and prices are not provided.',
        searchUrl:
            'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent('${area.nameEn} hotel Tokyo')}',
      ),
    );
  }

  List<EventSummary> _rank(
    List<EventSummary> events, {
    required RouteThemeProfile theme,
    required TokyoArea area,
    required String interestQuery,
  }) {
    final copy = [...events];
    final q = interestQuery.trim().toLowerCase();
    copy.sort((a, b) {
      switch (theme) {
        case RouteThemeProfile.minimizeTravel:
          return _dist(a, area).compareTo(_dist(b, area));
        case RouteThemeProfile.interestFit:
          return _interestScore(b, q).compareTo(_interestScore(a, q));
        case RouteThemeProfile.maximizeEvents:
          return a.startDate.compareTo(b.startDate);
        case RouteThemeProfile.leisurelyPace:
          final byPart = (b.isParticipatory ? 1 : 0).compareTo(a.isParticipatory ? 1 : 0);
          if (byPart != 0) return byPart;
          return a.startDate.compareTo(b.startDate);
        case RouteThemeProfile.costEfficient:
          // No fees invented: prefer participatory public/education categories as proxy.
          final sa = _costProxy(a);
          final sb = _costProxy(b);
          if (sa != sb) return sa.compareTo(sb);
          return a.startDate.compareTo(b.startDate);
      }
    });
    return copy;
  }

  double _dist(EventSummary e, TokyoArea area) {
    final lat = e.latitude ?? area.latitude;
    final lon = e.longitude ?? area.longitude;
    final dLat = lat - area.latitude;
    final dLon = lon - area.longitude;
    return dLat * dLat + dLon * dLon;
  }

  int _interestScore(EventSummary e, String q) {
    if (q.isEmpty) return e.isParticipatory ? 2 : 1;
    final hay = '${e.titleJa} ${e.titleEn ?? ''} ${e.categoryId ?? ''} ${e.venueNameJa ?? ''}'
        .toLowerCase();
    var score = 0;
    for (final token in q.split(RegExp(r'\s+'))) {
      if (token.isNotEmpty && hay.contains(token)) score += 3;
    }
    if (e.isParticipatory) score += 1;
    return score;
  }

  int _costProxy(EventSummary e) {
    final cat = e.categoryId ?? '';
    if (cat == 'PUBLIC_SERVICE' || cat == 'EDUCATION' || cat == 'COMMUNITY') return 0;
    if (e.isParticipatory) return 1;
    return 2;
  }

  bool _eventOverlapsDay(EventSummary event, DateTime day) {
    final d = DateTime(day.year, day.month, day.day);
    final start = DateTime(event.startDate.year, event.startDate.month, event.startDate.day);
    final end = DateTime(event.endDate.year, event.endDate.month, event.endDate.day);
    return !d.isBefore(start) && !d.isAfter(end);
  }

  static Uri googleMapsDirectionsUrl({
    required List<RouteStop> dayStops,
    required TransportMode transport,
  }) {
    if (dayStops.isEmpty) {
      return Uri.parse('https://www.google.com/maps');
    }
    final origin = '${dayStops.first.latitude},${dayStops.first.longitude}';
    final destination =
        '${dayStops.last.latitude},${dayStops.last.longitude}';
    final waypoints = dayStops.length <= 2
        ? null
        : dayStops
            .sublist(1, dayStops.length - 1)
            .map((s) => '${s.latitude},${s.longitude}')
            .join('|');
    return Uri.https('www.google.com', '/maps/dir/', {
      'api': '1',
      'origin': origin,
      'destination': destination,
      if (waypoints != null && waypoints.isNotEmpty) 'waypoints': waypoints,
      'travelmode': transport.id,
    });
  }
}
