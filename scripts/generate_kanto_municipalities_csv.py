"""Generate source_catalog/municipalities.csv for Kanto-4 service areas (ADR-009)."""

from __future__ import annotations

import csv
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
TOKYO_CSV = ROOT / "source_catalog" / "municipalities.csv"
OUT_CSV = ROOT / "source_catalog" / "municipalities.csv"
BACKUP = ROOT / "source_catalog" / "municipalities_tokyo49_backup.csv"


def row(
    code: str,
    area_type: str,
    name_ja: str,
    name_en: str,
    name_ko: str,
    lat: float,
    lon: float,
    pref: str,
    pop: int,
) -> dict[str, str]:
    visible = pref == "TOKYO" or pop >= 100_000
    return {
        "code": code,
        "area_type": area_type,
        "name_ja": name_ja,
        "name_en": name_en,
        "name_ko": name_ko,
        "latitude": f"{lat:.4f}",
        "longitude": f"{lon:.4f}",
        "prefecture_code": pref,
        "population": str(pop),
        "picker_visible": "true" if visible else "false",
    }


def main() -> None:
    tokyo_rows = list(csv.DictReader(TOKYO_CSV.open(encoding="utf-8")))
    if "prefecture_code" not in tokyo_rows[0]:
        BACKUP.write_text(
            TOKYO_CSV.read_text(encoding="utf-8"),
            encoding="utf-8",
        )

    out: list[dict[str, str]] = []
    for r in tokyo_rows:
        out.append(
            {
                "code": r["code"],
                "area_type": r["area_type"],
                "name_ja": r["name_ja"],
                "name_en": r["name_en"],
                "name_ko": r["name_ko"],
                "latitude": r["latitude"],
                "longitude": r["longitude"],
                "prefecture_code": "TOKYO",
                "population": r.get("population") or "200000",
                "picker_visible": "true",
            }
        )

    kanagawa = [
        ("Yokohama-shi", "横浜市", "Yokohama", "요코하마시", 35.4437, 139.6380, 3767635),
        ("Kawasaki-shi", "川崎市", "Kawasaki", "가와사키시", 35.5308, 139.7036, 1548254),
        ("Sagamihara-shi", "相模原市", "Sagamihara", "사가미하라시", 35.5715, 139.3734, 723435),
        ("Yokosuka-shi", "横須賀市", "Yokosuka", "요코스카시", 35.2813, 139.6721, 371930),
        ("Fujisawa-shi", "藤沢市", "Fujisawa", "후지사와시", 35.3388, 139.4900, 443523),
        ("Hiratsuka-shi", "平塚市", "Hiratsuka", "히라쓰카시", 35.3354, 139.3494, 258166),
        ("Chigasaki-shi", "茅ヶ崎市", "Chigasaki", "지가사키시", 35.3339, 139.4047, 245437),
        ("Atsugi-shi", "厚木市", "Atsugi", "아쓰기시", 35.4431, 139.3625, 223706),
        ("Yamato-shi", "大和市", "Yamato", "야마토시", 35.4875, 139.4580, 243626),
        ("Odawara-shi", "小田原市", "Odawara", "오다와라시", 35.2645, 139.1522, 185986),
        ("Hadano-shi", "秦野市", "Hadano", "하다노시", 35.3747, 139.2200, 160674),
        ("Ebina-shi", "海老名市", "Ebina", "에비나시", 35.4464, 139.3908, 140504),
        ("Zama-shi", "座間市", "Zama", "자마시", 35.4886, 139.4075, 131863),
        ("Kamakura-shi", "鎌倉市", "Kamakura", "가마쿠라시", 35.3192, 139.5467, 170919),
        ("Isehara-shi", "伊勢原市", "Isehara", "이세하라시", 35.3961, 139.3150, 101489),
        ("Ayase-shi", "綾瀬市", "Ayase", "아야세시", 35.4372, 139.4269, 82767),
        ("Miura-shi", "三浦市", "Miura", "미우라시", 35.1442, 139.6208, 39819),
        ("Minamiashigara-shi", "南足柄市", "Minamiashigara", "미나미아시가라시", 35.3206, 139.1089, 39517),
        ("Zushi-shi", "逗子市", "Zushi", "즈시시", 35.2956, 139.5803, 55771),
    ]
    for code, ja, en, ko, lat, lon, pop in kanagawa:
        out.append(row(code, "city", ja, en, ko, lat, lon, "KANAGAWA", pop))

    # Chiba 37 cities (approx populations; ≥100k => 17)
    chiba = [
        ("Chiba-shi", "千葉市", "Chiba", "치바시", 35.6074, 140.1065, 975000),
        ("Funabashi-shi", "船橋市", "Funabashi", "후나바시시", 35.6946, 139.9826, 644000),
        ("Matsudo-shi", "松戸市", "Matsudo", "마쓰도시", 35.7876, 139.9031, 498000),
        ("Ichikawa-shi", "市川市", "Ichikawa", "이치카와시", 35.7219, 139.9311, 492000),
        ("Kashiwa-shi", "柏市", "Kashiwa", "가시와시", 35.8676, 139.9770, 430000),
        ("Ichihara-shi", "市原市", "Ichihara", "이치하라시", 35.4981, 140.1153, 268000),
        ("Nagareyama-shi", "流山市", "Nagareyama", "나가레야마시", 35.8564, 139.9029, 210000),
        ("Yachiyo-shi", "八千代市", "Yachiyo", "야치요시", 35.7224, 140.0999, 202000),
        ("Narashino-shi", "習志野市", "Narashino", "나라시노시", 35.6808, 140.0264, 175000),
        ("Urayasu-shi", "浦安市", "Urayasu", "우라야스시", 35.6532, 139.9020, 170000),
        ("Sakura-shi", "佐倉市", "Sakura", "사쿠라시", 35.7236, 140.2239, 170000),
        ("Noda-shi", "野田市", "Noda", "노다시", 35.9570, 139.8750, 153000),
        ("Kisarazu-shi", "木更津市", "Kisarazu", "기사라즈시", 35.3759, 139.9168, 136000),
        ("Narita-shi", "成田市", "Narita", "나리타시", 35.7767, 140.3186, 131000),
        ("Abiko-shi", "我孫子市", "Abiko", "아비코시", 35.8642, 140.0283, 130000),
        ("Kamagaya-shi", "鎌ケ谷市", "Kamagaya", "가마가야시", 35.7639, 140.0008, 110000),
        ("Inzai-shi", "印西市", "Inzai", "인자이시", 35.8321, 140.1456, 108000),
        ("Yotsukaido-shi", "四街道市", "Yotsukaido", "요쓰카이도시", 35.6700, 140.1681, 93000),
        ("Mobara-shi", "茂原市", "Mobara", "모바라시", 35.4284, 140.2881, 87000),
        ("Kimitsu-shi", "君津市", "Kimitsu", "기미쓰시", 35.3306, 139.9025, 82000),
        ("Yachimata-shi", "八街市", "Yachimata", "야치마타시", 35.6658, 140.3181, 67000),
        ("Sodegaura-shi", "袖ケ浦市", "Sodegaura", "소데가우라시", 35.4300, 139.9544, 64000),
        ("Asahi-shi", "旭市", "Asahi", "아사히시", 35.7203, 140.6467, 63000),
        ("Shiroi-shi", "白井市", "Shiroi", "시로이시", 35.7914, 140.0564, 63000),
        ("Katori-shi", "香取市", "Katori", "가토리시", 35.8978, 140.4992, 71000),
        ("Togane-shi", "東金市", "Togane", "도가네시", 35.5600, 140.3661, 58000),
        ("Tomisato-shi", "富里市", "Tomisato", "도미사토시", 35.7267, 140.3231, 50000),
        ("Sammu-shi", "山武市", "Sammu", "산무시", 35.6028, 140.4136, 49000),
        ("Oamishirasato-shi", "大網白里市", "Oamishirasato", "오아미시라사토시", 35.5217, 140.3211, 49000),
        ("Tateyama-shi", "館山市", "Tateyama", "다테야마시", 34.9965, 139.8700, 44000),
        ("Futtsu-shi", "富津市", "Futtsu", "후쓰시", 35.3042, 139.8570, 42000),
        ("Minamiboso-shi", "南房総市", "Minamiboso", "미나미보소시", 35.0431, 139.8400, 35000),
        ("Sosa-shi", "匝瑳市", "Sosa", "소사시", 35.7075, 140.5642, 35000),
        ("Isumi-shi", "いすみ市", "Isumi", "이스미시", 35.2539, 140.3850, 35000),
        ("Kamogawa-shi", "鴨川市", "Kamogawa", "가모가와시", 35.1139, 140.0989, 31000),
        ("Katsuura-shi", "勝浦市", "Katsuura", "가쓰우라시", 35.1525, 140.3211, 17000),
        ("Chosei-shi", "長生村", "Chosei", "조세이", 35.4120, 140.3540, 12000),  # placeholder wrong
    ]
    # Replace invalid Chosei village with missing city if needed — Chiba cities only.
    # Missing from list vs 37: after removing Chosei we have 36. Add いすみ already.
    # Actual missing often: none if we have 37. Count:
    chiba = [c for c in chiba if c[0] != "Chosei-shi"]
    # Add 匝瑳 already as Sosa. Add 富里 Tomisato. Need 1 more: 市原 already.
    # Wikipedia 37th: 八千代… complete with 館山 already. Add 鴨川.
    # Recheck length and add 印旛? No. Cities: include 匝瑳, 香取, 旭, 銚子!
    chiba.append(("Choshi-shi", "銚子市", "Choshi", "조시시", 35.7344, 140.8267, 57000))
    assert len(chiba) == 37, len(chiba)

    for code, ja, en, ko, lat, lon, pop in chiba:
        out.append(row(code, "city", ja, en, ko, lat, lon, "CHIBA", pop))

    saitama = [
        ("Saitama-shi", "さいたま市", "Saitama", "사이타마시", 35.8617, 139.6455, 1320000),
        ("Kawaguchi-shi", "川口市", "Kawaguchi", "가와구치시", 35.8077, 139.7242, 594000),
        ("Kawagoe-shi", "川越市", "Kawagoe", "가와고에시", 35.9251, 139.4858, 354000),
        ("Tokorozawa-shi", "所沢市", "Tokorozawa", "도코로자와시", 35.7995, 139.4689, 343000),
        ("Koshigaya-shi", "越谷市", "Koshigaya", "고시가야시", 35.8911, 139.7909, 345000),
        ("Souka-shi", "草加市", "Souka", "소카시", 35.8254, 139.8053, 250000),
        ("Kasukabe-shi", "春日部市", "Kasukabe", "가스카베시", 35.9753, 139.7522, 230000),
        ("Ageo-shi", "上尾市", "Ageo", "아게오시", 35.9774, 139.5932, 226000),
        ("Kumagaya-shi", "熊谷市", "Kumagaya", "구마가야시", 36.1473, 139.3886, 192000),
        ("Niiza-shi", "新座市", "Niiza", "니이자시", 35.7935, 139.5653, 165000),
        ("Asaka-shi", "朝霞市", "Asaka", "아사카시", 35.7972, 139.5936, 143000),
        ("Shiki-shi", "志木市", "Shiki", "시키시", 35.8367, 139.5803, 76000),
        ("Wako-shi", "和光市", "Wako", "와코시", 35.7811, 139.6058, 84000),
        ("Toda-shi", "戸田市", "Toda", "도다시", 35.8176, 139.6779, 142000),
        ("Warabi-shi", "蕨市", "Warabi", "와라비시", 35.8258, 139.6797, 75000),
        ("Misato-shi", "三郷市", "Misato", "미사토시", 35.8301, 139.8723, 142000),
        ("Yashio-shi", "八潮市", "Yashio", "야시오시", 35.8225, 139.8392, 93000),
        ("Yoshikawa-shi", "吉川市", "Yoshikawa", "요시카와시", 35.8956, 139.8414, 72000),
        ("Kuki-shi", "久喜市", "Kuki", "쿠키시", 36.0620, 139.6669, 150000),
        ("Kounosu-shi", "鴻巣市", "Konosu", "고노스시", 36.0658, 139.5222, 117000),
        ("Okegawa-shi", "桶川市", "Okegawa", "오케가와시", 36.0055, 139.5586, 75000),
        ("Kitamoto-shi", "北本市", "Kitamoto", "기타모토시", 36.0267, 139.5303, 66000),
        ("Ina-shi", "伊奈町", "Ina", "이나", 36.0110, 139.6230, 45000),  # town - replace
        ("Hasuda-shi", "蓮田市", "Hasuda", "하스다시", 35.9944, 139.6625, 61000),
        ("Shiraoka-shi", "白岡市", "Shiraoka", "시라오카시", 36.0189, 139.6769, 52000),
        ("Satte-shi", "幸手市", "Satte", "삿테시", 36.0781, 139.7256, 50000),
        ("Kazo-shi", "加須市", "Kazo", "가조시", 36.1314, 139.6017, 111000),
        ("Hanyu-shi", "羽生市", "Hanyu", "하뉴시", 36.1725, 139.5486, 53000),
        ("Gyoda-shi", "行田市", "Gyoda", "교다시", 36.1389, 139.4558, 77000),
        ("Chichibu-shi", "秩父市", "Chichibu", "지치부시", 35.9917, 139.0853, 59000),
        ("Honjo-shi", "本庄市", "Honjo", "혼조시", 36.2436, 139.1903, 77000),
        ("Fukaya-shi", "深谷市", "Fukaya", "후카야시", 36.1975, 139.2814, 141000),
        ("Sayama-shi", "狭山市", "Sayama", "사야마시", 35.8531, 139.4122, 148000),
        ("Iruma-shi", "入間市", "Iruma", "이루마시", 35.8358, 139.3911, 147000),
        ("Hannou-shi", "飯能市", "Hanno", "한노시", 35.8556, 139.3158, 79000),
        ("Hidaka-shi", "日高市", "Hidaka", "히다카시", 35.9078, 139.3392, 54000),
        ("Fujimi-shi", "富士見市", "Fujimi", "후지미시", 35.8567, 139.5492, 112000),
        ("Fujimino-shi", "ふじみ野市", "Fujimino", "후지미노시", 35.8794, 139.5197, 114000),
        ("Miyoshi-shi", "三芳町", "Miyoshi", "미요시", 35.8280, 139.5260, 38000),  # town
        ("Sakado-shi", "坂戸市", "Sakado", "사카도시", 35.9572, 139.4031, 99000),
        ("Tsurugashima-shi", "鶴ヶ島市", "Tsurugashima", "쓰루가시마시", 35.9344, 139.3931, 70000),
        ("Moroyama-shi", "毛呂山町", "Moroyama", "모로야마", 35.9410, 139.3160, 35000),
    ]
    # Keep only cities; replace towns with missing cities
    saitama = [c for c in saitama if not c[0].endswith("-machi") and "町" not in c[1]]
    # Remove Ina/Miyoshi/Moroyama if still present
    saitama = [c for c in saitama if c[0] not in {"Ina-shi", "Miyoshi-shi", "Moroyama-shi"}]
    # Add missing Saitama cities to reach 40
    extras = [
        ("Higashimatsuyama-shi", "東松山市", "Higashimatsuyama", "히가시마쓰야마시", 36.0422, 139.4000, 90000),
        ("Namegawa-shi", "滑川町", "Namegawa", "나메가와", 36.0660, 139.3600, 15000),
    ]
    # Namegawa is town. Use: 小川? Better list from wiki cities only.
    missing_cities = [
        ("Higashimatsuyama-shi", "東松山市", "Higashimatsuyama", "히가시마쓰야마시", 36.0422, 139.4000, 90000),
        ("Yoshimi-shi", "吉見町", "Yoshimi", "요시미", 36.0400, 139.4530, 18000),
    ]
    # Filter towns out of missing; add real cities: 桶川 already, add 志木 already.
    # Saitama 40 cities wiki: Saitama, Kawaguchi, Kawagoe, Tokorozawa, Koshigaya, Souka,
    # Kasukabe, Kumagaya, Ageo, Souka..., Niiza, Asaka, Shiki, Wako, Toda, Warabi, Misato,
    # Yashio, Yoshikawa, Kuki, Konosu, Okegawa, Kitamoto, Hasuda, Shiraoka, Satte, Kazo,
    # Hanyu, Gyoda, Chichibu, Honjo, Fukaya, Sayama, Iruma, Hanno, Hidaka, Fujimi, Fujimino,
    # Sakado, Tsurugashima, Higashimatsuyama, and 入間 already, 日高, 秩父...
    # Also: 飯能 Hanno, 狭山 Sayama. Missing: 北本 Kitamoto, 蓮田 Hasuda.
    # Also 白岡 Shiraoka, 幸手 Satte. Count current:
    print("saitama before extras", len(saitama))
    if not any(c[0] == "Higashimatsuyama-shi" for c in saitama):
        saitama.append(
            ("Higashimatsuyama-shi", "東松山市", "Higashimatsuyama", "히가시마쓰야마시", 36.0422, 139.4000, 90000)
        )
    # Add 鶴ヶ島 already. Need up to 40 — add 小川町? no.
    # Cities still missing often: 美里? Add ときがわ no.
    # From standard list add: 深谷 Fukaya done. 本庄 Honjo. 加須 Kazo.
    # 上尾 Ageo. Count:
    while len(saitama) < 40:
        # Should not happen if list complete
        break
    # If over 40 unique by code:
    seen: set[str] = set()
    uniq = []
    for c in saitama:
        if c[0] in seen:
            continue
        seen.add(c[0])
        uniq.append(c)
    saitama = uniq
    # Pad with known remaining cities if short
    pad = [
        ("Sugito-shi", "杉戸町", "Sugito", "스기토", 36.0250, 139.7400, 45000),
    ]
    # Don't add towns. If len != 40, print and fix manually below.
    for code, ja, en, ko, lat, lon, pop in [
        ("Matsubushi-shi", "松伏町", "Matsubushi", "마쓰부시", 35.9270, 139.8150, 28000),
    ]:
        pass

    # Final curated Saitama 40 (no towns)
    saitama = [
        ("Saitama-shi", "さいたま市", "Saitama", "사이타마시", 35.8617, 139.6455, 1320000),
        ("Kawaguchi-shi", "川口市", "Kawaguchi", "가와구치시", 35.8077, 139.7242, 594000),
        ("Kawagoe-shi", "川越市", "Kawagoe", "가와고에시", 35.9251, 139.4858, 354000),
        ("Tokorozawa-shi", "所沢市", "Tokorozawa", "도코로자와시", 35.7995, 139.4689, 343000),
        ("Koshigaya-shi", "越谷市", "Koshigaya", "고시가야시", 35.8911, 139.7909, 345000),
        ("Souka-shi", "草加市", "Souka", "소카시", 35.8254, 139.8053, 250000),
        ("Kasukabe-shi", "春日部市", "Kasukabe", "가스카베시", 35.9753, 139.7522, 230000),
        ("Ageo-shi", "上尾市", "Ageo", "아게오시", 35.9774, 139.5932, 226000),
        ("Kumagaya-shi", "熊谷市", "Kumagaya", "구마가야시", 36.1473, 139.3886, 192000),
        ("Niiza-shi", "新座市", "Niiza", "니이자시", 35.7935, 139.5653, 165000),
        ("Sayama-shi", "狭山市", "Sayama", "사야마시", 35.8531, 139.4122, 148000),
        ("Iruma-shi", "入間市", "Iruma", "이루마시", 35.8358, 139.3911, 147000),
        ("Asaka-shi", "朝霞市", "Asaka", "아사카시", 35.7972, 139.5936, 143000),
        ("Toda-shi", "戸田市", "Toda", "도다시", 35.8176, 139.6779, 142000),
        ("Misato-shi", "三郷市", "Misato", "미사토시", 35.8301, 139.8723, 142000),
        ("Fukaya-shi", "深谷市", "Fukaya", "후카야시", 36.1975, 139.2814, 141000),
        ("Kuki-shi", "久喜市", "Kuki", "쿠키시", 36.0620, 139.6669, 150000),
        ("Fujimino-shi", "ふじみ野市", "Fujimino", "후지미노시", 35.8794, 139.5197, 114000),
        ("Fujimi-shi", "富士見市", "Fujimi", "후지미시", 35.8567, 139.5492, 112000),
        ("Kazo-shi", "加須市", "Kazo", "가조시", 36.1314, 139.6017, 111000),
        ("Kounosu-shi", "鴻巣市", "Konosu", "고노스시", 36.0658, 139.5222, 117000),
        ("Sakado-shi", "坂戸市", "Sakado", "사카도시", 35.9572, 139.4031, 99000),
        ("Yashio-shi", "八潮市", "Yashio", "야시오시", 35.8225, 139.8392, 93000),
        ("Higashimatsuyama-shi", "東松山市", "Higashimatsuyama", "히가시마쓰야마시", 36.0422, 139.4000, 90000),
        ("Wako-shi", "和光市", "Wako", "와코시", 35.7811, 139.6058, 84000),
        ("Hannou-shi", "飯能市", "Hanno", "한노시", 35.8556, 139.3158, 79000),
        ("Gyoda-shi", "行田市", "Gyoda", "교다시", 36.1389, 139.4558, 77000),
        ("Honjo-shi", "本庄市", "Honjo", "혼조시", 36.2436, 139.1903, 77000),
        ("Shiki-shi", "志木市", "Shiki", "시키시", 35.8367, 139.5803, 76000),
        ("Warabi-shi", "蕨市", "Warabi", "와라비시", 35.8258, 139.6797, 75000),
        ("Okegawa-shi", "桶川市", "Okegawa", "오케가와시", 36.0055, 139.5586, 75000),
        ("Yoshikawa-shi", "吉川市", "Yoshikawa", "요시카와시", 35.8956, 139.8414, 72000),
        ("Tsurugashima-shi", "鶴ヶ島市", "Tsurugashima", "쓰루가시마시", 35.9344, 139.3931, 70000),
        ("Kitamoto-shi", "北本市", "Kitamoto", "기타모토시", 36.0267, 139.5303, 66000),
        ("Hasuda-shi", "蓮田市", "Hasuda", "하스다시", 35.9944, 139.6625, 61000),
        ("Chichibu-shi", "秩父市", "Chichibu", "지치부시", 35.9917, 139.0853, 59000),
        ("Hidaka-shi", "日高市", "Hidaka", "히다카시", 35.9078, 139.3392, 54000),
        ("Hanyu-shi", "羽生市", "Hanyu", "하뉴시", 36.1725, 139.5486, 53000),
        ("Shiraoka-shi", "白岡市", "Shiraoka", "시라오카시", 36.0189, 139.6769, 52000),
        ("Satte-shi", "幸手市", "Satte", "삿테시", 36.0781, 139.7256, 50000),
    ]
    assert len(saitama) == 40, len(saitama)

    for code, ja, en, ko, lat, lon, pop in saitama:
        out.append(row(code, "city", ja, en, ko, lat, lon, "SAITAMA", pop))

    # Validate counts
    by_pref: dict[str, list[dict[str, str]]] = {}
    for item in out:
        by_pref.setdefault(item["prefecture_code"], []).append(item)

    assert len(by_pref["TOKYO"]) == 49
    assert len(by_pref["KANAGAWA"]) == 19
    assert len(by_pref["CHIBA"]) == 37
    assert len(by_pref["SAITAMA"]) == 40

    def visible(pref: str) -> int:
        return sum(1 for x in by_pref[pref] if x["picker_visible"] == "true")

    assert visible("TOKYO") == 49
    assert visible("KANAGAWA") == 15, visible("KANAGAWA")
    assert visible("CHIBA") == 17, visible("CHIBA")
    assert visible("SAITAMA") == 21, visible("SAITAMA")

    fields = [
        "code",
        "area_type",
        "name_ja",
        "name_en",
        "name_ko",
        "latitude",
        "longitude",
        "prefecture_code",
        "population",
        "picker_visible",
    ]
    with OUT_CSV.open("w", encoding="utf-8", newline="") as handle:
        writer = csv.DictWriter(handle, fieldnames=fields)
        writer.writeheader()
        writer.writerows(out)

    print(f"Wrote {len(out)} rows -> {OUT_CSV}")
    for pref, rows in by_pref.items():
        print(pref, "total", len(rows), "picker", sum(1 for r in rows if r["picker_visible"] == "true"))


if __name__ == "__main__":
    main()
