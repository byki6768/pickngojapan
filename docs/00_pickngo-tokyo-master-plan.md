# Pick-N-Go Tokyo 통합 앱 개발 기획서

본 문서는 일본 도쿄에 거주하는 20~30대 남녀를 대상으로 공공기관·유통기업·일반 기업이 공식 발신하는 이벤트 정보를 자동 수집하고, AI를 활용해 실제 방문 및 참여가 가능한 맞춤형 일정을 제안하는 비영리 플랫폼 **Pick-N-Go Tokyo**의 통합 개발 기획서이다. 초기 기획 원안과 브레인스토밍 결과물, 그리고 상위 공통 플랫폼인 **Pick-N-Go Japan**(23개 기술 설계서) 및 지역 애플리케이션인 **Pick-N-Go Tokyo**(12개 서비스 명세서), AI 에이전트 실행 지침(6개 프롬프트 및 규칙 문서) 등 총 51개의 설계 자료를 단일 기준 문서로 통합하였다.

## 1. 프로젝트 정체성과 플랫폼-지역 이중 구조

Pick-N-Go 프로젝트는 단순한 단발성 이벤트 검색 앱이 아니라, 다중 출처의 공개 데이터를 자동으로 연결·정제·검증·관리하는 **공통 데이터 인텔리전스 플랫폼(Pick-N-Go Japan)**과 그 위에서 구동되는 **첫 번째 지역 서비스(Pick-N-Go Tokyo)**라는 이중 구조로 설계된다. Project Charter 및 System Architecture Specification에 정의된 바와 같이, 이 분리는 향후 오사카·교토·요코하마·나고야 등 일본 전역으로 서비스를 확장할 때 수집 엔진과 데이터베이스 코어를 재개발하지 않고 지역 데이터와 출처 카탈로그만 추가해 재사용하기 위한 전략적 결정이다.

동시에 이 프로젝트는 두 가지 핵심 목표를 동시에 추구한다. 첫째는 사용자에게 무료로 신뢰할 수 있는 지역 이벤트와 실행 가능한 방문 동선을 제공하는 **비영리 공익 서비스**로서의 목표이며, 둘째는 일본인 개발 팀원들에게 **Cursor**나 **Google Antigravity** 같은 AI 코딩 에이전트를 활용해 설정 기반(Config-Driven) 멀티소스 수집, 파이프라인 관제(Observability), 엄격한 테스트 및 거버넌스를 갖춘 상용급 소프트웨어를 구축할 수 있음을 입증하는 **엔지니어링 포트폴리오**로서의 목표이다.

| 구분 | Pick-N-Go Japan (상위 공통 플랫폼) | Pick-N-Go Tokyo (1차 지역 서비스) |
| :--- | :--- | :--- |
| **핵심 역할** | 일본 전역 공개 정보의 자동 발견·수집·정규화·중복 제거·품질 관리 | 도쿄 49개 지역 이벤트 검색 및 AI 맞춤형 방문 루트(Route) 생성 |
| **주요 사용자** | 플랫폼 관리자, 데이터 리뷰어, 소스 엔지니어, AI 개발 에이전트 | 일본 거주 20~30대 남녀 (일반 회원 및 Guest 이용자) |
| **핵심 모듈** | Source Discovery, Universal Connector Framework, Deduplication, Admin Console | 49개 지역 반경 10km 검색, 다국어 UI, 하이브리드 지도, AI 루트 플래너 |
| **문서 체계** | 23개 공통 플랫폼 기술 명세서 (`01_japan_platform`) | 12개 도쿄 서비스 명세서 (`02_tokyo_application`) + 6개 Agent 프롬프트 |
| **비영리 원칙** | Zero-Cost 배치 수집, 무료 지오코딩, 권한 게이트 기반 합법 수집 | 무료 OpenStreetMap 기본 렌더링, Google Maps 공식 URL 스킴 길찾기 |

> **비목표(Non-Goals) 경계**: Project Charter와 Scope and Assumption Register(S-001, S-012)에 명시된 바와 같이, 본 프로젝트는 일본 내 모든 이벤트를 100% 빠짐없이 수집하겠다고 보장하지 않는다. 로그인 우회, 유료 콘텐츠·CAPTCHA 우회, 무단 이미지 미러링을 금지하며, 초기 MVP 범위에서는 티켓 예매, 숙박 실시간 예약·결제, 사용자 제보 이벤트 등록 기능을 제외한다.

---

## 2. 대상 지역 정의 및 반경 10km 공간 검색 모델

1차 서비스 대상은 도쿄도(東京都)의 행정구역 중 도서 및 정·촌(5개 정·8개 촌)을 제외한 **23개 특별구(Special Wards)**와 **26개 시(Cities)**, 총 **49개 주요 도시 지역**으로 엄격히 한정한다. Tokyo Municipality and Geospatial Data Specification에 따르면 각 지역은 번역된 표시명과 분리된 영문 코드(`code`, 예: `Shibuya-ku`, `Hachioji-shi`)를 고유 식별자로 사용하며, 각 구청(区役所) 및 시청(市役所)의 공식 위·경도 좌표를 검색 중심점으로 삼는다.

사용자가 특정 지역을 선택하거나 AI가 1곳을 추천하면, 검색 범위는 **선택한 행정구역 내부**뿐만 아니라 **해당 중심 좌표로부터 반경 10km(`10,000.0m`) 이내**의 인접 지역까지 확장된다. 이는 실제 도쿄 생활권에서 구·시 경계를 넘나드는 이동이 빈번한 20~30대의 행동 패턴을 반영한 설계이며, PostGIS의 `ST_DWithin` 공간 쿼리를 통해 데이터베이스 레벨에서 밀리초 단위로 처리된다.

