# 06. Admin Console, Security, Observability, QA & Deployment Specification

> **통합 대상 원본 문서**: `17_Admin_Console_and_Source_Management_UX_Specification.md`, `18_Security_Privacy_and_Data_Governance_Specification.md`, `19_Test_Strategy_and_Quality_Gates.md`, `20_Observability_and_Operations_Runbook.md`, `21_Deployment_CICD_and_Environment_Specification.md`, `12_Tokyo_Test_Scenarios_and_Acceptance_Criteria.md`  
> **Cursor 개발 기준**: 본 문서는 관리자 콘솔, 시스템 상태 관제, 보안/저작권 거버넌스, Fixture 기반 테스트, CI/CD 배포 및 롤백 절차를 정의한다. Cursor Agent는 모든 PR 및 Phase 완료 시 본 문서의 Quality Gates를 통과해야 한다.

---

## 1. Admin Console & 운영 관제 (`SystemStatusScreen`)

### 1.1 앱 내 공개 상태 화면 (`SystemStatusScreen`)

일반 사용자와 포트폴리오 리뷰어가 수집 파이프라인의 투명성을 확인할 수 있도록 활성 출처 수, 누적 유효 이벤트 수, 최근 `crawl_logs` 실행 결과(성공/병합/실패 건수 및 실행 시간)를 실시간 시각화한다.

### 1.2 관리자 전용 Source Management & 8단계 Onboarding Wizard

1. 출처 URL 입력 → 2. SSRF 안전 스캔 및 `robots.txt` 점검 → 3. 커넥터 유형 자동 감지 → 4. 이용약관 및 허용 필드(`allowed_fields`) 검토 → 5. 테스트 수집 및 샘플 추출 미리보기 → 6. 주기/Rate Limit 설정 → 7. 회귀 테스트용 Fixture 저장 → 8. 인간 관리자 최종 승인(`APPROVED`) 및 활성화.

* **주의**: HTTP 200 응답만으로 녹색 '승인' 배지를 표시하지 않으며, `PENDING`, `RESTRICTED`, `BLOCKED` 상태를 명확히 구분한다.
* **Source Coverage Map & Performance Analytics**: 도쿄 49개 구·시별 출처 분포 지도와 출처별 안정성·오류율·일정(Route) 반영률을 추적한다.
* **파서 이상 감지 알림**: 기존에 20건 이상 수집되던 출처가 갑자기 `0건`을 반환하면 성공이 아닌 **Parser 이상 경고**로 분류하여 Slack/Discord 웹훅 알림을 발송한다.

---

## 2. 보안, 개인정보 및 저작권 거버넌스

* **시크릿 보호**: `GEMINI_API_KEY`와 `SUPABASE_SERVICE_ROLE_KEY`는 절대 Flutter 클라이언트 번들에 포함하지 않는다. 프로덕션 AI 호출은 Supabase Edge Function 프록시를 경유한다.
* **Untrusted Data 처리**: 외부 웹에서 수집한 텍스트는 프롬프트 인젝션 및 XSS 방어를 위해 반드시 이스케이프 및 스키마 검증 후 저장·렌더링한다.
* **이미지 저작권 (S-009)**: 허가 없는 타사 이미지 무단 미러링을 금지한다. 핫링크 허용 공식 URL을 우선 참조하고, 권한이 확인된 경우에만 WebP 경량화 후 Google Cloud Storage(`byki0304@gmail.com`)에 저장한다.

---

## 3. 테스트 전략 및 도쿄 인수 테스트 시나리오

### 3.1 Sanitized Fixture Repository & Source Replay

외부 사이트 장애와 무관하게 파서를 검증할 수 있도록 `tests/fixtures/{rss,jsonld,html,ics}/`에 정제된 샘플을 보관하고 Unit · Integration · Regression · Contract 테스트를 자동화한다. 파서 수정 시 과거 샘플을 재실행하는 Source Replay를 지원한다.

### 3.2 도쿄 핵심 인수 테스트 시나리오 (Acceptance Criteria)

* **지리/검색**: 도쿄 49개 지역 전체 조회, 반경 10km 경계 내 인접 구 이벤트 포함, 10km 초과 제외, 기간 미입력 시 익일부터 30일 기본 적용, 좌표 누락 이벤트의 Route 제외 검증.
* **인증/수명주기**: 이메일·휴대폰·Google·Guest(닉네임 필수) 로그인, 72시간 경과 Guest 및 3일 경과 과거 이벤트 자동 삭제, 타 사용자 루트 접근 차단(RLS).
* **다국어/UI**: 일본어 기본값, 전 화면 실시간 일·영·한 토글, 참여형 화면의 `[방문 일정 짜기]`(좌) + `[다른 도시로 가기]`(우) 동일 크기 배치 검증.
* **루트 플래너**: 기간 미입력 시 `Let's Go` 비활성화, 최대 5개 서로 다른 테마 후보 생성, 시간 중첩 없음, 숙박 지역 제안 포함, OSM 저작권 표기 및 Google Maps URL 스킴 실행 검증.

---

## 4. CI/CD 배포 및 운영 런북

* **환경 분리**: `local` → `staging` → `production` (GitHub Secrets 및 Vercel Environment Variables 분리).
* **배포 파이프라인**:
  * **Flutter Web**: GitHub `main` 머지 시 Vercel 자동 빌드 및 배포 (롤백 시 Vercel 즉시 이전 배포 활성화).
  * **Collector**: GitHub Actions `cron: '0 18 */3 * *'` 실행 (트래픽/규모 확장 시 Cloud Run Jobs + Cloud Scheduler로 이관).
  * **Database**: `supabase db push` 기반 순차 마이그레이션 및 사전 백업 필수.
* **운영 프로덕션 배포는 반드시 인간 프로젝트 오너의 명시적 승인 후에만 실행한다.**
