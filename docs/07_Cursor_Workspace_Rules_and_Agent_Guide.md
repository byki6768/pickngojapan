# 07. Cursor Workspace Rules & AI Agent Collaboration Guide

> **통합 대상 원본 문서**: `AGENTS.md`, `22_Cursor_Agent_Development_Guide.md`, `AEc05[KHS](Gemini)ai_agent_collaboration_guide.md`, `AEc05[KHS](Gemini)cursor_ai_rules_PickNgo_Tokyo.md`  
> **Cursor 개발 기준**: 본 문서는 Cursor Agent가 저장소 내에서 코드를 작성·수정·리뷰할 때 따라야 하는 최상위 헌법(`AGENTS.md`)과 `.cursor/rules/*.mdc` 규칙, 모노레포 디렉터리 경계 및 중단 조건을 정의한다.

---

## 1. AI 에이전트 공통 헌법 (`AGENTS.md` 핵심 원칙)

1. **100% 영어 코드베이스**: 모든 코드, 파일명, 폴더명, 변수/함수/클래스명, SQL 테이블/컬럼명, 코드 주석, Git 커밋 메시지, 기술 문서는 예외 없이 **영어(English)**로만 작성한다.
2. **사용자 UI 다국어 분리**: 최종 사용자에게 노출되는 문자열은 **일본어(`ja`, 기본값)**, 영어(`en`), 한국어(`ko`) 별도 리소스 파일로 분리하고 모든 화면에서 실시간 토글을 지원한다.
3. **Zero-Cost 아키텍처 준수**: 상시 유료 백엔드 서버를 도입하지 않는다. 지도 렌더링은 OpenStreetMap(`flutter_map`), 길찾기는 Google Maps URL 스킴(`url_launcher`), 지오코딩은 일본 GSI API(`msearch.gsi.go.jp`)를 사용한다.
4. **Config-Driven & 컴플라이언스 수집**: URL을 코드에 하드코딩하지 않고 `crawl_sources`에서 읽는다. `RobotsComplianceChecker`(`compliance.py`)와 `deduplicator.py`를 거치지 않는 스크래핑 코드 작성을 금지한다.
5. **도메인 불변 조건(Invariants)**:
   * 대상 지역은 도쿄 49개 구·시(23개 구 + 26개 시) `tokyo_areas.code`와 정확히 일치해야 한다.
   * 반경 검색은 `10,000.0m` PostGIS `get_events_within_radius` RPC를 사용한다.
   * 참여형 화면의 `[방문 일정 짜기]` 버튼은 `[다른 도시로 가기]` 바로 왼쪽에 동일 크기로 배치한다.
   * 루트 플래너는 기간 입력이 필수이며 후보(1)~(5) 최대 5개까지 생성한다.
   * Guest 데이터는 72시간 후, 종료 이벤트는 3일 후 자동 파기된다.
6. **보안 및 권한 경계**: `GEMINI_API_KEY`, `SUPABASE_SERVICE_ROLE_KEY` 등 시크릿을 클라이언트 코드에 노출하거나 커밋하지 않는다. AI 에이전트는 외부 출처 약관 승인(`APPROVED`), 프로덕션 배포, DB 파괴적 삭제를 스스로 실행할 수 없다.

---

## 2. 모노레포 디렉터리 구조 및 경계

| 경로 | 담당 기술 및 역할 | 소유 에이전트 경계 |
| :--- | :--- | :--- |
| `AGENTS.md` | 모든 AI 에이전트가 공유하는 최상위 규칙 | 공통 (변경 시 승인 필수) |
| `.cursor/rules/` | `00_conventions.mdc` ~ `06_testing_and_git.mdc` | Cursor 전용 규칙 |
| `.cursor/skills/` | `source-onboarding`, `connector-development` 등 반복 절차 | Cursor 워크플로우 |
| `.agents/rules/` | Antigravity용 수집·데이터 정책·리뷰 규칙 | Antigravity 병행 시 사용 |
| `apps/mobile/` | Flutter 앱 (`lib/models/`, `screens/`, `services/`, `widgets/`) | Flutter/Dart 경계 |
| `apps/admin/` | Source Management Admin Console UI | Admin UI 경계 |
| `services/collector/` | Python 3.12 수집 봇 (`event_crawler.py`, `compliance.py`, `deduplicator.py`) | Python 수집/정제 경계 |
| `source_catalog/` | `municipalities.csv`, `source_registry.yaml`, 테스트 Fixture | 설정/데이터 경계 |
| `supabase/` | `migrations/`, `seed/`, `functions/` (Edge Functions) | DB/SQL/RPC 경계 |
| `tests/` | `unit/`, `integration/`, `regression/`, `contract/` | QA 및 회귀 테스트 경계 |

---

## 3. Cursor 작업 프로토콜 및 중단 조건 (Stop Conditions)

### 3.1 표준 작업 순서

1. 요청된 Phase 및 관련 명세서(01~06번 문서)를 먼저 읽는다.
2. 기존 코드와 테스트를 점검한 뒤 **다중 파일 변경 계획(Change Plan)**을 먼저 제시한다.
3. 한 번에 전체 앱을 구현하지 말고 **작은 수직 슬라이스(Vertical Slice)** 단위로 구현한다.
4. 변경 사항에 대한 단위/회귀 테스트 및 Fixture를 추가하고 실제 실행 결과를 확인한다.
5. 완료 보고 시 **Summary, Files Changed, Decisions, Tests Run, Risks/Limitations, Follow-up Items**를 누락 없이 보고한다.

### 3.2 즉시 중단 및 인간 확인 요청 조건

아래 상황에서는 코드를 임의로 작성하거나 추정하지 말고 즉시 중단하여 사용자에게 확인을 요청한다.

* 외부 출처의 이용약관(ToS)이나 이미지 저작권 허용 여부가 불명확할 때.
* 승인된 아키텍처 결정(ADR-001~008) 또는 API/DB 스키마 계약을 변경해야 할 때.
* 실제 API 키, 프로덕션 DB 접근 권한, Vercel/Cloud Run 프로덕션 배포가 필요할 때.
* 테스트 실행 환경이 없어 검증 결과를 확인할 수 없을 때 (미실행 테스트를 통과했다고 보고 금지).
