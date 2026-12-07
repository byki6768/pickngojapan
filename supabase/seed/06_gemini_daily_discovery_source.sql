-- Gemini daily discovery crawl source (ADR-007 amended 2026-12-07).
INSERT INTO public.crawl_sources (
  source_key, name, adapter_type, target_url, priority, permission_status,
  allowed_fields, is_active, crawl_interval_hours, tokyo_area_code, notes
) VALUES (
  'gemini_tokyo_daily_discovery',
  'Gemini Tokyo daily event discovery',
  'ai_assisted',
  'https://generativelanguage.googleapis.com/v1beta/models',
  20,
  'APPROVED',
  '["title", "start_date", "end_date", "venue_name", "source_url", "summary", "category_id"]'::jsonb,
  TRUE,
  24,
  NULL,
  'ADR-007 amended 2026-12-07. Daily fill; pilots/PR TIMES/Open Data win on facts. Cost caps via GEMINI_DISCOVERY_*.'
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
  notes = EXCLUDED.notes,
  updated_at = NOW();
