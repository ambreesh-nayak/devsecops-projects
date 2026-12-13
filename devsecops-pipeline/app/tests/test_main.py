import pytest

from main import app


@pytest.fixture
def client():
    app.testing = True
    with app.test_client() as c:
        yield c


def test_index(client):
    r = client.get("/")
    assert r.status_code == 200
    assert r.get_json()["service"] == "devsecops-app"


def test_health(client):
    r = client.get("/health")
    assert r.status_code == 200
    assert r.get_json()["status"] == "ok"


def test_ready(client):
    assert client.get("/ready").status_code == 200


def test_metrics(client):
    client.get("/")
    r = client.get("/metrics")
    assert r.status_code == 200
    assert b"app_requests_total" in r.data