### 2.1 도쿄 23개 특별구 마스터 목록

아래 표는 데이터베이스의 `tokyo_areas` 테이블에 적재되는 23개 특별구의 표준 코드, 다국어 명칭, 그리고 중심 좌표를 정리한 것이다.

| 표준 코드 (`code`) | 일본어 (`name_ja`) | 영어 (`name_en`) | 한국어 (`name_ko`) | 위도 (`latitude`) | 경도 (`longitude`) |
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

### 2.2 도쿄 26개 시 마스터 목록

서부 다마(多摩) 지역을 포함한 도쿄 26개 시 역시 동일한 좌표 체계와 반경 10km 검색 규칙을 적용받는다. 주소나 좌표가 확인되지 않은 미검증 이벤트는 별도 큐로 분리하며, 정확한 위치 좌표가 없는 이벤트는 거리 기반 방문 일정(Route)에 자동 포함하지 않는다.

| 표준 코드 (`code`) | 일본어 (`name_ja`) | 영어 (`name_en`) | 한국어 (`name_ko`) | 위도 (`latitude`) | 경도 (`longitude`) |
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

## 3. 데이터 수집 아키텍처: Config-Driven 커넥터와 컴플라이언스

Pick-N-Go의 핵심 경쟁력은 개별 웹사이트마다 일회성 크롤러를 난립시키지 않고, **설정 기반(Config-Driven) 플러그인 커넥터 프레임워크**를 통해 수십~수백 개의 일본 공식 출처를 단일 엔진으로 수용하는 데 있다. Universal Connector Framework Specification과 Connector Catalog Specification에 따라 수집 대상 URL은 Python 코드에 하드코딩하지 않고 Supabase의 `crawl_sources`(또는 `sources`) 테이블과 YAML 매니페스트로 분리하여 관리한다.

### 3.1 핵심 수집 채널 및 출처 그룹

초기 기획에서 정의된 4대 RSS 피드와 공식 웹사이트 수집 대상은 Tokyo Event Source Catalog Specification의 8대 출처 그룹과 결합하여 우선순위에 따라 온보딩된다.

1. **공식 보도자료 및 뉴스 RSS**: `PR TIMES` 공식 RSS(`https://prtimes.jp/index.rdf`), 일본 `Google 뉴스` 검색 RSS(도쿄 49개 지역명 및 `イベント`, `展示会`, `ポップアップ` 등 키워드 조합), 일본 `Google 알리미(Alerts)` RSS, `Yahoo! JAPAN 뉴스` 공식 RSS(지역·카테고리별). 단, 뉴스 검색 RSS는 기사를 무단 재배포하는 용도가 아니라 주최 기관·기업의 공식 이벤트 URL을 발견하는 보조 채널로 활용한다.
2. **도쿄도 오픈데이터 및 공공기관**: 도쿄도 오픈데이터 카탈로그(CKAN API), 도쿄도청 보도발표 페이지, 23개 특별구청 및 26개 시청 공식 이벤트 페이지, 지역 관광협회, 공립 미술관·박물관·도서관·체육시설·공연장.
3. **주요 유통기업 및 일반 기업·기관**: 백화점, 쇼핑몰(예: 롯폰기 힐즈, 도쿄 미드타운), 대형마트, 가전·패션 유통사, 대형 서점, 복합문화공간 및 브랜드 팝업스토어·체험회·공개 강연 홈페이지.

### 3.2 Universal Connector Framework (8종 어댑터 우선순위)

홈페이지에 접속해 데이터를 수집할 때는 유지보수 비용과 파서 파손 위험을 줄이기 위해 구조화된 데이터부터 우선 적용하는 계층적 선택 원칙을 따른다.

| 우선순위 | 커넥터 유형 | 적용 대상 및 기술 | 도입 단계 |
| :--- | :--- | :--- | :--- |
| 1 | **REST API / Open Data** | 도쿄도 오픈데이터 등 공식 API 및 JSON/CSV 응답 | MVP 필수 |
| 2 | **JSON-LD / Schema.org** | `<script type="application/ld+json">` 내 `@type: Event` 및 `@graph` 추출 (`BeautifulSoup4`) | MVP 필수 |
| 3 | **Calendar (ICS / iCal)** | 공식 캘린더 피드의 반복 일정(`RRULE`), 시간대(`Asia/Tokyo`), 취소/변경 추적 | 초기 확장 |
| 4 | **RSS / Atom Feed** | PR TIMES, Google News/Alerts, Yahoo! JAPAN RSS 파싱 (`feedparser`) | MVP 필수 |
| 5 | **Static HTML** | 구조화 데이터가 없는 정적 공식 홈페이지의 CSS 선택자 기반 목록 추출 | MVP 필수 |
| 6 | **Sitemap Discovery** | 공개 `sitemap.xml`을 통한 신규 이벤트 페이지 탐색 (권한 검증 전 수집 보류) | 초기 확장 |
| 7 | **Browser Automation** | JavaScript 렌더링이 필수적인 소수 핵심 사이트에 제한적 적용 (`Playwright`) | 후속(P2) |
| 8 | **AI-Assisted Extraction** | 결정론적 파서로 추출 불가능한 비정형 문서 보조 추출 (사후 검증 및 비용 제한 필수) | 후속(P2) |

### 3.3 Source Discovery와 Permission Gate (기술적 접근성과 법적 허용의 분리)

일본은 저작권과 스크래핑 에티켓에 매우 엄격하므로, Source Discovery Specification과 ADR-006은 **"웹페이지가 공개되어 기술적으로 접근 가능하다는 사실(Reachability)이 저장·재배포·번역·AI 가공·이미지 사용의 법적 허용(Permission)을 의미하지 않는다"**는 대원칙을 세웠다.

