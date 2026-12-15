from app import app


def test_home_returns_ok():
    client = app.test_client()
    response = client.get("/")
    assert response.status_code == 200
    assert response.json["status"] == "ok"


def test_health_returns_healthy():
    client = app.test_client()
    response = client.get("/health")
    assert response.status_code == 200
    assert response.json == {"status": "healthy"}


def test_ready_returns_ready():
    client = app.test_client()
    response = client.get("/ready")
    assert response.status_code == 200
    assert response.json == {"status": "ready"}


def test_config_endpoint_is_removed(monkeypatch):
    monkeypatch.setenv("FAKE_SECRET_FOR_TEST", "super secret value")
    client = app.test_client()
    response = client.get("/config")
    assert response.status_code == 404
    assert b"super-secret-value" not in response.data



def test_security_headers_are_set():
    client = app.test_client()
    response = client.get("/")
    assert response.headers["X-Content-Type-Options"] == "nosniff"
    assert response.headers["Cache-Control"] == "no-store"
    assert "default-src 'none'" in response.headers["Content-Security-Policy"]


def test_debug_mode_is_off():
    assert app.debug is False
