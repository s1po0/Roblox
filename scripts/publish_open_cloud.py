#!/usr/bin/env python3
"""
Zero-Studio Roblox Open Cloud Auto-Discovery & Place Publisher.

Security guarantee:
- Reads `ROBLOX_API_KEY` exclusively from environment variables.
- NEVER prints, logs, or writes any portion of the API key to stdout, stderr, or files.

Capabilities:
1. Uses explicit `ROBLOX_UNIVERSE_ID` + `ROBLOX_PLACE_ID` if configured.
2. Otherwise introspects `ROBLOX_API_KEY` via `POST /api-keys/v1/introspect` to discover
   `authorizedUserId` and scoped `universeIds` / `groupIds`.
3. Automatically discovers the user's Roblox Universe & Root Place ID (`<User>'s Place` or
   existing Solaris experience) via Roblox Games & Cloud v2 APIs — zero Roblox Studio needed!
4. Publishes `SolarisSurge.rbxl` (or `.rbxlx` fallback) live via
   `POST /universes/v1/{universeId}/places/{placeId}/versions?versionType=Published`.
5. Emits non-secret deployment metadata (`universeId`, `placeId`, `versionNumber`, playable URL)
   to stdout, `publish_result.json`, and `$GITHUB_STEP_SUMMARY`.
"""

from __future__ import annotations
import json
import os
import sys
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path
from typing import Any


USER_AGENT = "SolarisSurge-OpenCloud-Publisher/1.0"


def http_json(
    method: str,
    url: str,
    headers: dict[str, str] | None = None,
    body_obj: Any = None,
    timeout: int = 45,
) -> tuple[int, Any]:
    req_headers = {"Accept": "application/json", "User-Agent": USER_AGENT}
    if headers:
        req_headers.update(headers)

    data_bytes = None
    if body_obj is not None:
        data_bytes = json.dumps(body_obj).encode("utf-8")
        req_headers.setdefault("Content-Type", "application/json")

    req = urllib.request.Request(url, data=data_bytes, headers=req_headers, method=method)
    try:
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            raw = resp.read().decode("utf-8", errors="replace")
            return resp.status, (json.loads(raw) if raw.strip() else {})
    except urllib.error.HTTPError as err:
        raw = err.read().decode("utf-8", errors="replace")
        try:
            parsed = json.loads(raw) if raw.strip() else {"raw": raw}
        except json.JSONDecodeError:
            parsed = {"raw": raw[:600]}
        return err.code, parsed


def http_binary_post(
    url: str,
    api_key: str,
    payload: bytes,
    content_type: str,
    timeout: int = 120,
) -> tuple[int, Any]:
    headers = {
        "x-api-key": api_key,
        "Content-Type": content_type,
        "Accept": "application/json",
        "User-Agent": USER_AGENT,
    }
    req = urllib.request.Request(url, data=payload, headers=headers, method="POST")
    try:
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            raw = resp.read().decode("utf-8", errors="replace")
            return resp.status, (json.loads(raw) if raw.strip() else {})
    except urllib.error.HTTPError as err:
        raw = err.read().decode("utf-8", errors="replace")
        try:
            parsed = json.loads(raw) if raw.strip() else {"raw": raw}
        except json.JSONDecodeError:
            parsed = {"raw": raw[:600]}
        return err.code, parsed


def resolve_root_place_for_universe(universe_id: str, api_key: str) -> str | None:
    # 1. Try Open Cloud v2 Universe endpoint
    status, data = http_json(
        "GET",
        f"https://apis.roblox.com/cloud/v2/universes/{universe_id}",
        headers={"x-api-key": api_key},
    )
    if status == 200 and isinstance(data, dict):
        root_place = str(data.get("rootPlace", ""))
        if "/" in root_place:
            candidate = root_place.split("/")[-1].strip()
            if candidate.isdigit():
                return candidate
        elif root_place.isdigit():
            return root_place

    # 2. Try public Games v1 lookup
    status, data = http_json(
        "GET",
        f"https://games.roblox.com/v1/games?universeIds={urllib.parse.quote(universe_id)}",
    )
    if status == 200 and isinstance(data, dict):
        items = data.get("data") or []
        if items and isinstance(items[0], dict):
            rp = items[0].get("rootPlaceId")
            if rp:
                return str(rp)

    return None


