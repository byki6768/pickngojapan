"""Generate supabase/seed/01_tokyo_areas.sql from municipalities.csv."""

from __future__ import annotations

import csv
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CSV_PATH = ROOT / "source_catalog" / "municipalities.csv"
OUT_PATH = ROOT / "supabase" / "seed" / "01_tokyo_areas.sql"


def main() -> None:
    rows: list[str] = []
    with CSV_PATH.open(encoding="utf-8", newline="") as handle:
        for row in csv.DictReader(handle):
            rows.append(
                "  ('{code}', '{area_type}', '{name_ja}', '{name_en}', '{name_ko}', {lat}, {lng})".format(
                    code=row["code"].replace("'", "''"),
                    area_type=row["area_type"].replace("'", "''"),
                    name_ja=row["name_ja"].replace("'", "''"),
                    name_en=row["name_en"].replace("'", "''"),
                    name_ko=row["name_ko"].replace("'", "''"),
                    lat=row["latitude"],
                    lng=row["longitude"],
                )
            )

    sql = "\n".join(
        [
            "-- Seed tokyo_areas from source_catalog/municipalities.csv (Phase 1)",
            "-- Idempotent upsert by primary key code.",
            "INSERT INTO public.tokyo_areas (code, area_type, name_ja, name_en, name_ko, latitude, longitude)",
            "VALUES",
            ",\n".join(rows),
            "ON CONFLICT (code) DO UPDATE SET",
            "  area_type = EXCLUDED.area_type,",
            "  name_ja = EXCLUDED.name_ja,",
            "  name_en = EXCLUDED.name_en,",
            "  name_ko = EXCLUDED.name_ko,",
            "  latitude = EXCLUDED.latitude,",
            "  longitude = EXCLUDED.longitude;",
            "",
        ]
    )
    OUT_PATH.parent.mkdir(parents=True, exist_ok=True)
    OUT_PATH.write_text(sql, encoding="utf-8")
    print(f"Wrote {OUT_PATH} rows={len(rows)}")


if __name__ == "__main__":
    main()
