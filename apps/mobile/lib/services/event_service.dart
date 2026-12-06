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

  String _ymd(DateTime value) {
    final local = DateTime(value.year, value.month, value.day);
    final y = local.year.toString().padLeft(4, '0');
    final m = local.month.toString().padLeft(2, '0');
    final d = local.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }
}
