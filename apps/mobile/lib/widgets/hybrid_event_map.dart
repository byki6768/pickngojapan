import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../models/route_candidate.dart';
import '../models/tokyo_area.dart';
import '../theme/app_tokens.dart';

/// OSM map only (ADR-008). Numbered visit stops + optional lodging pins.
/// Google road routing opens externally via URL scheme — never overlaid here.
class HybridEventMap extends StatelessWidget {
  const HybridEventMap({
    super.key,
    required this.area,
    required this.stops,
    this.lodgingOptions = const [],
    this.height = 420,
    this.expand = false,
    this.showVisitConnectors = true,
    this.interactive,
  });

  final TokyoArea area;
  final List<RouteStop> stops;
  final List<LodgingOption> lodgingOptions;
  final double height;
  final bool expand;
  final bool showVisitConnectors;

  /// When null, follows [expand]: fixed-height maps inside page scroll views
  /// must not steal vertical drags from the parent ListView.
  final bool? interactive;

  static const double _markerBox = 24;
  static const double _markerFont = 11;

  List<RouteStop> get _ordered {
    final copy = [...stops];
    copy.sort((a, b) {
      final byDay = a.dayIndex.compareTo(b.dayIndex);
      if (byDay != 0) return byDay;
      return a.orderInDay.compareTo(b.orderInDay);
    });
    return copy;
  }

  List<LatLng> _displayPoints(List<RouteStop> ordered) {
    final groups = <String, List<int>>{};
    for (var i = 0; i < ordered.length; i++) {
      final key =
          '${ordered[i].latitude.toStringAsFixed(5)},${ordered[i].longitude.toStringAsFixed(5)}';
      groups.putIfAbsent(key, () => []).add(i);
    }

    final points = List<LatLng>.generate(
      ordered.length,
      (i) => LatLng(ordered[i].latitude, ordered[i].longitude),
    );

    for (final indexes in groups.values) {
      if (indexes.length < 2) continue;
      final base = points[indexes.first];
      const ringMeters = 40.0;
      for (var n = 0; n < indexes.length; n++) {
        final angle = (2 * math.pi * n) / indexes.length;
        final ring = 1 + (n ~/ 8);
        final meters = ringMeters * ring;
        final dx = (meters * math.cos(angle)) / 111320;
        final cosLat = math.cos(base.latitude * math.pi / 180).abs();
        final dy = (meters * math.sin(angle)) / (111320 * (cosLat < 0.2 ? 0.2 : cosLat));
        points[indexes[n]] = LatLng(base.latitude + dx, base.longitude + dy);
      }
    }
    return points;
  }

  @override
  Widget build(BuildContext context) {
    final ordered = _ordered;
    final points = _displayPoints(ordered);
    final lodgingPoints = [
      for (final o in lodgingOptions) LatLng(o.latitude, o.longitude),
    ];
    final allPoints = [...points, ...lodgingPoints];
    final center = allPoints.isNotEmpty
        ? allPoints[allPoints.length ~/ 2]
        : LatLng(area.latitude, area.longitude);

    final markers = <Marker>[
      for (var i = 0; i < ordered.length; i++)
        Marker(
          point: points[i],
          width: _markerBox,
          height: _markerBox,
          alignment: Alignment.center,
          child: Container(
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: AppTokens.visitMarker,
              shape: BoxShape.circle,
            ),
            child: Text(
              '${i + 1}',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: _markerFont,
                fontWeight: FontWeight.w700,
                height: 1,
              ),
            ),
          ),
        ),
      for (var i = 0; i < lodgingOptions.length; i++)
        Marker(
          point: lodgingPoints[i],
          width: 28,
          height: 28,
          alignment: Alignment.center,
          child: Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppTokens.lodgingMarker,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 1.5),
            ),
            child: Text(
              'H${i + 1}',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 9,
                fontWeight: FontWeight.w800,
                height: 1,
              ),
            ),
          ),
        ),
    ];

    final fitCoords = [
      ...allPoints,
      LatLng(area.latitude, area.longitude),
    ];

    final allowInteraction = interactive ?? expand;
    Widget map = ClipRRect(
      borderRadius: BorderRadius.circular(AppTokens.radiusMd),
      child: FlutterMap(
        options: MapOptions(
          initialCenter: center,
          initialZoom: allPoints.length <= 1 ? 13 : 12,
          initialCameraFit: fitCoords.length >= 2
              ? CameraFit.coordinates(
                  coordinates: fitCoords,
                  padding: const EdgeInsets.all(28),
                  maxZoom: 15,
                )
              : null,
          interactionOptions: InteractionOptions(
            flags: allowInteraction ? InteractiveFlag.all : InteractiveFlag.none,
          ),
        ),
        children: [
          TileLayer(
            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            userAgentPackageName: 'pickngo_tokyo',
          ),
          CircleLayer(
            circles: [
              CircleMarker(
                point: LatLng(area.latitude, area.longitude),
                radius: 10000,
                useRadiusInMeter: true,
                color: const Color(0x181B2A41),
                borderStrokeWidth: 1,
                borderColor: AppTokens.primary.withValues(alpha: 0.45),
              ),
            ],
          ),
          if (showVisitConnectors && points.length >= 2)
            PolylineLayer(
              polylines: [
                Polyline(
                  points: points,
                  strokeWidth: 2,
                  color: AppTokens.visitMarker.withValues(alpha: 0.85),
                  borderStrokeWidth: 0.5,
                  borderColor: Colors.white,
                ),
              ],
            ),
          MarkerLayer(markers: markers),
        ],
      ),
    );
    // IgnorePointer lets parent scroll views win vertical drag on mobile/web.
    if (!allowInteraction) {
      map = IgnorePointer(child: map);
    }

    final captionParts = <String>[
      '© OpenStreetMap contributors',
      if (ordered.isNotEmpty) '${ordered.length}',
      if (lodgingOptions.isNotEmpty) 'H${lodgingOptions.length}',
    ];

    final caption = Text(
      captionParts.join(' · '),
      style: Theme.of(context).textTheme.bodySmall,
      textAlign: TextAlign.center,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );

    if (expand) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: map),
          const SizedBox(height: 2),
          caption,
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        // Hard height + clip so FlutterMap cannot inflate parent scroll extent.
        SizedBox(
          height: height,
          width: double.infinity,
          child: ClipRect(child: map),
        ),
        const SizedBox(height: 2),
        caption,
      ],
    );
  }
}