1. **SSRF 방어 및 안전 점검**: 관리자가 신규 URL을 입력하면 Discovery 엔진은 사설 IP, 루프백, 클라우드 메타데이터 대역 접근과 비정상 리다이렉트를 차단한 뒤 `robots.txt`, 이용약관, RSS/Sitemap/JSON-LD 존재 여부를 안전하게 스캔한다.
2. **현지 크롤링 에티켓 (`compliance.py`)**: `RobotsComplianceChecker`가 도메인별 `robots.txt`를 캐싱·검증하고(401/403 응답 시 보수적으로 전면 차단 간주), 사이트가 명시한 `Crawl-delay` 또는 최소 8.0초 이상의 요청 간격을 준수하며 투명한 비영리 `User-Agent`(`PickNGoTokyoBot/1.0`)를 전송한다.
3. **인간 승인 게이트(Human-in-the-Loop)**: AI 에이전트나 Discovery 도구가 출처의 이용약관을 스스로 승인할 수 없다. 모든 신규 출처는 `PENDING` 상태로 등록되어 사람의 권한 검토(`approved`, `restricted`, `blocked`)와 허용 필드 확인을 거친 후에만 스케줄러에 활성화된다.

## 4. 이벤트 데이터 파이프라인, 중복 제거 및 60일/3일 수명주기

수집된 원시 데이터는 Event Data Pipeline Specification에 정의된 6단계 파이프라인을 거쳐 사용자에게 노출 가능한 신뢰성 있는 이벤트로 변환된다.

1. **Source Observation**: 커넥터가 원본 피드 항목이나 메타데이터를 출처 버전과 함께 기록한다.
2. **Parsed Record**: 커넥터/파서 버전에 따라 제목, 날짜, 장소, URL을 결정론적으로 추출한다.
3. **Event Candidate**: 도메인 표준 스키마로 정규화하되 누락 필드와 불확실성 플래그를 보존한다.
4. **Validated Candidate**: 날짜·형식·출처 증빙을 검증하며, 스키마 오류나 날짜 충돌이 있는 항목은 게시하지 않고 **검토/격리 큐(Review/Quarantine Queue)**로 보낸다.
5. **Canonical Event**: 다중 출처 중복 제거를 거쳐 통합된 정본 이벤트 레코드를 생성하고 수정 이력(`event_revisions`)을 추적한다.
6. **Event Occurrence**: 검색과 방문 일정(Route)에 즉시 활용할 수 있는 구체적 날짜/시간 회차 단위로 전개한다.

### 4.1 이벤트 정의와 '참여형 이벤트' 분류 기준

사용자 기획과 Domain Model Specification에 따라 이벤트는 두 단계로 엄격히 구분한다.

* **모든 이벤트 (All Events)**: 기업이나 공공기관이 대외적으로 공식 발표한 모든 행사, 프로모션, 신제품 발표, 보도자료 등 공표된 일정을 포괄한다.
* **참여형 이벤트 (Participatory Events)**: 전체 이벤트 중 일반 소비자나 대중이 현장에 직접 방문하여 **참여, 관람, 견학, 체험**할 수 있는 행사만을 선별한 집합이다. 방문 일정(Route) 생성 기능에는 참여형 이벤트 중에서도 **명확한 개최일/회차, 검증된 좌표, 공식 URL**을 갖춘 Route-Ready 이벤트만 투입된다.

또한 Tokyo Event Taxonomy and Local Data Specification에 따라 다국어 전환 시 일관성을 유지하기 위해 13개의 언어 독립적 카테고리 ID(`FOOD_DRINK`, `SHOPPING`, `ART_CULTURE`, `MUSIC`, `ENTERTAINMENT`, `SPORTS`, `TECHNOLOGY`, `NATURE`, `FESTIVAL`, `EDUCATION`, `LIFESTYLE`, `COMMUNITY`, `PUBLIC_SERVICE`)를 사용하며, 일본어 원문 제목과 공식 주소를 정본으로 보존한 채 영어·한국어 라벨을 매핑한다.

### 4.2 다중 소스 중복 제거 (`deduplicator.py`)

PR TIMES와 Yahoo! JAPAN 뉴스, 그리고 기업의 공식 홈페이지에 동일한 이벤트가 동시에 게시되는 경우가 빈번하므로 URL 해시(`source_url_hash`)만으로는 중복을 막을 수 없다. Deduplication Specification과 `deduplicator.py` 구현은 다단계 병합 전략을 사용한다.

* **1단계 (정확한 식별자 및 URL 정규화)**: 출처 GUID와 쿼리 파라미터를 정리한 정규화 URL을 대조한다.
* **2단계 (일본어 제목 정규화 및 유사도 비교)**: 동일 `start_date` 및 `tokyo_area_en` 범위 내에서 일본어 전각/반각 문자를 NFKC로 통일하고 `【東京】`, `[PR]`, `「期間限定」` 같은 괄호 말머리를 제거한 뒤 `SequenceMatcher`(또는 `RapidFuzz`) 유사도가 임계치(예: 0.72) 이상이면 동일 이벤트로 판정한다. 단, 매년 열리는 동일 명칭 축제가 오병합되지 않도록 날짜·장소·주최자 조건을 함께 검증한다.
* **3단계 (우선순위 기반 병합)**: `SOURCE_PRIORITY`(예: 도쿄도청 100 > 상업시설 공식 90 > PR TIMES 70 > 야후 뉴스 50 > 구글 뉴스 40)에 따라 상위 공식 출처의 제목과 URL을 채택하되, 요약문·이미지·좌표는 더 풍부한 필드를 취사선택해 병합하고 복수의 원본 출처 연결(`event_sources`)을 유지한다.

