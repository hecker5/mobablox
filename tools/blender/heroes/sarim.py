"""Sarim (صارم), the knight tank: silver plate with a glowing blue Y on the chest, helmet with a
blue plume, navy cape and tabard, and a great sword that folds into a tower shield.
Reference: docs/HERO_REFERENCES.md (Sarim turnaround)."""
import importlib
import os
import sys

REPO = os.environ.get("KAFU_REPO", r"C:\Users\xxtro\Documents\mobablox")
sys.path.insert(0, os.path.join(REPO, "tools", "blender"))
import kafu_blender as K  # noqa: E402

importlib.reload(K)

PALETTE = {
    "skin": (160, 112, 76), "skin_shadow": (126, 86, 58), "eye_white": (236, 230, 220), "eye_dark": (25, 20, 18),
    "black": (22, 19, 18), "beard": (32, 26, 22), "steel": (196, 200, 210), "steel_dark": (128, 134, 150),
    "navy": (38, 48, 118), "navy_dark": (26, 32, 78), "silver": (214, 218, 226), "glow": (90, 175, 255),
    "gold": (218, 172, 72), "plume": (40, 82, 255), "leather": (82, 60, 46),
}

hero = K.Hero("Sarim", PALETTE, os.path.join(REPO, "assets", "export"))
B = K.body(hero, {
    "skin": "skin", "height": 1.02, "top": "steel", "top_trim": "navy", "belt": "leather", "belt_trim": "gold",
    "pants": "navy_dark", "boots": "steel", "boots_trim": "steel_dark", "sleeves": "navy_dark",
    "forearms": "steel", "gloves": "steel", "cuffs": "steel_dark", "beard": "beard", "beard_style": "short",
})
F, H = B["F"], B["H"]
S = F.shape

# Chest plate: the glowing Y, plate lines and the shoulder medallions
S("UpperTorso", "glow", "box", (0, -0.72, 3.95), (0.1, 0.05, 0.95))
for sx in (1, -1):
    S("UpperTorso", "glow", "box", (0.22 * sx, -0.72, 4.6), (0.1, 0.05, 0.55), rot=(0, 35 * sx, 0))
    S("UpperTorso", "steel_dark", "box", (0.62 * sx, -0.7, 4.0), (0.06, 0.05, 1.2), rot=(0, -8 * sx, 0))
    S("UpperTorso", "gold", "cyl", (0.82 * sx, -0.66, 4.75), (0.34, 0.34, 0.06), rot=(90, 0, 0), seg=10)
    # Knee guards and thigh plates
    S(f"{('Left' if sx > 0 else 'Right')}UpperLeg", "steel", "ball", (0.55 * sx, -0.3, 1.72), (0.55, 0.36, 0.5),
      seg=10, rings=6)
    S(f"{('Left' if sx > 0 else 'Right')}LowerLeg", "steel_dark", "box", (0.55 * sx, -0.36, 1.05),
      (0.36, 0.1, 0.9), taper=(1.25, 1.0), bevel=0.04)

# Helmet with cheek guards, nose guard and the blue plume
HL = "KnightHelm"
H.shape(HL, "steel", "ball", (0, 0.08, 5.9), (1.16, 1.16, 0.86), seg=14, rings=8)
H.shape(HL, "steel", "box", (0, -0.52, 5.62), (0.1, 0.06, 0.4))
for sx in (1, -1):
    H.shape(HL, "steel", "box", (0.5 * sx, -0.12, 5.4), (0.12, 0.62, 0.6), rot=(0, 0, 10 * sx), bevel=0.03)
H.shape(HL, "steel_dark", "ring", (0, 0.06, 5.66), (1.18, 1.18, 0.1), seg=16, rings=4)
H.shape(HL, "plume", "ball", (0, 0.12, 6.52), (0.22, 1.15, 0.72), seg=10, rings=7)
H.shape(HL, "plume", "ball", (0, 0.62, 6.1), (0.2, 0.7, 1.0), seg=10, rings=7)
H.shape(HL, "steel_dark", "box", (0, 0.1, 6.25), (0.16, 0.9, 0.12))
H.accessory(HL, "HatAttachment", (0, 0, 6.1))

