# 02. Tokyo Geospatial, Domain Model & Event Taxonomy Specification

> **통합 대상 원본 문서**: `04_Domain_Model_and_Event_Taxonomy.md`, `03_Tokyo_Municipality_and_Geospatial_Data_Specification.md`, `05_Tokyo_Event_Taxonomy_and_Local_Data_Specification.md`  
> **Cursor 개발 기준**: 본 문서는 도쿄 49개 구·시 마스터 데이터, 반경 10km 공간 검색 불변 규칙, 이벤트 도메인 계층 모델, 그리고 일본어·영어·한국어 다국어 데이터 처리 기준을 정의한다. Cursor Agent는 `municipalities.csv`, `tokyo_areas` 시드 SQL, Python 도메인 모델(Pydantic v2) 및 Flutter 모델 구현 시 본 명세를 100% 준수해야 한다.

---

## 1. 도쿄 49개 주요 도시 지역 마스터 데이터

1차 서비스 대상은 도쿄도 전체가 아닌 **23개 특별구(Special Wards)**와 **26개 시(Cities)** 총 **49개 주요 도시 지역**으로 엄격히 제한된다(도서 및 정·촌 제외). 모든 지역은 번역된 화면 표시명과 분리된 불변의 영문 코드(`code`)를 기본 키로 사용하며, 각 구청·시청의 공식 위·경도 좌표를 검색 중심점으로 삼는다.

### 1.1 도쿄 23개 특별구 (Special Wards)

| 코드 (`code`) | 일본어 (`name_ja`) | 영어 (`name_en`) | 한국어 (`name_ko`) | 위도 (`latitude`) | 경도 (`longitude`) |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `Chiyoda-ku` | 千代田区 | Chiyoda | 치요다구 | 35.6940 | 139.7536 |
| `Chuo-ku` | 中央区 | Chuo | 주오구 | 35.6706 | 139.7720 |
| `Minato-ku` | 港区 | Minato | 미나토구 | 35.6581 | 139.7515 |
| `Shinjuku-ku` | 新宿区 | Shinjuku | 신주쿠구 | 35.6938 | 139.7034 |
| `Bunkyo-ku` | 文京区 | Bunkyo | 분쿄구 | 35.7081 | 139.7522 |
| `Taito-ku` | 台東区 | Taito | 다이토구 | 35.7126 | 139.7800 |
| `Sumida-ku` | 墨田区 | Sumida | 스미다구 | 35.7107 | 139.8015 |
| `Koto-ku` | 江東区 | Koto | 고토구 | 35.6728 | 139.8174 |
| `Shinagawa-ku` | 品川区 | Shinagawa | 시나가와구 | 35.6092 | 139.7302 |
| `Meguro-ku` | 目黒区 | Meguro | 메구로구 | 35.6415 | 139.6982 |
| `Ota-ku` | 大田区 | Ota | 오타구 | 35.5614 | 139.7161 |
| `Setagaya-ku` | 世田谷区 | Setagaya | 세타가야구 | 35.6466 | 139.6532 |
| `Shibuya-ku` | 渋谷区 | Shibuya | 시부야구 | 35.6636 | 139.6977 |
| `Nakano-ku` | 中野区 | Nakano | 나카노구 | 35.7074 | 139.6638 |
| `Suginami-ku` | 杉並区 | Suginami | 스기나미구 | 35.6995 | 139.6364 |
| `Toshima-ku` | 豊島区 | Toshima | 도시마구 | 35.7261 | 139.7166 |
| `Kita-ku` | 北区 | Kita | 기타구 | 35.7528 | 139.7335 |
| `Arakawa-ku` | 荒川区 | Arakawa | 아라카와구 | 35.7361 | 139.7834 |
| `Itabashi-ku` | 板橋区 | Itabashi | 이타바시구 | 35.7512 | 139.7092 |
| `Nerima-ku` | 練馬区 | Nerima | 네리마구 | 35.7356 | 139.6517 |
| `Adachi-ku` | 足立区 | Adachi | 아다치구 | 35.7750 | 139.8045 |
| `Katsushika-ku` | 葛飾区 | Katsushika | 가쓰시카구 | 35.7435 | 139.8472 |
| `Edogawa-ku` | 江戸川区 | Edogawa | 에도가와구 | 35.7066 | 139.8683 |

### 1.2 도쿄 26개 시 (Cities)

