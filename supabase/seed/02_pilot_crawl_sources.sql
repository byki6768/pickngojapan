-- Human-approved pilot crawl sources (2026-12-06).
-- Image fields excluded (S-009). Active only with permission_status=APPROVED.

INSERT INTO public.crawl_sources (
    source_key,
    name,
    adapter_type,
    target_url,
    priority,
    permission_status,
    allowed_fields,
    is_active,
    crawl_interval_hours,
    tokyo_area_code,
    notes
) VALUES
(
    'shinjuku_ku_official_site',
    'Shinjuku City Official Website',
    'html',
    'https://www.city.shinjuku.lg.jp/event/calendar/calendar.php',
    100,
    'APPROVED',
    '["title","start_date","end_date","venue_name","source_url","summary"]'::jsonb,
    TRUE,
    72,
    'Shinjuku-ku',
    'Human APPROVED 2026-12-06. crawl_mode=structured_fields. No image mirroring.'
),
(
    'shibuya_ku_official_portal',
    'Shibuya City Portal Official Website',
    'html',
    'https://www.city.shibuya.tokyo.jp/contents/event/calendar/',
    100,
    'APPROVED',
    '["title","start_date","end_date","venue_name","source_url","summary"]'::jsonb,
    TRUE,
    72,
    'Shibuya-ku',
    'Human APPROVED 2026-12-06. crawl_mode=structured_fields. No image mirroring.'
),
(
    'hachioji_shi_official_site',
    'Hachioji City Official Website',
    'html',
    'https://www.city.hachioji.tokyo.jp/event/event.html',
    100,
    'APPROVED',
    '["title","start_date","end_date","venue_name","source_url","summary"]'::jsonb,
    TRUE,
    72,
    'Hachioji-shi',
    'Human APPROVED 2026-12-06. crawl_mode=structured_fields. Calendar listing URL. No image mirroring.'
)
ON CONFLICT (source_key) DO UPDATE SET
    name = EXCLUDED.name,
    adapter_type = EXCLUDED.adapter_type,
    target_url = EXCLUDED.target_url,
    priority = EXCLUDED.priority,
    permission_status = EXCLUDED.permission_status,
    allowed_fields = EXCLUDED.allowed_fields,
    is_active = EXCLUDED.is_active,
    crawl_interval_hours = EXCLUDED.crawl_interval_hours,
    tokyo_area_code = EXCLUDED.tokyo_area_code,
    notes = EXCLUDED.notes,
    updated_at = NOW();
