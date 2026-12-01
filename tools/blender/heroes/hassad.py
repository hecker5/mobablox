"""Hassad (حصّاد): hooded in dark violet, leather armour with a glowing violet seam, a ragged
cloak, wrapped belt and a long scythe with a glowing edge.
Reference: docs/HERO_REFERENCES.md (Hassad turnaround)."""
import importlib
import math
import os
import sys

REPO = os.environ.get("KAFU_REPO", r"C:\Users\xxtro\Documents\mobablox")
sys.path.insert(0, os.path.join(REPO, "tools", "blender"))
import kafu_blender as K  # noqa: E402

importlib.reload(K)

PALETTE = {
    "skin": (176, 128, 94), "skin_shadow": (140, 98, 70), "eye_white": (236, 230, 220), "eye_dark": (25, 20, 18),
    "black": (22, 19, 18), "beard": (34, 27, 24), "violet": (72, 44, 92), "violet_dark": (44, 28, 58),
    "leather": (52, 40, 48), "leather_dark": (34, 27, 32), "glow": (190, 90, 255), "steel": (178, 180, 190),
    "wood": (46, 34, 38), "bronze": (170, 120, 60),
}

hero = K.Hero("Hassad", PALETTE, os.path.join(REPO, "assets", "export"))
B = K.body(hero, {
    "skin": "skin", "width": 0.8, "depth": 0.8, "height": 1.0, "top": "leather", "top_trim": "leather_dark",
    "belt": "leather_dark", "belt_trim": "bronze", "pants": "violet_dark", "boots": "leather_dark",
    "sleeves": "leather", "forearms": "leather_dark", "gloves": "leather_dark", "cuffs": "violet",
    "beard": "beard", "beard_style": "short", "irises": "glow",
})
F, H = B["F"], B["H"]
S = F.shape

S("UpperTorso", "glow", "box", (0, -0.69, 4.05), (0.08, 0.05, 1.2))
for sx in (1, -1):
    S("UpperTorso", "leather_dark", "box", (0.45 * sx, -0.68, 4.2), (0.5, 0.06, 0.9), rot=(0, 12 * sx, 0), bevel=0.03)
    S("UpperTorso", "leather_dark", "box", (0.0, -0.69, 3.55 + 0.0), (1.8, 0.06, 0.12), rot=(0, 10 * sx, 0))

# Deep hood with a cowl around the neck
HD = "Hood"
H.shape(HD, "violet", "ball", (0, 0.24, 5.7), (1.32, 1.36, 1.36), seg=14, rings=9)
H.shape(HD, "violet", "cone", (0, 0.72, 6.12), (0.7, 0.7, 0.8), taper=(0.05, 0.05), rot=(50, 0, 0), seg=8)
for sx in (1, -1):
    H.shape(HD, "violet_dark", "box", (0.56 * sx, -0.2, 5.4), (0.14, 0.5, 0.9), rot=(0, 0, 6 * sx), bevel=0.03)
S(HD, "violet", "ring", (0, 0, 4.95), (1.7, 1.3, 0.45), seg=14, rings=6)
S(HD, "violet_dark", "cone", (0, -0.3, 4.55), (1.4, 0.6, 0.7), taper=(1.2, 1.3), rot=(180, 0, 0), seg=8)
H.accessory(HD, "HatAttachment", (0, 0, 6.1))

# Ragged cloak hanging from the shoulders, jagged hem
CL = "Cloak"
rows = []
for r in range(8):
    t = r / 7
    z = 4.85 - t * 3.6
    half = 1.05 + 0.3 * t
    rows.append([(u * half, 0.62 + 0.3 * t + 0.15 * u * u, z) for u in (-1, -0.66, -0.33, 0, 0.33, 0.66, 1)])
hero.sheet(CL, "violet_dark", [[F.p(v) for v in row] for row in rows], thickness=0.05)
for i, x in enumerate((-1.15, -0.75, -0.35, 0.05, 0.45, 0.85, 1.2)):
    S(CL, "violet_dark", "cone", (x, 0.93, 1.05 - 0.15 * (i % 2)), (0.36, 0.06, 0.6), taper=(0.05, 1.0),
      rot=(180, 0, 0), seg=4)
F.accessory(CL, "BodyBackAttachment", (0, 0.66, 4.1))

# Leather waist flaps
FL = "Flaps"
for sx in (1, -1):
    S(FL, "leather", "box", (0.62 * sx, -0.55, 2.55), (0.6, 0.06, 1.1), taper=(1.2, 1.0), bevel=0.03)
S(FL, "violet", "box", (0, -0.62, 2.45), (0.55, 0.05, 1.2), taper=(1.3, 1.0))
F.accessory(FL, "WaistFrontAttachment", (0, -0.62, 3.0))

# Scythe: handle up +Z from the grip; the blade curves forward (-Y) from the top
W = 4.0
SC, SCG = "Scythe", "ScytheGlow"
hero.shape(SC, "wood", "cyl", (W, 0, 2.0), (0.28, 0.28, 6.6), seg=8, smooth=True)
hero.shape(SC, "bronze", "cyl", (W, 0, 4.95), (0.4, 0.4, 0.45), seg=8)
hero.shape(SC, "steel", "cone", (W, 0, -1.45), (0.3, 0.3, 0.5), taper=(0.1, 0.1), rot=(180, 0, 0), seg=4)
segs = [(-1.0, 5.15, 1.8, -10), (-2.5, 4.75, 1.6, -30), (-3.55, 4.05, 1.2, -55)]
for y, z, length, a in segs:
    hero.shape(SC, "steel", "box", (W, y, z), (0.12, length, 0.7 if y > -2 else 0.5), rot=(a, 0, 0))
hero.shape(SC, "steel", "box", (W, 0.6, 5.2), (0.12, 1.2, 0.35), rot=(30, 0, 0))
hero.shape(SCG, "glow", "box", (W, -2.1, 4.55), (0.14, 4.2, 0.12), rot=(-28, 0, 0))
for i in range(3):
    hero.shape(SCG, "glow", "box", (W, 0, 1.6 + i * 0.9), (0.32, 0.32, 0.2), rot=(0, 0, 45))
hero.weapon(SC, grip=(W, 0, 0), trail_a=(W, -3.9, 3.8), trail_b=(W, -0.4, 5.2), extra=(SCG,))

tris = hero.finish()
print({"tris": hero.triangles(), "per_part": tris})
