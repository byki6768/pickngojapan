-- Allow backend collector (service_role) to upsert events and write crawl logs.
-- Public clients remain read-only via existing RLS policies.

GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.events TO service_role;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.event_sources TO service_role;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.crawl_logs TO service_role;
GRANT SELECT ON TABLE public.crawl_sources TO service_role;
GRANT SELECT ON TABLE public.tokyo_areas TO service_role;
