"""Tuwaiq (طويق), the mountain tank: red shemagh and black agal, bronze breastplate with the
palm-and-swords emblem, brown bisht with gold trim over a beige thobe, spear and round shield.
Reference: docs/HERO_REFERENCES.md (Tuwaiq turnaround)."""
import importlib
import math
import os
import sys

REPO = os.environ.get("KAFU_REPO", r"C:\Users\xxtro\Documents\mobablox")
sys.path.insert(0, os.path.join(REPO, "tools", "blender"))
import kafu_blender as K  # noqa: E402

importlib.reload(K)

PALETTE = {
    "skin": (155, 105, 70), "skin_shadow": (122, 80, 52), "eye_white": (236, 230, 220), "eye_dark": (25, 20, 18),
    "black": (22, 19, 18), "beard": (32, 25, 21), "red": (190, 42, 46), "white": (236, 230, 218),
    "agal": (26, 23, 23), "thobe": (214, 190, 150), "bisht": (112, 64, 38), "bisht_dark": (84, 46, 28),
    "gold": (222, 172, 72), "bronze": (172, 112, 62), "bronze_dark": (126, 80, 46), "leather": (92, 60, 38),
    "boots": (112, 70, 42), "wood": (96, 62, 36), "steel": (192, 196, 206), "glow": (255, 190, 80),
    "shield": (112, 72, 46),
}

hero = K.Hero("Tuwaiq", PALETTE, os.path.join(REPO, "assets", "export"))
B = K.body(hero, {
    "skin": "skin", "top": "bronze", "top_trim": "thobe", "belt": "leather", "belt_trim": "gold",
    "pants": "thobe", "boots": "boots", "boots_trim": "bisht_dark", "sleeves": "bisht", "cuffs": "gold",
    "beard": "beard",
})
F = B["F"]
S = F.shape

# Breastplate: scale bands and the palm-and-swords emblem
for z in (3.85, 3.6):
    S("UpperTorso", "bronze_dark", "box", (0, -0.69, z), (1.7, 0.06, 0.06))
S("UpperTorso", "gold", "box", (0, -0.71, 4.38), (0.07, 0.04, 0.42))
for a in (-50, 0, 50):
    S("UpperTorso", "gold", "cone", (0.12 * math.sin(math.radians(a)), -0.72, 4.62), (0.1, 0.04, 0.3),
      taper=(0.1, 0.5), rot=(0, a, 0), seg=4)
for sx in (1, -1):
    S("UpperTorso", "gold", "box", (0, -0.72, 4.18), (0.06, 0.03, 0.62), rot=(0, 55 * sx, 0))
S("UpperTorso", "thobe", "box", (0, -0.62, 4.85), (0.5, 0.1, 0.25))  # thobe collar

# Shemagh with the agal, and its long point down the back
SH = "Shemagh"
H = B["H"]
H.shape(SH, "red", "ball", (0, 0.05, 5.86), (1.12, 1.12, 0.76), seg=14, rings=8)
H.shape(SH, "white", "box", (0, -0.5, 5.9), (0.92, 0.05, 0.08))
H.shape(SH, "red", "box", (0, 0.42, 5.25), (1.3, 0.26, 1.2), taper=(0.82, 1.0), bevel=0.06)
for sx in (1, -1):
    H.shape(SH, "red", "box", (0.57 * sx, 0.1, 5.25), (0.12, 0.66, 1.0), taper=(1.0, 0.75), bevel=0.03)
    H.shape(SH, "white", "box", (0.6 * sx, 0.1, 4.78), (0.08, 0.68, 0.08))
for i in range(3):
    H.shape(SH, "white", "box", (0, 0.56, 5.6 - i * 0.3), (1.1 - i * 0.06, 0.03, 0.05))
H.shape(SH, "agal", "ring", (0, 0.03, 6.04), (1.1, 1.1, 0.12), seg=16, rings=6)
H.shape(SH, "agal", "ring", (0, 0.03, 5.95), (1.1, 1.1, 0.12), seg=16, rings=6)
S(SH, "white", "cone", (0, 0.69, 3.95), (1.4, 0.1, 1.8), taper=(0.04, 1.0), rot=(180, 0, 0), seg=4)
S(SH, "red", "cone", (0, 0.72, 4.02), (1.24, 0.1, 1.64), taper=(0.04, 1.0), rot=(180, 0, 0), seg=4)
H.accessory(SH, "HatAttachment", (0, 0, 6.1))

# Bisht: open brown cloak with gold trim, down to the ankles
BI = "Bisht"
rows = []
for r in range(8):
    t = r / 7
    z = 4.9 - t * 4.0
    half = 1.15 + 0.35 * t
    rows.append([(u * half, 0.68 + 0.3 * t + 0.12 * u * u, z) for u in (-1, -0.66, -0.33, 0, 0.33, 0.66, 1)])
