-- Provisional route-ready coords for pilot events:
-- copy validated tokyo_areas centroids when venue-level geocode is still missing.
-- Venue GSI geocode remains the preferred upgrade path.

UPDATE public.events e
SET
    latitude = a.latitude,
    longitude = a.longitude,
    location = a.center_point,
    updated_at = NOW()
FROM public.tokyo_areas a
WHERE e.tokyo_area_en = a.code
  AND (e.latitude IS NULL OR e.longitude IS NULL OR e.location IS NULL);
