import asyncio

import httpx
from fastapi.testclient import TestClient

from app.checker import Checker, probe
from app.config import Settings
from app.main import create_app


def _mock_client(handler) -> httpx.AsyncClient:
    return httpx.AsyncClient(transport=httpx.MockTransport(handler))


def test_probe_marks_2xx_up():
    async def run():
        async with _mock_client(lambda req: httpx.Response(200)) as c:
            return await probe(c, "https://ok.test")

    r = asyncio.run(run())
    assert r.up and r.status_code == 200 and r.error is None


def test_probe_marks_5xx_down():
    async def run():
        async with _mock_client(lambda req: httpx.Response(503)) as c:
            return await probe(c, "https://bad.test")

    r = asyncio.run(run())
    assert not r.up and r.error == "HTTP 503"


def test_probe_handles_connection_error():
    def boom(req):
        raise httpx.ConnectError("refused", request=req)

    async def run():
        async with _mock_client(boom) as c:
            return await probe(c, "https://down.test")

    r = asyncio.run(run())
    assert not r.up and r.status_code is None and r.error == "ConnectError"


def test_checker_round_updates_latest():
    checker = Checker(["https://a.test", "https://b.test"], interval=30, timeout=5)

    def handler(req):
        return httpx.Response(200 if req.url.host == "a.test" else 500)

    async def run():
        async with _mock_client(handler) as c:
            await checker.run_once(c)

    asyncio.run(run())
    assert checker.rounds_completed == 1
    assert checker.latest["https://a.test"].up is True
    assert checker.latest["https://b.test"].up is False


def _client(**overrides) -> TestClient:
    settings = Settings(targets=["https://a.test"], **overrides)
    return TestClient(create_app(settings, start_checker=False))


def test_healthz():
    with _client() as c:
        assert c.get("/healthz").json() == {"status": "ok"}


def test_readyz_is_503_until_first_round():
    with _client() as c:
        assert c.get("/readyz").status_code == 503
        c.app.state.checker.rounds_completed = 1
        assert c.get("/readyz").status_code == 200


def test_status_reports_version_and_targets():
    with _client(version="1.2.3") as c:
        body = c.get("/status").json()
        assert body["version"] == "1.2.3"
        assert body["targets_total"] == 1


def test_error_injection_fails_every_request_at_rate_1():
    with _client(error_rate=1.0) as c:
        assert c.get("/status").status_code == 500


def test_metrics_exposed():
    with _client() as c:
        c.get("/healthz")
        text = c.get("/metrics").text
        assert "opspilot_http_requests_total" in text
        assert "opspilot_target_up" in text or "opspilot_probes_total" in text
