-- Allow municipal/recommended Open Data CSV connector (alternate channel).
ALTER TABLE public.crawl_sources
  DROP CONSTRAINT IF EXISTS crawl_sources_adapter_type_check;

ALTER TABLE public.crawl_sources
  ADD CONSTRAINT crawl_sources_adapter_type_check
  CHECK (
    adapter_type = ANY (
      ARRAY[
        'open_data_api'::text,
        'open_data_csv'::text,
        'jsonld'::text,
        'ics'::text,
        'rss'::text,
        'html'::text,
        'sitemap'::text,
        'browser'::text,
        'ai_assisted'::text
      ]
    )
  );