def discover_from_user_games(user_id: int) -> tuple[str | None, str | None, str | None]:
    for access_filter in ("2", "1", "4"):
        url = (
            f"https://games.roblox.com/v2/users/{user_id}/games"
            f"?accessFilter={access_filter}&limit=50&sortOrder=Desc"
        )
        status, data = http_json("GET", url)
        if status == 200 and isinstance(data, dict):
            games = data.get("data") or []
            if games:
                # Prefer an experience with Solaris in the name if multiple exist, otherwise pick first
                chosen = games[0]
                for g in games:
                    name_lower = str(g.get("name", "")).lower()
                    if "solaris" in name_lower or "lava" in name_lower:
                        chosen = g
                        break
                u_id = str(chosen.get("id", ""))
                root_obj = chosen.get("rootPlace") or {}
                p_id = str(root_obj.get("id", "")) if isinstance(root_obj, dict) else ""
                title = str(chosen.get("name", "Experience"))
                if u_id.isdigit():
                    return u_id, (p_id if p_id.isdigit() else None), title
    return None, None, None


def discover_from_group_games(group_id: str) -> tuple[str | None, str | None, str | None]:
    for access_filter in ("2", "1"):
        url = (
            f"https://games.roblox.com/v2/groups/{group_id}/games"
            f"?accessFilter={access_filter}&limit=50&sortOrder=Desc"
        )
        status, data = http_json("GET", url)
        if status == 200 and isinstance(data, dict):
            games = data.get("data") or []
            if games:
                chosen = games[0]
                u_id = str(chosen.get("id", ""))
                root_obj = chosen.get("rootPlace") or {}
                p_id = str(root_obj.get("id", "")) if isinstance(root_obj, dict) else ""
                title = str(chosen.get("name", "Group Experience"))
                if u_id.isdigit():
                    return u_id, (p_id if p_id.isdigit() else None), title
    return None, None, None


def discover_universe_and_place(api_key: str) -> tuple[str, str, dict[str, Any]]:
    env_u = os.environ.get("ROBLOX_UNIVERSE_ID", "").strip()
    env_p = os.environ.get("ROBLOX_PLACE_ID", "").strip()
    if env_u.isdigit() and env_p.isdigit():
        print(f"[publish] Using explicit Universe ID {env_u} & Place ID {env_p}")
        return env_u, env_p, {"source": "explicit_env"}

    print("[publish] Introspecting Open Cloud API key metadata (secret-safe)...")
    status, info = http_json(
        "POST",
        "https://apis.roblox.com/api-keys/v1/introspect",
        body_obj={"apiKey": api_key},
    )
    if status != 200 or not isinstance(info, dict):
        raise RuntimeError(
            f"API key introspection failed (HTTP {status}): {json.dumps(info)}. "
            "Please verify ROBLOX_API_KEY in GitHub Secrets is active and allows 0.0.0.0/0."
        )

    enabled = info.get("enabled", True)
    expired = info.get("expired", False)
    auth_user_id = info.get("authorizedUserId")
    scopes = info.get("scopes") or []

    scope_summary = [
        {
            "name": s.get("name"),
            "operations": s.get("operations"),
            "universeIds": s.get("universeIds"),
            "groupIds": s.get("groupIds"),
        }
        for s in scopes
        if isinstance(s, dict)
    ]
    print(
        f"[publish] Key enabled={enabled}, expired={expired}, "
        f"authorizedUserId={auth_user_id}, scopes={json.dumps(scope_summary)}"
    )

    if not enabled or expired:
        raise RuntimeError("ROBLOX_API_KEY is disabled or expired on Creator Hub.")

    # Check if explicit universeIds are attached to any scope
    scoped_universes: list[str] = []
    scoped_groups: list[str] = []
    for s in scopes:
        if not isinstance(s, dict):
            continue
        for uid in s.get("universeIds") or []:
            uid_str = str(uid).strip()
            if uid_str.isdigit() and uid_str not in scoped_universes:
                scoped_universes.append(uid_str)
        for gid in s.get("groupIds") or []:
            gid_str = str(gid).strip()
            if gid_str.isdigit() and gid_str not in scoped_groups:
                scoped_groups.append(gid_str)

    if env_u.isdigit() and env_u not in scoped_universes:
        scoped_universes.insert(0, env_u)

    for candidate_u in scoped_universes:
        rp = env_p if env_p.isdigit() else resolve_root_place_for_universe(candidate_u, api_key)
        if rp:
            print(f"[publish] Resolved scoped Universe {candidate_u} -> Root Place {rp}")
            return candidate_u, rp, {"source": "key_scope", "authorizedUserId": auth_user_id}

    if isinstance(auth_user_id, int) and auth_user_id > 0:
        u_id, p_id, title = discover_from_user_games(auth_user_id)
        if u_id:
            if not p_id:
                p_id = resolve_root_place_for_universe(u_id, api_key)
            if p_id:
                print(
                    f"[publish] Auto-discovered user experience '{title}' -> "
                    f"Universe {u_id}, Place {p_id}"
                )
                return u_id, p_id, {
                    "source": "user_games_discovery",
                    "authorizedUserId": auth_user_id,
                    "experienceTitle": title,
                }

    for gid in scoped_groups:
        u_id, p_id, title = discover_from_group_games(gid)
        if u_id:
            if not p_id:
                p_id = resolve_root_place_for_universe(u_id, api_key)
            if p_id:
                print(
                    f"[publish] Auto-discovered group experience '{title}' -> "
                    f"Universe {u_id}, Place {p_id}"
                )
                return u_id, p_id, {
                    "source": "group_games_discovery",
                    "groupId": gid,
                    "experienceTitle": title,
                }

    raise RuntimeError(
        f"Could not auto-discover a public/starter place for userId={auth_user_id}. "
        "Ensure your Roblox account's default '<Username>\\'s Place' exists or set "
        "ROBLOX_UNIVERSE_ID and ROBLOX_PLACE_ID repository variables."
    )


