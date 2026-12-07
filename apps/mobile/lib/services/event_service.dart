import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/event_summary.dart';

class EventService {
  EventService({SupabaseClient? client}) : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  Future<List<EventSummary>> searchWithinRadius({
    required String areaCode,
    required DateTime startDate,
    required DateTime endDate,
    bool onlyParticipatory = false,
    double radiusMeters = 10000,
  }) async {
    final rows = await _client.rpc(
      'get_events_within_radius',
      params: {
        'p_area_code': areaCode,
        'p_start_date': _ymd(startDate),
        'p_end_date': _ymd(endDate),
        'p_only_participatory': onlyParticipatory,
        'p_radius_meters': radiusMeters,
      },
    );

    return (rows as List<dynamic>)
        .map((row) => EventSummary.fromJson(Map<String, dynamic>.from(row as Map)))
        .toList();
  }

  /// Merge 10km RPC results for multiple Tokyo areas (dedupe by event id).
  Future<List<EventSummary>> searchWithinAreas({
    required List<String> areaCodes,
    required DateTime startDate,
    required DateTime endDate,
    bool onlyParticipatory = false,
    double radiusMeters = 10000,
  }) async {
    if (areaCodes.isEmpty) return const [];
    if (areaCodes.length == 1) {
      return searchWithinRadius(
        areaCode: areaCodes.first,
        startDate: startDate,
        endDate: endDate,
        onlyParticipatory: onlyParticipatory,
        radiusMeters: radiusMeters,
      );
    }

    // Many-area Pick-N-Go / AI city scopes: one table query by area code.
    // Avoids N parallel radius RPCs (Tokyo-49 used to hang / return empty UX).
    if (areaCodes.length > 3) {
      return searchByAreaCodes(
        areaCodes: areaCodes,
        startDate: startDate,
        endDate: endDate,
        onlyParticipatory: onlyParticipatory,
      );
    }

    final batches = await Future.wait(
      areaCodes.map(
        (code) => searchWithinRadius(
          areaCode: code,
          startDate: startDate,
          endDate: endDate,
          onlyParticipatory: onlyParticipatory,
          radiusMeters: radiusMeters,
        ),
      ),
    );

    final byId = <String, EventSummary>{};
    for (final batch in batches) {
      for (final event in batch) {
        final existing = byId[event.id];
        if (existing == null) {
          byId[event.id] = event;
          continue;
        }
        final existingDist = existing.distanceMeters;
        final nextDist = event.distanceMeters;
        if (existingDist == null ||
            (nextDist != null && nextDist < existingDist)) {
          byId[event.id] = event;
        }
      }
    }

    final merged = byId.values.toList()
      ..sort((a, b) => a.startDate.compareTo(b.startDate));
    return merged;
  }

  /// Direct area-code filter (no radius expand). Fast for multi-city AI plans.
  Future<List<EventSummary>> searchByAreaCodes({
    required List<String> areaCodes,
    required DateTime startDate,
    required DateTime endDate,
    bool onlyParticipatory = false,
  }) async {
    if (areaCodes.isEmpty) return const [];
    final start = _ymd(startDate);
    final end = _ymd(endDate);

    // Date overlap: event.start <= range.end AND event.end >= range.start
    final filter = _client
        .from('events')
        .select(
          'id, title_ja, title_en, title_ko, category_id, is_participatory, '
          'start_date, end_date, tokyo_area_en, venue_name_ja, source_url, '
          'image_url, latitude, longitude',
        )
        .eq('status', 'ACTIVE')
        .inFilter('tokyo_area_en', areaCodes)
        .lte('start_date', end)
        .gte('end_date', start);
    final filtered = onlyParticipatory
        ? filter.eq('is_participatory', true)
        : filter;
    final rows = await filtered.order('start_date');
    return (rows as List<dynamic>)
        .map((row) => EventSummary.fromJson(Map<String, dynamic>.from(row as Map)))
        .toList();
  }

  String _ymd(DateTime value) {
    final local = DateTime(value.year, value.month, value.day);
    final y = local.year.toString().padLeft(4, '0');
    final m = local.month.toString().padLeft(2, '0');
    final d = local.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }
}
