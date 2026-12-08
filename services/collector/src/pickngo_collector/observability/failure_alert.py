"""Final-failure alerts for scheduled collector runs (email + optional webhook)."""

from __future__ import annotations

import os
import smtplib
import ssl
from email.message import EmailMessage
from typing import Protocol
from urllib import error, request


class Notifier(Protocol):
    def send(self, title: str, body: str) -> bool:
        """Return True when the notification was accepted."""


class SmtpEmailNotifier:
    """Send plain-text mail via SMTP (STARTTLS when port is 587)."""

    def __init__(
        self,
        *,
        host: str,
        port: int,
        user: str,
        password: str,
        mail_from: str,
        mail_to: str,
    ) -> None:
        self.host = host
        self.port = port
        self.user = user
        self.password = password
        self.mail_from = mail_from
        self.mail_to = mail_to

    def send(self, title: str, body: str) -> bool:
        message = EmailMessage()
        message["Subject"] = title
        message["From"] = self.mail_from
        message["To"] = self.mail_to
        message.set_content(body)
        if self.port == 465:
            context = ssl.create_default_context()
            with smtplib.SMTP_SSL(self.host, self.port, context=context, timeout=30) as smtp:
                if self.user:
                    smtp.login(self.user, self.password)
                smtp.send_message(message)
        else:
            with smtplib.SMTP(self.host, self.port, timeout=30) as smtp:
                smtp.ehlo()
                if self.port == 587:
                    smtp.starttls(context=ssl.create_default_context())
                    smtp.ehlo()
                if self.user:
                    smtp.login(self.user, self.password)
                smtp.send_message(message)
        return True


class WebhookNotifier:
    def __init__(self, url: str) -> None:
        self.url = url

    def send(self, title: str, body: str) -> bool:
        payload = f'{{"title":{_json_escape(title)},"body":{_json_escape(body)}}}'.encode(
            "utf-8"
        )
        req = request.Request(
            self.url,
            data=payload,
            headers={"Content-Type": "application/json"},
            method="POST",
        )
        try:
            with request.urlopen(req, timeout=20) as resp:  # noqa: S310
                return 200 <= getattr(resp, "status", 200) < 300
        except error.URLError:
            return False


def _json_escape(value: str) -> str:
    return '"' + value.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n") + '"'


def build_notifiers_from_env() -> list[Notifier]:
    notifiers: list[Notifier] = []
    webhook = os.environ.get("ALERT_WEBHOOK_URL", "").strip()
    if webhook:
        notifiers.append(WebhookNotifier(webhook))

    host = os.environ.get("SMTP_HOST", "").strip()
    user = os.environ.get("SMTP_USER", "").strip()
    password = os.environ.get("SMTP_PASSWORD", "").strip()
    mail_to = (
        os.environ.get("ALERT_EMAIL_TO", "").strip() or "byki6768@gmail.com"
    )
    mail_from = os.environ.get("SMTP_FROM", "").strip() or user or mail_to
    port_raw = os.environ.get("SMTP_PORT", "587").strip() or "587"
    if host and mail_to:
        notifiers.append(
            SmtpEmailNotifier(
                host=host,
                port=int(port_raw),
                user=user,
                password=password,
                mail_from=mail_from,
                mail_to=mail_to,
            )
        )
    return notifiers


def notify_final_failure(*, job_name: str, attempts: int, detail: str) -> bool:
    """Notify operators after all scheduled retries failed. Returns True if any notifier succeeded."""
    title = f"[Pick-N-Go] collector failure: {job_name}"
    body = (
        f"Job `{job_name}` failed after {attempts} attempts "
        f"(30-minute spacing). Next window is the following scheduled "
        f"04:10 JST run.\n\nDetails:\n{detail}\n"
    )
    sent_any = False
    notifiers = build_notifiers_from_env()
    if not notifiers:
        print(
            "WARN: no ALERT_WEBHOOK_URL / SMTP_* configured; "
            f"cannot email failure for {job_name}"
        )
        print(body)
        return False
    for notifier in notifiers:
        try:
            if notifier.send(title, body):
                sent_any = True
                print(f"alert sent via {type(notifier).__name__}")
            else:
                print(f"alert rejected via {type(notifier).__name__}")
        except Exception as exc:  # noqa: BLE001
            print(f"alert error via {type(notifier).__name__}: {exc}")
    return sent_any
