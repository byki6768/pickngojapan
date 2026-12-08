"""Gemini model failover ordering and rate-limit handling."""

from __future__ import annotations

from pickngo_collector.enrichment.gemini_client import GeminiModelFailoverClient


class _FakeClient(GeminiModelFailoverClient):
    def __init__(self, fail_models: set[str], **kwargs):
        super().__init__(api_key="test-key", **kwargs)
        self.fail_models = fail_models
        self.calls: list[str] = []

    def _call_model(
        self, *, model: str, prompt: str, use_google_search: bool = False
    ) -> str:  # noqa: ARG002
        self.calls.append(model)
        if model in self.fail_models:
            raise RuntimeError(f"HTTP 429 model={model}: RESOURCE_EXHAUSTED quota")
        return '{"is_participatory": true, "category_id": "FESTIVAL"}'


def test_failover_skips_rate_limited_models() -> None:
    client = _FakeClient(
        fail_models={"gemini-2.5-flash", "gemini-3.5-flash"},
        models=[
            "gemini-2.5-flash",
            "gemini-3.5-flash",
            "gemini-neon",
            "gemini-argon",
            "gemini-hydrogen",
        ],
    )
    result = client.generate_text("hello")
    assert result.model == "gemini-neon"
    assert client.calls == ["gemini-2.5-flash", "gemini-3.5-flash", "gemini-neon"]


def test_env_model_order_prefers_gemini_model(monkeypatch) -> None:
    monkeypatch.setenv("GEMINI_MODEL", "gemini-neon")
    monkeypatch.setenv(
        "GEMINI_MODEL_FALLBACK",
        "gemini-2.5-flash,gemini-3.5-flash,gemini-neon,gemini-argon,gemini-hydrogen",
    )
    client = GeminiModelFailoverClient(api_key="x")
    assert client.models[0] == "gemini-neon"
    assert client.models.count("gemini-neon") == 1
