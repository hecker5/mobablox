"""Copies ReplicatedStorage/KafuAssets out of a place saved by Roblox Studio.

The heroes' 3D models are imported and set up in Studio. build_place.py builds
KAFU.rbxlx from src/ only, so this script keeps the models in the repo:

    python tools/extract_assets.py [KAFU.rbxlx]   ->  assets/KafuAssets.rbxmx

build_place.py then copies assets/KafuAssets.rbxmx back into ReplicatedStorage.
"""
import os
import sys
import xml.etree.ElementTree as ET

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "KafuAssets.rbxmx")
FOLDER = "KafuAssets"


def item_name(item):
    for prop in item.findall("./Properties/*"):
        if prop.get("name") == "Name":
            return prop.text or ""
    return ""


def main():
    source = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "KAFU.rbxlx")
    tree = ET.parse(source)
    root = tree.getroot()

    storage = next((i for i in root.findall("Item") if i.get("class") == "ReplicatedStorage"), None)
    folder = None
    if storage is not None:
        folder = next((i for i in storage.findall("Item") if item_name(i) == FOLDER), None)
    if folder is None:
        sys.exit(f"ReplicatedStorage/{FOLDER} not found in {source}")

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

    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    ET.ElementTree(out).write(OUT, encoding="utf-8", xml_declaration=False)
    heroes = [item_name(i) for i in folder.findall("Item")]
    print(f"wrote {OUT} (heroes: {', '.join(heroes) or 'none'})")


if __name__ == "__main__":
    main()
