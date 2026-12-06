"""Japan GSI address search geocoding client (free)."""

from __future__ import annotations

import json
from typing import Any, Protocol
from urllib.parse import quote

from pickngo_collector.models import GeocodeResult

DEFAULT_GSI_BASE_URL = "https://msearch.gsi.go.jp/address-search/AddressSearch"

# Tokyo mainland bbox from docs/02
LAT_MIN, LAT_MAX = 35.50, 35.90
LNG_MIN, LNG_MAX = 138.90, 139.95


class HttpJsonGetter(Protocol):
    def get_json(self, url: str, headers: dict[str, str] | None = None) -> Any:
        """Return parsed JSON for a GET request."""


class GsiGeocoder:
    def __init__(
        self,
        *,
        base_url: str = DEFAULT_GSI_BASE_URL,
        http: HttpJsonGetter | None = None,
        user_agent: str = "PickNGoTokyoBot/1.0",
    ) -> None:
        self.base_url = base_url.rstrip("?")
        self.http = http
        self.user_agent = user_agent

    def build_url(self, address: str) -> str:
        return f"{self.base_url}?q={quote(address)}"

    def geocode(self, address: str) -> GeocodeResult | None:
        cleaned = address.strip()
        if not cleaned:
            return None
        if self.http is None:
            raise RuntimeError("GsiGeocoder requires an HTTP client for live geocoding")

        payload = self.http.get_json(
            self.build_url(cleaned),
            headers={"User-Agent": self.user_agent},
        )
        return self.parse_response(cleaned, payload)

    def parse_response(self, address: str, payload: Any) -> GeocodeResult | None:
        """Parse GSI AddressSearch JSON (list of Feature-like objects)."""
        if isinstance(payload, str):
            payload = json.loads(payload)
        if not isinstance(payload, list) or not payload:
            return None

        first = payload[0]
        if not isinstance(first, dict):
            return None
        geometry = first.get("geometry") or {}
        coords = geometry.get("coordinates")
        if not isinstance(coords, (list, tuple)) or len(coords) < 2:
            return None

        lng = float(coords[0])
        lat = float(coords[1])
        if not self.in_tokyo_bbox(lat, lng):
            return None

        return GeocodeResult(
            address=address,
            latitude=lat,
            longitude=lng,
            provider="gsi",
            raw=first if isinstance(first, dict) else {},
        )

    @staticmethod
    def in_tokyo_bbox(latitude: float, longitude: float) -> bool:
        return LAT_MIN <= latitude <= LAT_MAX and LNG_MIN <= longitude <= LNG_MAX
