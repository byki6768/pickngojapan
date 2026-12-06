# 05. UI/UX Design System, User Journey, Route Optimization & Hybrid Map Specification

> **통합 대상 원본 문서**: `06_Tokyo_User_Journey_and_UI_UX_Specification.md`, `07_Tokyo_Design_System_and_Localization_Bible.md`, `09_Tokyo_Event_Search_and_Recommendation_Specification.md`, `10_Tokyo_Route_Planning_and_Optimization_Specification.md`, `11_Tokyo_Maps_Transportation_and_Lodging_Integration_Specification.md`  
> **Cursor 개발 기준**: 본 문서는 Flutter 앱(`apps/mobile/`)의 화면 흐름, 디자인 토큰, 3개 국어 다국어 리소스, AI 추천·루트 생성 알고리즘, 그리고 OpenStreetMap + Google Maps 하이브리드 지도 구현 규칙을 정의한다.

---

## 1. 디자인 시스템 및 3개 국어 다국어(i18n) 원칙

* **언어 기본값 및 실시간 토글**: 사용자 UI/UX/HUD의 기본 언어는 **일본어(`ja`)**이며, 모든 화면 상단의 언어 토글 버튼으로 **일본어(`ja`) · 영어(`en`) · 한국어(`ko`)**를 즉시 전환하고 사용자 설정으로 저장한다.
* **리소스 분리**: `assets/l10n/ja.json`, `en.json`, `ko.json`으로 독립 관리하며, 번역 조각을 문자열 덧셈으로 이어 붙이지 않고 ICU 플레이스홀더를 사용한다. 일본어 공식 기관명과 이벤트 원문 제목은 훼손 없이 병기한다.
* **디자인 토큰**: `lib/theme/app_tokens.dart` 단일 파일에 색상 역할(`primary`, `secondary`, `accent`, `surface`, `background`, `text`, `muted`, `success`, `warning`, `error`), 타이포그래피, 여백, 반경, 아이콘 크기를 정의한다. 모든 인터랙티브 버튼은 `default`, `hover/focus`, `pressed`, `disabled`, `loading`, `error` 상태를 구현한다.

---

## 2. 3단계 핵심 사용자 여정 (User Flow)

### 2.1 로그인 및 온보딩 (`AuthScreen`)

* **4종 로그인**: 이메일(ID 활용), 휴대폰 번호(ID 활용), Google OAuth, Guest 로그인.
* **Guest 규칙**: Guest 선택 시 **닉네임 입력을 필수**로 요구하며, "72시간 후 Guest 데이터가 자동 삭제됩니다" 안내 배너를 표시한다.

### 2.2 Step 1. 지역·기간·관심사 탐색 (`AreaPickerScreen`)

1. **언제 (기간)**: Google Schedule(캘린더) 형태 기간 선택기. **미입력 시 클릭 다음 날부터 기본 30일간**으로 자동 설정한다.
2. **어디서 (지역)**: 도쿄 49개 구·시 선택(전체 / 23개 구 / 26개 시 필터 및 검색) 또는 **'AI에게 맡기기'**.
3. **무엇을 (관심 내용)**: 13개 카테고리 칩 선택, 자유 키워드 입력 또는 **'AI에게 맡기기'**.
4. **`[Pick-N-Go]` 실행**: 'AI에게 맡기기' 선택 시 Gemini AI API가 사용자 성향과 **실제 DB의 49개 지역별 유효 이벤트 수·카테고리 다양성**을 분석해 1개 지역을 자동 선정한다(데이터 없는 지역을 임의로 추천 금지). 선택된 지역 중심 **반경 10km 이내** 이벤트를 `get_events_within_radius` RPC로 조회해 날짜별로 임시 저장한다.

### 2.3 Step 2. 이벤트 조회 및 버튼 배치 규칙 (`EventListScreen`)

임시 저장 완료 후 **`[모든 이벤트 보기]`**와 **`[참여형 이벤트 보기]`** 2개의 버튼이 표시된다.

