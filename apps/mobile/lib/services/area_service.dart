import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/tokyo_area.dart';

class AreaService {
  AreaService({SupabaseClient? client}) : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  Future<List<TokyoArea>> fetchAreas() async {
    final rows = await _client
        .from('tokyo_areas')
        .select('code, area_type, name_ja, name_en, name_ko, latitude, longitude')
        .order('code');
    return (rows as List<dynamic>)
        .map((row) => TokyoArea.fromJson(Map<String, dynamic>.from(row as Map)))
        .toList();
  }
}
