-- Phase 1: core source registry schema (files only; not auto-applied remotely)
-- Tables: tokyo_areas, crawl_sources, crawl_logs
-- PostGIS required for center_point geography.

CREATE EXTENSION IF NOT EXISTS postgis;
CREATE EXTENSION IF NOT EXISTS "pgcrypto";

CREATE TABLE IF NOT EXISTS public.tokyo_areas (
    code TEXT PRIMARY KEY,
    area_type TEXT NOT NULL CHECK (area_type IN ('ward', 'city')),
    name_ja TEXT NOT NULL,
    name_en TEXT NOT NULL,
    name_ko TEXT NOT NULL,
    latitude DOUBLE PRECISION NOT NULL,
    longitude DOUBLE PRECISION NOT NULL,
    center_point GEOGRAPHY(POINT, 4326) GENERATED ALWAYS AS (
        ST_SetSRID(ST_MakePoint(longitude, latitude), 4326)::geography
    ) STORED,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_tokyo_areas_center_point
    ON public.tokyo_areas USING GIST (center_point);

CREATE TABLE IF NOT EXISTS public.crawl_sources (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    source_key TEXT NOT NULL UNIQUE,
    name TEXT NOT NULL,
    adapter_type TEXT NOT NULL CHECK (
        adapter_type IN (
            'open_data_api',
            'jsonld',
            'ics',
            'rss',
            'html',
            'sitemap',
            'browser',
            'ai_assisted'
        )
    ),
    target_url TEXT NOT NULL,
    priority INTEGER NOT NULL DEFAULT 50,
    permission_status TEXT NOT NULL DEFAULT 'PENDING' CHECK (
        permission_status IN ('PENDING', 'APPROVED', 'RESTRICTED', 'BLOCKED')
    ),
    allowed_fields JSONB NOT NULL DEFAULT '[]'::jsonb,
    is_active BOOLEAN NOT NULL DEFAULT FALSE,
    crawl_interval_hours INTEGER NOT NULL DEFAULT 72,
    tokyo_area_code TEXT NULL REFERENCES public.tokyo_areas (code),
    notes TEXT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT crawl_sources_active_requires_approval CHECK (
        is_active = FALSE OR permission_status = 'APPROVED'
    )
);

CREATE INDEX IF NOT EXISTS idx_sources_active
    ON public.crawl_sources (is_active, permission_status);

CREATE TABLE IF NOT EXISTS public.crawl_logs (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    source_id UUID NULL REFERENCES public.crawl_sources (id) ON DELETE SET NULL,
    started_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    finished_at TIMESTAMPTZ NULL,
    status TEXT NOT NULL CHECK (status IN ('SUCCESS', 'PARTIAL', 'FAILED')),
    fetched_count INTEGER NOT NULL DEFAULT 0,
    inserted_count INTEGER NOT NULL DEFAULT 0,
    merged_count INTEGER NOT NULL DEFAULT 0,
    error_message TEXT NULL,
    duration_ms INTEGER NULL
);

CREATE INDEX IF NOT EXISTS idx_logs_started
    ON public.crawl_logs (started_at DESC);

ALTER TABLE public.tokyo_areas ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.crawl_sources ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.crawl_logs ENABLE ROW LEVEL SECURITY;

-- Public read for area master and non-sensitive crawl log summaries.
DROP POLICY IF EXISTS tokyo_areas_public_read ON public.tokyo_areas;
CREATE POLICY tokyo_areas_public_read
    ON public.tokyo_areas
    FOR SELECT
    TO anon, authenticated
    USING (true);

DROP POLICY IF EXISTS crawl_logs_public_read ON public.crawl_logs;
CREATE POLICY crawl_logs_public_read
    ON public.crawl_logs
    FOR SELECT
    TO anon, authenticated
    USING (true);

-- crawl_sources: authenticated read of non-blocked rows; writes via service_role only.
DROP POLICY IF EXISTS crawl_sources_authenticated_read ON public.crawl_sources;
CREATE POLICY crawl_sources_authenticated_read
    ON public.crawl_sources
    FOR SELECT
    TO authenticated
    USING (permission_status <> 'BLOCKED');
