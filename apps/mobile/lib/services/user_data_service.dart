import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/route_candidate.dart';
import '../models/tokyo_area.dart';

class SearchHistoryItem {
  const SearchHistoryItem({
    required this.id,
    required this.areaCodes,
    required this.areaLabels,
    required this.startDate,
    required this.endDate,
    required this.interestQuery,
    required this.categoryIds,
    required this.participatoryOnly,
    required this.source,
    required this.createdAt,
  });

  final String id;
  final List<String> areaCodes;
  final List<String> areaLabels;
  final DateTime? startDate;
  final DateTime? endDate;
  final String? interestQuery;
  final List<String> categoryIds;
  final bool participatoryOnly;
  final String source;
  final DateTime createdAt;

  factory SearchHistoryItem.fromRow(Map<String, dynamic> row) {
    DateTime? parseDate(dynamic v) {
      if (v == null) return null;
      return DateTime.tryParse(v.toString());
    }

    List<String> asStringList(dynamic v) {
      if (v is List) {
        return v.map((e) => e.toString()).toList();
      }
      return const [];
    }

    return SearchHistoryItem(
      id: row['id'].toString(),
      areaCodes: asStringList(row['area_codes']),
      areaLabels: asStringList(row['area_labels']),
      startDate: parseDate(row['start_date']),
      endDate: parseDate(row['end_date']),
      interestQuery: row['interest_query']?.toString(),
      categoryIds: asStringList(row['category_ids']),
      participatoryOnly: row['participatory_only'] == true,
      source: row['source']?.toString() ?? 'manual',
      createdAt: DateTime.tryParse(row['created_at']?.toString() ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
    );
  }
}

class SavedRouteItem {
  const SavedRouteItem({
    required this.id,
    required this.candidateIndex,
    required this.themeProfile,
    required this.startDate,
    required this.endDate,
    required this.transportMode,
    required this.routeStops,
    required this.createdAt,
  });

  final String id;
  final int candidateIndex;
  final String? themeProfile;
  final DateTime startDate;
  final DateTime endDate;
  final String? transportMode;
  final List<dynamic> routeStops;
  final DateTime createdAt;

  factory SavedRouteItem.fromRow(Map<String, dynamic> row) {
    return SavedRouteItem(
      id: row['id'].toString(),
      candidateIndex: (row['candidate_index'] as num?)?.toInt() ?? 1,
      themeProfile: row['theme_profile']?.toString(),
      startDate: DateTime.parse(row['start_date'].toString()),
      endDate: DateTime.parse(row['end_date'].toString()),
      transportMode: row['transport_mode']?.toString(),
      routeStops: row['route_stops'] is List
          ? List<dynamic>.from(row['route_stops'] as List)
          : const [],
      createdAt: DateTime.tryParse(row['created_at']?.toString() ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
    );
  }
}

/// Persists user search history and saved routes (owner RLS).
class UserDataService {
  UserDataService({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  String? get _userId => _client.auth.currentUser?.id;

  Future<void> recordSearch({
    required List<TokyoArea> areas,
    required DateTime startDate,
    required DateTime endDate,
    String interestQuery = '',
    List<String> categoryIds = const [],
    bool participatoryOnly = false,
    String source = 'manual',
    String localeCode = 'ja',
  }) async {
    final userId = _userId;
    if (userId == null || areas.isEmpty) return;

    await _client.from('search_history').insert({
      'user_id': userId,
      'area_codes': areas.map((a) => a.code).toList(),
      'area_labels': areas.map((a) => a.localizedName(localeCode)).toList(),
      'start_date': _dateOnly(startDate),
      'end_date': _dateOnly(endDate),
      'interest_query': interestQuery.trim().isEmpty ? null : interestQuery.trim(),
      'category_ids': categoryIds,
      'participatory_only': participatoryOnly,
      'source': source,
    });
  }

  Future<void> saveRouteCandidate({
    required RouteCandidate candidate,
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    final userId = _userId;
    if (userId == null) return;

    await _client.from('saved_routes').insert({
      'user_id': userId,
      'candidate_index': candidate.index,
      'theme_profile': candidate.theme.id,
      'start_date': _dateOnly(startDate),
      'end_date': _dateOnly(endDate),
      'transport_mode': candidate.transport.id,
      'lodging_suggestion': {
        'areaLabel': candidate.lodging.areaLabel,
        'guideNote': candidate.lodging.guideNote,
        'searchUrl': candidate.lodging.searchUrl,
        'options': candidate.lodging.options
            .map(
              (o) => {
                'id': o.id,
                'titleKey': o.titleKey,
                'areaCode': o.areaCode,
                'searchUrl': o.searchUrl,
              },
            )
            .toList(),
      },
      'route_stops': candidate.stops
          .map(
            (s) => {
              'eventId': s.event.id,
              'titleJa': s.event.titleJa,
              'dayIndex': s.dayIndex,
              'orderInDay': s.orderInDay,
              'latitude': s.latitude,
              'longitude': s.longitude,
              'sourceUrl': s.event.sourceUrl,
              'startDate': _dateOnly(s.event.startDate),
            },
          )
          .toList(),
    });
  }

  Future<List<SearchHistoryItem>> listSearchHistory({int limit = 50}) async {
    final userId = _userId;
    if (userId == null) return const [];
    final rows = await _client
        .from('search_history')
        .select()
        .eq('user_id', userId)
        .order('created_at', ascending: false)
        .limit(limit);
    return (rows as List)
        .map((r) => SearchHistoryItem.fromRow(Map<String, dynamic>.from(r as Map)))
        .toList();
  }

  Future<List<SavedRouteItem>> listSavedRoutes({int limit = 50}) async {
    final userId = _userId;
    if (userId == null) return const [];
    final rows = await _client
        .from('saved_routes')
        .select()
        .eq('user_id', userId)
        .order('created_at', ascending: false)
        .limit(limit);
    return (rows as List)
        .map((r) => SavedRouteItem.fromRow(Map<String, dynamic>.from(r as Map)))
        .toList();
  }

  String _dateOnly(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';
}
