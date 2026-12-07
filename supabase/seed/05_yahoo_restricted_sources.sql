-- Yahoo RSS catalog rows: robots allow, ToS blocks app reuse → RESTRICTED.
INSERT INTO public.crawl_sources (
  source_key, name, adapter_type, target_url, priority, permission_status,
  allowed_fields, is_active, crawl_interval_hours, tokyo_area_code, notes
) VALUES
(
  'yahoo_news_domestic_category',
  'Yahoo News Domestic category RSS (RESTRICTED)',
  'rss',
  'https://news.yahoo.co.jp/rss/categories/domestic.xml',
  50,
  'RESTRICTED',
  '["title", "start_date", "end_date", "venue_name", "source_url", "summary"]'::jsonb,
  FALSE,
  24,
  NULL,
  'Robots allow but Yahoo RSS ToS blocks app reuse. Catalog only.'
),
(
  'yahoo_news_local_category',
  'Yahoo News Local category RSS (RESTRICTED)',
  'rss',
  'https://news.yahoo.co.jp/rss/categories/local.xml',
  50,
  'RESTRICTED',
  '["title", "start_date", "end_date", "venue_name", "source_url", "summary"]'::jsonb,
  FALSE,
  24,
  NULL,
  'Robots allow but Yahoo RSS ToS blocks app reuse. Catalog only.'
),
(
  'yahoo_news_local_topics',
  'Yahoo News Local topics RSS (RESTRICTED)',
  'rss',
  'https://news.yahoo.co.jp/rss/topics/local.xml',
  50,
  'RESTRICTED',
  '["title", "start_date", "end_date", "venue_name", "source_url", "summary"]'::jsonb,
  FALSE,
  24,
  NULL,
  'Robots allow but Yahoo RSS ToS blocks app reuse. Catalog only.'
)
ON CONFLICT (source_key) DO UPDATE SET
  name = EXCLUDED.name,
  target_url = EXCLUDED.target_url,
  permission_status = EXCLUDED.permission_status,
  is_active = EXCLUDED.is_active,
  notes = EXCLUDED.notes,
  updated_at = NOW();
