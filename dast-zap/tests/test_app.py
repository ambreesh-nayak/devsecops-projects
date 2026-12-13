import re
import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "app"))

from app import create_app  # noqa: E402

SECURITY_HEADERS = [
    "Content-Security-Policy",
    "X-Frame-Options",
    "X-Content-Type-Options",
    "Referrer-Policy",
    "Permissions-Policy",
    "Cross-Origin-Opener-Policy",
    "Cross-Origin-Embedder-Policy",
    "Cross-Origin-Resource-Policy",
]


@pytest.fixture
def client():
    return create_app().test_client()


def token(client):
    page = client.get("/").get_data(as_text=True)
    return re.search(r'name="csrf_token" value="([0-9a-f]+)"', page).group(1)


def post(client, message):
    return client.post("/", data={"message": message, "csrf_token": token(client)})


def test_health(client):
    assert client.get("/health").get_json() == {"status": "ok"}


def test_a_message_is_saved_and_shown(client):
    assert post(client, "the build is green").status_code == 302
    assert "the build is green" in client.get("/").get_data(as_text=True)


def test_script_in_a_message_is_escaped(client):
    post(client, "<script>alert(1)</script>")
    page = client.get("/").get_data(as_text=True)
    assert "<script>" not in page
    assert "&lt;script&gt;" in page


def test_post_without_the_form_token_is_refused(client):
    client.get("/")
    assert client.post("/", data={"message": "forged"}).status_code == 400
    assert "forged" not in client.get("/").get_data(as_text=True)


@pytest.mark.parametrize("message", ["", "   ", "x" * 201])
def test_empty_or_too_long_messages_are_refused(client, message):
    assert post(client, message).status_code == 400


def test_only_the_latest_messages_are_kept(client):
    for number in range(55):
        post(client, f"note-{number:02d}")
    page = client.get("/").get_data(as_text=True)
    assert "note-54" in page
    assert "note-04" not in page


def test_search_shows_matches_and_escapes_the_query(client):
    post(client, "deploy finished")
    post(client, "lunch")
    page = client.get("/search?q=deploy").get_data(as_text=True)
    assert "deploy finished" in page
    assert "lunch" not in page
    assert "<img" not in client.get("/search?q=<img src=x>").get_data(as_text=True)


@pytest.mark.parametrize("path", ["/", "/search?q=a", "/health", "/missing", "/static/style.css"])
def test_hardened_mode_sends_security_headers_everywhere(client, path):
    response = client.get(path)
    for header in SECURITY_HEADERS:
        assert header in response.headers, f"{header} missing on {path}"
    assert "default-src 'none'" in response.headers["Content-Security-Policy"]


def test_hardened_session_cookie_has_flags(client):
    cookie = client.get("/").headers["Set-Cookie"]
    assert "HttpOnly" in cookie
    assert "SameSite=Strict" in cookie


def test_cookie_is_secure_when_served_over_https(monkeypatch):
    monkeypatch.setenv("COOKIE_SECURE", "1")
    assert "Secure" in create_app().test_client().get("/").headers["Set-Cookie"]


def test_weak_mode_leaves_the_protections_off():
    response = create_app(hardened=False).test_client().get("/")
    assert not [h for h in SECURITY_HEADERS if h in response.headers]
    assert "HttpOnly" not in response.headers["Set-Cookie"]
    assert "SameSite" not in response.headers["Set-Cookie"]