hero.sheet(BI, "bisht", [[F.p(v) for v in row] for row in rows], thickness=0.07)
S(BI, "gold", "box", (0, 0.99, 0.95), (3.0, 0.1, 0.16))
for sx in (1, -1):
    S(BI, "bisht", "box", (1.02 * sx, -0.05, 2.75), (0.4, 1.3, 4.1), rot=(0, -4 * sx, 0), bevel=0.04)
    S(BI, "gold", "box", (0.85 * sx, -0.66, 2.75), (0.12, 0.08, 4.1), rot=(0, -4 * sx, 0))
    S(BI, "gold", "box", (1.1 * sx, -0.05, 0.75), (0.46, 1.34, 0.12))
F.accessory(BI, "BodyBackAttachment", (0, 0.66, 4.1))

# Thobe skirt under the bisht
TH = "Thobe"
S(TH, "thobe", "cone", (0, 0, 1.9), (2.0, 1.4, 2.6), taper=(0.82, 0.86), rot=(180, 0, 0), seg=14, smooth=True)
F.accessory(TH, "WaistCenterAttachment", (0, 0, 3.0))

# Bronze pauldrons
for side, sx in K.SIDES:
    name = f"{side}Pauldron"
    S(name, "bronze", "ball", (1.6 * sx, 0, 4.82), (1.15, 1.08, 0.7), seg=12, rings=7)
    S(name, "bronze_dark", "ball", (1.72 * sx, 0, 4.58), (1.0, 0.98, 0.45), seg=12, rings=6)
    S(name, "gold", "ring", (1.6 * sx, 0, 4.62), (1.18, 1.1, 0.08), seg=14, rings=4)
    F.accessory(name, f"{side}ShoulderAttachment", (1.6 * sx, 0, 4.85))

# Round shield on the left forearm, facing out
SHD = "Shield"
c = (2.12, 0, 3.15)
S(SHD, "shield", "cyl", c, (2.7, 2.7, 0.22), rot=(0, 90, 0), seg=16)
S(SHD, "gold", "ring", (2.24, 0, 3.15), (2.8, 2.8, 0.2), rot=(0, 90, 0), seg=18, rings=5)
S(SHD, "gold", "ball", (2.26, 0, 3.15), (0.2, 0.62, 0.62), seg=10, rings=6)
S(SHD, "glow", "ball", (2.33, 0, 3.15), (0.12, 0.38, 0.38), seg=8, rings=5)
for i in range(8):
    a = math.radians(i * 45)
    d = (0, math.cos(a), math.sin(a))
    S(SHD, "gold", "cone", (2.26, 0.62 * d[1], 3.15 + 0.62 * d[2]), (0.14, 0.06, 0.55), taper=(0.05, 0.05),
      seg=4, direction=d)
F.accessory(SHD, "LeftShieldAttachment", (1.7, 0, 3.15), body_part="LeftLowerArm")

# Spear: built beside him, the grip at the origin of its own space; it points forward (-Y)
W = 4.0
SP, SPG = "Spear", "SpearGlow"
hero.shape(SP, "wood", "cyl", (W, -1.9, 0), (0.24, 0.24, 8.4), rot=(90, 0, 0), seg=8, smooth=True)
hero.shape(SP, "leather", "cyl", (W, 0, 0), (0.3, 0.3, 0.9), rot=(90, 0, 0), seg=8)
hero.shape(SP, "gold", "cyl", (W, -5.95, 0), (0.36, 0.36, 0.3), rot=(90, 0, 0), seg=8)
hero.shape(SP, "steel", "cone", (W, -6.75, 0), (0.5, 0.18, 1.4), taper=(0.05, 0.2), direction=(0, -1, 0), seg=4)
hero.shape(SP, "gold", "cone", (W, 2.45, 0), (0.3, 0.3, 0.5), taper=(0.1, 0.1), direction=(0, 1, 0), seg=6)
hero.shape(SP, "red", "box", (W + 0.1, -5.7, -0.45), (0.04, 0.22, 0.9), rot=(-8, 0, 0))
hero.shape(SP, "white", "box", (W - 0.1, -5.6, -0.4), (0.04, 0.2, 0.75), rot=(10, 0, 0))
hero.shape(SPG, "glow", "cone", (W, -6.6, 0), (0.18, 0.08, 0.6), taper=(0.1, 0.4), direction=(0, -1, 0), seg=4)
hero.weapon(SP, grip=(W, 0, 0), trail_a=(W, -7.4, 0), trail_b=(W, -5.9, 0), extra=(SPG,))

tris = hero.finish()
print({"tris": hero.triangles(), "per_part": tris})
