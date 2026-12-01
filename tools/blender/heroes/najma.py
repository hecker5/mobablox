"""Najma (نجمة), the star healer, dressed modestly: a violet headscarf under a ring of small stars,
a long lavender dress with a gold star and sash, a wide violet cloak with gold stars, violet
boots, and a glowing crystal in her hand (her big orb floats beside her in game).
Reference: docs/HERO_REFERENCES.md (Najma turnaround), made modest: hair covered, loose clothes."""
import importlib
import math
import os
import sys

REPO = os.environ.get("KAFU_REPO", r"C:\Users\xxtro\Documents\mobablox")
sys.path.insert(0, os.path.join(REPO, "tools", "blender"))
import kafu_blender as K  # noqa: E402

importlib.reload(K)

PALETTE = {
    "skin": (196, 150, 118), "skin_shadow": (160, 118, 90), "eye_white": (236, 230, 220), "eye_dark": (52, 40, 70),
    "black": (30, 24, 34), "brows": (60, 42, 34), "scarf": (104, 64, 148), "scarf_dark": (78, 46, 116),
    "dress": (186, 160, 214), "dress_dark": (150, 124, 186), "cloak": (110, 56, 150), "gold": (226, 184, 90),
    "boots": (120, 96, 150), "glow": (200, 170, 255), "star": (255, 222, 130), "lips": (176, 110, 100),
}

hero = K.Hero("Najma", PALETTE, os.path.join(REPO, "assets", "export"))
B = K.body(hero, {
    "skin": "skin", "width": 0.72, "depth": 0.74, "height": 0.95, "head": 0.95, "top": "dress",
    "top_trim": "dress_dark", "belt": "gold", "belt_trim": "star", "pants": "dress_dark", "boots": "boots",
    "boots_trim": "scarf_dark", "sleeves": "dress", "forearms": "dress", "cuffs": "gold", "brows": "brows",
    "brow_size": (0.22, 0.05, 0.035), "mouth": "lips",
})
F, H = B["F"], B["H"]
S = F.shape

# Gold star on the chest
for a in (0, 45, 90, 135):
    S("UpperTorso", "star", "box", (0, -0.7, 4.3), (0.06, 0.04, 0.55 if a % 90 == 0 else 0.32), rot=(0, a, 0))

# Headscarf covering hair and neck
HJ = "Headscarf"
H.shape(HJ, "scarf", "ball", (0, 0.28, 5.7), (1.22, 1.3, 1.36), seg=14, rings=9)
for sx in (1, -1):
    H.shape(HJ, "scarf", "box", (0.55 * sx, -0.12, 5.45), (0.14, 0.6, 1.0), taper=(1.0, 0.8), bevel=0.04)
H.shape(HJ, "scarf", "box", (0, -0.36, 6.12), (0.9, 0.3, 0.2), bevel=0.06)
H.shape(HJ, "scarf_dark", "cone", (0, 0.05, 4.85), (1.5, 1.25, 0.75), taper=(0.6, 0.6), seg=12)
H.shape(HJ, "gold", "ring", (0, 0.1, 6.05), (1.0, 1.0, 0.06), seg=16, rings=4)
H.accessory(HJ, "HatAttachment", (0, 0, 6.1))

# Ring of small stars floating above her head
ST = "StarCrownGlow"
for i in range(7):
    a = math.radians(-90 + (i - 3) * 28)
    size = 0.34 if i == 3 else 0.2
    H.shape(ST, "star", "cone", (0.62 * math.cos(a), 0.3 + 0.62 * math.sin(a) * 0.4, 6.55 + (0.12 if i == 3 else 0)),
            (size, size * 0.4, size * 1.4), taper=(0.05, 0.05), seg=4)
H.accessory(ST, "HairAttachment", (0, 0, 6.1))

# Long dress with the gold sash hanging in front
DR = "Dress"
S(DR, "dress", "cone", (0, 0, 1.9), (2.4, 1.6, 2.6), taper=(0.66, 0.72), seg=14, smooth=True)
S(DR, "gold", "ring", (0, 0, 0.62), (2.42, 1.62, 0.1), seg=16, rings=4)
S(DR, "gold", "box", (0.3, -0.62, 2.25), (0.32, 0.06, 1.7), rot=(0, -6, 0))
S(DR, "gold", "box", (0.05, -0.62, 2.45), (0.26, 0.06, 1.2), rot=(0, 4, 0))
F.accessory(DR, "WaistCenterAttachment", (0, 0, 3.0))

# Wide violet cloak with gold stars on the hem
CL = "Cloak"
rows = []
for r in range(8):
    t = r / 7
    z = 4.95 - t * 4.2
    half = 1.15 + 0.7 * t
    rows.append([(u * half, 0.65 + 0.35 * t + 0.2 * u * u, z) for u in (-1, -0.66, -0.33, 0, 0.33, 0.66, 1)])
hero.sheet(CL, "cloak", [[F.p(v) for v in row] for row in rows], thickness=0.06)
S(CL, "gold", "box", (0, 1.05, 0.8), (3.6, 0.1, 0.14))
for x in (-0.9, 0, 0.9):  # small diamond stars on the hem
    size = 0.34 if x == 0 else 0.22
    S(CL, "gold", "box", (x, 1.08, 1.2), (size, 0.04, size), rot=(0, 45, 0))
F.accessory(CL, "BodyBackAttachment", (0, 0.66, 4.1))

# Glowing crystal held in her hand
W = 4.0
OR, ORG = "Orb", "OrbGlow"
hero.shape(OR, "gold", "ball", (W, 0, 0), (0.4, 0.4, 0.4), seg=8, rings=5)
hero.shape(ORG, "glow", "cone", (W, 0, 0.55), (0.36, 0.36, 0.5), taper=(1.0, 1.0), seg=6)
hero.shape(ORG, "glow", "cone", (W, 0, 1.0), (0.36, 0.36, 0.4), taper=(0.05, 0.05), seg=6)
hero.weapon(OR, grip=(W, 0, 0), extra=(ORG,))

tris = hero.finish()
print({"tris": hero.triangles(), "per_part": tris})
