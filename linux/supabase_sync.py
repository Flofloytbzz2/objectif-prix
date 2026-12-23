#!/usr/bin/env python3
"""Per-goal Supabase REST synchronization for ObjectifPrix Linux."""

from __future__ import annotations

import json
import os
import urllib.error
import urllib.parse
import urllib.request
from datetime import datetime, timezone
from typing import Any

from supabase_auth import SUPABASE_KEY, SUPABASE_URL


def _request(
    method: str,
    url: str,
    *,
    access_token: str,
    body: Any = None,
    prefer: str | None = None,
) -> Any:
    payload = json.dumps(body, ensure_ascii=False).encode("utf-8") if body is not None else None
    headers = {
        "apikey": SUPABASE_KEY,
        "Authorization": "Bearer " + access_token,
        "Accept": "application/json",
        "Content-Type": "application/json",
        "User-Agent": "ObjectifPrix-Linux",
        "Accept-Profile": "public",
        "Content-Profile": "public",
    }
    if prefer:
        headers["Prefer"] = prefer
    req = urllib.request.Request(url, data=payload, method=method, headers=headers)
    try:
        with urllib.request.urlopen(req, timeout=30) as response:
            raw = response.read().decode("utf-8")
    except urllib.error.HTTPError as exc:
        detail = exc.read().decode("utf-8", errors="replace")
        try:
            parsed = json.loads(detail) if detail else {}
            code = parsed.get("code") or ""
            message = parsed.get("message") or parsed.get("details") or parsed.get("hint") or detail
        except (ValueError, AttributeError):
            code = ""
            message = detail or f"Erreur HTTP {exc.code}"

        if exc.code == 404 and code == "PGRST205":
            message = (
                "Supabase ne trouve pas public.goal_records dans son schéma API. "
                "La table est absente ou le cache du schéma n'est pas à jour. "
                "Vérifie la table dans Supabase puis recharge le schéma API."
            )
        elif exc.code == 404 and not message:
            message = "La route REST demandée est introuvable."

        endpoint = urllib.parse.urlsplit(url)
        safe_path = endpoint.path
        raise RuntimeError(
            f"Synchronisation Supabase ({exc.code}, {safe_path})"
            + (f" [{code}]" if code else "")
            + f" : {message}"
        ) from exc
    except urllib.error.URLError as exc:
        raise RuntimeError(f"Connexion à Supabase impossible : {exc.reason}") from exc
    if not raw:
        return []
    return json.loads(raw)


class SupabaseSync:
    """Stores one row per goal; RLS isolates every user's rows."""

    table_url = SUPABASE_URL + "/rest/v1/goal_records"

    def __init__(self, session: dict[str, Any]) -> None:
        user = session.get("user") or {}
        self.user_id = user.get("id")
        self.access_token = session.get("access_token")
        if not self.user_id or not self.access_token:
            raise RuntimeError("Session Supabase invalide. Reconnecte-toi.")

    def pull_goals(self) -> list[dict[str, Any]]:
        query = urllib.parse.urlencode({
            "select": "goal_id,payload,updated_at,deleted",
            "user_id": "eq." + self.user_id,
            "order": "updated_at.asc",
        })
        rows = _request(
            "GET",
            self.table_url + "?" + query,
            access_token=self.access_token,
        )
        result = []
        for row in rows if isinstance(rows, list) else []:
            payload = row.get("payload")
            if not isinstance(payload, dict):
                continue
            goal = dict(payload)
            goal.setdefault("id", row.get("goal_id"))
            goal["deleted"] = bool(row.get("deleted", goal.get("deleted", False)))
            if row.get("updated_at"):
                goal["updatedAt"] = row["updated_at"]
            result.append(goal)
        return result

    def push_goals(self, goals: list[dict[str, Any]]) -> None:
        rows = []
        for goal in goals:
            goal_id = str(goal.get("id") or "").strip()
            if not goal_id:
                continue
            updated_at = goal.get("updatedAt") or datetime.now(timezone.utc).isoformat()
            payload = dict(goal)
            rows.append({
                "user_id": self.user_id,
                "goal_id": goal_id,
                "payload": payload,
                "updated_at": updated_at,
                "deleted": bool(goal.get("deleted", False)),
            })
        if not rows:
            return
        query = urllib.parse.urlencode({"on_conflict": "user_id,goal_id"})
        _request(
            "POST",
            self.table_url + "?" + query,
            access_token=self.access_token,
            body=rows,
            prefer="resolution=merge-duplicates,return=minimal",
        )
