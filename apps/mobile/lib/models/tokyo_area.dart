/// Service-area row from `tokyo_areas` (ADR-009 Kanto-4; table name is legacy).
class TokyoArea {
  const TokyoArea({
    required this.code,
    required this.areaType,
    required this.nameJa,
    required this.nameEn,
    required this.nameKo,
    required this.latitude,
    required this.longitude,
    this.prefectureCode = 'TOKYO',
    this.population,
    this.pickerVisible = true,
  });

  final String code;
  final String areaType;
  final String nameJa;
  final String nameEn;
  final String nameKo;
  final double latitude;
  final double longitude;
  final String prefectureCode;
  final int? population;
  final bool pickerVisible;

  bool get isWard => areaType == 'ward';
  bool get isCity => areaType == 'city';

  static String formatNames(List<TokyoArea> areas, String localeCode) {
    if (areas.isEmpty) return '';
    if (areas.length == 1) return areas.first.localizedName(localeCode);
    if (areas.length <= 3) {
      return areas.map((a) => a.localizedName(localeCode)).join(' · ');
    }
    final head = areas.take(2).map((a) => a.localizedName(localeCode)).join(' · ');
    return '$head +${areas.length - 2}';
  }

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
      prefectureCode: (json['prefecture_code'] as String?) ?? 'TOKYO',
      population: json['population'] == null ? null : (json['population'] as num).toInt(),
      pickerVisible: json['picker_visible'] as bool? ?? true,
    );
  }
}

/// Top-of-picker geography scope chips (ADR-009).
enum AreaPickerScope {
  all,
  tokyoAll,
  tokyoWards,
  tokyoCities,
  kanagawaAll,
  kanagawaCities,
  chibaAll,
  chibaCities,
  saitamaAll,
  saitamaCities,
}

extension AreaPickerScopeX on AreaPickerScope {
  String get l10nKey => switch (this) {
        AreaPickerScope.all => 'scopeAll',
        AreaPickerScope.tokyoAll => 'scopeTokyoAll',
        AreaPickerScope.tokyoWards => 'scopeTokyoWards',
        AreaPickerScope.tokyoCities => 'scopeTokyoCities',
        AreaPickerScope.kanagawaAll => 'scopeKanagawaAll',
        AreaPickerScope.kanagawaCities => 'scopeKanagawaCities',
        AreaPickerScope.chibaAll => 'scopeChibaAll',
        AreaPickerScope.chibaCities => 'scopeChibaCities',
        AreaPickerScope.saitamaAll => 'scopeSaitamaAll',
        AreaPickerScope.saitamaCities => 'scopeSaitamaCities',
      };

  /// Codes included when this scope chip is activated (may include non-pill cities).
  List<TokyoArea> matchingAreas(List<TokyoArea> all) {
    switch (this) {
      case AreaPickerScope.all:
        return List.of(all);
      case AreaPickerScope.tokyoAll:
        return all.where((a) => a.prefectureCode == 'TOKYO').toList();
      case AreaPickerScope.tokyoWards:
        return all.where((a) => a.prefectureCode == 'TOKYO' && a.isWard).toList();
      case AreaPickerScope.tokyoCities:
        return all.where((a) => a.prefectureCode == 'TOKYO' && a.isCity).toList();
      case AreaPickerScope.kanagawaAll:
        return all.where((a) => a.prefectureCode == 'KANAGAWA').toList();
      case AreaPickerScope.kanagawaCities:
        return all
            .where((a) => a.prefectureCode == 'KANAGAWA' && a.pickerVisible)
            .toList();
      case AreaPickerScope.chibaAll:
        return all.where((a) => a.prefectureCode == 'CHIBA').toList();
      case AreaPickerScope.chibaCities:
        return all.where((a) => a.prefectureCode == 'CHIBA' && a.pickerVisible).toList();
      case AreaPickerScope.saitamaAll:
        return all.where((a) => a.prefectureCode == 'SAITAMA').toList();
      case AreaPickerScope.saitamaCities:
        return all
            .where((a) => a.prefectureCode == 'SAITAMA' && a.pickerVisible)
            .toList();
    }
  }
}
