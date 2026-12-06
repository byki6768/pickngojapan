class TokyoArea {
  const TokyoArea({
    required this.code,
    required this.areaType,
    required this.nameJa,
    required this.nameEn,
    required this.nameKo,
    required this.latitude,
    required this.longitude,
  });

  final String code;
  final String areaType;
  final String nameJa;
  final String nameEn;
  final String nameKo;
  final double latitude;
  final double longitude;

  bool get isWard => areaType == 'ward';

  String localizedName(String localeCode) {
    switch (localeCode) {
      case 'en':
        return nameEn;
      case 'ko':
        return nameKo;
      case 'ja':
      default:
        return nameJa;
    }
  }

  factory TokyoArea.fromJson(Map<String, dynamic> json) {
    return TokyoArea(
      code: json['code'] as String,
      areaType: json['area_type'] as String,
      nameJa: json['name_ja'] as String,
      nameEn: json['name_en'] as String,
      nameKo: json['name_ko'] as String,
      latitude: (json['latitude'] as num).toDouble(),
      longitude: (json['longitude'] as num).toDouble(),
    );
  }
}
