"""Ghaith (غيث), the water healer: blue-and-white shemagh with a black agal, grey thobe, a white
bisht with glowing blue trim, leather belt with a gem, sandals, and a white staff holding a
water drop in a golden cradle.
Reference: docs/HERO_REFERENCES.md (Ghaith turnaround)."""
import importlib
import math
import os
import sys

REPO = os.environ.get("KAFU_REPO", r"C:\Users\xxtro\Documents\mobablox")
sys.path.insert(0, os.path.join(REPO, "tools", "blender"))
import kafu_blender as K  # noqa: E402

importlib.reload(K)

PALETTE = {
    "skin": (176, 128, 92), "skin_shadow": (140, 100, 70), "eye_white": (236, 230, 220), "eye_dark": (25, 20, 18),
    "black": (22, 20, 20), "beard": (34, 27, 22), "blue": (60, 110, 200), "white": (236, 238, 242),
    "agal": (24, 22, 24), "thobe": (170, 182, 196), "bisht": (232, 236, 242), "glow": (110, 200, 255),
    "gold": (214, 172, 80), "leather": (110, 70, 42), "staff": (226, 222, 210),
}

hero = K.Hero("Ghaith", PALETTE, os.path.join(REPO, "assets", "export"))
B = K.body(hero, {
    "skin": "skin", "width": 0.86, "depth": 0.84, "height": 1.0, "top": "thobe", "top_trim": "thobe",
    "belt": "leather", "belt_trim": "gold", "pants": "thobe", "boots": "skin", "boots_trim": "leather",
    "tall_boots": False, "sleeves": "bisht", "forearms": "thobe", "beard": "beard", "beard_style": "short",
})
F, H = B["F"], B["H"]
S = F.shape

S("UpperTorso", "thobe", "box", (0, -0.62, 4.85), (0.46, 0.12, 0.28))
S("LowerTorso", "glow", "box", (0, -0.69, 3.28), (0.2, 0.04, 0.2), rot=(0, 45, 0))
for sx in (1, -1):
    S(f"{('Left' if sx > 0 else 'Right')}Foot", "leather", "box", (0.55 * sx, -0.3, 0.4), (0.76, 0.2, 0.12))

# Blue-and-white shemagh, black agal, long point down the back
SH = "Shemagh"
H.shape(SH, "blue", "ball", (0, 0.05, 5.86), (1.12, 1.12, 0.76), seg=14, rings=8)
H.shape(SH, "white", "box", (0, -0.5, 5.9), (0.92, 0.05, 0.08))
H.shape(SH, "blue", "box", (0, 0.42, 5.25), (1.3, 0.26, 1.2), taper=(0.82, 1.0), bevel=0.06)
for sx in (1, -1):
    H.shape(SH, "blue", "box", (0.57 * sx, 0.1, 5.25), (0.12, 0.66, 1.0), taper=(1.0, 0.75), bevel=0.03)
for i in range(3):
    H.shape(SH, "white", "box", (0, 0.56, 5.6 - i * 0.3), (1.1 - i * 0.06, 0.03, 0.05))
    for sx in (1, -1):
        H.shape(SH, "white", "box", (0.64 * sx, 0.1, 5.55 - i * 0.28), (0.03, 0.62, 0.05))
H.shape(SH, "agal", "ring", (0, 0.03, 6.04), (1.1, 1.1, 0.12), seg=16, rings=6)
H.shape(SH, "agal", "ring", (0, 0.03, 5.95), (1.1, 1.1, 0.12), seg=16, rings=6)
S(SH, "white", "cone", (0, 0.69, 3.95), (1.4, 0.1, 1.8), taper=(0.04, 1.0), rot=(180, 0, 0), seg=4)
S(SH, "blue", "cone", (0, 0.72, 4.02), (1.24, 0.1, 1.64), taper=(0.04, 1.0), rot=(180, 0, 0), seg=4)
H.accessory(SH, "HatAttachment", (0, 0, 6.1))

