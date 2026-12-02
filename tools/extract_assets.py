"""Copies the Studio-made folders out of a place saved by Roblox Studio.

The heroes' 3D models (ReplicatedStorage/KafuAssets) and the map kits
(ReplicatedStorage/KafuMaps) are imported and set up in Studio. build_place.py
builds KAFU.rbxlx from src/ only, so this script keeps them in the repo:

    python tools/extract_assets.py [KAFU.rbxlx]
        ->  assets/KafuAssets.rbxmx, assets/KafuMaps.rbxmx

build_place.py then copies them back into ReplicatedStorage. A folder that is
missing from the place is skipped (its .rbxmx is left as it is).
"""
import os
import sys
import xml.etree.ElementTree as ET

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FOLDERS = ("KafuAssets", "KafuMaps")


def item_name(item):
    for prop in item.findall("./Properties/*"):
        if prop.get("name") == "Name":
            return prop.text or ""
    return ""


def extract(root, storage, name):
    folder = next((i for i in storage.findall("Item") if item_name(i) == name), None)
    if folder is None:
        print(f"ReplicatedStorage/{name} not found: skipped")
        return

    # References that point outside the folder can't come along
    inside = {i.get("referent") for i in folder.iter("Item")}
    for ref in folder.iter("Ref"):
        if ref.text not in inside:
            ref.text = "null"

    # Shared strings (mesh physics data etc.) used by the folder
    used = {s.text for s in folder.iter("SharedString") if s.text}
    out = ET.Element("roblox", {"version": "4"})
    out.append(folder)
    shared = root.find("SharedStrings")
    if shared is not None and used:
        keep = ET.SubElement(out, "SharedStrings")
        for s in shared.findall("SharedString"):
            if s.get("md5") in used:
                keep.append(s)

    path = os.path.join(ROOT, "assets", f"{name}.rbxmx")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    ET.ElementTree(out).write(path, encoding="utf-8", xml_declaration=False)
    children = [item_name(i) for i in folder.findall("Item")]
    print(f"wrote {path} ({', '.join(children) or 'empty'})")


def main():
    source = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "KAFU.rbxlx")
    root = ET.parse(source).getroot()
    storage = next((i for i in root.findall("Item") if i.get("class") == "ReplicatedStorage"), None)
    if storage is None:
        sys.exit(f"ReplicatedStorage not found in {source}")
    for name in FOLDERS:
        extract(root, storage, name)


if __name__ == "__main__":
    main()
