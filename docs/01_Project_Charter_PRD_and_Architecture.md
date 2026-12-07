# 01. Project Charter, PRD & System Architecture Specification

> **통합 대상 원본 문서**: `01_Project_Charter.md`, `02_Product_Requirements_Document.md`, `03_Product_Scope_and_Roadmap.md`, `05_System_Architecture_Specification.md`, `06_Architecture_Decision_Records.md`, `01_Tokyo_Project_Brief.md`, `02_Tokyo_Product_Requirements_Document.md`, `SCOPE_AND_ASSUMPTION_REGISTER.md`  
> **Cursor 개발 기준**: 본 문서는 Pick-N-Go Japan(공통 데이터 플랫폼)과 Pick-N-Go Tokyo(1차 지역 앱)의 최상위 제품 헌장, 기능/비기능 요구사항, 시스템 경계 및 아키텍처 결정 기록(ADR)을 정의한다. Cursor Agent는 모든 설계 및 구현 시 본 문서의 비목표(Non-Goals)와 ADR 불변 원칙을 준수해야 한다.

---

## 1. 프로젝트 정체성과 이중 구조 (Platform & Regional App)

Pick-N-Go 프로젝트는 일본 전역의 공개 이벤트 정보를 체계적으로 수집·정제·검증·관리하는 **공통 데이터 인텔리전스 플랫폼(`Pick-N-Go Japan`)**과, 그 위에서 동작하는 첫 번째 지역 애플리케이션인 **`Pick-N-Go Tokyo`**의 이중 구조로 설계된다.

* **비영리 공익 서비스 목표**: 일본 도쿄에 거주하는 20~30대 남녀를 대상으로 공공기관, 주요 유통기업, 일반 기업이 대외적으로 공식 발표한 이벤트 정보를 무료로 제공하고, AI를 통해 실제 방문 및 참여가 가능한 맞춤형 일정(Route)을 제안한다.
* **엔지니어링 포트폴리오 목표**: 일본인 개발 팀원들에게 Cursor 등 AI 코딩 에이전트를 활용해 설정 기반(Config-Driven) 멀티소스 수집, 파이프라인 관제(Observability), 엄격한 테스트 및 컴플라이언스 게이트를 갖춘 상용급 소프트웨어를 구축할 수 있음을 입증한다.
* **확장성 설계**: 향후 오사카·교토·요코하마·나고야 등 타 지역으로 확장할 때 수집 엔진과 DB 코어를 재개발하지 않고 지역 마스터 데이터와 출처 카탈로그만 추가하여 재사용한다.

### 비목표(Non-Goals) 및 MVP 제외 범위

Cursor Agent는 아래 항목을 임의로 구현하거나 약속해서는 안 된다.

* 일본 내 모든 이벤트를 100% 빠짐없이 수집한다는 포괄성 보장을 하지 않는다(S-001).
* 로그인 우회, 유료 콘텐츠·CAPTCHA 우회, `robots.txt` 무시, 무단 이미지 미러링을 금지한다(S-009).
* 초기 MVP(S-012)에서는 티켓 예매, 숙박 실시간 예약·결제, 사용자 제보 공개 이벤트 등록, 소셜 피드 기능을 제외한다.

---

## 2. 제품 요구사항 정의 (PRD)

### 2.1 Pick-N-Go Japan 공통 플랫폼 기능 요구사항 (FR-01 ~ FR-12)

플랫폼 관리자, 소스 엔지니어, 데이터 리뷰어, 지역 앱 팀을 위한 공통 백엔드 요구사항은 다음과 같다.