| 코드 (`code`) | 일본어 (`name_ja`) | 영어 (`name_en`) | 한국어 (`name_ko`) | 위도 (`latitude`) | 경도 (`longitude`) |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `Hachioji-shi` | 八王子市 | Hachioji | 하치오지시 | 35.6664 | 139.3160 |
| `Tachikawa-shi` | 立川市 | Tachikawa | 다치카와시 | 35.7140 | 139.4079 |
| `Musashino-shi` | 武蔵野市 | Musashino | 무사시노시 | 35.7176 | 139.5661 |
| `Mitaka-shi` | 三鷹市 | Mitaka | 미타카시 | 35.6836 | 139.5596 |
| `Ome-shi` | 青梅市 | Ome | 오메시 | 35.7880 | 139.2758 |
| `Fuchu-shi` | 府中市 | Fuchu | 후추시 | 35.6690 | 139.4777 |
| `Akishima-shi` | 昭島市 | Akishima | 아키시마시 | 35.7055 | 139.3536 |
| `Chofu-shi` | 調布市 | Chofu | 조후시 | 35.6506 | 139.5407 |
| `Machida-shi` | 町田市 | Machida | 마치다시 | 35.5467 | 139.4386 |
| `Koganei-shi` | 小金井市 | Koganei | 고가네이시 | 35.6995 | 139.5030 |
| `Kodaira-shi` | 小平市 | Kodaira | 고다이라시 | 35.7284 | 139.4775 |
| `Hino-shi` | 日野市 | Hino | 히노시 | 35.6713 | 139.3949 |
| `Higashimurayama-shi` | 東村山市 | Higashimurayama | 히가시무라야마시 | 35.7546 | 139.4685 |
| `Kokubunji-shi` | 国分寺市 | Kokubunji | 고쿠분지시 | 35.7104 | 139.4632 |
| `Kunitachi-shi` | 国立市 | Kunitachi | 구니타치시 | 35.6840 | 139.4414 |
| `Fussa-shi` | 福生市 | Fussa | 훗사시 | 35.7385 | 139.3270 |
| `Komae-shi` | 狛江市 | Komae | 고마에시 | 35.6349 | 139.5787 |
| `Higashiyamato-shi` | 東大和市 | Higashiyamato | 히가시야마토시 | 35.7453 | 139.4265 |
| `Kiyose-shi` | 清瀬市 | Kiyose | 기요세시 | 35.7858 | 139.5264 |
| `Higashikurume-shi` | 東久留米市 | Higashikurume | 히가시쿠루메시 | 35.7580 | 139.5299 |
| `Musashimurayama-shi` | 武蔵村山市 | Musashimurayama | 무사시무라야마시 | 35.7549 | 139.3875 |
| `Tama-shi` | 多摩市 | Tama | 다마시 | 35.6369 | 139.4463 |
| `Inagi-shi` | 稲城市 | Inagi | 이나기시 | 35.6380 | 139.5046 |
| `Hamura-shi` | 羽村市 | Hamura | 하무라시 | 35.7672 | 139.3110 |
| `Akiruno-shi` | あきる野市 | Akiruno | 아키루노시 | 35.7289 | 139.2942 |
| `Nishitokyo-shi` | 西東京市 | Nishitokyo | 니시도쿄시 | 35.7256 | 139.5383 |

---

## 2. 공간 검색 및 지오코딩 불변 규칙

* **반경 10km 검색 규칙**: 사용자가 특정 지역을 선택하면 해당 행정구역 코드(`tokyo_area_en = p_area_code`)와 일치하는 이벤트뿐만 아니라, 해당 지역의 중심 좌표로부터 **반경 10km(`10,000.0m`) 이내**(`ST_DWithin`)에 위치한 모든 인접 이벤트를 함께 조회한다.
* **거리 산출 및 표기**: 결과 카드에는 중심점으로부터의 직선 거리(`distance_meters`)를 제공하며, 선택된 행정구역 경계 외부이지만 반경 10km 내에 포함된 인접 도시 이벤트임을 UI에 투명하게 표시한다.
* **좌표 품질 분리**: 좌표가 없는 이벤트(`location IS NULL`)는 `tokyo_area_en` 일치 시 목록 검색에는 노출될 수 있으나, 거리 기반 **Route Planning 후보군에서는 제외**하고 별도 미검증 큐로 관리한다.
* **일본 주소 정규화 및 무료 지오코딩**: 전각/반각 숫자, 도쿄도/구·시/정목(丁目)/번지(番地) 표기를 정규화한 뒤 일본 국토지리원(GSI) 무료 주소 검색 API(`msearch.gsi.go.jp`)로 좌표를 조회한다. 좌표 범위는 도쿄 본토 바운딩 박스(`lat: 35.50~35.90, lng: 138.90~139.95`)로 교차 검증한다.

---

## 3. 도메인 모델 및 이벤트 분류 체계 (Domain Model)

### 3.1 핵심 도메인 엔티티 계층

