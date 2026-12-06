import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../models/route_candidate.dart';
import '../models/tokyo_area.dart';

/// OSM map only (ADR-008). Google routes open externally via URL scheme.
class HybridEventMap extends StatelessWidget {
  const HybridEventMap({
    super.key,
    required this.area,
    required this.stops,
    this.height = 220,
  });

  final TokyoArea area;
  final List<RouteStop> stops;
  final double height;

  @override
  Widget build(BuildContext context) {
    final center = LatLng(area.latitude, area.longitude);
    final markers = <Marker>[
      Marker(
        point: center,
        width: 36,
        height: 36,
        child: const Icon(Icons.location_city, color: Color(0xFF1B2A41)),
      ),
      for (var i = 0; i < stops.length; i++)
        Marker(
          point: LatLng(stops[i].latitude, stops[i].longitude),
          width: 40,
          height: 40,
          child: CircleAvatar(
            radius: 14,
            backgroundColor: const Color(0xFFC45C26),
            child: Text(
              '${i + 1}',
              style: const TextStyle(color: Colors.white, fontSize: 12),
            ),
          ),
        ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: height,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: FlutterMap(
              options: MapOptions(
                initialCenter: center,
                initialZoom: 12,
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'pickngo_tokyo',
                ),
                CircleLayer(
                  circles: [
                    CircleMarker(
                      point: center,
                      radius: 10000,
                      useRadiusInMeter: true,
                      color: const Color(0x331B2A41),
                      borderStrokeWidth: 1,
                      borderColor: const Color(0xFF1B2A41),
                    ),
                  ],
                ),
                MarkerLayer(markers: markers),
              ],
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          '© OpenStreetMap contributors',
          style: Theme.of(context).textTheme.bodySmall,
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}