| 요구사항 ID | 핵심 기능 명세 | 우선순위 |
| :--- | :--- | :--- |
| **FR-01** | 출처 ID, 발행자, 지역 범위, 유형, 약관, 권한 상태, 허용 메서드/필드, 주기, 상태를 포함한 **Source Registry** 유지 | P0 |
| **FR-02** | 접근·이용이 허용된 범위 내에서 공개 RSS/Atom, Sitemap, JSON-LD, API 문서, 이벤트 페이지 패턴 **Discovery** | P1 |
| **FR-03** | 공통 인터페이스(`discover`, `fetch`, `parse`, `normalize`)를 따르는 **플러그인 커넥터** 실행 | P0 |
| **FR-04** | 원시 관측(`Source Observation`), 후보(`Event Candidate`), 정본(`Canonical Event`) 계층 분리 저장 | P0 |
| **FR-05** | 이벤트 날짜, 시간대(`Asia/Tokyo`), 위치, 카테고리, 발행자, 출처 증빙(Provenance) 정규화 | P0 |
| **FR-06** | 다중 출처 간 **중복 이벤트 탐지** 및 복수 출처 관계(`event_sources`) 유지 | P0 |
| **FR-07** | 이벤트 변경, 취소, 일정 재조정 및 출처 버전(`event_revisions`) 추적 | P1 |
| **FR-08** | 결정론적 스키마/날짜 검증 및 선택적 Gemini AI 정제(Enrichment) 적용 | P0 |
| **FR-09** | 재시도, 부분 실패(Partial Failure), 멱등성(Idempotency), 출처별 Circuit Breaker 지원 | P0 |
| **FR-10** | 출처 등록, 테스트 수집, 승인, 활성화, 일시중지, 상태 관제를 위한 **Admin Console** 제공 | P1 |
| **FR-11** | 하위 애플리케이션에 인증·문서화된 API 제공 | P0 |
| **FR-12** | 명시적 보존 정책에 따른 로그 및 메트릭 유지·정리 | P0 |

### 2.2 Pick-N-Go Tokyo 사용자 앱 핵심 요구사항

도쿄 거주 20~30대 최종 사용자를 위한 애플리케이션 요구사항은 다음과 같다.

1. **인증 및 Guest 수명주기**: 이메일, 휴대폰 번호, Google OAuth, Guest 로그인(닉네임 필수, 72시간 후 자동 삭제) 지원.
2. **언어 및 기본 설정**: UI/UX/HUD 전체 화면 **일본어(기본)**, 영어, 한국어 실시간 토글 지원.
3. **탐색 조건 및 기본 기간**: 언제(기간, 미입력 시 익일부터 기본 30일), 어디서(도쿄 49개 구·시 또는 AI 추천), 무엇을(관심사 또는 AI 위임) 입력 후 `Pick-N-Go` 실행.
4. **공간 검색**: 선택된 도시 중심 좌표 기준 **반경 10km(`10,000m`) 이내**의 모든/참여형 이벤트 검색 및 날짜별 임시 저장.
5. **결과 뷰 분리**: `모든 이벤트 보기`와 `참여형 이벤트 보기` 제공, 시작일 오름차순 정렬, 공식 URL 및 저작권 준수 이미지 표시.
6. **방문 일정(Route) 생성**: Google Schedule 형식 기간 필수 입력, 교통편/관심사/AI 위임 선택 후 `Let's Go` 클릭 시 숙박 지역 제안·이동시간·체류시간을 반영한 **최대 5개 Route 후보** 생성 및 비교.

### 2.3 비기능 요구사항 (NFR)

* **신뢰성**: 단일 출처의 수집 실패가 전체 배치 작업을 중단시키지 않아야 한다.
* **유지보수성**: 신규 출처 추가 시 중앙 파이프라인 코드를 수정하지 않고 설정(YAML/DB) 또는 어댑터 플러그인으로 해결한다.
* **보안**: `GEMINI_API_KEY`, `SUPABASE_SERVICE_ROLE_KEY` 등 모든 시크릿은 서버 측에만 보관하며 RLS로 사용자 데이터를 격리한다.
* **비용 효율(Zero-Cost)**: 상시 유료 백엔드 서버를 두지 않고 스케줄 배치와 무료/저비용 클라우드 티어를 우선 활용한다.

---

## 3. 시스템 아키텍처 및 기술 스택

### 3.1 계층별 기술 스택 (Cursor 구현 표준)

| 계층 | 채택 기술 | 역할 및 비영리 비용 최적화 근거 |
| :--- | :--- | :--- |
| **Frontend (Mobile/Web)** | **Flutter** (Dart) | 단일 코드베이스로 Web/iOS/Android 지원, Vercel 웹 배포 |
| **Database & Auth** | **Supabase** (PostgreSQL + PostGIS + pg_cron) | 반경 10km 공간 쿼리, RLS 접근 제어, 3일/72시간 자동 파기 내장 |
| **Collector & Pipeline** | **Python 3.12** (Pydantic v2, BeautifulSoup4, feedparser) | Config-Driven 크롤러, `robots.txt` 준수, 중복 제거, GSI 지오코딩 |
| **AI Engine** | **Google Gemini 2.5 Flash** | Structured Outputs 기반 비정형 정제, 지역 추천, 5대 루트 테마 구성 |
| **Batch Runtime** | **GitHub Actions** (초기) / **Cloud Run Jobs + Scheduler** (확장) | 3일 주기 자동 수집 실행 (유료 상시 서버 배제) |
| **Maps & Geocoding** | **OpenStreetMap (`flutter_map`)** + **Google Maps URL Scheme** + **일본 GSI API** | 무료 OSM 지도 렌더링, 무료 공식 URL 길찾기 연동, 무료 일본 주소 지오코딩 |
| **Large File Storage** | **Google Cloud Storage** (`byki0304@gmail.com`) | WebP 변환 및 권한 확인이 완료된 이미지·정적 에셋 보관 |
| **Deployment** | **GitHub** → **Vercel** | 형상 관리 및 Flutter Web 자동 배포 |

