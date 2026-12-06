# 04. Database Schema, Backend API & Data Lifecycle Specification

> **통합 대상 원본 문서**: `15_Database_Schema_and_Data_Lifecycle_Specification.md`, `16_Backend_API_and_Integration_Specification.md`, `08_Tokyo_Authentication_and_User_Lifecycle_Specification.md`  
> **Cursor 개발 기준**: 본 문서는 Supabase(PostgreSQL + PostGIS + pg_cron)의 테이블 DDL, RLS 보안 정책, 반경 10km 공간 검색 RPC, 3일/72시간 자동 파기 스케줄, 그리고 Flutter·Python·Admin 간 API 계약을 정의한다. Cursor Agent는 모든 DB 변경을 `supabase/migrations/` 파일로 작성해야 한다.

---

## 1. Supabase 데이터베이스 스키마 설계

초기 MVP의 빠른 가동을 위한 코어 테이블과 플랫폼 고도화용 확장 테이블을 호환 가능하게 설계한다.

### 1.1 핵심 테이블 명세

| 테이블명 | 역할 및 주요 컬럼 | 인덱스 및 제약 |
| :--- | :--- | :--- |
| **`tokyo_areas`** | 도쿄 49개 구·시 마스터. `code`(PK, 예: `Shibuya-ku`), `area_type`(`ward`/`city`), `name_ja`, `name_en`, `name_ko`, `latitude`, `longitude`, `center_point`(`GEOGRAPHY(Point, 4326) GENERATED ALWAYS`) | `GIST (center_point)` |
| **`crawl_sources`** | Config-Driven 수집 대상 레지스트리. `id`, `source_key`(UNIQUE), `name`, `adapter_type`, `target_url`, `priority`, `permission_status`(`PENDING`/`APPROVED`/`RESTRICTED`/`BLOCKED`), `allowed_fields`(JSONB), `is_active`, `crawl_interval_hours` | `idx_sources_active (is_active, permission_status)` |
| **`events`** | 정본 이벤트. `id`, `source_id`(FK), `source_url`, `source_url_hash`(UNIQUE), `title_ja`, `title_en`, `title_ko`, `summary_ja/en/ko`, `category_id`, `is_participatory`, `quality_grade`(`A`/`B`/`C`/`D`), `start_date`, `end_date`, `is_date_only`, `tokyo_area_en`(FK), `venue_name_ja`, `address`, `latitude`, `longitude`, `location`(`GEOGRAPHY(Point, 4326)`), `image_url`, `image_rights_status`, `status`(`ACTIVE`/`CANCELLED`/`RESCHEDULED`) | `GIST (location)`, `idx_events_dates (start_date, end_date)`, `idx_events_participatory (is_participatory)` |
| **`event_sources`** | 다중 출처 병합 이력(M:N). `event_id`(FK), `source_id`(FK), `original_url`, `observed_at` | `PRIMARY KEY (event_id, source_id)` |
| **`crawl_logs`** | 수집 실행 관제 로그. `id`, `source_id`(FK), `started_at`, `finished_at`, `status`(`SUCCESS`/`PARTIAL`/`FAILED`), `fetched_count`, `inserted_count`, `merged_count`, `error_message`, `duration_ms` | `idx_logs_started (started_at DESC)` |
| **`app_users`** | 사용자 계정. `id`(UUID, PK), `auth_provider`(`email`/`phone`/`google`/`guest`), `identifier`, `nickname`, `preferred_locale`(`ja`/`en`/`ko`), `is_guest`(BOOLEAN), `expires_at`, `created_at` | `idx_users_guest_expiry (is_guest, created_at)` |
| **`saved_routes`** | 사용자 생성 방문 루트(최대 5개 후보). `id`, `user_id`(FK `ON DELETE CASCADE`), `candidate_index`(1~5), `theme_profile`, `start_date`, `end_date`, `transport_mode`, `lodging_suggestion`(JSONB), `route_stops`(JSONB), `created_at` | `idx_routes_user (user_id)` |

*(확장 단계에서는 `source_items`, `event_candidates`, `event_occurrences`, `event_revisions`, `audit_logs` 테이블을 단계적으로 추가한다.)*

### 1.2 PostGIS 반경 10km 검색 RPC (`get_events_within_radius`)

프론트엔드는 아래 PostgreSQL 함수를 호출해 단일 RPC로 반경 10km(`10000.0m`) 검색을 수행한다. 기간 미입력 시 익일부터 30일간을 기본값으로 자동 적용한다.

