"""Siraj (سراج), the lantern healer: white turban with an amber gem, grey beard, white thobe and
a black bisht with wide sleeves and gold trim, sandals, and a glowing brass lantern.
Reference: docs/HERO_REFERENCES.md (Siraj turnaround)."""
import importlib
import os
import sys

REPO = os.environ.get("KAFU_REPO", r"C:\Users\xxtro\Documents\mobablox")
sys.path.insert(0, os.path.join(REPO, "tools", "blender"))
import kafu_blender as K  # noqa: E402

importlib.reload(K)

PALETTE = {
    "skin": (170, 120, 84), "skin_shadow": (136, 94, 64), "eye_white": (236, 230, 220), "eye_dark": (25, 20, 18),
    "black": (24, 22, 22), "beard": (130, 126, 120), "turban": (232, 226, 210), "thobe": (230, 224, 210),
    "bisht": (36, 32, 30), "gold": (214, 168, 72), "leather": (100, 64, 40), "glow": (255, 176, 64),
    "brass": (196, 150, 70), "copper": (140, 80, 50),
}

hero = K.Hero("Siraj", PALETTE, os.path.join(REPO, "assets", "export"))
B = K.body(hero, {
    "skin": "skin", "width": 0.86, "depth": 0.84, "height": 0.98, "top": "thobe", "top_trim": "thobe",
    "belt": "leather", "belt_trim": "gold", "pants": "thobe", "boots": "skin", "boots_trim": "leather",
    "tall_boots": False, "sleeves": "bisht", "forearms": "thobe", "beard": "beard", "brows": "beard",
})
F, H = B["F"], B["H"]
S = F.shape

S("UpperTorso", "thobe", "box", (0, -0.62, 4.85), (0.46, 0.12, 0.28))  # collar
for sx in (1, -1):  # sandal straps
    S(f"{('Left' if sx > 0 else 'Right')}Foot", "leather", "box", (0.55 * sx, -0.3, 0.4), (0.76, 0.2, 0.12))

TU = "Turban"
H.shape(TU, "turban", "ball", (0, 0.04, 5.95), (1.16, 1.16, 0.82), seg=14, rings=8)
for k in range(3):
    H.shape(TU, "turban", "ring", (0, 0.04, 5.72 + k * 0.16), (1.16 - k * 0.08, 1.16 - k * 0.08, 0.16), seg=14, rings=4)
H.shape(TU, "gold", "cyl", (0, -0.56, 5.98), (0.3, 0.3, 0.08), rot=(90, 0, 0), seg=10)
H.shape(TU, "glow", "ball", (0, -0.6, 5.98), (0.18, 0.1, 0.18), seg=8, rings=5)
H.accessory(TU, "HatAttachment", (0, 0, 6.1))

TH = "Thobe"
S(TH, "thobe", "cone", (0, 0, 1.9), (1.85, 1.3, 2.7), taper=(0.84, 0.88), rot=(180, 0, 0), seg=14, smooth=True)
F.accessory(TH, "WaistCenterAttachment", (0, 0, 3.0))

# Black bisht: open front with wide gold borders, wide sleeves
BI = "Bisht"
rows = []
for r in range(8):
    t = r / 7
    z = 4.95 - t * 4.1
    half = 1.2 + 0.4 * t
    rows.append([(u * half, 0.66 + 0.25 * t + 0.15 * u * u, z) for u in (-1, -0.66, -0.33, 0, 0.33, 0.66, 1)])
hero.sheet(BI, "bisht", [[F.p(v) for v in row] for row in rows], thickness=0.07)
S(BI, "gold", "box", (0, 0.92, 0.95), (3.3, 0.1, 0.2))
S(BI, "gold", "box", (0, 0.7, 4.92), (2.3, 0.14, 0.18))
for sx in (1, -1):
    S(BI, "bisht", "box", (1.1 * sx, -0.08, 2.8), (0.45, 1.35, 4.2), rot=(0, -5 * sx, 0), bevel=0.04)
    S(BI, "gold", "box", (0.9 * sx, -0.72, 2.8), (0.22, 0.08, 4.2), rot=(0, -5 * sx, 0))
    S(BI, "gold", "box", (1.2 * sx, -0.08, 0.78), (0.5, 1.38, 0.16))
F.accessory(BI, "BodyBackAttachment", (0, 0.66, 4.1))
# Wide sleeves, worn on the upper arms so they follow the arms
for side, sx in K.SIDES:
    SL = f"{side}Sleeve"
    S(SL, "bisht", "cone", (1.62 * sx, 0, 3.85), (1.05, 1.0, 1.7), taper=(0.75, 0.75), rot=(180, 0, 0), seg=10)
    S(SL, "gold", "ring", (1.62 * sx, 0, 3.02), (1.06, 1.0, 0.14), seg=12, rings=4)
    F.accessory(SL, f"{side}ShoulderAttachment", (1.6 * sx, 0, 4.85))

# Brass lantern hanging below the fist (-Z), ring handle in the hand
W = 4.0
LA, LAG = "Lantern", "LanternGlow"
hero.shape(LA, "brass", "ring", (W, 0, 0.0), (0.5, 0.5, 0.08), rot=(90, 0, 0), seg=10, rings=4)
hero.shape(LA, "copper", "cyl", (W, 0, -0.55), (0.12, 0.12, 0.6), seg=6)
hero.shape(LA, "brass", "cone", (W, 0, -0.95), (1.0, 1.0, 0.5), taper=(0.35, 0.35), seg=8)
hero.shape(LA, "copper", "cyl", (W, 0, -1.25), (1.1, 1.1, 0.14), seg=8)
for i in range(8):
    import math
    a = math.radians(i * 45 + 22.5)
    hero.shape(LA, "brass", "box", (W + 0.47 * math.cos(a), 0.47 * math.sin(a), -1.75), (0.08, 0.08, 1.0))
hero.shape(LA, "copper", "cyl", (W, 0, -2.3), (1.1, 1.1, 0.14), seg=8)
hero.shape(LA, "brass", "cone", (W, 0, -2.6), (0.8, 0.8, 0.45), taper=(0.2, 0.2), rot=(180, 0, 0), seg=8)
hero.shape(LAG, "glow", "cyl", (W, 0, -1.75), (0.88, 0.88, 0.95), seg=8)
hero.weapon(LA, grip=(W, 0, 0), extra=(LAG,))

tris = hero.finish()
print({"tris": hero.triangles(), "per_part": tris})
