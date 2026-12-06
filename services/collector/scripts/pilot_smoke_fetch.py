"""Compliance-gated smoke fetch for human-approved pilots (no event upsert)."""

from __future__ import annotations

import sys
from pathlib import Path

import yaml

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "services" / "collector" / "src"))

from pickngo_collector.connectors.base import ConnectorConfig  # noqa: E402
from pickngo_collector.connectors.html_connector import HtmlConnector  # noqa: E402
from pickngo_collector.http_fetch import build_compliance_checker  # noqa: E402


def main() -> int:
    pilot_dir = ROOT / "source_catalog" / "pilot_sources"
    checker = build_compliance_checker()
    failures = 0

    for path in sorted(pilot_dir.glob("*.yaml")):
        data = yaml.safe_load(path.read_text(encoding="utf-8"))
        if data.get("permission_status") != "APPROVED" or not data.get("is_active"):
            print(f"SKIP {path.name}: not approved/active")
            continue

        config = ConnectorConfig(
            source_key=data["source_key"],
            adapter_type=data["adapter_type"],
            target_url=data["target_url"],
            permission_status=data["permission_status"],
            is_active=data["is_active"],
            allowed_fields=list(data.get("allowed_fields") or []),
        )
        connector = HtmlConnector(config)
        url = str(config.target_url)
        try:
            decision = checker.can_fetch(url)
            if not decision.allowed:
                raise PermissionError(decision.reason)
            body = connector.fetch(url)
            print(
                f"OK {data['source_key']}: {url} bytes={len(body)} robots={decision.reason}"
            )
        except Exception as exc:  # noqa: BLE001 — smoke report
            failures += 1
            print(f"FAIL {data['source_key']}: {url} -> {exc}")

    return 1 if failures else 0


if __name__ == "__main__":
    raise SystemExit(main())
