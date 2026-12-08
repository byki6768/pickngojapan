"""Failure alert helpers (no live SMTP)."""

from __future__ import annotations

from pickngo_collector.observability.failure_alert import (
    SmtpEmailNotifier,
    build_notifiers_from_env,
    notify_final_failure,
)


def test_build_notifiers_empty_without_config(monkeypatch) -> None:
    monkeypatch.delenv("ALERT_WEBHOOK_URL", raising=False)
    monkeypatch.delenv("SMTP_HOST", raising=False)
    assert build_notifiers_from_env() == []


def test_build_notifiers_includes_smtp_when_host_set(monkeypatch) -> None:
    monkeypatch.delenv("ALERT_WEBHOOK_URL", raising=False)
    monkeypatch.setenv("SMTP_HOST", "smtp.example.com")
    monkeypatch.setenv("SMTP_USER", "bot@example.com")
    monkeypatch.setenv("SMTP_PASSWORD", "secret")
    monkeypatch.setenv("ALERT_EMAIL_TO", "byki6768@gmail.com")
    notifiers = build_notifiers_from_env()
    assert len(notifiers) == 1
    assert isinstance(notifiers[0], SmtpEmailNotifier)
    assert notifiers[0].mail_to == "byki6768@gmail.com"


def test_notify_final_failure_without_notifiers_returns_false(monkeypatch, capsys) -> None:
    monkeypatch.delenv("ALERT_WEBHOOK_URL", raising=False)
    monkeypatch.delenv("SMTP_HOST", raising=False)
    ok = notify_final_failure(job_name="unit-test-job", attempts=6, detail="boom")
    assert ok is False
    captured = capsys.readouterr().out
    assert "unit-test-job" in captured
