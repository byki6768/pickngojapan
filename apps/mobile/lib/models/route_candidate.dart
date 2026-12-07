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

/// Guide-only lodging candidate (no live inventory / prices — MVP non-goal).
class LodgingOption {
  const LodgingOption({
    required this.id,
    required this.titleKey,
    required this.areaCode,
    required this.areaLabel,
    required this.latitude,
    required this.longitude,
    required this.searchUrl,
    required this.guideNote,
  });

  final String id;
  /// l10n key such as `lodgingNearCenter`, `lodgingNearStation`.
  final String titleKey;
  final String areaCode;
  final String areaLabel;
  final double latitude;
  final double longitude;
  final String searchUrl;
  final String guideNote;
}

class LodgingSuggestion {
  const LodgingSuggestion({
    required this.areaLabel,
    required this.guideNote,
    required this.searchUrl,
    this.options = const [],
  });

  final String areaLabel;
  final String guideNote;
  final String searchUrl;
  final List<LodgingOption> options;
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