```sql
CREATE OR REPLACE FUNCTION public.get_events_within_radius(
    p_area_code TEXT,
    p_start_date DATE DEFAULT (CURRENT_DATE + INTERVAL '1 day')::DATE,
    p_end_date DATE DEFAULT (CURRENT_DATE + INTERVAL '31 days')::DATE,
    p_only_participatory BOOLEAN DEFAULT FALSE,
    p_radius_meters DOUBLE PRECISION DEFAULT 10000.0
)
RETURNS TABLE (
    id UUID,
    title_ja TEXT,
    title_en TEXT,
    title_ko TEXT,
    category_id TEXT,
    is_participatory BOOLEAN,
    start_date DATE,
    end_date DATE,
    tokyo_area_en TEXT,
    venue_name_ja TEXT,
    source_url TEXT,
    image_url TEXT,
    latitude DOUBLE PRECISION,
    longitude DOUBLE PRECISION,
    distance_meters DOUBLE PRECISION
)
LANGUAGE sql STABLE
AS $$
    WITH target_center AS (
        SELECT center_point FROM public.tokyo_areas WHERE code = p_area_code LIMIT 1
    )
    SELECT
        e.id, e.title_ja, e.title_en, e.title_ko, e.category_id,
        e.is_participatory, e.start_date, e.end_date, e.tokyo_area_en,
        e.venue_name_ja, e.source_url, e.image_url, e.latitude, e.longitude,
        ST_Distance(e.location, tc.center_point) AS distance_meters
    FROM public.events e
    CROSS JOIN target_center tc
    WHERE e.status = 'ACTIVE'
      AND e.end_date >= p_start_date
      AND e.start_date <= p_end_date
      AND (NOT p_only_participatory OR e.is_participatory = TRUE)
      AND (
          e.tokyo_area_en = p_area_code
          OR (e.location IS NOT NULL AND ST_DWithin(e.location, tc.center_point, p_radius_meters))
      )
    ORDER BY e.start_date ASC, distance_meters ASC NULLS LAST;
$$;
```

---

## 2. 데이터 수명주기 및 `pg_cron` 자동 파기

### 2.1 60일 적재 및 3일 슬라이딩 윈도우

* **초기 60일 데이터**: 수집 봇은 실행일 기준 향후 **60일간**의 이벤트만 수집 대상으로 필터링하여 저장한다.
* **3일 주기 과거 데이터 삭제**: 종료일(`end_date`)이 업데이트 기준일로부터 **3일 이전**인 이벤트는 `pg_cron`으로 순차 삭제한다.
* **Guest 72시간 자동 삭제**: Guest 계정은 생성 후 **72시간** 경과 시 `pg_cron`이 매시간 검사하여 삭제하며, `ON DELETE CASCADE`에 의해 해당 Guest의 `saved_routes` 및 임시 검색 세션도 함께 영구 삭제된다(공용 `events` 데이터는 보존).

```sql
-- 1) Delete events ended more than 3 days ago (Every 3 days at 03:30 JST / 18:30 UTC)
SELECT cron.schedule(
    'cleanup-expired-events-3days',
    '30 18 */3 * *',
    $$ DELETE FROM public.events WHERE end_date < (CURRENT_DATE - INTERVAL '3 days'); $$
);

-- 2) Delete Guest users older than 72 hours (Hourly)
SELECT cron.schedule(
    'cleanup-guest-data-72hours',
    '0 * * * *',
    $$ DELETE FROM public.app_users WHERE is_guest = TRUE AND created_at < (NOW() - INTERVAL '72 hours'); $$
);

-- 3) Delete crawl_logs older than 30 days (Weekly)
SELECT cron.schedule(
    'cleanup-old-crawl-logs',
    '0 19 * * 0',
    $$ DELETE FROM public.crawl_logs WHERE started_at < (NOW() - INTERVAL '30 days'); $$
);
```

---

## 3. 인증, RLS 보안 및 API 계약

### 3.1 4종 로그인 및 RLS (Row Level Security)

* **로그인 방식**: 이메일, 휴대폰 번호, Google OAuth, Guest(닉네임 필수). 기획 요구사항상 이메일/휴대폰은 별도 인증 없이 ID로만 활용하되, 프로덕션 전환 시 비밀번호/OTP 보안 강화를 위한 확장 필드(S-008)를 열어둔다.
* **RLS 정책**:
  * `events`, `tokyo_areas`, `crawl_logs`: 공개 읽기(`SELECT`) 허용, 쓰기(`INSERT`/`UPDATE`/`DELETE`)는 `service_role` 또는 `admin` 역할로만 제한.
  * `crawl_sources`: `admin`만 전체 조회/수정 가능.
  * `app_users`, `saved_routes`: `auth.uid() = id` 또는 `auth.uid() = user_id`인 본인 데이터만 조회·수정·삭제 가능.

### 3.2 Backend API 그룹 및 표준 에러 모델

* **Public/Read API**: `/api/v1/areas`, `/api/v1/events/search`, `/api/v1/events/{id}`, `/api/v1/system/status`.
* **Authenticated User API**: `/api/v1/ai/recommend-area`, `/api/v1/routes/generate`, `/api/v1/routes/saved`, `/api/v1/account`.
* **Admin API**: `/api/v1/admin/sources`, `/api/v1/admin/sources/{id}/approve`, `/api/v1/admin/sources/{id}/test-fetch`, `/api/v1/admin/logs`.
* **표준 에러 코드**: `VALIDATION_ERROR`, `UNAUTHORIZED`, `FORBIDDEN`, `NOT_FOUND`, `RATE_LIMITED`, `SOURCE_NOT_APPROVED`, `CONFLICT`, `INTERNAL_ERROR`. 응답에는 `trace_id`를 포함하되 스택 트레이스나 시크릿은 절대 노출하지 않는다.
