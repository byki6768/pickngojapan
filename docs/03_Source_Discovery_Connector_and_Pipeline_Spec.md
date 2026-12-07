# 03. Source Discovery, Connector Framework & Data Pipeline Specification

> **통합 대상 원본 문서**: `07_Source_Discovery_Specification.md`, `08_Source_Registry_and_Permission_Specification.md`, `09_Universal_Connector_Framework_Specification.md`, `10_Connector_Catalog_and_Integration_Specification.md`, `11_Collection_Orchestration_and_Reliability_Specification.md`, `12_Event_Data_Pipeline_Specification.md`, `13_Deduplication_and_Event_Revision_Specification.md`, `14_AI_Enrichment_and_Data_Quality_Specification.md`, `04_Tokyo_Event_Source_Catalog_and_Onboarding_Plan.md`  
> **Cursor 개발 기준**: 본 문서는 Python 수집기(`services/collector/`)의 핵심 설계 명세이다. Cursor Agent는 모든 URL을 코드에 하드코딩하지 않고 `crawl_sources` 기반의 Config-Driven 구조로 구현하며, `RobotsComplianceChecker`와 `deduplicator.py`를 반드시 경유하도록 구현해야 한다.

---

## 1. Source Discovery & Permission Gate

### 1.1 기술적 접근성 vs 법적 허용 분리 (ADR-006)

웹페이지가 공개되어 HTTP 200으로 접근 가능하다는 사실(Reachability)은 데이터를 저장·재배포·번역·AI 가공·이미지 미러링할 수 있는 법적 권한(Permission)을 의미하지 않는다.

* **SSRF 방어**: Discovery 엔진이 URL을 점검할 때는 사설 IP 대역, 루프백 주소, 클라우드 메타데이터 엔드포인트 및 비허용 프로토콜·과도한 리다이렉트를 차단한다.
* **인간 승인 게이트**: AI 에이전트나 Discovery 스크립트는 출처의 이용약관을 스스로 승인할 수 없다. 신규 출처는 반드시 `PENDING` 상태로 등록되어 관리자가 `APPROVED`, `RESTRICTED`, `BLOCKED` 상태와 허용 필드(`allowed_fields`)를 검토한 뒤에만 스케줄러가 수집을 시작한다.

### 1.2 현지 크롤링 에티켓 (`compliance.py`)

모든 HTTP 수집 요청은 `RobotsComplianceChecker`를 통과해야 한다.

1. 도메인별 `robots.txt`를 캐싱·파싱하며, `401`/`403` 응답 시 보수적으로 수집 금지(Disallow)로 간주한다.
2. `robots.txt`에 명시된 `Crawl-delay` 또는 최소 **1.5초 이상**의 요청 간격(Domain Rate Limit)을 준수한다.
3. 투명한 비영리 식별 헤더(`User-Agent: PickNGoTokyoBot/1.0`)를 전송한다.

---

## 2. 도쿄 이벤트 출처 카탈로그 및 8종 커넥터 프레임워크

### 2.1 핵심 수집 채널 (4대 RSS + 8대 출처 그룹)

1. **보도자료 및 뉴스 RSS**: `PR TIMES` 공식 RSS, 일본 `Google 뉴스` 검색 RSS(도쿄 49개 구·시 및 이벤트 키워드 조합), 일본 `Google 알리미(Alerts)` RSS, `Yahoo! JAPAN 뉴스` 공식 RSS(지역·카테고리별). 뉴스 RSS는 기사 본문 복제용이 아니라 공식 이벤트 페이지 URL 발견용으로 사용한다.
2. **도쿄 8대 출처 그룹**: 도쿄도 오픈데이터 카탈로그(CKAN API), 도쿄도청 보도발표, 23개 특별구·26개 시 공식 이벤트 페이지, 지역 관광협회, 공립 미술관·박물관·도서관·체육시설, 주요 백화점·쇼핑몰·유통기업, 대형 서점·복합문화공간, 브랜드 팝업·체험회 공식 홈페이지.

### 2.2 Universal Connector Framework (8종 어댑터 우선순위)

유지보수성과 안정성을 위해 구조화된 데이터 포맷부터 우선 선택한다.

| 우선순위 | 커넥터 유형 (`adapter_type`) | 처리 기술 및 특징 | 도입 단계 |
| :--- | :--- | :--- | :--- |
| 1 | `open_data_api` | 도쿄도 오픈데이터 등 공식 REST/CKAN API (JSON/CSV) | MVP (P0) |
| 2 | `jsonld` | HTML 내 `application/ld+json` 스크립트의 `@type: Event` 추출 | MVP (P0) |
| 3 | `ics` | 공식 iCal 캘린더 피드(`RRULE` 반복 일정, 취소 상태) | 초기 확장 (P1) |
| 4 | `rss` | PR TIMES, Google News/Alerts, Yahoo! JAPAN RSS/Atom (`feedparser`) | MVP (P0) |
| 5 | `html` | 정적 HTML 페이지의 CSS 선택자 기반 추출 (`BeautifulSoup4`) | MVP (P0) |
| 6 | `sitemap` | `sitemap.xml`을 통한 신규 이벤트 URL 탐색 (권한 검증 전 수집 보류) | 초기 확장 (P1) |
| 7 | `browser` | JS 렌더링 필수 사이트 제한적 적용 (`Playwright`) | 후속 (P2) |
| 8 | `ai_assisted` | 비정형 HTML/문서 보조 추출 (결정론적 검증 필수) | 후속 (P2) |