### 4.3 Gemini AI 정제 경계 및 무료 지오코딩

비영리 운영의 API 비용을 통제하기 위해 Gemini 2.5 Flash는 모든 레코드에 무분별하게 호출하지 않고, 규칙 기반 파서로 처리하기 어려운 비정형 일본어 보도자료의 구조화(`EventClassification` JSON Schema 강제), 참여형 여부 판별, 카테고리 분류, 다국어(영/한) 번역 보조에만 제한적으로 사용한다. ADR-007에 따라 AI는 **절대로 입장료, 운영시간, 좌표, 이동시간을 임의로 지어내어서는 안 되며**, 모든 AI 출력은 결정론적 백엔드 검증을 통과해야 한다. 주소의 위·경도 변환은 유료 Google Geocoding API 대신 무료이면서 일본 주소 정확도가 높은 **일본 국토지리원(GSI) 주소 검색 API (`msearch.gsi.go.jp`)**를 우선 사용하고, OpenStreetMap Nominatim을 보조로 활용한다.

### 4.4 최초 60일 적재 및 3일 주기 슬라이딩 윈도우(Sliding Window)

데이터베이스 용량을 최적화하고 정보의 최신성을 유지하기 위해 엄격한 데이터 수명주기 정책을 적용한다.

* **최초 60일 데이터 구축**: 서비스 런칭 시 향후 **60일간** 진행 예정인 도쿄 49개 지역의 공개 이벤트 데이터를 수집해 Supabase에 적재한다.
* **3일 주기 자동 업데이트**: `cron: '0 18 */3 * *'`(한국/일본 시간 3일 주기 새벽 3시) 스케줄에 따라 수집 봇이 자동 실행되어 신규 이벤트를 추가하고 변경·취소 상태를 갱신한다. (Scope and Assumption Register S-003에 따라 RSS 피드는 항목 유실 방지를 위해 일일 경량 체크, 웹사이트 전체 재점검은 3일 주기로 분리 운영하는 방안도 허용한다.)
* **과거 데이터 순차 자동 삭제**: Supabase `pg_cron` 스케줄러가 업데이트 기준일로부터 **종료일이 3일 이전(`end_date < CURRENT_DATE - INTERVAL '3 days'`)**인 과거 이벤트 레코드를 순차적으로 영구 삭제하며, `crawl_logs` 역시 30일 경과 시 자동 정리한다.

---

## 5. 사용자 여정(User Flow) 및 화면별 UI/UX 명세

Flutter로 구현되는 사용자 애플리케이션은 모든 화면에서 **일본어(기본값), 영어, 한국어**를 실시간으로 전환할 수 있는 토글 버튼을 상단에 제공하며, Tokyo User Journey Specification에 따라 3단계 핵심 플로우로 구성된다.

### 5.1 로그인 및 게스트 진입

앱 실행 시 이메일, 휴대폰 번호, Google OAuth, Guest 로그인 4가지를 제공한다. 이메일과 휴대폰 번호는 별도의 인증 절차 없이 식별용 ID로만 활용한다는 기획 요구사항을 반영하되, Scope and Assumption Register(S-008) 및 Authentication Specification에 따라 실제 운영 환경에서는 비밀번호·OTP 등 최소한의 보안 메커니즘 적용 여부와 미인증 ID의 보안 한계를 명확히 관리한다. Guest 로그인 시에는 **반드시 닉네임(Nickname)을 입력**해야 하며, 해당 세션 데이터는 생성 후 **72시간 뒤 순차적으로 자동 삭제**된다.

### 5.2 Step 1. 지역 및 조건 탐색 (`AreaPickerScreen` / Pick-N-Go)

로그인 후 사용자는 세 가지 조건을 입력하거나 AI에게 위임한다.

1. **언제 (기간)**: Google Schedule(캘린더) 형태의 기간 선택기로 시작일과 종료일을 입력한다. 기간을 설정하지 않고 진행할 경우 **버튼 클릭 다음 날부터 기본 30일간**으로 자동 설정된다.
2. **어디서 (지역)**: 도쿄 49개 지역(전체 / 23개 구 / 26개 시 필터 및 검색 지원) 중 1곳을 선택한다.
3. **무엇을 (관심 내용)**: 음식, 쇼핑, 패션, 예술·문화, 음악, 스포츠, 기술, 자연, 축제, 교육, 라이프스타일, 무료 이벤트 등 관심 분야를 입력하거나 선택한다.
4. **AI에게 맡기기 & [Pick-N-Go] 버튼**: 'AI에게 맡기기'를 선택하고 `[Pick-N-Go]`를 클릭하면 Gemini AI API가 사용자 성향과 실제 DB에 저장된 49개 지역의 유효 이벤트 수·카테고리 다양성을 분석해 1개 지역을 자동 선정한다. 이후 선택된 도시 중심에서 **반경 10km 이내**의 이벤트를 조회해 날짜별로 임시 저장한다.

### 5.3 Step 2. 이벤트 분류 및 조회 (`EventListScreen`)

임시 저장이 완료되면 화면에 **`[모든 이벤트 보기]`**와 **`[참여형 이벤트 보기]`** 2개의 버튼이 노출된다. 두 목록 모두 **이벤트 시작 날짜 오름차순**으로 정렬되며, 각 카드에는 공식 URL(필수 첨부 지향), 대표 이미지(저작권 확인 및 WebP 최적화), 개최 기간, 장소, 출처 배지가 표시된다. 내비게이션 버튼 배치는 사용자 기획의 정확한 명세를 따른다.