TH = "Thobe"
S(TH, "thobe", "cone", (0, 0, 1.9), (1.85, 1.3, 2.7), taper=(0.84, 0.88), rot=(180, 0, 0), seg=14, smooth=True)
F.accessory(TH, "WaistCenterAttachment", (0, 0, 3.0))

# White bisht, open in front, wide sleeves and glowing blue borders
BI = "Bisht"
rows = []
for r in range(8):
    t = r / 7
    z = 4.95 - t * 3.95
    half = 1.2 + 0.45 * t
    rows.append([(u * half, 0.66 + 0.25 * t + 0.15 * u * u, z) for u in (-1, -0.66, -0.33, 0, 0.33, 0.66, 1)])
hero.sheet(BI, "bisht", [[F.p(v) for v in row] for row in rows], thickness=0.07)
for sx in (1, -1):
    S(BI, "bisht", "box", (1.1 * sx, -0.08, 2.9), (0.45, 1.35, 4.0), rot=(0, -5 * sx, 0), bevel=0.04)
    S(BI, "blue", "box", (0.9 * sx, -0.72, 2.9), (0.14, 0.08, 4.0), rot=(0, -5 * sx, 0))
S(BI, "blue", "box", (0, 0.93, 1.05), (3.3, 0.1, 0.14))
F.accessory(BI, "BodyBackAttachment", (0, 0.66, 4.1))
for side, sx in K.SIDES:
    SL = f"{side}Sleeve"
    S(SL, "bisht", "cone", (1.62 * sx, 0, 3.85), (1.05, 1.0, 1.7), taper=(0.75, 0.75), rot=(180, 0, 0), seg=10)
    S(SL, "blue", "ring", (1.62 * sx, 0, 3.02), (1.06, 1.0, 0.12), seg=12, rings=4)
    F.accessory(SL, f"{side}ShoulderAttachment", (1.6 * sx, 0, 4.85))
BG = "BishtTrimGlow"  # the glowing lines on the bisht's front edges
for sx in (1, -1):
    S(BG, "glow", "box", (0.98 * sx, -0.74, 2.9), (0.05, 0.05, 4.0), rot=(0, -5 * sx, 0))
F.accessory(BG, "BodyFrontAttachment", (0, -0.66, 4.1))

# Water staff: white shaft up +Z, gold spiral, a golden cradle with the water drop on top
W = 4.0
WS, WSG = "WaterStaff", "WaterStaffGlow"
hero.shape(WS, "staff", "cyl", (W, 0, 2.2), (0.3, 0.3, 6.8), seg=8, smooth=True)
for i in range(10):
    a = i * 0.9
    hero.shape(WS, "gold", "box", (W + 0.16 * math.cos(a), 0.16 * math.sin(a), -0.6 + i * 0.6), (0.06, 0.06, 0.45),
               rot=(0, 0, math.degrees(a)))
hero.shape(WS, "gold", "cone", (W, 0, -1.4), (0.3, 0.3, 0.4), taper=(0.1, 0.1), rot=(180, 0, 0), seg=6)
hero.shape(WS, "gold", "cyl", (W, 0, 5.55), (0.5, 0.5, 0.25), seg=8)
for i in range(3):
    a = i * 2 * math.pi / 3
    d = (math.cos(a) * 0.6, math.sin(a) * 0.6, 1.0)
    hero.shape(WS, "gold", "cone", (W + 0.3 * math.cos(a), 0.3 * math.sin(a), 6.0), (0.12, 0.12, 1.0),
               taper=(0.3, 0.3), seg=5, direction=d)
hero.shape(WSG, "glow", "ball", (W, 0, 6.55), (0.85, 0.85, 0.85), seg=10, rings=7)
hero.shape(WSG, "glow", "cone", (W, 0, 7.15), (0.5, 0.5, 0.6), taper=(0.05, 0.05), seg=8)
hero.weapon(WS, grip=(W, 0, 0), extra=(WSG,))

tris = hero.finish()
print({"tris": hero.triangles(), "per_part": tris})