1. **Source & Source Item**: 수집 대상 출처 메타데이터와 출처로부터 관측된 원시 레코드.
2. **Event Candidate**: 단일 출처에서 파싱·정규화된 후보 레코드(누락 필드 및 불확실성 플래그 포함).
3. **Canonical Event**: 다중 출처 중복 제거를 거쳐 통합된 정본 이벤트. `event_revisions`를 통해 일정 변경·취소 이력을 관리한다.
4. **Event Occurrence**: 실제 검색과 방문 일정(Route)에 사용되는 구체적 개최 회차(날짜, 시작/종료 시각, 예약 필요 여부, 상태).

### 3.2 '모든 이벤트' vs '참여형 이벤트' 판별 기준

* **모든 이벤트 (All Events)**: 공공기관, 유통기업, 일반 기업이 공식적으로 대외 발표한 모든 행사, 프로모션, 신제품/신규 매장 공지, 보도자료를 포함한다.
* **참여형 이벤트 (Participatory Events)**: 일반 소비자나 대중이 현장에 직접 방문하여 **참여, 관람, 견학, 체험**할 수 있는 이벤트(`is_participatory = TRUE`)로 한정한다. B2B 전용, 주주총회, 단순 온라인 캠페인, 내부 직원 행사는 제외한다.
* **Route-Ready 조건**: 참여형 이벤트 중에서도 **확인된 개최일/시간, 검증된 위·경도 좌표, 취소되지 않은 상태(`CANCELLED` 제외), 공식 URL**을 모두 갖춘 이벤트만 방문 일정 생성에 사용한다.

### 3.3 13개 언어 독립적 카테고리 ID (`event_taxonomy`)

다국어 토글 시 데이터 정합성을 유지하기 위해 카테고리는 영문 ID로 저장하고 UI에서 일본어/영어/한국어로 매핑한다.

| 카테고리 ID | 일본어 라벨 | 영어 라벨 | 한국어 라벨 | 주요 일본어 탐색 키워드 |
| :--- | :--- | :--- | :--- | :--- |
| `FOOD_DRINK` | グルメ・飲食 | Food & Drink | 음식·음료 | グルメフェス, 物産展, 試飲, フードイベント |
| `SHOPPING` | ショッピング・限定 | Shopping & Pop-up | 쇼핑·팝업 | ポップアップ, 限定ショップ, マルシェ, セール |
| `ART_CULTURE` | アート・文化 | Art & Culture | 예술·문화 | 美術展, 展覧会, ギャラリー, ミュージアム |
| `MUSIC` | 音楽・ライブ | Music & Live | 음악·공연 | ライブ, コンサート, フェス, 音楽イベント |
| `ENTERTAINMENT` | エンタメ・映画 | Entertainment | 엔터테인먼트 | 映画祭, アニメ, 舞台, ゲームイベント |
| `SPORTS` | スポーツ | Sports | 스포츠 | マラソン, スポーツ体験, 観戦, フィットネス |
| `TECHNOLOGY` | テクノロジー | Technology | 기술·IT | テックイベント, 展示会, AI, ガジェット |
| `NATURE` | 自然・公園 | Nature & Parks | 자연·공원 | 花見, イルミネーション, 公園イベント, 植物園 |
| `FESTIVAL` | 祭り・伝統 | Festivals & Tradition | 축제·전통 | 祭り, 花火大会, 縁日, 伝統行事 |
| `EDUCATION` | 講座・見学 | Workshops & Tours | 강좌·견학 | ワークショップ, 講演会, 工場見学, セミナー |
| `LIFESTYLE` | ライフスタイル | Lifestyle | 라이프스타일 | 雑貨, インテリア, ファッション, ウェルネス |
| `COMMUNITY` | 地域交流 | Community | 지역 커뮤니티 | 地域イベント, 商店街, フリーマーケット |
| `PUBLIC_SERVICE` | 行政・公共案内 | Public Announcements | 공공·행정 안내 | 広報, 募集, 自治体イベント, 防災体験 |

### 3.4 다국어 처리 파이프라인 원칙

* **원문 보존**: 공식 일본어 제목(`title_ja`)과 공식 기관·장소명(`venue_name_ja`)은 훼손 없이 정본으로 유지한다.
* **번역 필드 분리**: 영어(`title_en`, `summary_en`) 및 한국어(`title_ko`, `summary_ko`)는 별도 번역 필드로 관리하며, 번역이 미완료된 경우 일본어 원문 폴백(Fallback) 및 번역 출처 표시를 적용한다.
* **시간대 및 포맷**: 모든 타임스탬프는 `Asia/Tokyo (JST, +09:00)` 기준으로 정규화하며, 종일/날짜만 있는 이벤트는 임의의 `00:00`~`23:59` 시각을 관람 가능 시간으로 착각하지 않도록 `is_date_only` 플래그로 구분한다.
