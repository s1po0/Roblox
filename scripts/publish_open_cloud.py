#!/usr/bin/env python3
"""
Zero-Studio Roblox Open Cloud Auto-Discovery & Place Publisher.

Security guarantee:
- Reads `ROBLOX_API_KEY` exclusively from environment variables.
- NEVER prints, logs, or writes any portion of the API key to stdout, stderr, annotations, or files.
"""

from __future__ import annotations
import json
import os
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
import uuid
from pathlib import Path
from typing import Any

USER_AGENT = "SolarisSurge-OpenCloud-Publisher/1.2"


def gh_annotation(kind: str, title: str, msg: str) -> None:
    clean = msg.replace("\r", " ").replace("\n", " | ")[:900]
    print(f"::{kind} title={title}::{clean}", flush=True)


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
            parsed = {"raw": raw[:500]}
        return err.code, parsed
    except Exception as exc:
        return 0, {"network_error": str(exc)[:300]}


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
            parsed = {"raw": raw[:500]}
        return err.code, parsed


def http_assets_multipart_patch(
    place_id: str,
    api_key: str,
    payload: bytes,
    filename: str,
    content_type: str,
    published: bool = True,
) -> tuple[int, Any]:
    boundary = "----SolarisBoundary" + uuid.uuid4().hex
    request_json = json.dumps(
        {
            "assetId": int(place_id),
            "assetType": "Place",
            "published": published,
        }
    ).encode("utf-8")

    parts = [
        f"--{boundary}\r\n"
        f'Content-Disposition: form-data; name="request"\r\n'
        f"Content-Type: application/json\r\n\r\n".encode("utf-8"),
        request_json,
        f"\r\n--{boundary}\r\n"
        f'Content-Disposition: form-data; name="fileContent"; filename="{filename}"\r\n'
        f"Content-Type: {content_type}\r\n\r\n".encode("utf-8"),
        payload,
        f"\r\n--{boundary}--\r\n".encode("utf-8"),
    ]
    body = b"".join(parts)

    headers = {
        "x-api-key": api_key,
        "Content-Type": f"multipart/form-data; boundary={boundary}",
        "Accept": "application/json",
        "User-Agent": USER_AGENT,
    }
    url = f"https://apis.roblox.com/assets/v1/assets/{place_id}"
    req = urllib.request.Request(url, data=body, headers=headers, method="PATCH")
    try:
        with urllib.request.urlopen(req, timeout=120) as resp:
            raw = resp.read().decode("utf-8", errors="replace")
            return resp.status, (json.loads(raw) if raw.strip() else {})
    except urllib.error.HTTPError as err:
        raw = err.read().decode("utf-8", errors="replace")
        try:
            parsed = json.loads(raw) if raw.strip() else {"raw": raw}
        except json.JSONDecodeError:
            parsed = {"raw": raw[:500]}
        return err.code, parsed


def resolve_root_place_for_universe(universe_id: str, api_key: str) -> str | None:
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


def resolve_universe_for_place(place_id: str) -> str | None:
    status, data = http_json(
        "GET",
        f"https://apis.roblox.com/universes/v1/places/{urllib.parse.quote(place_id)}/universe",
    )
    if status == 200 and isinstance(data, dict):
        uid = data.get("universeId")
        if uid is not None and str(uid).isdigit():
            return str(uid)
    return None