모든 커넥터는 공통 추상 인터페이스(`discover()`, `fetch()`, `parse()`, `normalize()`)를 구현하며, 요청 타임아웃(15초), 최대 응답 크기(5MB), 허용 MIME 타입 검증을 강제한다.

---

## 3. 수집 오케스트레이션 및 신뢰성 (Orchestration)

* **실행 주기**: 최초 런칭 시 향후 **60일간**의 데이터를 적재하며, 이후 **3일 주기**(`0 18 */3 * *` UTC = JST 03:00)로 자동 업데이트를 수행한다(RSS 피드는 항목 유실 방지를 위해 일일 경량 체크, 웹사이트 재점검은 3일 주기로 분리 가능).
* **부분 실패 격리 (Partial Failure Isolation)**: 1개 출처의 타임아웃·파싱 오류가 전체 배치를 중단시켜서는 안 된다. 출처별 오류는 `crawl_logs`에 기록하고 다음 출처로 진행한다.
* **지수 백오프 및 Circuit Breaker**: `429 Too Many Requests` 또는 `5xx` 오류 시 지수 백오프(Exponential Backoff)로 최대 3회 재시도하며, 연속 실패 임계치(5회 연속 실패) 도달 시 해당 출처를 자동 일시중지(`circuit_open`)하고 관리자 알림을 발송한다.

---

## 4. 6단계 데이터 파이프라인 및 중복 제거 (`deduplicator.py`)

### 4.1 6단계 변환 파이프라인

1. **Source Observation**: 원본 피드·메타데이터를 `source_id`, `fetched_at`, `connector_version`과 함께 저장.
2. **Parsed Record**: 결정론적 파서로 제목, 날짜 문자열, 장소, 공식 URL 추출.
3. **Event Candidate**: 표준 스키마로 매핑하고 누락/불확실성 플래그 기록.
4. **Validated Candidate**: 날짜 역전(`end_date < start_date`), 필수 필드 누락, URL 형식 오류 시 게시하지 않고 **Quarantine/Review Queue**로 격리.
5. **Canonical Event**: 다중 출처 중복 제거 후 정본 생성 및 `event_revisions` 이력 기록.
6. **Event Occurrence**: 날짜별 회차 전개 및 검색 인덱스 반영.

### 4.2 다중 소스 중복 제거 (`deduplicator.py`)

동일 이벤트가 PR TIMES, Yahoo! 뉴스, 공식 홈페이지에 동시 게재될 때를 대비한 3단계 병합 규칙:

1. **URL 정규화 및 해시**: UTM 파라미터 등 추적 쿼리를 제거한 `source_url_hash` 일치 시 즉시 병합.
2. **일본어 제목 정규화 유사도**: 동일 `start_date` 및 `tokyo_area_en` 내에서 전각/반각 NFKC 정규화 및 `【東京】`, `[PR]`, `「期間限定」` 등 말머리 제거 후 `SequenceMatcher` 유사도 `0.72` 이상이면 동일 이벤트 후보로 판정(연례 축제 오병합 방지를 위해 장소·주최자 교차 확인).
3. **출처 우선순위(`SOURCE_PRIORITY`) 병합**: 도쿄도청/공공기관(100) > 상업시설/유통사 공식(90) > PR TIMES(70) > Yahoo! 뉴스(50) > Google 뉴스(40) 순으로 정본 제목·URL을 채택하고, 요약·이미지·좌표는 결측치가 없는 풍부한 필드를 취사선택해 병합하며 `event_sources`로 모든 출처 연결을 보존한다.

---

## 5. Gemini AI 정제 및 데이터 품질 등급 (A ~ D)

* **AI 경계 (ADR-007, 2026-12-07 개정)**: (1) 정제 — JSON Schema 분류·번역 보조. (2) **일일 검색 적재** — Tokyo-49 이벤트 후보를 비용 상한 내에서 저장 가능. 단 파일럿 HTML·PR TIMES·Open Data CSV와 동일 이벤트면 결정론적 출처가 우선. 요금·영업시간·이동시간·`permission_status`는 AI가 발명하지 않는다. 스키마: `schemas/gemini_daily_events.schema.json`.
* **결정론적 품질 등급**:
  * **Grade A (Route-Ready)**: 확정 날짜/시간 + 검증된 좌표 + 공식 URL + 참여형 확인 → 검색 및 루트 생성 포함.
  * **Grade B (Search-Ready)**: 날짜·지역 확인되었으나 상세 시간 또는 정밀 좌표 보완 필요 → 목록 검색 노출, 루트 제외.
  * **Grade C (Review Needed)**: 날짜 모호 또는 중복 의심 → 관리자 검토 큐 대기.
  * **Grade D (Excluded)**: 필수 정보 누락 또는 비참여형 → 사용자 추천 및 루트에서 제외.