| 화면 구분 | 표시 대상 및 정렬 | 버튼 배치 규칙 (상단 우측 & 리스트 최하단 동일 배치) |
| :--- | :--- | :--- |
| **모든 이벤트 보기** | 수집된 전체 이벤트 (비참여형 공지 포함), 시작일 오름차순 | 상단 우측 및 리스트 끝단: **`[다른 도시로 가기]`** |
| **참여형 이벤트 보기** | 소비자 참여·관람·견학 가능 이벤트만 필터링, 시작일 오름차순 | 상단 우측 및 리스트 끝단: **`[다른 도시로 가기]`** 및 바로 왼쪽 동일 크기의 **`[방문 일정 짜기]`** |

### 5.4 Step 3. AI 맞춤형 방문 루트 생성 (`RoutePlannerScreen` / Let's Go)

`[방문 일정 짜기]` 버튼을 클릭하면 일정 설계 화면으로 이동한다.

1. **필수 및 선택 입력**: **언제(기간)**는 Google Schedule 형식으로 **사용자가 반드시 입력**해야 `[Let's Go]` 버튼이 활성화된다. **무엇을(관심 내용)**과 **어떻게(교통편: 대중교통, 도보, 자전거, 택시, 차량)**는 직접 입력하거나 `'AI에게 맡기기'`를 선택한다.
2. **루트 생성 및 다중 후보 비교 (최대 5개)**: `[Let's Go]`를 클릭하면 Gemini AI API와 경로 계산 로직이 결합되어 **후보(1)**을 생성한다. 결과 화면 하단에는 `[Let's Go]` 버튼이 다시 배치되어 클릭할 때마다 기존 후보와 겹치지 않는 새로운 테마의 **후보(2) ~ 후보(5)**까지 **최대 5개**를 생성하고, 상단 탭을 클릭하며 일정을 비교·검토할 수 있다. 생성 실패 시에는 후보 슬롯을 차감하지 않는다.

---

## 6. AI 추천 및 다중 방문 루트 최적화 엔진

Tokyo Route Planning and Optimization Specification은 AI가 환각(Hallucination)으로 불가능한 동선을 짜지 않도록 **AI의 추론 역할과 결정론적 검증 엔진의 역할을 엄격히 분리**한다.

1. **Route-Ready 적격성 필터**: 참여형 이벤트 중에서도 정확한 개최일/운영시간, 유효한 위·경도 좌표, 취소되지 않은 상태, 공식 URL이 확인된 이벤트만 루트 후보군에 편입한다.
2. **결정론적 제약 검증**: 이벤트 간 방문 시간 중첩 금지, 입장 마감 시간 이전 도착, 교통수단별 이동 시간 및 환승 버퍼 확보, 충분한 체류 시간 보장, 다일 일정 시 식사·휴식 시간 배치를 백엔드 로직이 검증한다.
3. **5대 후보 최적화 프로필**: 최대 5개의 Route 후보는 단순 무작위 재배열이 아니라 각기 다른 목적 함수를 적용해 차별화된다.
   * **Candidate 1**: 이동 시간 및 동선 거리 최소화
   * **Candidate 2**: 사용자 관심 분야 적합도 최대화
   * **Candidate 3**: 기간 내 참여 가능한 이벤트 수 최대화
   * **Candidate 4**: 여유로운 이동과 충분한 체류 시간 확보
   * **Candidate 5**: 무료 이벤트 및 이동 비용 효율성 극대화
4. **숙박 지역 제안**: 1박 이상의 일정에는 다음 날 첫 이벤트 클러스터와의 접근성, 주요 철도역 환승 편의성, 야간 치안·상업시설 접근성을 고려한 **추천 숙박 지역/역세권 및 공식 정보 링크**를 포함한다. 단, 제휴 숙박 API가 연동되기 전인 MVP 단계에서는 실시간 객실 재고나 가격을 지어내지 않고 '추천 숙박 지역 및 검색 가이드'로 명확히 표기한다.

## 7. 하이브리드 지도, 교통 및 Zero-Cost 인프라 아키텍처

비영리 프로젝트로서 트래픽 급증 시 API 과금 폭탄을 방지하고 고정 서버 비용을 0원에 가깝게 유지하기 위해, Pick-N-Go Tokyo는 무료 오픈소스와 공식 URL 스킴을 결합한 하이브리드 아키텍처를 채택한다.

### 7.1 OpenStreetMap + Google Maps 하이브리드 및 약관 분리 원칙

Tokyo Maps, Transportation and Lodging Integration Specification과 ADR-008은 지도 서비스 약관 위반을 막기 위해 두 플랫폼의 역할을 명확히 분리한다.

* **기본 지도 탐색 및 마커 표시 (OpenStreetMap)**: Flutter의 `flutter_map`과 `latlong2`를 사용해 도쿄 49개 지역 중심점, 반경 10km 원형 오버레이, 참여형/일반 이벤트 마커를 무료 OSM 타일 위에 렌더링한다. 이를 통해 Google Maps Dynamic Map API 호출 비용을 원천 차단한다. 단, 트래픽 증가 시 OSM 공용 타일 서버의 공정 사용 정책(Tile Usage Policy)을 준수하기 위해 타일 캐싱이나 자체/저비용 타일 프로바이더 전환 경로를 열어두고, 하단에 `© OpenStreetMap contributors` 저작권을 필수 표기한다.
* **정밀 길찾기 및 다중 경유지 실행 (Google Maps URL Scheme)**: 사용자가 특정 이벤트나 생성된 하루치 루트(숙박지 출발 → 이벤트 경유)의 실제 길찾기를 원할 때는 유료 Google Routes API를 백엔드에서 대량 호출하는 대신, `url_launcher`를 통해 무료 Google Maps 공식 URL 스킴(출발지·목적지·다중 경유지·이동수단 파라미터 포함)을 외부 Google Maps 앱 또는 웹으로 직접 실행한다.
* **약관 준수 경계**: Google Maps Platform 약관상 Google Routes API의 경로 데이터를 OSM 지도 위에 덧그려 표시하는 혼합 행위는 금지되므로, OSM 지도 위에는 OSM 기반 경로 엔진(OSRM, GraphHopper, Valhalla 등)의 결과만 표시하고 Google 경로는 Google Maps 화면이나 외부 앱으로만 연결한다. 일본 대중교통의 정밀 환승 시간표는 도보·차량과 달리 OSM만으로 완전하지 않으므로, 실시간 환승이 미지원되는 구간은 추정치임을 명시하고 Google Maps 외부 길찾기 버튼을 병행 제공한다.

