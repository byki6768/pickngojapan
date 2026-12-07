import 'dart:collection';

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
    required List<TokyoArea> areas,
    required DateTime startDate,
    required DateTime endDate,
    required List<RouteThemeProfile> alreadyUsed,
    required TransportMode transport,
    String interestQuery = '',
    Set<String> excludeEventIds = const {},
  }) {
    if (alreadyUsed.length >= maxCandidates) return null;
    if (areas.isEmpty) return null;

    final theme = themeOrder.firstWhere(
      (t) => !alreadyUsed.contains(t),
      orElse: () => themeOrder.first,
    );

    final primary = areas.first;
    final routeReady = pool.where((e) {
      final home = _homeArea(e, areas);
      final lat = e.latitude ?? home.latitude;
      final lon = e.longitude ?? home.longitude;
      return e.sourceUrl != null && e.sourceUrl!.isNotEmpty && lat != 0 && lon != 0;
    }).toList();

    if (routeReady.isEmpty) return null;

    // Prefer events not already featured on earlier candidates so cards diverge.
    // Do NOT fall back to the full pool — that reused the same lead event.
    final selectionPool = excludeEventIds.isEmpty
        ? routeReady
        : routeReady.where((e) => !excludeEventIds.contains(e.id)).toList();
    if (selectionPool.isEmpty) return null;

    final ranked = _rank(
      selectionPool,
      theme: theme,
      areas: areas,
      interestQuery: interestQuery,
      diversitySalt: alreadyUsed.length,
    );
    final days = endDate.difference(startDate).inDays + 1;
    final perDayCap = theme == RouteThemeProfile.leisurelyPace
        ? 2
        : theme == RouteThemeProfile.maximizeEvents
            ? 4
            : 3;

    final stops = <RouteStop>[];
    final usedIds = <String>{};
    for (var day = 0; day < days; day++) {
      final dayDate = startDate.add(Duration(days: day));
      final dayPool = ranked
          .where((e) => !usedIds.contains(e.id) && _eventOverlapsDay(e, dayDate))
          .toList();
      final picked = _pickBalanced(dayPool, areas: areas, cap: perDayCap);
      var order = 0;
      for (final event in picked) {
        final home = _homeArea(event, areas);
        final lat = event.latitude ?? home.latitude;
        final lon = event.longitude ?? home.longitude;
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
      final picked = _pickBalanced(
        ranked,
        areas: areas,
        cap: perDayCap * days.clamp(1, 7),
      );
      var day = 0;
      var order = 0;
      for (final event in picked) {
        final home = _homeArea(event, areas);
        final lat = event.latitude ?? home.latitude;
        final lon = event.longitude ?? home.longitude;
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

    final areaNames = areas.map((a) => a.nameEn).join(', ');
    final lodgingOptions = _buildLodgingOptions(areas);
    return RouteCandidate(
      index: alreadyUsed.length + 1,
      theme: theme,
      stops: stops,
      transport: transport,
      lodging: LodgingSuggestion(
        areaLabel: areas.map((a) => a.nameJa).join(' / '),
        guideNote:
            'Recommend lodging near selected areas ($areaNames). '
            'Live inventory and prices are not provided.',
        searchUrl: lodgingOptions.isNotEmpty
            ? lodgingOptions.first.searchUrl
            : 'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent('${primary.nameEn} hotel Tokyo')}',
        options: lodgingOptions,
      ),
    );
  }

  /// Build up to [count] theme cards with **distinct lead events** (by id + title).
  ///
  /// Used by AI Pick Screen 3: sequential [buildNextCandidate] was consuming the
  /// whole small pool on card 1, then falling back to the same top event.
  List<RouteCandidate> buildDiverseThemeCandidates({
    required List<EventSummary> pool,
    required List<TokyoArea> areas,
    required DateTime startDate,
    required DateTime endDate,
    required TransportMode transport,
    String interestQuery = '',
    int count = 3,
  }) {
    if (areas.isEmpty || count <= 0) return const [];

    final routeReady = pool.where((e) {
      final home = _homeArea(e, areas);
      final lat = e.latitude ?? home.latitude;
      final lon = e.longitude ?? home.longitude;
      return e.sourceUrl != null &&
          e.sourceUrl!.isNotEmpty &&
          lat != 0 &&
          lon != 0;
    }).toList();
    if (routeReady.isEmpty) return const [];

    // Collapse duplicate scrapes that share the same Japanese title.
    final uniqueByTitle = <String, EventSummary>{};
    for (final event in routeReady) {
      uniqueByTitle.putIfAbsent(_titleKey(event), () => event);
    }
    final unique = uniqueByTitle.values.toList();

    final leadIds = <String>{};
    final leadTitles = <String>{};
    final leads = <EventSummary>[];
    final themes = <RouteThemeProfile>[];

    final target = count.clamp(1, maxCandidates);
    for (var i = 0; i < target && i < themeOrder.length; i++) {
      final theme = themeOrder[i];
      final ranked = _rank(
        unique,
        theme: theme,
        areas: areas,
        interestQuery: interestQuery,
        diversitySalt: i,
      );
      EventSummary? lead;
      for (final event in ranked) {
        final key = _titleKey(event);
        if (leadIds.contains(event.id) || leadTitles.contains(key)) continue;
        lead = event;
        break;
      }
      if (lead == null) break;
      leads.add(lead);
      themes.add(theme);
      leadIds.add(lead.id);
      leadTitles.add(_titleKey(lead));
    }
    if (leads.isEmpty) return const [];

    final days = endDate.difference(startDate).inDays + 1;
    final cards = <RouteCandidate>[];
    final primary = areas.first;
    final usedCompanionIds = <String>{};
    final usedCompanionTitles = <String>{};

    for (var i = 0; i < leads.length; i++) {
      final theme = themes[i];
      final lead = leads[i];
      final perDayCap = theme == RouteThemeProfile.leisurelyPace
          ? 2
          : theme == RouteThemeProfile.maximizeEvents
              ? 4
              : 3;
      // Keep routes short so one card cannot monopolize a tiny pool.
      final companionCap =
          ((perDayCap * days.clamp(1, 3)) - 1).clamp(0, 2);

      bool usableCompanion(EventSummary e, {required bool allowReuse}) {
        if (e.id == lead.id || _titleKey(e) == _titleKey(lead)) return false;
        // Never steal another card's lead title.
        if (leadTitles.contains(_titleKey(e))) return false;
        if (allowReuse) return true;
        return !usedCompanionIds.contains(e.id) &&
            !usedCompanionTitles.contains(_titleKey(e));
      }

      var companionSource =
          routeReady.where((e) => usableCompanion(e, allowReuse: false)).toList();
      if (companionSource.length < companionCap) {
        companionSource =
            routeReady.where((e) => usableCompanion(e, allowReuse: true)).toList();
      }
      final rankedCompanions = _rank(
        companionSource,
        theme: theme,
        areas: areas,
        interestQuery: interestQuery,
        diversitySalt: i + 10,
      );
      final companions =
          _pickBalanced(rankedCompanions, areas: areas, cap: companionCap);
      for (final c in companions) {
        usedCompanionIds.add(c.id);
        usedCompanionTitles.add(_titleKey(c));
      }

      final ordered = <EventSummary>[lead, ...companions];
      final stops = <RouteStop>[];
      var day = 0;
      var order = 0;
      for (final event in ordered) {
        final home = _homeArea(event, areas);
        final lat = event.latitude ?? home.latitude;
        final lon = event.longitude ?? home.longitude;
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
          if (day >= days) {
            // Remaining events still attach to the last day so the lead stays
            // first and nothing is dropped silently.
            day = days - 1;
            order = stops.where((s) => s.dayIndex == day).length;
          }
        }
      }

      final lodgingOptions = _buildLodgingOptions(areas);
      final areaNames = areas.map((a) => a.nameEn).join(', ');
      cards.add(
        RouteCandidate(
          index: i + 1,
          theme: theme,
          stops: stops,
          transport: transport,
          lodging: LodgingSuggestion(
            areaLabel: areas.map((a) => a.nameJa).join(' / '),
            guideNote:
                'Recommend lodging near selected areas ($areaNames). '
                'Live inventory and prices are not provided.',
            searchUrl: lodgingOptions.isNotEmpty
                ? lodgingOptions.first.searchUrl
                : 'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent('${primary.nameEn} hotel Tokyo')}',
            options: lodgingOptions,
          ),
        ),
      );
    }

    return cards;
  }

  String _titleKey(EventSummary event) {
    return event.titleJa.trim().toLowerCase();
  }

  /// Deterministic guide options per area (Google Maps search URLs only).
  List<LodgingOption> _buildLodgingOptions(List<TokyoArea> areas) {
    final out = <LodgingOption>[];
    for (final area in areas) {
      final queries = <(String key, String query)>[
        ('lodgingNearCenter', '${area.nameEn} hotel Tokyo'),
        ('lodgingNearStation', '${area.nameEn} station hotel Tokyo'),
        ('lodgingFamilyGuide', '${area.nameEn} family hotel Tokyo'),
      ];
      for (var i = 0; i < queries.length; i++) {
        final q = queries[i];
        // Slight offset so map pins are distinct near the area centroid.
        final lat = area.latitude + (i - 1) * 0.004;
        final lon = area.longitude + (i % 2 == 0 ? -0.003 : 0.003);
        out.add(
          LodgingOption(
            id: '${area.code}-$i',
            titleKey: q.$1,
            areaCode: area.code,
            areaLabel: area.nameJa,
            latitude: lat,
            longitude: lon,
            searchUrl:
                'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(q.$2)}',
            guideNote:
                'Guide only near ${area.nameEn}. No live inventory or prices.',
          ),
        );
      }
    }
    return out;
  }

  /// Round-robin across selected areas so multi-city picks are not Shinjuku-only.
  List<EventSummary> _pickBalanced(
    List<EventSummary> ranked, {
    required List<TokyoArea> areas,
    required int cap,
  }) {
    if (ranked.isEmpty || cap <= 0) return const [];
    if (areas.length == 1) return ranked.take(cap).toList();

    final queues = <String, Queue<EventSummary>>{
      for (final a in areas) a.code: Queue<EventSummary>(),
    };
    final orphan = Queue<EventSummary>();
    for (final event in ranked) {
      final home = _homeArea(event, areas);
      final q = queues[home.code];
      if (q != null) {
        q.add(event);
      } else {
        orphan.add(event);
      }
    }

    final picked = <EventSummary>[];
    final used = <String>{};
    var progressed = true;
    while (picked.length < cap && progressed) {
      progressed = false;
      for (final area in areas) {
        if (picked.length >= cap) break;
        final q = queues[area.code]!;
        while (q.isNotEmpty) {
          final next = q.removeFirst();
          if (used.add(next.id)) {
            picked.add(next);
            progressed = true;
            break;
          }
        }
      }
      if (picked.length >= cap) break;
      while (orphan.isNotEmpty && picked.length < cap) {
        final next = orphan.removeFirst();
        if (used.add(next.id)) {
          picked.add(next);
          progressed = true;
          break;
        }
      }
    }
    return picked;
  }

  TokyoArea _homeArea(EventSummary event, List<TokyoArea> areas) {
    final label = (event.tokyoAreaEn ?? '').trim();
    for (final area in areas) {
      if (label == area.code ||
          label == area.nameEn ||
          label == area.nameJa ||
          label.toLowerCase() == area.nameEn.toLowerCase()) {
        return area;
      }
    }
    return areas.reduce(
      (a, b) => _distToArea(event, a) <= _distToArea(event, b) ? a : b,
    );
  }

  List<EventSummary> _rank(
    List<EventSummary> events, {
    required RouteThemeProfile theme,
    required List<TokyoArea> areas,
    required String interestQuery,
    int diversitySalt = 0,
  }) {
    final copy = [...events];
    final q = interestQuery.trim().toLowerCase();
    copy.sort((a, b) {
      var cmp = 0;
      switch (theme) {
        case RouteThemeProfile.minimizeTravel:
          cmp = _minDist(a, areas).compareTo(_minDist(b, areas));
        case RouteThemeProfile.interestFit:
          cmp = _interestScore(b, q).compareTo(_interestScore(a, q));
        case RouteThemeProfile.maximizeEvents:
          cmp = a.startDate.compareTo(b.startDate);
        case RouteThemeProfile.leisurelyPace:
          cmp =
              (b.isParticipatory ? 1 : 0).compareTo(a.isParticipatory ? 1 : 0);
          if (cmp == 0) cmp = a.startDate.compareTo(b.startDate);
        case RouteThemeProfile.costEfficient:
          cmp = _costProxy(a).compareTo(_costProxy(b));
          if (cmp == 0) cmp = a.startDate.compareTo(b.startDate);
      }
      if (cmp != 0) return cmp;
      // Break score ties so equal-distance / equal-date pools still diverge
      // across successive theme candidates.
      final ta = _diversityKey(a.id, theme, diversitySalt);
      final tb = _diversityKey(b.id, theme, diversitySalt);
      if (ta != tb) return ta.compareTo(tb);
      return a.id.compareTo(b.id);
    });
    return copy;
  }

  int _diversityKey(String id, RouteThemeProfile theme, int salt) {
    final themeBias = themeOrder.indexOf(theme) + 1;
    return Object.hash(id, themeBias, salt);
  }

  double _minDist(EventSummary e, List<TokyoArea> areas) {
    var best = double.infinity;
    for (final area in areas) {
      final d = _distToArea(e, area);
      if (d < best) best = d;
    }
    return best;
  }

  double _distToArea(EventSummary e, TokyoArea area) {
    final lat = e.latitude ?? area.latitude;
    final lon = e.longitude ?? area.longitude;
    final dLat = lat - area.latitude;
    final dLon = lon - area.longitude;
    return dLat * dLat + dLon * dLon;
  }

  int _interestScore(EventSummary e, String q) {
    if (q.isEmpty) return e.isParticipatory ? 2 : 1;
    final hay =
        '${e.titleJa} ${e.titleEn ?? ''} ${e.categoryId ?? ''} ${e.venueNameJa ?? ''}'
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
    if (cat == 'PUBLIC_SERVICE' || cat == 'EDUCATION' || cat == 'COMMUNITY') {
      return 0;
    }
    if (e.isParticipatory) return 1;
    return 2;
  }

  bool _eventOverlapsDay(EventSummary event, DateTime day) {
    final d = DateTime(day.year, day.month, day.day);
    final start =
        DateTime(event.startDate.year, event.startDate.month, event.startDate.day);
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
    final destination = '${dayStops.last.latitude},${dayStops.last.longitude}';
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