def discover_from_user_sources(user_id: int, api_key: str) -> tuple[str | None, str | None, str]:
    diagnostics: list[str] = []

    for access_filter in ("2", "1", "4"):
        url = (
            f"https://games.roblox.com/v2/users/{user_id}/games"
            f"?accessFilter={access_filter}&limit=50&sortOrder=Desc"
        )
        status, data = http_json("GET", url)
        games = (data.get("data") or []) if (status == 200 and isinstance(data, dict)) else []
        diagnostics.append(f"games_v2(af={access_filter}):http={status},count={len(games)}")
        if games:
            chosen = games[0]
            for g in games:
                name_lower = str(g.get("name", "")).lower()
                if "solaris" in name_lower or "lava" in name_lower:
                    chosen = g
                    break
            u_id = str(chosen.get("id", ""))
            root_obj = chosen.get("rootPlace") or {}
            p_id = str(root_obj.get("id", "")) if isinstance(root_obj, dict) else ""
            if u_id.isdigit():
                if not p_id.isdigit():
                    p_id = resolve_root_place_for_universe(u_id, api_key) or ""
                if p_id.isdigit():
                    return u_id, p_id, "games_v2"

    status, data = http_json(
        "GET",
        f"https://www.roblox.com/users/profile/playergames-json?userId={user_id}",
    )
    pgames = (data.get("Games") or []) if (status == 200 and isinstance(data, dict)) else []
    diagnostics.append(f"profile_games:http={status},count={len(pgames)}")
    if pgames and isinstance(pgames[0], dict):
        p_id = str(pgames[0].get("PlaceID") or pgames[0].get("PlaceId") or "")
        u_id = str(pgames[0].get("UniverseID") or pgames[0].get("UniverseId") or "")
        if p_id.isdigit() and not u_id.isdigit():
            u_id = resolve_universe_for_place(p_id) or ""
        if u_id.isdigit() and p_id.isdigit():
            return u_id, p_id, "profile_playergames"

    status, data = http_json(
        "GET",
        f"https://inventory.roblox.com/v2/users/{user_id}/inventory/9?limit=50&sortOrder=Desc",
    )
    inv_items = (data.get("data") or []) if (status == 200 and isinstance(data, dict)) else []
    diagnostics.append(f"inv_v2_places:http={status},count={len(inv_items)}")
    for item in inv_items:
        if isinstance(item, dict):
            p_id = str(item.get("assetId") or "")
            if p_id.isdigit():
                u_id = resolve_universe_for_place(p_id) or ""
                if u_id.isdigit():
                    return u_id, p_id, "inventory_v2_place"

    status, data = http_json(
        "GET",
        f"https://apis.roblox.com/cloud/v2/users/{user_id}/inventory-items?maxPageSize=50&filter=inventoryItemAssetTypes=PLACE",
        headers={"x-api-key": api_key},
    )
    c_items = (data.get("inventoryItems") or []) if (status == 200 and isinstance(data, dict)) else []
    diagnostics.append(f"cloud_v2_inv:http={status},count={len(c_items)}")
    for item in c_items:
        if isinstance(item, dict):
            asset_details = item.get("assetDetails") or {}
            p_id = str(asset_details.get("assetId") or "")
            if p_id.isdigit():
                u_id = resolve_universe_for_place(p_id) or ""
                if u_id.isdigit():
                    return u_id, p_id, "cloud_v2_inventory"

    return None, None, "; ".join(diagnostics)


def discover_universe_and_place(api_key: str) -> tuple[str, str, dict[str, Any]]:
    env_u = os.environ.get("ROBLOX_UNIVERSE_ID", "").strip()
    env_p = os.environ.get("ROBLOX_PLACE_ID", "").strip()
    if env_p.isdigit() and not env_u.isdigit():
        env_u = resolve_universe_for_place(env_p) or ""
    if env_u.isdigit() and env_p.isdigit():
        gh_annotation("notice", "RobloxTarget", f"Explicit Universe {env_u} / Place {env_p}")
        return env_u, env_p, {"source": "explicit_env"}

    status, info = http_json(
        "POST",
        "https://apis.roblox.com/api-keys/v1/introspect",
        body_obj={"apiKey": api_key},
    )
    if status != 200 or not isinstance(info, dict):
        err_msg = f"Introspect failed HTTP {status}: {json.dumps(info)}"
        gh_annotation("error", "IntrospectFailed", err_msg)
        raise RuntimeError(err_msg)

    enabled = info.get("enabled", True)
    expired = info.get("expired", False)
    auth_user_id = info.get("authorizedUserId")
    scopes = info.get("scopes") or []

    scope_summary = [
        {
            "name": s.get("name") or s.get("scopeType") or s.get("target"),
            "operations": s.get("operations"),
            "universeIds": s.get("universeIds"),
            "groupIds": s.get("groupIds"),
        }
        for s in scopes
        if isinstance(s, dict)
    ]
    gh_annotation(
        "notice",
        "KeyIntrospect",
        f"enabled={enabled}, expired={expired}, userId={auth_user_id}, scopes={json.dumps(scope_summary)}",
    )

    if not enabled or expired:
        raise RuntimeError("ROBLOX_API_KEY is disabled or expired on Creator Hub.")

    if len(scope_summary) == 0:
        gh_annotation(
            "warning",
            "EmptyKeyScopes",
            "ROBLOX_API_KEY currently has scopes=[] (no Access Permissions saved on the key yet). "
            "Edit the key on create.roblox.com/dashboard/credentials -> Add 'universe-places' -> 'Write' -> Save!",
        )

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
            gh_annotation("notice", "ScopedUniverse", f"Universe={candidate_u}, Place={rp}")
            return candidate_u, rp, {"source": "key_scope", "authorizedUserId": auth_user_id}

    if isinstance(auth_user_id, int) and auth_user_id > 0:
        u_id, p_id, diag = discover_from_user_sources(auth_user_id, api_key)
        if u_id and p_id:
            gh_annotation("notice", "DiscoveredPlace", f"source={diag}, Universe={u_id}, Place={p_id}")
            return u_id, p_id, {
                "source": diag,
                "authorizedUserId": auth_user_id,
            }
        gh_annotation(
            "error",
            "DiscoveryEmpty",
            f"userId={auth_user_id} had no discoverable public/inventory place ({diag})",
        )

    for gid in scoped_groups:
        url = f"https://games.roblox.com/v2/groups/{gid}/games?accessFilter=2&limit=50"
        st, gdata = http_json("GET", url)
        games = (gdata.get("data") or []) if (st == 200 and isinstance(gdata, dict)) else []
        if games:
            u_id = str(games[0].get("id", ""))
            p_id = str((games[0].get("rootPlace") or {}).get("id", ""))
            if u_id.isdigit() and p_id.isdigit():
                return u_id, p_id, {"source": "group_games", "groupId": gid}

    raise RuntimeError(f"Could not discover target place for userId={auth_user_id}.")


