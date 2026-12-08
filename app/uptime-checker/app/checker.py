"""Probes target URLs and records the results as Prometheus metrics."""

from __future__ import annotations

import asyncio
import logging
import time
from dataclasses import dataclass

import httpx
from prometheus_client import Counter, Gauge, Histogram

log = logging.getLogger("uptime-checker")

TARGET_UP = Gauge("opspilot_target_up", "1 if the last probe succeeded, else 0", ["target"])
PROBE_DURATION = Histogram(
    "opspilot_probe_duration_seconds",
    "Probe latency in seconds",
    ["target"],
    buckets=(0.05, 0.1, 0.25, 0.5, 1, 2, 5, 10),
)
PROBES_TOTAL = Counter("opspilot_probes_total", "Probes run", ["target", "result"])
LAST_PROBE_TS = Gauge("opspilot_last_probe_timestamp_seconds", "Unix time of the last probe", ["target"])


@dataclass
class ProbeResult:
    target: str
    up: bool
    status_code: int | None
    latency_seconds: float
    error: str | None = None
    checked_at: float = 0.0


async def probe(client: httpx.AsyncClient, target: str) -> ProbeResult:
    """Probe one URL. Any 2xx/3xx counts as up."""
    start = time.perf_counter()
    try:
        resp = await client.get(target)
        latency = time.perf_counter() - start
        up = resp.status_code < 400
        error = None if up else f"HTTP {resp.status_code}"
        return ProbeResult(target, up, resp.status_code, latency, error, time.time())
    except httpx.HTTPError as exc:
        latency = time.perf_counter() - start
        return ProbeResult(target, False, None, latency, type(exc).__name__, time.time())


def record(result: ProbeResult) -> None:
    TARGET_UP.labels(result.target).set(1 if result.up else 0)
    PROBE_DURATION.labels(result.target).observe(result.latency_seconds)
    PROBES_TOTAL.labels(result.target, "up" if result.up else "down").inc()
    LAST_PROBE_TS.labels(result.target).set(result.checked_at)


class Checker:
    """Runs probe rounds in the background and keeps the latest result per target."""

    def __init__(self, targets: list[str], interval: float, timeout: float) -> None:
        self.targets = targets
        self.interval = interval
        self.timeout = timeout
        self.latest: dict[str, ProbeResult] = {}
        self.rounds_completed = 0
        self._task: asyncio.Task | None = None

    async def run_once(self, client: httpx.AsyncClient) -> list[ProbeResult]:
        results = await asyncio.gather(*(probe(client, t) for t in self.targets))
        for r in results:
            record(r)
            prev = self.latest.get(r.target)
            if prev is not None and prev.up != r.up:
                log.warning("target %s changed state: %s -> %s", r.target,
                            "up" if prev.up else "down", "up" if r.up else "down")
            self.latest[r.target] = r
        self.rounds_completed += 1
        return results

    async def _loop(self) -> None:
        async with httpx.AsyncClient(timeout=self.timeout, follow_redirects=True) as client:
            while True:
                try:
                    await self.run_once(client)
                except Exception:  # never let one bad round kill the loop
                    log.exception("probe round failed")
                await asyncio.sleep(self.interval)

    def start(self) -> None:
        if self._task is None:
            self._task = asyncio.create_task(self._loop())

    async def stop(self) -> None:
        if self._task is not None:
            self._task.cancel()
            try:
                await self._task
            except asyncio.CancelledError:
                pass
            self._task = None
