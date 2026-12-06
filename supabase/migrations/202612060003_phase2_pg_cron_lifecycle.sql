-- Phase 2: lifecycle cleanup jobs (files only).
-- Requires pg_cron extension enabled on the target Supabase project before apply.

CREATE EXTENSION IF NOT EXISTS pg_cron;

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

-- 3) Delete crawl_logs older than 30 days (Weekly Sunday 19:00 UTC)
SELECT cron.schedule(
    'cleanup-old-crawl-logs',
    '0 19 * * 0',
    $$ DELETE FROM public.crawl_logs WHERE started_at < (NOW() - INTERVAL '30 days'); $$
);