* **공통 표시 규칙**: 두 목록 모두 **이벤트 시작 날짜 오름차순** 정렬, 공식 URL 링크, 저작권 준수 이미지(WebP/공식 URL), 개최일, 장소, 중심점 거리(`km`), 출처 배지 표시.
* **필수 버튼 배치 규칙 (정확히 준수)**:
  * **모든 이벤트 보기 화면**: 화면 **상단 우측**과 **리스트 최하단**에 **`[다른 도시로 가기]`** 버튼 배치.
  * **참여형 이벤트 보기 화면**: 화면 **상단 우측**과 **리스트 최하단**에 **`[다른 도시로 가기]`** 버튼을 배치하고, **그 바로 왼쪽에 동일한 크기**로 **`[방문 일정 짜기]`** 버튼을 배치한다.

### 2.4 Step 3. AI 방문 일정 짜기 (`RoutePlannerScreen`)

1. **필수 및 선택 입력**: **언제(기간)**는 Google Schedule 형식으로 **반드시 사용자가 입력**해야 `[Let's Go]` 버튼이 활성화된다. **무엇을(관심 내용)**과 **어떻게(교통편: 대중교통/도보/자전거/택시/차량)**는 직접 입력 또는 `'AI에게 맡기기'` 선택.
2. **`[Let's Go]` 및 최대 5개 후보 생성**: 클릭 시 **후보(1)**을 생성하며, 결과 화면 하단의 `[Let's Go]` 버튼을 다시 클릭할 때마다 기존과 다른 테마의 **후보(2) ~ 후보(5)**까지 **최대 5개**를 생성해 상단 탭으로 비교 검토할 수 있다(실패 시 후보 슬롯 미차감).

---

## 3. AI 루트 최적화 엔진 및 숙박 제안

### 3.1 결정론적 제약 검증 + Gemini 테마 구성

AI가 불가능한 일정을 만들지 않도록 백엔드가 먼저 **Route-Ready 이벤트(Grade A)**만 추린 뒤 시간 중첩·입장 마감·교통수단별 이동시간·환승 버퍼·식사/휴식 시간을 검증한다.

### 3.2 5대 후보 최적화 프로필

* **Candidate 1**: 이동 시간 및 동선 거리 최소화
* **Candidate 2**: 사용자 관심 분야 적합도 최대화
* **Candidate 3**: 기간 내 참여 가능한 이벤트 수 최대화
* **Candidate 4**: 여유로운 이동과 충분한 체류 시간 확보
* **Candidate 5**: 무료 이벤트 및 이동 비용 효율성 극대화

### 3.3 숙박 지역 제안 원칙

1박 이상의 일정에는 다음 날 첫 이벤트 클러스터와의 접근성, 주요 철도역 환승 편의성, 야간 치안을 고려한 **추천 숙박 지역/역세권 및 공식 안내 링크**를 포함한다. 실시간 객실 재고나 가격은 임의로 생성하지 않고 '추천 숙박 지역 가이드'로 표기한다.

---

## 4. 하이브리드 지도 및 교통 연동 (ADR-008)

* **OpenStreetMap (`flutter_map` + `latlong2`)**: 도쿄 49개 중심점, 반경 10km 원형 오버레이, 이벤트 마커를 무료 OSM 타일 위에 렌더링하고 하단에 `© OpenStreetMap contributors`를 필수 표기한다.
* **Google Maps URL Scheme (`url_launcher`)**: 유료 Google Routes API 호출을 배제하고, 사용자가 길찾기 버튼을 누르면 외부 Google Maps 앱/웹으로 직접 연결하는 무료 공식 URL 스킴(`travelmode=transit/walking/driving` 포함)을 실행한다.
* **약관 분리 원칙**: Google Maps API 경로 데이터를 OSM 지도 위에 덧그리지 않으며, OSM 위에는 OSM 기반 경로만 표시한다.
