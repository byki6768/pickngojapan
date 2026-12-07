-- Password-based email/phone auth support, search history, 100-day registered retention.

-- Ensure app_users.auth_provider only uses canonical values.
ALTER TABLE public.app_users
    DROP CONSTRAINT IF EXISTS app_users_auth_provider_check;

ALTER TABLE public.app_users
    ADD CONSTRAINT app_users_auth_provider_check
    CHECK (auth_provider IN ('email', 'phone', 'google', 'guest'));

ALTER TABLE public.app_users
    ADD COLUMN IF NOT EXISTS last_active_at TIMESTAMPTZ NOT NULL DEFAULT NOW();

CREATE INDEX IF NOT EXISTS idx_users_registered_expiry
    ON public.app_users (is_guest, expires_at)
    WHERE is_guest = FALSE;

CREATE TABLE IF NOT EXISTS public.search_history (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES public.app_users (id) ON DELETE CASCADE,
    area_codes TEXT[] NOT NULL DEFAULT '{}'::text[],
    area_labels TEXT[] NOT NULL DEFAULT '{}'::text[],
    start_date DATE NULL,
    end_date DATE NULL,
    interest_query TEXT NULL,
    category_ids TEXT[] NOT NULL DEFAULT '{}'::text[],
    participatory_only BOOLEAN NOT NULL DEFAULT FALSE,
    source TEXT NOT NULL DEFAULT 'manual'
        CHECK (source IN ('manual', 'ai')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_search_history_user_created
    ON public.search_history (user_id, created_at DESC);

ALTER TABLE public.search_history ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS search_history_owner_all ON public.search_history;
CREATE POLICY search_history_owner_all
    ON public.search_history
    FOR ALL
    TO authenticated
    USING (auth.uid() = user_id)
    WITH CHECK (auth.uid() = user_id);

GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.search_history TO authenticated;

-- Guest cleanup remains 72h (existing job). Registered users expire via expires_at (100 days, refreshed on login).
SELECT cron.schedule(
    'cleanup-registered-data-100days',
    '15 * * * *',
    $$ DELETE FROM public.app_users
       WHERE is_guest = FALSE
         AND expires_at IS NOT NULL
         AND expires_at < NOW(); $$
);
