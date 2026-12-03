"""Hassad v2 scythe: traces the clean side view (Higgsfield sheet) into 2D data
that hassad_v2.py builds the weapon from. Runs in normal Python (needs OpenCV):

    python tools/blender/heroes/hassad_v2_scythe_trace.py

Reads  assets/heroes/hassad/ref/scythe_side.png
Writes assets/heroes/hassad/scythe_profile.json (pixel coordinates, y down)
       assets/heroes/hassad/scythe_texture.png (512 x 1024, edges bled outwards)
  blade:  outer outline of the flat head (blade + back spike + socket), cut at the collar
  glow:   outlines of the violet glow lines on the blade and on the shaft
  shaft:  [y, centre_x, half_width] rows for the round shaft + bronze collar
"""
import json
import os

import cv2
import numpy as np

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
SRC = os.path.join(ROOT, "assets", "heroes", "hassad", "ref", "scythe_side.png")
OUT = os.path.join(ROOT, "assets", "heroes", "hassad", "scythe_profile.json")

HEAD_CUT = 292  # rows above this are the flat head, below it the round shaft


def outlines(mask, min_area, eps):
    cs, _ = cv2.findContours(mask, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_NONE)
    out = []
    for c in cs:
        if cv2.contourArea(c) < min_area:
            continue
        c = cv2.approxPolyDP(c, eps, True)
        if len(c) >= 3:
            out.append([[int(p[0][0]), int(p[0][1])] for p in c])
    return out


def main():
    img = cv2.imread(SRC)
    a = img.astype(int)
    h, w = a.shape[:2]
    bg = np.median(a[:20, -20:].reshape(-1, 3), axis=0)
    fg = (np.abs(a - bg).sum(2) > 30).astype(np.uint8)
    fg = cv2.morphologyEx(fg, cv2.MORPH_CLOSE, np.ones((5, 5), np.uint8))
    fg = cv2.morphologyEx(fg, cv2.MORPH_OPEN, np.ones((3, 3), np.uint8))

    head = fg.copy()
    head[HEAD_CUT:] = 0
    blade = max(outlines(head, 2000, 1.5), key=lambda c: cv2.contourArea(np.array(c)))

    b, g, r = a[..., 0], a[..., 1], a[..., 2]
    violet = ((r > 150) & (b > 150) & (g < r - 50) & (g < b - 50)).astype(np.uint8)
    violet = cv2.morphologyEx(violet, cv2.MORPH_CLOSE, np.ones((3, 3), np.uint8))
    # soften the pixel steps so the Neon strips get smooth edges
    violet = (cv2.GaussianBlur(violet.astype(np.float32), (0, 0), 2.2) > 0.5).astype(np.uint8)
    glow_head = violet.copy()
    glow_head[HEAD_CUT:] = 0
    glow_shaft = violet.copy()
    glow_shaft[:HEAD_CUT + 150] = 0  # the collar has no glow

    rows = []
    for y in range(205, h, 6):
        xs = np.where(fg[y])[0]
        if y < HEAD_CUT:
            xs = xs[(xs > 160) & (xs < 300)]
        if len(xs) == 0:
            continue
        # the run around the shaft
        runs, s, p = [], xs[0], xs[0]
        for x in xs[1:]:
            if x != p + 1:
                runs.append((s, p))
                s = x
            p = x
        runs.append((s, p))
        s, e = min(runs, key=lambda r: abs((r[0] + r[1]) / 2 - 228))
        if y < HEAD_CUT:
            s, e = max(s, 172), min(e, 280)
        rows.append([int(y), (s + e) / 2, (e - s + 1) / 2])

    data = {
        "image": os.path.basename(SRC),
        "size": [w, h],
        "head_cut": HEAD_CUT,
        "blade": blade,
        "glow_blade": outlines(glow_head, 60, 1.6),
        "glow_shaft": outlines(glow_shaft, 60, 1.6),
        "shaft": rows,
    }
    # texture: the weapon pixels pushed outwards over the grey background, so edge texels
    # never pick up the backdrop (512 x 1024 for Roblox)
    ring = cv2.dilate(fg, np.ones((25, 25), np.uint8)) - fg
    tex = cv2.inpaint(img, ring, 6, cv2.INPAINT_TELEA)
    tex[(ring == 0) & (fg == 0)] = tex[fg > 0].mean(0).astype(np.uint8)
    tex = cv2.resize(tex, (512, 1024), interpolation=cv2.INTER_AREA)
    cv2.imwrite(os.path.join(ROOT, "assets", "heroes", "hassad", "scythe_texture.png"), tex)

    with open(OUT, "w", encoding="utf-8") as f:
        json.dump(data, f)
    print({k: len(v) if isinstance(v, list) else v for k, v in data.items()})


if __name__ == "__main__":
    main()
