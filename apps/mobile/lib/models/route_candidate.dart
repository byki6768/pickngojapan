import 'event_summary.dart';

enum RouteThemeProfile {
  minimizeTravel,
  interestFit,
  maximizeEvents,
  leisurelyPace,
  costEfficient,
}

extension RouteThemeProfileX on RouteThemeProfile {
  String get id {
    switch (this) {
      case RouteThemeProfile.minimizeTravel:
        return 'MINIMIZE_TRAVEL';
      case RouteThemeProfile.interestFit:
        return 'INTEREST_FIT';
      case RouteThemeProfile.maximizeEvents:
        return 'MAXIMIZE_EVENTS';
      case RouteThemeProfile.leisurelyPace:
        return 'LEISURELY_PACE';
      case RouteThemeProfile.costEfficient:
        return 'COST_EFFICIENT';
    }
  }
}

enum TransportMode {
  transit,
  walking,
  bicycle,
  taxi,
  driving,
}

extension TransportModeX on TransportMode {
  String get id {
    switch (this) {
      case TransportMode.transit:
        return 'transit';
      case TransportMode.walking:
        return 'walking';
      case TransportMode.bicycle:
        return 'bicycling';
      case TransportMode.taxi:
        return 'driving';
      case TransportMode.driving:
        return 'driving';
    }
  }
}

class RouteStop {
  const RouteStop({
    required this.event,
    required this.dayIndex,
    required this.orderInDay,
    required this.latitude,
    required this.longitude,
    required this.usesAreaCentroid,
  });

  final EventSummary event;
  final int dayIndex;
  final int orderInDay;
  final double latitude;
  final double longitude;
  final bool usesAreaCentroid;
}

class LodgingSuggestion {
  const LodgingSuggestion({
    required this.areaLabel,
    required this.guideNote,
    required this.searchUrl,
  });

  final String areaLabel;
  final String guideNote;
  final String searchUrl;
}

class RouteCandidate {
  const RouteCandidate({
    required this.index,
    required this.theme,
    required this.stops,
    required this.lodging,
    required this.transport,
  });

  final int index; // 1..5
  final RouteThemeProfile theme;
  final List<RouteStop> stops;
  final LodgingSuggestion lodging;
  final TransportMode transport;
}
