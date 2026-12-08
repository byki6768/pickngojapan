"""Run a collector command with polite retries for GitHub Actions.

Policy (2026-12-08):
- Up to 6 attempts
- 30 minutes between failed attempts
- On final failure, email/webhook alert (ALERT_EMAIL_TO / SMTP_* / ALERT_WEBHOOK_URL)
- Next natural retry is the following scheduled 04:10 JST window
"""

from __future__ import annotations

import argparse
import os
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "services" / "collector" / "src"))

from pickngo_collector.observability.failure_alert import (  # noqa: E402
    notify_final_failure,
)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--job-name", required=True, help="Label used in alerts")
    parser.add_argument("--attempts", type=int, default=6)
    parser.add_argument("--delay-seconds", type=int, default=30 * 60)
    parser.add_argument(
        "command",
        nargs=argparse.REMAINDER,
        help="Command after `--`, e.g. -- python scripts/run_area_ingest.py ...",
    )
    args = parser.parse_args()
    command = list(args.command)
    if command and command[0] == "--":
        command = command[1:]
    if not command:
        print("ERROR: missing command after --")
        return 2

    attempts = max(1, args.attempts)
    delay = max(0, args.delay_seconds)
    logs: list[str] = []

    for attempt in range(1, attempts + 1):
        print(f"==> {args.job_name} attempt {attempt}/{attempts}: {' '.join(command)}")
        started = time.monotonic()
        proc = subprocess.run(command, check=False)  # noqa: S603
        elapsed = int(time.monotonic() - started)
        line = f"attempt={attempt} exit={proc.returncode} elapsed_s={elapsed}"
        print(line)
        logs.append(line)
        if proc.returncode == 0:
            print(f"SUCCESS on attempt {attempt}")
            return 0
        if attempt < attempts:
            print(f"waiting {delay}s before retry...")
            time.sleep(delay)

    detail = "\n".join(logs) or "no attempt logs"
    notify_final_failure(job_name=args.job_name, attempts=attempts, detail=detail)
    return 1


if __name__ == "__main__":
    # Allow CI to keep stdout unbuffered.
    os.environ.setdefault("PYTHONUNBUFFERED", "1")
    raise SystemExit(main())