### 7.2 전체 기술 스택 및 수집 런타임 선택

| 계층 | 채택 기술 / 도구 | 비영리 비용 최적화 및 아키텍처 근거 |
| :--- | :--- | :--- |
| **Frontend** | **Flutter** (Web / iOS / Android) | 단일 코드베이스로 크로스 플랫폼 지원, Vercel 웹 배포 연동 |
| **Database & Auth** | **Supabase** (PostgreSQL + PostGIS + pg_cron) | 반경 10km 공간 쿼리, RLS 접근 제어, 3일/72시간 자동 파기 내장 |
| **AI Engine** | **Google Gemini 2.5 Flash** | Structured Outputs 기반 정제, 지역 추천, 5대 루트 테마 생성 (Edge Function 프록시로 키 보호) |
| **Large Storage** | **Google Cloud Storage** (`byki0304@gmail.com`) | WebP 변환으로 용량 70% 절감된 허용 이미지 및 정적 리소스 보관 |
| **VCS & Deployment** | **GitHub** → **Vercel** | 소스 코드 형상 관리 및 Flutter Web 자동 빌드·배포 |
| **Geocoding** | **일본 국토지리원(GSI) API** | 일본 주소 좌표 변환 무료 제공 (유료 Google Geocoding 대체) |
| **Collector Runtime** | **GitHub Actions** (경량) / **Cloud Run Jobs + Cloud Scheduler** (확장) | 초기 무비용(월 2,000분 무료) 배치는 GitHub Actions 3일 cron으로 구동하고, 크롤링 규모 및 IP·타임아웃 관리가 커지면 ADR-003에 따라 Cloud Run Jobs로 이관 |

---

## 8. 데이터베이스 스키마 및 인증·Guest 72시간 수명주기

Database Schema and Data Lifecycle Specification은 초기 MVP를 빠르게 가동하기 위한 **핵심 운영 스키마**와 플랫폼 고도화를 위한 **엔터프라이즈 확장 스키마**를 호환 가능하게 설계한다.

### 8.1 핵심 테이블 구조 및 역할

1. **`tokyo_areas` (또는 `municipalities`)**: 도쿄 49개 구·시의 영문 코드, 일·영·한 명칭, 위·경도, `GENERATED ALWAYS`로 자동 계산되는 PostGIS `GEOGRAPHY(Point, 4326)` 컬럼 및 GIST 공간 인덱스.
2. **`crawl_sources` (`sources` & `source_permissions`)**: 코드 수정 없이 수집 대상을 제어하는 설정 레지스트리. `source_key`, `adapter_type`(`rss`, `jsonld`, `open_data_api` 등), `target_url`, `priority`, `permission_status`(`PENDING`, `APPROVED`, `RESTRICTED`, `BLOCKED`), `is_active` 관리.
3. **`events` (및 `event_occurrences`, `event_revisions`)**: `source_url_hash` 기반 중복 방지, `is_participatory` 플래그, `start_date`/`end_date`, `tokyo_area_en` 외래키, `location` GIST 인덱스 포함. 확장 단계에서는 원시 관측(`source_items`), 후보(`event_candidates`), 다국어 번역(`event_translations`), 이미지 권리(`event_media`) 테이블로 계층 분리한다.
4. **`crawl_logs` (`source_runs`)**: 매 봇 실행 시 `fetched_count`, `inserted_count`, `merged_count`, `status`, `error_message`, `duration_ms`를 기록해 관제 대시보드에 공급한다.
5. **`app_users` (`user_profiles`) & `saved_routes` (`route_candidates`, `route_stops`)**: 이메일·휴대폰·Google·Guest 4종 계정과 사용자가 생성한 최대 5개 Route 후보를 JSONB/관계형으로 저장하며, 사용자 소유 데이터는 Supabase RLS(Row Level Security)로 타인의 접근을 차단한다.

### 8.2 PostGIS 반경 10km RPC 및 `pg_cron` 자동 파기

프론트엔드는 DB 함수 `get_events_within_radius(p_area_code, p_start_date, p_end_date, p_only_participatory, p_radius_meters)`를 호출해 단일 RPC로 반경 10km 검색을 수행한다. 기간 파라미터가 누락되면 DB 기본값으로 `CURRENT_DATE + 1 day`부터 `31 days`(익일부터 30일간)를 자동 적용한다.

```sql
-- Job 1: Delete events ended more than 3 days ago (Every 3 days at 03:30 JST)
SELECT cron.schedule(
    'cleanup-expired-events-3days',
    '30 18 */3 * *',
    $$ DELETE FROM public.events WHERE end_date < (CURRENT_DATE - INTERVAL '3 days'); $$
);

-- Job 2: Delete Guest users and cascaded routes older than 72 hours (Hourly)
SELECT cron.schedule(
    'cleanup-guest-data-72hours',
    '0 * * * *',
    $$ DELETE FROM public.app_users WHERE is_guest = TRUE AND created_at < (NOW() - INTERVAL '72 hours'); $$
);
```

