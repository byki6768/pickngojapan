-- Phase 2: events / event_sources + radius RPC (files only; not auto-applied remotely)

CREATE TABLE IF NOT EXISTS public.events (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    source_id UUID NULL REFERENCES public.crawl_sources (id) ON DELETE SET NULL,
    source_url TEXT NOT NULL,
    source_url_hash TEXT NOT NULL UNIQUE,
    title_ja TEXT NOT NULL,
    title_en TEXT NULL,
    title_ko TEXT NULL,
    summary_ja TEXT NULL,
    summary_en TEXT NULL,
    summary_ko TEXT NULL,
    category_id TEXT NULL,
    is_participatory BOOLEAN NOT NULL DEFAULT FALSE,
    quality_grade TEXT NOT NULL DEFAULT 'C' CHECK (quality_grade IN ('A', 'B', 'C', 'D')),
    start_date DATE NOT NULL,
    end_date DATE NOT NULL,
    is_date_only BOOLEAN NOT NULL DEFAULT TRUE,
    tokyo_area_en TEXT NULL REFERENCES public.tokyo_areas (code),
    venue_name_ja TEXT NULL,
    address TEXT NULL,
    latitude DOUBLE PRECISION NULL,
    longitude DOUBLE PRECISION NULL,
    location GEOGRAPHY(POINT, 4326) NULL,
    image_url TEXT NULL,
    image_rights_status TEXT NOT NULL DEFAULT 'UNKNOWN',
    status TEXT NOT NULL DEFAULT 'ACTIVE' CHECK (status IN ('ACTIVE', 'CANCELLED', 'RESCHEDULED')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT events_date_order CHECK (end_date >= start_date)
);

CREATE INDEX IF NOT EXISTS idx_events_location ON public.events USING GIST (location);
CREATE INDEX IF NOT EXISTS idx_events_dates ON public.events (start_date, end_date);
CREATE INDEX IF NOT EXISTS idx_events_participatory ON public.events (is_participatory);
CREATE INDEX IF NOT EXISTS idx_events_tokyo_area ON public.events (tokyo_area_en);

CREATE TABLE IF NOT EXISTS public.event_sources (
    event_id UUID NOT NULL REFERENCES public.events (id) ON DELETE CASCADE,
    source_id UUID NOT NULL REFERENCES public.crawl_sources (id) ON DELETE CASCADE,
    original_url TEXT NOT NULL,
    observed_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (event_id, source_id)
);

-- Minimal user tables so lifecycle cron SQL is valid when applied later.
CREATE TABLE IF NOT EXISTS public.app_users (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    auth_provider TEXT NOT NULL CHECK (auth_provider IN ('email', 'phone', 'google', 'guest')),
    identifier TEXT NULL,
    nickname TEXT NULL,
    preferred_locale TEXT NOT NULL DEFAULT 'ja' CHECK (preferred_locale IN ('ja', 'en', 'ko')),
    is_guest BOOLEAN NOT NULL DEFAULT FALSE,
    expires_at TIMESTAMPTZ NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_users_guest_expiry
    ON public.app_users (is_guest, created_at);

CREATE TABLE IF NOT EXISTS public.saved_routes (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES public.app_users (id) ON DELETE CASCADE,
    candidate_index INTEGER NOT NULL CHECK (candidate_index BETWEEN 1 AND 5),
    theme_profile TEXT NULL,
    start_date DATE NOT NULL,
    end_date DATE NOT NULL,
    transport_mode TEXT NULL,
    lodging_suggestion JSONB NOT NULL DEFAULT '{}'::jsonb,
    route_stops JSONB NOT NULL DEFAULT '[]'::jsonb,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_routes_user ON public.saved_routes (user_id);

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
LANGUAGE sql
STABLE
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

ALTER TABLE public.events ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.event_sources ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.app_users ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.saved_routes ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS events_public_read ON public.events;
CREATE POLICY events_public_read
    ON public.events
    FOR SELECT
    TO anon, authenticated
    USING (status = 'ACTIVE');

DROP POLICY IF EXISTS app_users_owner_all ON public.app_users;
CREATE POLICY app_users_owner_all
    ON public.app_users
    FOR ALL
    TO authenticated
    USING (auth.uid() = id)
    WITH CHECK (auth.uid() = id);

DROP POLICY IF EXISTS saved_routes_owner_all ON public.saved_routes;
CREATE POLICY saved_routes_owner_all
    ON public.saved_routes
    FOR ALL
    TO authenticated
    USING (auth.uid() = user_id)
    WITH CHECK (auth.uid() = user_id);
