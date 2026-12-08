"""Runtime settings, read from environment variables."""

from __future__ import annotations

import os
from dataclasses import dataclass, field


def _targets_from_env() -> list[str]:
    raw = os.getenv("TARGETS", "https://example.com")
    return [t.strip() for t in raw.split(",") if t.strip()]


def _float_env(name: str, default: float) -> float:
    try:
        return float(os.getenv(name, default))
    except ValueError:
        return default


@dataclass(frozen=True)
class Settings:
    # Comma-separated list of URLs to probe, e.g. "https://a.com,https://b.com/health"
    targets: list[str] = field(default_factory=_targets_from_env)
    # Seconds between probe rounds
    interval: float = field(default_factory=lambda: _float_env("CHECK_INTERVAL_SECONDS", 30))
    # Per-request timeout in seconds
    timeout: float = field(default_factory=lambda: _float_env("CHECK_TIMEOUT_SECONDS", 5))
    # Fraction of /status requests that fail on purpose (0.0-1.0).
    # Used in Phase 4 to show Argo Rollouts aborting a bad canary.
    error_rate: float = field(default_factory=lambda: _float_env("ERROR_RATE", 0.0))
    # Shown on /status so you can see which version a canary is serving
    version: str = field(default_factory=lambda: os.getenv("APP_VERSION", "dev"))
