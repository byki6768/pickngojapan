class EventSummary {
  const EventSummary({
    required this.id,
    required this.titleJa,
    this.titleEn,
    this.titleKo,
    this.categoryId,
    required this.isParticipatory,
    required this.startDate,
    required this.endDate,
    this.tokyoAreaEn,
    this.venueNameJa,
    this.sourceUrl,
    this.imageUrl,
    this.latitude,
    this.longitude,
    this.distanceMeters,
  });

  final String id;
  final String titleJa;
  final String? titleEn;
  final String? titleKo;
  final String? categoryId;
  final bool isParticipatory;
  final DateTime startDate;
  final DateTime endDate;
  final String? tokyoAreaEn;
  final String? venueNameJa;
  final String? sourceUrl;
  final String? imageUrl;
  final double? latitude;
  final double? longitude;
  final double? distanceMeters;

  String localizedTitle(String localeCode) {
    switch (localeCode) {
      case 'en':
        return (titleEn?.isNotEmpty ?? false) ? titleEn! : titleJa;
      case 'ko':
        return (titleKo?.isNotEmpty ?? false) ? titleKo! : titleJa;
      case 'ja':
      default:
        return titleJa;
    }
  }

  factory EventSummary.fromJson(Map<String, dynamic> json) {
    return EventSummary(
      id: json['id'].toString(),
      titleJa: json['title_ja'] as String? ?? '',
      titleEn: json['title_en'] as String?,
      titleKo: json['title_ko'] as String?,
      categoryId: json['category_id'] as String?,
      isParticipatory: json['is_participatory'] as bool? ?? false,
      startDate: DateTime.parse(json['start_date'].toString()),
      endDate: DateTime.parse(json['end_date'].toString()),
      tokyoAreaEn: json['tokyo_area_en'] as String?,
      venueNameJa: json['venue_name_ja'] as String?,
      sourceUrl: json['source_url'] as String?,
      imageUrl: json['image_url'] as String?,
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      distanceMeters: (json['distance_meters'] as num?)?.toDouble(),
    );
  }
}