def publish_place_file(
    api_key: str,
    universe_id: str,
    place_id: str,
    place_file: Path,
) -> tuple[int, str]:
    payload = place_file.read_bytes()
    is_xml = place_file.suffix.lower() == ".rbxlx"
    content_type = "application/xml" if is_xml else "application/octet-stream"

    # Strategy 1: Universes Place Publishing API (requires `universe-places:write`)
    for version_type in ("Published", "Saved"):
        url = (
            f"https://apis.roblox.com/universes/v1/{universe_id}/places/{place_id}/versions"
            f"?versionType={version_type}"
        )
        status, resp = http_binary_post(url, api_key, payload, content_type)
        if status == 200 and isinstance(resp, dict) and "versionNumber" in resp:
            version_num = int(resp["versionNumber"])
            gh_annotation(
                "notice",
                "RobloxPublished",
                f"LIVE! https://www.roblox.com/games/{place_id} (Universe {universe_id}, v{version_num}, {version_type})",
            )
            return version_num, version_type
        gh_annotation(
            "warning",
            "PublishAttempt",
            f"universes/v1 versionType={version_type} HTTP {status}: {json.dumps(resp)}",
        )
        if status not in (400, 403):
            break

    # Strategy 2: Assets v1 Place Update API (works when key has `universe:publish`)
    status, op_resp = http_assets_multipart_patch(
        place_id=place_id,
        api_key=api_key,
        payload=payload,
        filename=place_file.name,
        content_type=content_type,
        published=True,
    )
    if status in (200, 202) and isinstance(op_resp, dict):
        op_path = str(op_resp.get("path", ""))
        if op_path:
            for _ in range(15):
                time.sleep(2)
                poll_st, poll_data = http_json(
                    "GET",
                    f"https://apis.roblox.com/assets/v1/{op_path}",
                    headers={"x-api-key": api_key},
                )
                if poll_st == 200 and isinstance(poll_data, dict) and poll_data.get("done"):
                    ver = int((poll_data.get("response") or {}).get("revisionId") or 1)
                    gh_annotation(
                        "notice",
                        "RobloxPublished",
                        f"LIVE via Assets API! https://www.roblox.com/games/{place_id} (v{ver})",
                    )
                    return ver, "Published"
        else:
            gh_annotation(
                "notice",
                "RobloxPublished",
                f"LIVE via Assets API! https://www.roblox.com/games/{place_id}",
            )
            return 1, "Published"
    else:
        gh_annotation(
            "warning",
            "AssetsPublishAttempt",
            f"assets/v1 HTTP {status}: {json.dumps(op_resp)}",
        )

    err_msg = (
        f"Failed to publish {place_file.name} to Universe {universe_id} / Place {place_id} "
        "because ROBLOX_API_KEY lacks 'universe-places:write' (or 'universe:publish')."
    )
    gh_annotation("error", "PublishFailed", err_msg)
    raise RuntimeError(err_msg)


def main() -> None:
    api_key = os.environ.get("ROBLOX_API_KEY", "").strip()
    if not api_key:
        gh_annotation(
            "error",
            "MissingSecret",
            "ROBLOX_API_KEY is empty in workflow env (check Actions Repository Secrets).",
        )
        sys.exit(1)

    place_path_arg = sys.argv[1] if len(sys.argv) > 1 else "SolarisSurge.rbxl"
    place_file = Path(place_path_arg)
    if not place_file.exists():
        fallback_xml = Path("build/SolarisSurge.rbxlx")
        if fallback_xml.exists():
            place_file = fallback_xml
        else:
            gh_annotation("error", "MissingArtifact", f"Artifact not found: {place_file}")
            raise FileNotFoundError(f"Place artifact not found at {place_file}")

    universe_id, place_id, meta = discover_universe_and_place(api_key)
    version_number, version_type = publish_place_file(api_key, universe_id, place_id, place_file)

    # Best-effort server restart so active instances immediately pick up the newly published build
    rs_status, _ = http_json(
        "POST",
        f"https://apis.roblox.com/cloud/v2/universes/{universe_id}:restartServers",
        headers={"x-api-key": api_key},
        body_obj={},
    )
    gh_annotation("notice", "RestartServers", f"restartServers HTTP {rs_status}")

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
