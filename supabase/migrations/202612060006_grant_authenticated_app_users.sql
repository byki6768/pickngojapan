-- Guest / email users need table privileges in addition to RLS policies.
-- Without these GRANTs, upserts fail with 42501 permission denied.

GRANT SELECT, INSERT, UPDATE ON TABLE public.app_users TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.saved_routes TO authenticated;

-- Ensure RPC remains callable for authenticated guests as well as anon.
GRANT EXECUTE ON FUNCTION public.get_events_within_radius(
  TEXT, DATE, DATE, BOOLEAN, DOUBLE PRECISION
) TO anon, authenticated;
