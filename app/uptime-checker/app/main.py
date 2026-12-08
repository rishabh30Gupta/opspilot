"""uptime-checker: probes URLs and exposes their status for Prometheus."""

from __future__ import annotations

import logging
import random
from contextlib import asynccontextmanager

from fastapi import FastAPI, Request, Response
from fastapi.responses import JSONResponse
from prometheus_client import CONTENT_TYPE_LATEST, Counter, Histogram, generate_latest

from .checker import Checker
from .config import Settings

logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(name)s %(message)s")

HTTP_REQUESTS = Counter("opspilot_http_requests_total", "HTTP requests served", ["path", "code"])
HTTP_LATENCY = Histogram("opspilot_http_request_duration_seconds", "HTTP request latency", ["path"])


def create_app(settings: Settings | None = None, start_checker: bool = True) -> FastAPI:
    settings = settings or Settings()
    checker = Checker(settings.targets, settings.interval, settings.timeout)

    @asynccontextmanager
    async def lifespan(_: FastAPI):
        if start_checker:
            checker.start()
        yield
        await checker.stop()

    app = FastAPI(title="uptime-checker", version=settings.version, lifespan=lifespan)
    app.state.checker = checker
    app.state.settings = settings

    @app.middleware("http")
    async def metrics_middleware(request: Request, call_next):
        path = request.url.path
        if path == "/metrics":
            return await call_next(request)
        with HTTP_LATENCY.labels(path).time():
            response = await call_next(request)
        HTTP_REQUESTS.labels(path, str(response.status_code)).inc()
        return response

    @app.get("/healthz")
    async def healthz():
        """Liveness: the process is running."""
        return {"status": "ok"}

    @app.get("/readyz")
    async def readyz():
        """Readiness: at least one probe round has finished."""
        if checker.rounds_completed == 0:
            return JSONResponse({"status": "starting"}, status_code=503)
        return {"status": "ready"}

    @app.get("/status")
    async def status():
        """Latest result for every target. Fails ERROR_RATE of the time for canary demos."""
        if settings.error_rate > 0 and random.random() < settings.error_rate:
            return JSONResponse({"error": "injected failure"}, status_code=500)
        targets = [
            {
                "target": r.target,
                "up": r.up,
                "status_code": r.status_code,
                "latency_ms": round(r.latency_seconds * 1000, 1),
                "error": r.error,
                "checked_at": r.checked_at,
            }
            for r in checker.latest.values()
        ]
        return {
            "version": settings.version,
            "targets_total": len(settings.targets),
            "targets_up": sum(1 for t in targets if t["up"]),
            "targets": targets,
        }

    @app.get("/metrics")
    async def metrics():
        return Response(generate_latest(), media_type=CONTENT_TYPE_LATEST)

    return app


app = create_app()
