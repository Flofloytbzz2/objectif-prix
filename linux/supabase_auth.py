#!/usr/bin/env python3
"""Supabase OAuth for ObjectifPrix Linux (Google and Discord only).

Uses the system browser and a loopback callback. Tokens are stored in a
0600-permission file under ~/.config/objectif-prix.
"""

from __future__ import annotations

import base64
import hashlib
import html
import json
import os
import secrets
import threading
import time
import urllib.error
import urllib.parse
import urllib.request
import webbrowser
from http.server import BaseHTTPRequestHandler, HTTPServer
from pathlib import Path
from typing import Any

SUPABASE_URL = os.environ.get(
    "OBJECTIFPRIX_SUPABASE_URL",
    "https://hdznumbhecftilkjtlqw.supabase.co",
).rstrip("/")
SUPABASE_KEY = os.environ.get(
    "OBJECTIFPRIX_SUPABASE_KEY",
    "sb_publishable_wRHIur-6OqVgC8evpU3pBw_iYpmLvGP",
)
CALLBACK_HOST = "127.0.0.1"
CALLBACK_PORT = 8765
CALLBACK_PATH = "/auth/callback"
SESSION_FILE = Path.home() / ".config" / "objectif-prix" / "supabase-session.json"
ALLOWED_PROVIDERS = {"google", "discord"}


def _b64url(data: bytes) -> str:
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode("ascii")


def _json_request(
    method: str,
    url: str,
    *,
    body: dict[str, Any] | None = None,
    access_token: str | None = None,
    timeout: int = 25,
) -> dict[str, Any]:
    payload = json.dumps(body).encode("utf-8") if body is not None else None
    headers = {
        "apikey": SUPABASE_KEY,
        "Accept": "application/json",
        "Content-Type": "application/json",
        "User-Agent": "ObjectifPrix-Linux",
    }
    if access_token:
        headers["Authorization"] = "Bearer " + access_token
    request = urllib.request.Request(url, data=payload, method=method, headers=headers)
    try:
        with urllib.request.urlopen(request, timeout=timeout) as response:
            raw = response.read().decode("utf-8")
    except urllib.error.HTTPError as exc:
        try:
            detail = exc.read().decode("utf-8", errors="replace")
            parsed = json.loads(detail) if detail else {}
            message = parsed.get("msg") or parsed.get("message") or parsed.get("error_description") or parsed.get("error") or detail
        except (ValueError, AttributeError):
            message = "Erreur HTTP " + str(exc.code)
        raise RuntimeError(f"Supabase ({exc.code}) : {message}") from exc
    except urllib.error.URLError as exc:
        raise RuntimeError(f"Connexion à Supabase impossible : {exc.reason}") from exc
    if not raw:
        return {}
    try:
        result = json.loads(raw)
    except ValueError as exc:
        raise RuntimeError("Réponse Supabase illisible.") from exc
    return result if isinstance(result, dict) else {"data": result}


class _CallbackHandler(BaseHTTPRequestHandler):
    result: dict[str, str] = {}
    received = threading.Event()
    expected_state = ""

    def do_GET(self) -> None:  # noqa: N802
        parsed = urllib.parse.urlparse(self.path)
        if parsed.path != CALLBACK_PATH:
            self.send_error(404)
            return
        query = urllib.parse.parse_qs(parsed.query)
        returned_state = (query.get("state") or [""])[0]
        if returned_state and returned_state != self.expected_state:
            type(self).result = {"error": "État OAuth invalide. Relance la connexion."}
        elif query.get("error"):
            type(self).result = {
                "error": (query.get("error_description") or query["error"])[0]
            }
        else:
            code = (query.get("code") or [""])[0]
            type(self).result = {"code": code} if code else {"error": "Code OAuth manquant."}
        self.received.set()
        message = self.result.get("error") or "Connexion reçue. Tu peux fermer cette fenêtre et revenir dans ObjectifPrix."
        page = (
            "<!doctype html><html lang='fr'><meta charset='utf-8'>"
            "<meta name='viewport' content='width=device-width,initial-scale=1'>"
            "<title>ObjectifPrix</title><body style='font:16px system-ui;background:#0a0e1a;color:#eaf0ff;"
            "display:grid;place-items:center;min-height:90vh'><main style='max-width:520px;padding:32px;"
            "background:#121829;border:1px solid #26304f;border-radius:22px;text-align:center'>"
            "<h1 style='color:#2de2b1'>ObjectifPrix</h1><p>" + html.escape(message) + "</p></main></body></html>"
        ).encode("utf-8")
        self.send_response(200)
        self.send_header("Content-Type", "text/html; charset=utf-8")
        self.send_header("Content-Length", str(len(page)))
        self.end_headers()
        self.wfile.write(page)

    def log_message(self, _format: str, *_args: Any) -> None:
        return