Guest 계정 삭제 시 `ON DELETE CASCADE`를 통해 `saved_routes`, `search_sessions`, 사용자 프로필이 연쇄 삭제되며, Auth 세션 및 GCS 내 사용자 종속 파일까지 함께 정리되도록 검증한다. 공용 `events` 레코드는 Guest 삭제 시 지워지지 않는다.

## 9. 운영 관제, 보안 거버넌스 및 테스트 품질 게이트

일본인 팀원들에게 시연할 포트폴리오에서 가장 높은 신뢰를 얻는 영역은 백그라운드 수집 엔진의 투명성과 장애 복구 체계이다.

### 9.1 공개 상태 대시보드 및 Admin Console

* **앱 내 시스템 상태 화면 (`SystemStatusScreen`)**: 일반 사용자와 팀원도 확인할 수 있는 관제 화면으로, 현재 활성화된 수집 소스 수, 총 이벤트 수, 최근 `crawl_logs` 실행 결과(성공/병합/실패 건수)를 실시간 시각화한다.
* **관리자 전용 Source Management Console**: 8단계 Source Onboarding Wizard(URL 입력 → 안전 스캔 → 커넥터 감지 → 권한/약관 검토 → 샘플 추출 미리보기 → 주기/예산 설정 → 회귀 Fixture 생성 → 인간 승인 및 활성화)를 제공한다. HTTP 200 응답만으로 녹색 '승인' 표시를 띄우는 것을 금지하며, `PENDING`, `RESTRICTED`, `BLOCKED` 배지를 명확히 구분한다. 또한 기존에 20건을 추출하던 파서가 갑자기 0건을 반환하면 성공이 아닌 **Parser 이상 경고**로 분류하고 Slack/Discord 웹훅 알림을 발송한다. 아울러 데이터 품질을 AI의 주관이 아닌 결정론적 규칙으로 평가해 **A~D 등급**(A: 방문 일정 사용 가능, B: 일부 정보 확인 필요, C: 추가 검증 필요, D: 추천 제외)을 부여하고, 도쿄 49개 지역별 등록 출처 분포를 보여주는 **Source Coverage Map**과 출처별 안정성·오류율·일정 반영 비율을 추적하는 **Source Performance Analytics**를 제공한다.

### 9.2 보안, 개인정보 및 저작권 거버넌스

* **API 키 및 데이터 경계**: Gemini API 키와 Supabase 서비스 역할 키는 절대 Flutter 클라이언트에 노출하지 않으며, Vercel 프로덕션에서는 Supabase Edge Function 프록시를 경유한다. 외부 수집 콘텐츠는 신뢰할 수 없는 데이터(Untrusted Data)로 취급해 비정상 입력 및 스크립트 주입 위험을 방어한다.
* **이미지 저작권 (S-009)**: 타사 이미지를 허가 없이 무단 미러링하지 않으며, 핫링크가 허용된 공식 이미지 URL을 우선 참조하고 권한이 확보된 경우에만 WebP 경량화 후 Google Cloud Storage에 저장한다.

### 9.3 Fixture 기반 테스트 및 Source Replay

웹사이트 HTML 구조 변경으로 봇이 망가지는 것을 방지하기 위해, Test Strategy Specification은 실제 사이트에 접속하지 않고도 파서를 검증할 수 있는 **Sanitized Fixture Repository**(`tests/fixtures/{rss,jsonld,html,ics}`)를 필수화한다. 정상/오류 XML, 날짜 누락, 429 응답, 중복 판정 케이스를 Unit/Integration/Regression 테스트로 자동화하며, 신규 파서 버전 배포 전 과거 샘플을 재실행해 결과를 비교하는 **Source Replay**를 지원한다.

---

## 10. AI 에이전트 협업 표준 및 41개 문서·모노레포 구조

Cursor와 Antigravity를 개발 에이전트로 활용하는 팀 환경에서 코드 충돌과 컨벤션 붕괴를 막기 위해 엄격한 언어 표준과 저장소 거버넌스를 수립한다.

### 10.1 언어 표준 및 다국어(i18n) 원칙

* **코드베이스 100% 영어 원칙**: 모든 소스 코드, 파일명, 폴더명, 변수·함수·클래스명, DB 테이블·컬럼명, 코드 주석, Git 커밋 메시지, 개발자 기술 문서는 예외 없이 **영어(English)로만** 작성한다.
* **UI/UX/HUD 3개 국어 실시간 토글**: 사용자에게 노출되는 모든 화면 문자열, 버튼, 에러 메시지, 지역명, 카테고리 라벨은 **일본어(Default)**, 영어, 한국어 별도 리소스(`ja.json`, `en.json`, `ko.json`)로 분리하며, 어느 화면에서든 상단 토글로 즉시 전환할 수 있어야 한다. 일본어 원문 이벤트 제목과 공식 기관명은 훼손하지 않고 보존한다.

### 10.2 모노레포 디렉터리 및 Agent 지침 분리

`AGENTS.md`에는 모든 AI 에이전트가 공유하는 공통 헌법(영어 코드, 일본어 기본 UI, Zero-Cost 원칙, 49개 지역 불변 조건, 권한 승인 금지)을 담고, 도구별 세부 규칙은 `.cursor/rules/*.mdc`와 `.agents/rules/*.md`로 분리한다.

