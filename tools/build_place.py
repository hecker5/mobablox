"""Builds KAFU.rbxlx (a Roblox place file) straight from the src/ folder.

Same layout as default.project.json, so the place can be opened in Roblox
Studio without installing Rojo:  python tools/build_place.py
"""
import os
import xml.etree.ElementTree as ET
from xml.sax.saxutils import escape

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
counter = [0]


def ref():
    counter[0] += 1
    return f"RBX{counter[0]:06d}"


def item(cls, name, props="", children=""):
    return (
        f'<Item class="{cls}" referent="{ref()}"><Properties>'
        f'<string name="Name">{escape(name)}</string>{props}</Properties>{children}</Item>'
    )


def source_prop(path):
    with open(path, encoding="utf-8") as f:
        code = f.read()
    if "]]>" in code:
        raise ValueError(f"{path} contains ']]>'")
    return f'<ProtectedString name="Source"><![CDATA[{code}]]></ProtectedString>'


def script_class(filename):
    if filename.endswith(".server.luau"):
        return "Script", filename[: -len(".server.luau")]
    if filename.endswith(".client.luau"):
        return "LocalScript", filename[: -len(".client.luau")]
    return "ModuleScript", filename[: -len(".luau")]


def build_dir(path, name):
    """A directory becomes a Folder, or a script if it has an init file."""
    entries = sorted(os.listdir(path))
    init = next((e for e in entries if e.startswith("init.") and e.endswith(".luau")), None)
    children = ""
    for entry in entries:
        full = os.path.join(path, entry)
        if entry == init:
            continue
        if os.path.isdir(full):
            children += build_dir(full, entry)
        elif entry.endswith(".luau"):
            cls, child_name = script_class(entry)
            children += item(cls, child_name, source_prop(full))
    if init:
        cls, _ = script_class(init)
        return item(cls, name, source_prop(os.path.join(path, init)), children)
    return item("Folder", name, "", children)


def studio_folders():
    """Folders made in Studio and kept by extract_assets.py: the heroes' 3D models
    (assets/KafuAssets.rbxmx) and the map kits (assets/KafuMaps.rbxmx).

    Returns (items xml, shared strings xml); a missing file adds nothing.
    """
    items, shared = "", {}
    for name in ("KafuAssets", "KafuMaps"):
        path = os.path.join(ROOT, "assets", f"{name}.rbxmx")
        if not os.path.exists(path):
            continue
        root = ET.parse(path).getroot()
        items += "".join(ET.tostring(i, encoding="unicode") for i in root.findall("Item"))
        block = root.find("SharedStrings")
        if block is not None:
            for s in block.findall("SharedString"):
                shared.setdefault(s.get("md5"), ET.tostring(s, encoding="unicode"))
    shared_xml = f"<SharedStrings>{''.join(shared.values())}</SharedStrings>" if shared else ""
    return items, shared_xml


# Lighting the scripts can't set: the Realistic style with quality first (the old
# Technology = Future). The dusk look itself is set at run time by TrainingMap.applyLighting.
LIGHTING_PROPS = (
    '<token name="LightingStyle">0</token>'
    '<bool name="PrioritizeLightingQuality">true</bool>'
    '<token name="Technology">4</token>'
)


def main():
    src = os.path.join(ROOT, "src")
    health_cls, health_name = script_class("Health.server.luau")
    asset_items, shared_strings = studio_folders()
    place = "".join(
        [
            item(
                "ReplicatedStorage",
                "ReplicatedStorage",
                "",
                build_dir(os.path.join(src, "shared"), "Shared") + asset_items,
            ),
            item("ServerScriptService", "ServerScriptService", "", build_dir(os.path.join(src, "server"), "Server")),
            item("Lighting", "Lighting", LIGHTING_PROPS),
            item(
                "StarterPlayer",
                "StarterPlayer",
                '<bool name="EnableMouseLockOption">false</bool>'
                '<float name="CameraMinZoomDistance">6</float>'
                '<float name="CameraMaxZoomDistance">14</float>',
                item("StarterPlayerScripts", "StarterPlayerScripts", "", build_dir(os.path.join(src, "client"), "Client"))
                + item(
                    "StarterCharacterScripts",
                    "StarterCharacterScripts",
                    "",
                    item(health_cls, health_name, source_prop(os.path.join(src, "character", "Health.server.luau"))),
                ),
            ),
            item("Players", "Players", '<bool name="CharacterAutoLoads">false</bool>'),
        ]
    )
    xml = (
        '<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" '
        'xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" '
        'xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">'
        f"{place}{shared_strings}</roblox>\n"
    )
    out = os.path.join(ROOT, "KAFU.rbxlx")
    with open(out, "w", encoding="utf-8") as f:
        f.write(xml)
    print(f"wrote {out} ({counter[0]} instances)")


if __name__ == "__main__":
    main()