class SupabaseAuth:
    """Small dependency-free Supabase Auth client using OAuth PKCE."""

    def __init__(self) -> None:
        if not SUPABASE_URL.startswith("https://") or not SUPABASE_KEY:
            raise RuntimeError("La configuration Supabase est incomplète.")
        self.session_file = SESSION_FILE

    def _save_session(self, session: dict[str, Any]) -> None:
        self.session_file.parent.mkdir(parents=True, exist_ok=True)
        temporary = self.session_file.with_suffix(".tmp")
        fd = os.open(temporary, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
        with os.fdopen(fd, "w", encoding="utf-8") as handle:
            json.dump(session, handle, ensure_ascii=False)
        os.replace(temporary, self.session_file)
        try:
            os.chmod(self.session_file, 0o600)
        except OSError:
            pass

    def clear_session(self) -> None:
        try:
            self.session_file.unlink()
        except FileNotFoundError:
            pass

    def _read_session(self) -> dict[str, Any] | None:
        try:
            value = json.loads(self.session_file.read_text(encoding="utf-8"))
            return value if isinstance(value, dict) else None
        except (OSError, ValueError):
            return None

    def restore_session(self) -> dict[str, Any] | None:
        session = self._read_session()
        if not session or not session.get("refresh_token"):
            return None
        expires_at = int(session.get("expires_at") or 0)
        if expires_at <= int(time.time()) + 60:
            refreshed = _json_request(
                "POST",
                SUPABASE_URL + "/auth/v1/token?grant_type=refresh_token",
                body={"refresh_token": session["refresh_token"]},
            )
            refreshed["expires_at"] = int(time.time()) + int(refreshed.get("expires_in", 3600))
            self._save_session(refreshed)
            session = refreshed
        return session

    def sign_in(self, provider: str, timeout: int = 240) -> dict[str, Any]:
        provider = provider.lower().strip()
        if provider not in ALLOWED_PROVIDERS:
            raise ValueError("Seuls Google et Discord sont disponibles.")
        verifier = _b64url(secrets.token_bytes(48))
        challenge = _b64url(hashlib.sha256(verifier.encode("ascii")).digest())
        state = secrets.token_urlsafe(32)
        handler = type(
            "ObjectifPrixOAuthCallback",
            (_CallbackHandler,),
            {"result": {}, "received": threading.Event(), "expected_state": state},
        )
        try:
            server = HTTPServer((CALLBACK_HOST, CALLBACK_PORT), handler)
        except OSError as exc:
            raise RuntimeError(
                f"Impossible d'ouvrir le retour de connexion sur le port {CALLBACK_PORT}. "
                "Ferme une autre instance d'ObjectifPrix puis réessaie."
            ) from exc
        server.timeout = 1

        redirect_uri = f"http://{CALLBACK_HOST}:{CALLBACK_PORT}{CALLBACK_PATH}"
        params = urllib.parse.urlencode({
            "provider": provider,
            "redirect_to": redirect_uri,
            "code_challenge": challenge,
            "code_challenge_method": "s256",
            "state": state,
        })
        authorize_url = f"{SUPABASE_URL}/auth/v1/authorize?{params}"
        try:
            if not webbrowser.open(authorize_url):
                raise RuntimeError("Impossible d'ouvrir le navigateur par défaut.")
            deadline = time.monotonic() + timeout
            while not handler.received.is_set() and time.monotonic() < deadline:
                server.handle_request()
            if not handler.received.is_set():
                raise TimeoutError("La connexion a expiré. Réessaie.")
            if handler.result.get("error"):
                raise RuntimeError(handler.result["error"])
            token_url = SUPABASE_URL + "/auth/v1/token?grant_type=pkce"
            session = _json_request(
                "POST",
                token_url,
                body={"auth_code": handler.result["code"], "code_verifier": verifier},
            )
            if not session.get("access_token") or not session.get("refresh_token"):
                raise RuntimeError("Supabase n'a pas renvoyé de session valide.")
            session["expires_at"] = int(time.time()) + int(session.get("expires_in", 3600))
            self._save_session(session)
            return session
        finally:
            server.server_close()

    def sign_out(self) -> None:
        session = self.restore_session()
        if session and session.get("access_token"):
            try:
                _json_request(
                    "POST",
                    SUPABASE_URL + "/auth/v1/logout",
                    access_token=session["access_token"],
                )
            finally:
                self.clear_session()
        else:
            self.clear_session()
