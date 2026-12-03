#!/usr/bin/env python3
"""
Deterministic standalone Roblox XML Place builder (`VelvetMidnight.rbxlx`).
Packages the entire `src/` Luau architecture into a valid `<roblox version="4">`
place file and verifies XML well-formedness.
"""

from __future__ import annotations
import sys
import uuid
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def cdata_wrap(text: str) -> str:
    safe = text.replace("]]>", "]]]]><![CDATA[>")
    return f"<![CDATA[{safe}]]>"


def new_ref() -> str:
    return "RBX" + uuid.uuid4().hex.upper()


def xml_escape_attr(text: str) -> str:
    return (
        text.replace("&", "&amp;")
        .replace("<", "&lt;")
        .replace(">", "&gt;")
        .replace('"', "&quot;")
    )


def render_script_item(class_name: str, name: str, source: str, children_xml: str = "") -> str:
    disabled_prop = ""
    if class_name in ("Script", "LocalScript"):
        disabled_prop = '<bool name="Disabled">false</bool>'
    return f"""
    <Item class="{class_name}" referent="{new_ref()}">
      <Properties>
        <string name="Name">{xml_escape_attr(name)}</string>
        {disabled_prop}
        <ProtectedString name="Source">{cdata_wrap(source)}</ProtectedString>
      </Properties>
      {children_xml}
    </Item>"""


def render_folder_from_dir(dir_path: Path, container_name: str) -> str:
    init_server = dir_path / "init.server.luau"
    init_client = dir_path / "init.client.luau"
    init_module = dir_path / "init.luau"

    children_parts: list[str] = []
    for entry in sorted(dir_path.iterdir(), key=lambda p: p.name):
        if entry.name in ("init.server.luau", "init.client.luau", "init.luau"):
            continue
        if entry.is_dir():
            children_parts.append(render_folder_from_dir(entry, entry.name))
        elif entry.is_file() and entry.name.endswith(".luau"):
            src = entry.read_text(encoding="utf-8")
            if entry.name.endswith(".server.luau"):
                stem = entry.name[: -len(".server.luau")]
                children_parts.append(render_script_item("Script", stem, src))
            elif entry.name.endswith(".client.luau"):
                stem = entry.name[: -len(".client.luau")]
                children_parts.append(render_script_item("LocalScript", stem, src))
            else:
                stem = entry.name[: -len(".luau")]
                children_parts.append(render_script_item("ModuleScript", stem, src))

    children_xml = "\n".join(children_parts)

    if init_server.exists():
        return render_script_item(
            "Script", container_name, init_server.read_text(encoding="utf-8"), children_xml
        )
    if init_client.exists():
        return render_script_item(
            "LocalScript", container_name, init_client.read_text(encoding="utf-8"), children_xml
        )
    if init_module.exists():
        return render_script_item(
            "ModuleScript", container_name, init_module.read_text(encoding="utf-8"), children_xml
        )

    return f"""
    <Item class="Folder" referent="{new_ref()}">
      <Properties>
        <string name="Name">{xml_escape_attr(container_name)}</string>
      </Properties>
      {children_xml}
    </Item>"""


def build_place_xml() -> str:
    rep_first_children: list[str] = []
    rep_first_dir = ROOT / "src" / "ReplicatedFirst"
    if rep_first_dir.exists():
        for entry in sorted(rep_first_dir.glob("*.luau")):
            src = entry.read_text(encoding="utf-8")
            if entry.name.endswith(".client.luau"):
                stem = entry.name[: -len(".client.luau")]
                rep_first_children.append(render_script_item("LocalScript", stem, src))

    shared_xml = render_folder_from_dir(ROOT / "src" / "shared", "Shared")
    server_xml = render_folder_from_dir(ROOT / "src" / "server", "Server")
    client_xml = render_folder_from_dir(ROOT / "src" / "client", "Client")

    return f"""<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">
  <External>null</External>
  <External>nil</External>
  <Item class="Workspace" referent="{new_ref()}">
    <Properties>
      <string name="Name">Workspace</string>
      <float name="FallenPartsDestroyHeight">-450</float>
      <float name="Gravity">196.2</float>
      <token name="SignalBehavior">2</token>
    </Properties>
    <Item class="Terrain" referent="{new_ref()}">
      <Properties>
        <string name="Name">Terrain</string>
        <bool name="Anchored">true</bool>
      </Properties>
    </Item>
  </Item>
  <Item class="Players" referent="{new_ref()}">
    <Properties>
      <string name="Name">Players</string>
      <bool name="CharacterAutoLoads">true</bool>
    </Properties>
  </Item>
  <Item class="Lighting" referent="{new_ref()}">
    <Properties>
      <string name="Name">Lighting</string>
      <token name="Technology">3</token>
    </Properties>
  </Item>
  <Item class="ReplicatedFirst" referent="{new_ref()}">
    <Properties>
      <string name="Name">ReplicatedFirst</string>
    </Properties>
    {"".join(rep_first_children)}
  </Item>
  <Item class="ReplicatedStorage" referent="{new_ref()}">
    <Properties>
      <string name="Name">ReplicatedStorage</string>
    </Properties>
    {shared_xml}
  </Item>
  <Item class="ServerScriptService" referent="{new_ref()}">
    <Properties>
      <string name="Name">ServerScriptService</string>
    </Properties>
    {server_xml}
  </Item>
  <Item class="StarterGui" referent="{new_ref()}">
    <Properties>
      <string name="Name">StarterGui</string>
      <bool name="ResetPlayerGuiOnSpawn">false</bool>
    </Properties>
  </Item>
  <Item class="StarterPlayer" referent="{new_ref()}">
    <Properties>
      <string name="Name">StarterPlayer</string>
      <bool name="AutoJumpEnabled">false</bool>
      <bool name="CharacterUseJumpPower">true</bool>
      <float name="CharacterJumpPower">0</float>
      <float name="CharacterWalkSpeed">0</float>
      <float name="CameraMaxZoomDistance">40</float>
    </Properties>
    <Item class="StarterPlayerScripts" referent="{new_ref()}">
      <Properties>
        <string name="Name">StarterPlayerScripts</string>
      </Properties>
      {client_xml}
    </Item>
  </Item>
  <Item class="SoundService" referent="{new_ref()}">
    <Properties>
      <string name="Name">SoundService</string>
      <bool name="RespectFilteringEnabled">true</bool>
    </Properties>
  </Item>
</roblox>
"""


def main() -> None:
    out_path = Path(sys.argv[1]) if len(sys.argv) > 1 else (ROOT / "build" / "VelvetMidnight.rbxlx")
    out_path.parent.mkdir(parents=True, exist_ok=True)

    xml_str = build_place_xml()
    out_path.write_text(xml_str, encoding="utf-8")

    tree = ET.parse(out_path)
    root = tree.getroot()
    scripts = (
        root.findall(".//Item[@class='Script']")
        + root.findall(".//Item[@class='LocalScript']")
        + root.findall(".//Item[@class='ModuleScript']")
    )
    expected = len(list((ROOT / "src").rglob("*.luau")))
    size_kb = out_path.stat().st_size / 1024.0
    print(f"[build_rbxlx] Built {out_path} ({size_kb:.1f} KB, {len(scripts)} Luau scripts verified)")
    if len(scripts) != expected:
        raise RuntimeError(f"Expected {expected} Luau scripts in place file, found {len(scripts)}")


if __name__ == "__main__":
    main()