| 디렉터리 / 파일 경로 | 주요 구성 및 역할 |
| :--- | :--- |
| `AGENTS.md`, `README.md` | AI 에이전트 공통 아키텍처 및 코딩 헌법, 저장소 개요 |
| `.cursor/rules/`, `.cursor/skills/` | Cursor 전용 규칙(`00_conventions` ~ `06_testing_and_git.mdc`) 및 반복 작업 스킬 |
| `.agents/rules/` | Antigravity용 수집·데이터 정책·코드 리뷰 규칙 |
| `docs/01_japan_platform/` | 공통 플랫폼 기술 명세서 23종 |
| `docs/02_tokyo_application/` | 도쿄 지역 서비스 명세서 12종 |
| `docs/03_cursor_agent/` | 부트스트랩·Phase별·온보딩·커넥터·QA·배포 실행 프롬프트 6종 |
| `apps/mobile/`, `apps/admin/` | Flutter 사용자 앱(`lib/models`, `screens`, `services`, `widgets`) 및 관리자 콘솔 |
| `services/collector/` | Python 수집 봇(`event_crawler`, `jsonld_scraper`, `compliance`, `deduplicator`) |
| `source_catalog/` | `municipalities.csv`, `source_registry.yaml`, 테스트용 Fixture 데이터 |
| `supabase/` | DB 마이그레이션, 시드 SQL, `pg_cron` 스크립트, Edge Functions |
| `tests/` | `unit/`, `integration/`, `regression/`, `contract/` 자동화 테스트 스위트 |

Cursor 작업은 단일 대형 프롬프트에 몰아넣지 않고 **Bootstrap → Phase별 실행 → Source Onboarding → Connector 개발 → 독립 Code Review/QA → Release/Deployment**의 6개 전용 프롬프트와 Phase Gate(테스트 통과 및 인간 승인 필수)로 통제한다.

---

## 11. 단계별 개발 로드맵 및 미결정 쟁점(Open Decisions)

초기 앱 화면 중심 개발 대신 **데이터 수집 검증 → DB·파이프라인 구축 → 관제 → 사용자 앱 → AI 루트 → 배포** 순서로 진행하여 데이터의 신뢰성과 플랫폼 확장성을 먼저 확보한다.

### 11.1 통합 개발 로드맵 (Phase 0 ~ Phase 6)

1. **Phase 0 — 사전 조사 및 아키텍처 확정**: 도쿄 49개 구·시 마스터 좌표 검증, 신주쿠·시부야·하치오지 3개 파일럿 지역 대상 PR TIMES·Google News·공공기관 약관 및 `robots.txt` 조사, ADR 및 `AGENTS.md` 확정.
2. **Phase 1 — Source Registry 및 Connector Framework**: `tokyo_areas`, `crawl_sources`, `crawl_logs` 스키마 배포, `compliance.py`·RSS·JSON-LD·HTML 어댑터 및 Fixture 회귀 테스트 구축.
3. **Phase 2 — 이벤트 파이프라인 및 60일 데이터 적재**: 6단계 파이프라인, `deduplicator.py`, Gemini 2.5 Flash 구조화 분류, GSI 무료 지오코딩 통합, 3일 주기 자동화 및 최초 60일 치 도쿄 49개 지역 데이터 적재.
4. **Phase 3 — 관제 대시보드 및 Admin Console**: `SystemStatusScreen` 및 Source Onboarding 8단계 Wizard, 파서 이상 감지 알림 구축.
5. **Phase 4 — Flutter 사용자 앱 및 다국어·인증**: 3개 국어(日/EN/한) 실시간 토글, 4종 로그인 및 Guest 72시간 `pg_cron` 삭제 검증, `AreaPickerScreen`, `EventListScreen`(반경 10km RPC, 상단 우측·하단 동일 크기 버튼 배치) 구현.
6. **Phase 5 — AI 루트 플래너 및 하이브리드 지도**: `RoutePlannerScreen`(Google Schedule 필수 기간, `Let's Go` 후보 1~5), 5대 최적화 프로필, 숙박 지역 제안, `HybridEventMap`(OSM + Google Maps URL 스킴) 통합.
7. **Phase 6 — 통합 QA, 보안 점검 및 포트폴리오 배포**: RLS·SSRF·비용 한도 테스트, Vercel 프로덕션 배포, 일본인 팀원 대상 라이브 시연(신규 출처 Discovery → Connector 등록 → 중복 병합 → 관제 로그 → Pick-N-Go 루트 생성).

### 11.2 착수 전 검증이 필요한 미결정 쟁점 (Open Decisions)

Scope and Assumption Register에 기록된 아래 항목들은 각 해당 Phase의 구현에 들어가기 전에 프로젝트 오너의 최종 확정이 필요하다.

| ID | 쟁점 영역 | 현재 기획 가정 | 사전 검증 및 결정 필요 사항 |
| :--- | :--- | :--- | :--- |
| **S-003** | 수집 주기 | RSS 일일 경량 체크, 웹사이트 3일 주기 재점검 | 각 출처별 이용약관 및 요청 빈도 제한(Rate Limit) 개별 확인 |
| **S-007** | 지도·교통 | OSM 기본 지도 + Google Maps URL 스킴 분리 | 프로덕션 트래픽 기준 OSM 타일 프로바이더 선정 및 일본 대중교통 경로 엔진 범위 확정 |
| **S-008** | 인증 보안 | 이메일·휴대폰 별도 인증 없이 ID로만 활용 | 실제 서비스 시 비밀번호/OTP 도입 여부 및 미인증 ID의 보안 한계 수용 여부 결정 |
| **S-009** | 이미지 권리 | 허가 없는 타사 이미지 무단 미러링 금지 | 공식 URL 직접 참조 vs GCS WebP 캐싱 허용 범위 및 대체 이미지 정책 확정 |
| **S-010** | 수집 런타임 | GitHub Actions(초기) / Cloud Run Jobs(확장) | 실행 리전(`asia-northeast1` 도쿄 등), 무료 할당량, IAM 및 비용 알림 한도 설정 |