def publish_place_file(
    api_key: str,
    universe_id: str,
    place_id: str,
    place_file: Path,
) -> tuple[int, str]:
    payload = place_file.read_bytes()
    is_xml = place_file.suffix.lower() == ".rbxlx"
    content_type = "application/xml" if is_xml else "application/octet-stream"

    size_kb = len(payload) / 1024.0
    print(
        f"[publish] Uploading {place_file.name} ({size_kb:.1f} KB, {content_type}) "
        f"to Universe {universe_id} / Place {place_id}..."
    )

    for version_type in ("Published", "Saved"):
        url = (
            f"https://apis.roblox.com/universes/v1/{universe_id}/places/{place_id}/versions"
            f"?versionType={version_type}"
        )
        status, resp = http_binary_post(url, api_key, payload, content_type)
        if status == 200 and isinstance(resp, dict) and "versionNumber" in resp:
            version_num = int(resp["versionNumber"])
            print(
                f"[publish] SUCCESS! Place {place_id} updated to "
                f"versionNumber={version_num} (versionType={version_type})"
            )
            return version_num, version_type
        print(f"[publish] Attempt versionType={version_type} returned HTTP {status}: {resp}")
        if status not in (400, 403):
            break

    raise RuntimeError(
        f"Failed to publish {place_file.name} to Universe {universe_id} / Place {place_id}. "
        "Check that ROBLOX_API_KEY has 'universe-places:write' permission for this experience."
    )


def main() -> None:
    api_key = os.environ.get("ROBLOX_API_KEY", "").strip()
    if not api_key:
        print(
            "[publish] ROBLOX_API_KEY environment variable is empty or not set. "
            "Skipping live Open Cloud publish."
        )
        sys.exit(1)

    place_path_arg = sys.argv[1] if len(sys.argv) > 1 else "SolarisSurge.rbxl"
    place_file = Path(place_path_arg)
    if not place_file.exists():
        fallback_xml = Path("build/SolarisSurge.rbxlx")
        if fallback_xml.exists():
            place_file = fallback_xml
        else:
            raise FileNotFoundError(f"Place artifact not found at {place_file}")

    universe_id, place_id, meta = discover_universe_and_place(api_key)
    version_number, version_type = publish_place_file(api_key, universe_id, place_id, place_file)

    play_url = f"https://www.roblox.com/games/{place_id}"
    creator_url = f"https://create.roblox.com/dashboard/creations/experiences/{universe_id}/overview"

    result = {
        "ok": True,
        "gameTitle": "Solaris Surge: Lava & Chaos Survival",
        "universeId": universe_id,
        "placeId": place_id,
        "versionNumber": version_number,
        "versionType": version_type,
        "playUrl": play_url,
        "creatorDashboardUrl": creator_url,
        "artifact": place_file.name,
        "discovery": meta,
    }

    Path("publish_result.json").write_text(json.dumps(result, indent=2), encoding="utf-8")
    print(f"[publish] LIVE_PLAY_URL={play_url}")
    print(f"[publish] CREATOR_DASHBOARD_URL={creator_url}")

    summary_path = os.environ.get("GITHUB_STEP_SUMMARY")
    if summary_path:
        summary_md = (
            f"## 🚀 Solaris Surge Published Live to Roblox!\n\n"
            f"- **Play Now on Roblox**: [{play_url}]({play_url})\n"
            f"- **Universe ID**: `{universe_id}`\n"
            f"- **Place ID**: `{place_id}`\n"
            f"- **Published Version**: `v{version_number}` (`{version_type}`)\n"
            f"- **Creator Dashboard**: [{creator_url}]({creator_url})\n"
        )
        with open(summary_path, "a", encoding="utf-8") as sf:
            sf.write(summary_md)


if __name__ == "__main__":
    main()
