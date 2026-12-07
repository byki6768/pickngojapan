"""Live Gemini generateContent client with sequential model failover."""

from __future__ import annotations

import json
import os
import urllib.error
import urllib.request
from dataclasses import dataclass
from typing import Any  # noqa: F401 — used in payload typing

DEFAULT_MODEL_FALLBACK: tuple[str, ...] = (
    "gemini-flash-lite-latest",
    "gemini-flash-latest",
    "gemini-3.1-flash-lite",
    "gemini-3-flash-preview",
)

_RATE_LIMIT_MARKERS = (
    "429",
    "resource_exhausted",
    "rate limit",
    "quota",
    "too many requests",
)
_UNAVAILABLE_MARKERS = (
    "404",
    "not found",
    "503",
    "unavailable",
    "overloaded",
    "model_not_found",
)


@dataclass
class GeminiCallResult:
    text: str
    model: str
    attempts: list[str]


class GeminiModelFailoverClient:
    """Try preferred Gemini models in order when usage/availability blocks one."""

    def __init__(
        self,
        *,
        api_key: str | None = None,
        models: list[str] | None = None,
        timeout_seconds: float = 30.0,
    ) -> None:
        self.api_key = (api_key if api_key is not None else os.environ.get("GEMINI_API_KEY", "")).strip()
        self.models = models or self._models_from_env()
        self.timeout_seconds = timeout_seconds
        self._preferred_model = self.models[0] if self.models else DEFAULT_MODEL_FALLBACK[0]

    @staticmethod
    def _models_from_env() -> list[str]:
        preferred = os.environ.get("GEMINI_MODEL", "").strip()
        raw = os.environ.get("GEMINI_MODEL_FALLBACK", "").strip()
        models: list[str] = []
        if raw:
            models.extend([part.strip() for part in raw.split(",") if part.strip()])
        elif DEFAULT_MODEL_FALLBACK:
            models.extend(DEFAULT_MODEL_FALLBACK)
        if preferred:
            models = [preferred] + [m for m in models if m != preferred]
        # De-dupe preserving order
        seen: set[str] = set()
        ordered: list[str] = []
        for model in models:
            if model not in seen:
                seen.add(model)
                ordered.append(model)
        return ordered or list(DEFAULT_MODEL_FALLBACK)

    @property
    def is_configured(self) -> bool:
        return bool(self.api_key) and bool(self.models)

    def generate_text(self, prompt: str) -> GeminiCallResult:
        return self.generate_json(prompt, use_google_search=False)

    def generate_json(
        self, prompt: str, *, use_google_search: bool = False
    ) -> GeminiCallResult:
        if not self.is_configured:
            raise RuntimeError("GEMINI_API_KEY is not configured")

        # Prefer grounding when requested; fall back to model-only on quota/tool errors.
        search_modes = [True, False] if use_google_search else [False]
        attempts: list[str] = []
        last_error: Exception | None = None
        ordered = list(self.models)
        if self._preferred_model in ordered:
            ordered = [self._preferred_model] + [m for m in ordered if m != self._preferred_model]

        for with_search in search_modes:
            for model in ordered:
                label = f"{model}+search" if with_search else model
                attempts.append(label)
                try:
                    text = self._call_model(
                        model=model,
                        prompt=prompt,
                        use_google_search=with_search,
                    )
                    self._preferred_model = model
                    return GeminiCallResult(text=text, model=model, attempts=attempts)
                except Exception as exc:  # noqa: BLE001 — failover is intentional
                    last_error = exc
                    if self._should_failover(exc):
                        continue
                    raise

        raise RuntimeError(
            f"All Gemini models failed ({', '.join(attempts)}): {last_error}"
        )

    def _call_model(
        self, *, model: str, prompt: str, use_google_search: bool = False
    ) -> str:
        url = (
            "https://generativelanguage.googleapis.com/v1beta/models/"
            f"{model}:generateContent"
        )
        payload_body: dict[str, Any] = {
            "contents": [{"role": "user", "parts": [{"text": prompt}]}],
            "generationConfig": {
                "temperature": 0.1,
                "responseMimeType": "application/json",
            },
        }
        if use_google_search:
            # Google Search grounding (paid tier quotas apply).
            payload_body["tools"] = [{"google_search": {}}]
        body = json.dumps(payload_body).encode("utf-8")
        request = urllib.request.Request(
            url,
            data=body,
            method="POST",
            headers={
                "Content-Type": "application/json",
                "x-goog-api-key": self.api_key,
                "User-Agent": "PickNGoTokyoBot/1.0",
            },
        )
        try:
            with urllib.request.urlopen(request, timeout=self.timeout_seconds) as response:  # noqa: S310
                payload = json.loads(response.read().decode("utf-8"))
        except urllib.error.HTTPError as exc:
            detail = exc.read().decode("utf-8", errors="replace") if exc.fp else ""
            raise RuntimeError(f"HTTP {exc.code} model={model}: {detail[:400]}") from exc

        return self._extract_text(payload)

    @staticmethod
    def _extract_text(payload: dict[str, Any]) -> str:
        candidates = payload.get("candidates") or []
        if not candidates:
            raise RuntimeError("Gemini response missing candidates")
        content = candidates[0].get("content") or {}
        parts = content.get("parts") or []
        texts = [str(part.get("text") or "") for part in parts if isinstance(part, dict)]
        joined = "\n".join(t for t in texts if t).strip()
        if not joined:
            raise RuntimeError("Gemini response missing text parts")
        return joined

    @staticmethod
    def _should_failover(exc: Exception) -> bool:
        message = str(exc).lower()
        return any(marker in message for marker in _RATE_LIMIT_MARKERS + _UNAVAILABLE_MARKERS)
