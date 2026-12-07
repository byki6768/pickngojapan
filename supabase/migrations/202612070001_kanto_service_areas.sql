-- ADR-009: expand tokyo_areas into Kanto-4 service geography metadata.
-- Table name tokyo_areas is retained for FK / RPC compatibility.

ALTER TABLE public.tokyo_areas
    ADD COLUMN IF NOT EXISTS prefecture_code TEXT NOT NULL DEFAULT 'TOKYO',
    ADD COLUMN IF NOT EXISTS population INTEGER NULL,
    ADD COLUMN IF NOT EXISTS picker_visible BOOLEAN NOT NULL DEFAULT TRUE;

ALTER TABLE public.tokyo_areas
    DROP CONSTRAINT IF EXISTS tokyo_areas_prefecture_code_check;

ALTER TABLE public.tokyo_areas
    ADD CONSTRAINT tokyo_areas_prefecture_code_check
    CHECK (prefecture_code IN ('TOKYO', 'KANAGAWA', 'CHIBA', 'SAITAMA'));

CREATE INDEX IF NOT EXISTS idx_tokyo_areas_prefecture_code
    ON public.tokyo_areas (prefecture_code);

CREATE INDEX IF NOT EXISTS idx_tokyo_areas_picker_visible
    ON public.tokyo_areas (picker_visible);

COMMENT ON COLUMN public.tokyo_areas.prefecture_code IS
    'ADR-009 prefecture: TOKYO | KANAGAWA | CHIBA | SAITAMA';
COMMENT ON COLUMN public.tokyo_areas.picker_visible IS
    'UI pill visibility; false for sub-100k cities outside Tokyo';
