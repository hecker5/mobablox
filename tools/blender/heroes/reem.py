"""Reem (ريم), the gazelle archer, dressed modestly: green headscarf with small gold gazelle horns
and a green gem, a long sand-coloured cloak, green tunic with gold trim, cream trousers, tall
brown boots, a quiver of glowing arrows and a gold-trimmed bow with a glowing string.
Reference: docs/HERO_REFERENCES.md (Reem turnaround)."""
import importlib
import math
import os
import sys

REPO = os.environ.get("KAFU_REPO", r"C:\Users\xxtro\Documents\mobablox")
sys.path.insert(0, os.path.join(REPO, "tools", "blender"))
import kafu_blender as K  # noqa: E402

importlib.reload(K)

PALETTE = {
    "skin": (186, 136, 100), "skin_shadow": (150, 106, 76), "eye_white": (236, 230, 220), "eye_dark": (48, 34, 24),
    "black": (26, 22, 20), "brows": (40, 30, 24), "green": (52, 86, 50), "green_dark": (36, 60, 36),
    "cloak": (214, 196, 156), "cloak_dark": (184, 164, 124), "cream": (222, 210, 186), "gold": (214, 170, 76),
    "leather": (104, 66, 40), "glow": (120, 255, 130), "wood": (112, 74, 42), "lips": (170, 104, 92),
}

hero = K.Hero("Reem", PALETTE, os.path.join(REPO, "assets", "export"))
B = K.body(hero, {
    "skin": "skin", "width": 0.72, "depth": 0.74, "height": 0.95, "head": 0.95, "top": "green",
    "top_trim": "green_dark", "belt": "leather", "belt_trim": "gold", "pants": "cream", "boots": "leather",
    "boots_trim": "gold", "sleeves": "cream", "forearms": "leather", "cuffs": "gold", "brows": "brows",
    "brow_size": (0.22, 0.05, 0.035), "mouth": "lips",
})
F, H = B["F"], B["H"]
S = F.shape

S("UpperTorso", "gold", "box", (0, -0.7, 4.1), (0.06, 0.04, 1.5))
S("LowerTorso", "leather", "box", (0.6, -0.68, 3.05), (0.5, 0.2, 0.42), bevel=0.05)

# Headscarf with gazelle horns and a gem on the forehead
HJ = "Headscarf"
H.shape(HJ, "green", "ball", (0, 0.28, 5.7), (1.22, 1.3, 1.36), seg=14, rings=9)
for sx in (1, -1):
    H.shape(HJ, "green", "box", (0.55 * sx, -0.12, 5.45), (0.14, 0.6, 1.0), taper=(1.0, 0.8), bevel=0.04)
H.shape(HJ, "green", "box", (0, -0.36, 6.12), (0.9, 0.3, 0.2), bevel=0.06)
H.shape(HJ, "green_dark", "cone", (0, 0.05, 4.85), (1.5, 1.25, 0.75), taper=(0.6, 0.6), seg=12)
for sx in (1, -1):
    H.shape(HJ, "gold", "cone", (0.36 * sx, 0.05, 6.45), (0.14, 0.14, 0.6), taper=(0.1, 0.1), seg=6,
            direction=(0.25 * sx, 0.45, 1))
H.shape(HJ, "glow", "box", (0, -0.52, 6.0), (0.14, 0.04, 0.2), rot=(0, 45, 0))
H.accessory(HJ, "HatAttachment", (0, 0, 6.1))

# Tunic skirt over the trousers, with a gold border
TU = "Tunic"
S(TU, "green", "cone", (0, 0, 2.3), (2.0, 1.45, 1.6), taper=(0.78, 0.8), seg=12, smooth=True)
S(TU, "gold", "ring", (0, 0, 1.52), (2.02, 1.47, 0.1), seg=16, rings=4)
F.accessory(TU, "WaistCenterAttachment", (0, 0, 3.0))

# Long sand-coloured cloak with a hood resting on the back
CL = "Cloak"
rows = []
for r in range(8):
    t = r / 7
    z = 4.95 - t * 3.7
    half = 1.2 + 0.55 * t
    rows.append([(u * half, 0.64 + 0.35 * t + 0.2 * u * u, z - 0.35 * abs(u) * t) for u in
                 (-1, -0.66, -0.33, 0, 0.33, 0.66, 1)])
hero.sheet(CL, "cloak", [[F.p(v) for v in row] for row in rows], thickness=0.06)
S(CL, "cloak_dark", "ball", (0, 0.75, 4.75), (1.3, 0.6, 0.6), seg=10, rings=6)
for sx in (1, -1):
    S(CL, "cloak", "cone", (1.2 * sx, -0.1, 4.35), (1.1, 1.3, 1.2), taper=(0.6, 0.7), rot=(180, 0, 0), seg=10)
S(CL, "glow", "box", (0.62, -0.58, 4.8), (0.14, 0.04, 0.14), rot=(0, 45, 0))
F.accessory(CL, "BodyBackAttachment", (0, 0.66, 4.1))

# Quiver across the back with glowing arrowheads
QV = "Quiver"
S(QV, "leather", "cyl", (0.55, 1.05, 4.1), (0.55, 0.55, 2.4), rot=(0, -25, 0), seg=10)
S(QV, "gold", "ring", (0.98, 1.05, 5.05), (0.58, 0.58, 0.08), rot=(0, -25, 0), seg=10, rings=4)
F.accessory(QV, "BodyBackAttachment", (0, 0.66, 4.1))
QG = "QuiverArrowsGlow"
for k in range(4):
    S(QG, "glow", "cone", (1.0 + 0.1 * k, 1.0 + 0.08 * (k % 2), 5.4 + 0.08 * k), (0.14, 0.14, 0.35),
      taper=(0.05, 0.05), seg=4, direction=(0.45, 0, 1))
F.accessory(QG, "BodyBackAttachment", (0, 0.66, 4.1))

# Bow: limbs above and below the grip (+Z / -Z) curving back toward her (+Y); glowing string
W = 4.0
BW, BWG = "Bow", "BowGlow"
hero.shape(BW, "wood", "box", (W, 0, 0), (0.3, 0.35, 1.0), bevel=0.05)
tips = {}
for sz in (1, -1):
    prev = (0.0, 0.5 * sz)
    for i in range(1, 6):
        z = sz * (0.5 + i * 0.6)
        y = 0.04 * i * i - (-0.15 if i == 5 else 0)
        mid = ((prev[0] + y) / 2, (prev[1] + z) / 2)
        length = math.hypot(y - prev[0], z - prev[1])
        tilt = math.degrees(math.atan2(y - prev[0], z - prev[1]))
        hero.shape(BW, "gold" if i % 2 == 0 else "wood", "box", (W, mid[0], mid[1]), (0.18, 0.22, length + 0.05),
                   rot=(-tilt, 0, 0))
        prev = (y, z)
    tips[sz] = prev
hero.shape(BWG, "glow", "box", (W, -0.2, 0), (0.24, 0.24, 0.24), rot=(45, 0, 45))
hero.weapon(BW, grip=(W, 0, 0), extra=(BWG,))
hero.attach(BW, "BeamA", (W, tips[1][0], tips[1][1]))
hero.attach(BW, "BeamB", (W, tips[-1][0], tips[-1][1]))

tris = hero.finish()
print({"tris": hero.triangles(), "per_part": tris})