### 3.2 아키텍처 결정 기록 (ADR-001 ~ ADR-008)

Cursor Agent는 아래 8가지 승인된 아키텍처 결정을 코드 내에서 임의로 변경할 수 없다.

* **ADR-001**: Python 수집기 서비스를 Flutter 클라이언트와 완전히 분리한다.
* **ADR-002**: Supabase PostgreSQL(+PostGIS)을 정본 이벤트 저장소로 사용한다.
* **ADR-003**: 배치 수집 런타임으로 Cloud Run Jobs + Cloud Scheduler(초기 경량 단계는 GitHub Actions cron 병행)를 사용한다.
* **ADR-004**: 설정 우선(Config-First) 커넥터 프레임워크를 기본으로 하며 커스텀 어댑터는 예외적인 경우에만 작성한다.
* **ADR-005**: 원시 관측(Source Observations), 후보(Candidates), 정본 이벤트(Canonical Events)를 별도 데이터 계층으로 분리한다.
* **ADR-006**: 출처 권한 상태(`permission_status`)는 공개 노출을 통제하는 차단 게이트(Blocking Gate)로 동작한다.
* **ADR-007** (2026-12-07 개정): Gemini **일일 검색 적재**를 허용하되, 파일럿 HTML·PR TIMES·Open Data CSV와 충돌 시 이들 결정론적 출처가 사실 필드를 우선한다. 요금·영업시간·이동시간·`permission_status`는 AI가 발명하지 않는다. 상세: `docs/adr/ADR-007_gemini_boundaries.md`.
* **ADR-008**: OpenStreetMap 기반 콘텐츠와 Google Maps 기반 경로/데이터는 각 제공사 약관을 준수하여 엄격히 분리한다.

---

## 4. 전체 개발 로드맵 (Phase 0 ~ Phase 6) 및 게이트

| Phase | 단계명 | 핵심 산출물 및 Cursor 통과 게이트(Gate) |
| :--- | :--- | :--- |
| **Phase 0** | 사전 조사 및 설계 확정 | 모노레포 스캐폴딩, 도쿄 49개 구·시 마스터 좌표 검증, 파일럿 3개 지역 약관/`robots.txt` 조사 |
| **Phase 1** | Source Registry & Connectors | `tokyo_areas`/`crawl_sources`/`crawl_logs` 마이그레이션, `compliance.py`, RSS/JSON-LD/HTML/API 어댑터, Fixture 테스트 |
| **Phase 2** | 데이터 파이프라인 & 60일 적재 | 6단계 파이프라인, `deduplicator.py`, Gemini 정제, GSI 지오코딩, 3일 주기 슬라이딩 윈도우 & 최초 60일 데이터 적재 |
| **Phase 3** | 관리자 콘솔 & 운영 관제 | `SystemStatusScreen`, Source Onboarding 8단계 Wizard, 파서 0건 이상 감지 알림, Audit 로그 |
| **Phase 4** | Flutter 사용자 앱 코어 | 4종 로그인 및 Guest 72시간 삭제, 3개 국어 실시간 토글, `AreaPickerScreen`, `EventListScreen`(반경 10km RPC) |
| **Phase 5** | AI 루트 플래너 & 하이브리드 지도 | `RoutePlannerScreen`(필수 기간, `Let's Go` 후보 1~5), 5대 최적화 프로필, 숙박 지역 제안, OSM+Google URL 스킴 |
| **Phase 6** | 통합 QA, 보안 점검 & 배포 | RLS·SSRF·비용 한도 검증, Vercel 스테이징/프로덕션 배포, 일본인 팀원 대상 라이브 시연 |
