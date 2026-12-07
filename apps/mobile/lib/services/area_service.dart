import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/tokyo_area.dart';

class AreaService {
  AreaService({SupabaseClient? client}) : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  Future<List<TokyoArea>> fetchAreas() async {
    final rows = await _client
        .from('tokyo_areas')
        .select(
          'code, area_type, name_ja, name_en, name_ko, latitude, longitude, '
          'prefecture_code, population, picker_visible',
        )
        .order('prefecture_code')
        .order('code');
    return (rows as List<dynamic>)
        .map((row) => TokyoArea.fromJson(Map<String, dynamic>.from(row as Map)))
        .toList();
  }

  /// Active event counts keyed by `tokyo_areas.code` (for AI area ranking).
  Future<Map<String, int>> fetchActiveEventCounts() async {
    final rows = await _client
        .from('events')
        .select('tokyo_area_en')
        .eq('status', 'ACTIVE')
        .not('tokyo_area_en', 'is', null);
    final counts = <String, int>{};
    for (final row in rows as List<dynamic>) {
      final code = (row as Map)['tokyo_area_en'] as String?;
      if (code == null || code.isEmpty) continue;
      counts[code] = (counts[code] ?? 0) + 1;
    }
    return counts;
  }
}
