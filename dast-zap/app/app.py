"""A tiny feedback board, used as the target of the ZAP attack test."""
import os
import secrets
from collections import deque

from flask import Flask, abort, redirect, render_template, request, session, url_for

MAX_LENGTH = 200
KEEP_MESSAGES = 50

SECURITY_HEADERS = {
    # Nothing loads unless it is listed here: no scripts at all, styles only from this site.
    "Content-Security-Policy": "default-src 'none'; style-src 'self'; form-action 'self'; "
                               "frame-ancestors 'none'; base-uri 'none'",
    "X-Frame-Options": "DENY",
    "X-Content-Type-Options": "nosniff",
    "Referrer-Policy": "no-referrer",
    "Permissions-Policy": "camera=(), geolocation=(), microphone=()",
    "Cross-Origin-Opener-Policy": "same-origin",
    "Cross-Origin-Embedder-Policy": "require-corp",
    "Cross-Origin-Resource-Policy": "same-origin",
    "Cache-Control": "no-store",
}


def create_app(hardened=True):
    """hardened=False drops the headers and cookie flags, to show that the scan notices."""
    app = Flask(__name__)
    app.config.update(
        SECRET_KEY=os.environ.get("SECRET_KEY") or secrets.token_hex(32),
        MAX_CONTENT_LENGTH=4096,
        SESSION_COOKIE_HTTPONLY=hardened,
        SESSION_COOKIE_SAMESITE="Strict" if hardened else None,
        SESSION_COOKIE_SECURE=os.environ.get("COOKIE_SECURE") == "1",
    )
    messages = deque(maxlen=KEEP_MESSAGES)

    def page(query="", status=200):
        session.setdefault("token", secrets.token_hex(16))
        shown = [m for m in messages if query.lower() in m.lower()]
        return render_template("index.html", messages=shown, query=query,
                               token=session["token"], max_length=MAX_LENGTH), status

    @app.get("/")
    def home():
        return page()

    @app.post("/")
    def add():
        sent = request.form.get("csrf_token", "")
        if not secrets.compare_digest(sent.encode(), session.get("token", "").encode()) or not sent:
            abort(400)
        message = request.form.get("message", "").strip()
        if not 0 < len(message) <= MAX_LENGTH:
            abort(400)
        messages.append(message)
        return redirect(url_for("home"))

    @app.get("/search")
    def search():
        return page(request.args.get("q", "")[:MAX_LENGTH])

    @app.get("/health")
    def health():
        return {"status": "ok"}

    if hardened:
        @app.after_request
        def add_security_headers(response):
            response.headers.update(SECURITY_HEADERS)
            return response

    return app


if __name__ == "__main__":
    from waitress import serve

    # ident="" stops the server from announcing its name and version.
    serve(create_app(hardened=os.environ.get("HARDENED", "1") != "0"),
          host=os.environ.get("HOST", "127.0.0.1"), port=int(os.environ.get("PORT", "5000")),
          ident="")