# Layered pauldrons with a gold star medallion
for side, sx in K.SIDES:
    name = f"{side}Pauldron"
    S(name, "steel", "ball", (1.62 * sx, 0, 4.86), (1.28, 1.16, 0.8), seg=12, rings=7)
    S(name, "steel_dark", "ball", (1.75 * sx, 0, 4.55), (1.12, 1.06, 0.5), seg=12, rings=6)
    S(name, "steel", "ball", (1.82 * sx, 0, 4.32), (0.98, 0.98, 0.4), seg=12, rings=6)
    F.accessory(name, f"{side}ShoulderAttachment", (1.6 * sx, 0, 4.85))

# Navy cape with a silver hem, down to the ankles
CAPE = "Cape"
rows = []
for r in range(8):
    t = r / 7
    z = 4.9 - t * 4.05
    half = 1.05 + 0.45 * t
    rows.append([(u * half, 0.7 + 0.35 * t * t + 0.18 * u * u, z) for u in (-1, -0.66, -0.33, 0, 0.33, 0.66, 1)])
hero.sheet(CAPE, "navy", [[F.p(v) for v in row] for row in rows], thickness=0.06)
S(CAPE, "silver", "box", (0, 1.06, 0.92), (3.0, 0.1, 0.14))
S(CAPE, "silver", "box", (0, 0.68, 4.88), (2.1, 0.12, 0.12))
F.accessory(CAPE, "BodyBackAttachment", (0, 0.66, 4.1))

# Tabard at the front, and steel tassets over the thighs
TAB = "Tabard"
S(TAB, "silver", "box", (0, -0.64, 2.3), (0.82, 0.04, 1.9), taper=(1.3, 1.0))
S(TAB, "navy", "box", (0, -0.67, 2.32), (0.68, 0.04, 1.8), taper=(1.3, 1.0))
S(TAB, "silver", "box", (0, -0.7, 1.95), (0.26, 0.03, 0.4), rot=(0, 45, 0))
for sx in (1, -1):
    S(TAB, "steel", "box", (0.62 * sx, -0.5, 2.55), (0.62, 0.12, 0.75), rot=(-8, 0, -6 * sx), bevel=0.04)
F.accessory(TAB, "WaistFrontAttachment", (0, -0.62, 3.0))

# Great sword (Sword form) that folds into a tower shield (Shield form); handle runs up +Z
W = 4.0
GS, BL, BLG, SH, SHG = "GreatSword", "GreatSwordBlade", "GreatSwordBladeGlow", "GreatSwordShield", "GreatSwordShieldGlow"
hero.shape(GS, "leather", "cyl", (W, 0, 0), (0.36, 0.36, 1.4), seg=8, smooth=True)
hero.shape(GS, "gold", "box", (W, 0, 0.85), (0.4, 2.0, 0.32), taper=(1.0, 0.7), bevel=0.05)
hero.shape(GS, "glow", "ball", (W, -0.02, 0.85), (0.3, 0.3, 0.36), seg=6, rings=4)
hero.shape(GS, "gold", "cone", (W, 0, -0.95), (0.42, 0.42, 0.5), taper=(0.1, 0.1), rot=(180, 0, 0), seg=4)
hero.shape(BL, "steel", "box", (W, 0, 4.4), (0.26, 1.34, 6.6), taper=(1.0, 0.82), bevel=0.04)
hero.shape(BL, "steel", "cone", (W, 0, 8.05), (0.26, 1.1, 0.75), taper=(1.0, 0.05), seg=4, rot=(0, 0, 45))
hero.shape(BLG, "glow", "box", (W, 0, 4.3), (0.3, 0.2, 6.0))
hero.shape(SH, "steel", "box", (W, -1.2, 1.2), (4.6, 0.42, 6.6), bevel=0.12)
hero.shape(SH, "gold", "box", (W, -1.42, 1.2), (4.9, 0.12, 0.3))
for sx in (1, -1):
    hero.shape(SH, "gold", "box", (W + 2.35 * sx, -1.2, 1.2), (0.3, 0.5, 6.8))
hero.shape(SH, "navy", "box", (W, -1.43, 1.2), (3.4, 0.06, 5.2))
hero.shape(SHG, "glow", "box", (W, -1.48, 1.6), (1.3, 0.06, 1.3), rot=(0, 45, 0))
hero.weapon(GS, grip=(W, 0, 0), trail_a=(W, 0, 8.3), trail_b=(W, 0, 1.3), extra=(BL, BLG, SH, SHG),
            forms={BL: "Sword", BLG: "Sword", SH: "Shield", SHG: "Shield"}, default_form="Sword")

tris = hero.finish()
print({"tris": hero.triangles(), "per_part": tris})
