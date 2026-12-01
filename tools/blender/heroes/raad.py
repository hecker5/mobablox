"""Raad (رعد), the heavy gunner: rolled-up tan shirt, olive tactical vest with a glowing badge,
crossed ammo belts, desert camo trousers with knee pads, goggles on his head and a machine gun
with a gold drum magazine.
Reference: docs/HERO_REFERENCES.md (Raad turnaround)."""
import importlib
import os
import sys

REPO = os.environ.get("KAFU_REPO", r"C:\Users\xxtro\Documents\mobablox")
sys.path.insert(0, os.path.join(REPO, "tools", "blender"))
import kafu_blender as K  # noqa: E402

importlib.reload(K)

PALETTE = {
    "skin": (166, 110, 74), "skin_shadow": (132, 86, 56), "eye_white": (236, 230, 220), "eye_dark": (25, 20, 18),
    "black": (22, 19, 18), "hair": (24, 20, 18), "shirt": (196, 170, 128), "vest": (92, 96, 62),
    "vest_dark": (66, 70, 46), "camo": (190, 160, 118), "camo_dark": (150, 118, 82), "boots": (184, 154, 108),
    "pad": (74, 70, 64), "brass": (226, 180, 70), "glow": (255, 220, 60), "gun": (62, 62, 66),
    "wood": (126, 70, 42), "glove": (92, 86, 66),
}

hero = K.Hero("Raad", PALETTE, os.path.join(REPO, "assets", "export"))
B = K.body(hero, {
    "skin": "skin", "width": 1.0, "height": 1.0, "top": "vest", "top_trim": "shirt", "belt": "vest_dark",
    "belt_trim": "brass", "pants": "camo", "boots": "boots", "boots_trim": "camo_dark", "sleeves": "shirt",
    "forearms": None, "gloves": "glove", "cuffs": "shirt", "hair": "hair", "beard": "hair", "beard_style": "short",
})
F, H = B["F"], B["H"]
S = F.shape

# Vest pockets, the glowing badge and the crossed ammo belts
for sx in (1, -1):
    S("UpperTorso", "vest_dark", "box", (0.5 * sx, -0.7, 3.75), (0.5, 0.1, 0.45), bevel=0.03)
    S("UpperTorso", "brass", "box", (0, -0.73, 4.15), (0.22, 0.12, 2.5), rot=(0, 38 * sx, 0))
    S("UpperTorso", "black", "box", (0, -0.76, 4.15), (0.08, 0.06, 2.5), rot=(0, 38 * sx, 0))
    S("UpperTorso", "brass", "box", (0, 0.73, 4.15), (0.22, 0.12, 2.5), rot=(0, 38 * sx, 0))
S("UpperTorso", "glow", "cone", (0.55, -0.72, 4.55), (0.36, 0.06, 0.4), taper=(1.0, 1.0), rot=(180, 0, 0), seg=4)
S("UpperTorso", "shirt", "box", (0, -0.6, 4.88), (0.7, 0.14, 0.22))
# Camo patches, thigh pouches and knee pads
for side, sx in K.SIDES:
    S(f"{side}UpperLeg", "camo_dark", "box", (0.55 * sx + 0.3 * sx, -0.1, 2.3), (0.3, 0.45, 0.4), bevel=0.04)
    S(f"{side}UpperLeg", "camo_dark", "ball", (0.5 * sx, -0.4, 2.6), (0.35, 0.12, 0.3), seg=6, rings=4)
    S(f"{side}LowerLeg", "pad", "box", (0.55 * sx, -0.4, 1.6), (0.55, 0.2, 0.6), bevel=0.08)
# Belt pouches on the back
for i in range(4):
    S("LowerTorso", "vest_dark", "box", (-0.66 + i * 0.44, 0.66, 3.15), (0.38, 0.16, 0.45), bevel=0.03)

# Goggles pushed up on his head
GG = "Goggles"
H.shape(GG, "black", "ring", (0, 0.02, 5.92), (1.06, 1.06, 0.1), seg=16, rings=4)
for sx in (1, -1):
    H.shape(GG, "gun", "cyl", (0.2 * sx, -0.46, 5.95), (0.3, 0.3, 0.14), rot=(90, 0, 0), seg=10)
    H.shape(GG, "brass", "cyl", (0.2 * sx, -0.54, 5.95), (0.24, 0.24, 0.04), rot=(90, 0, 0), seg=10)
H.accessory(GG, "HatAttachment", (0, 0, 6.1))

# Armoured shoulder pads
for side, sx in K.SIDES:
    name = f"{side}Pauldron"
    S(name, "pad", "ball", (1.62 * sx, 0, 4.8), (1.1, 1.05, 0.62), seg=10, rings=6)
    S(name, "glow", "box", (1.95 * sx, -0.2, 4.7), (0.06, 0.12, 0.4))
    F.accessory(name, f"{side}ShoulderAttachment", (1.6 * sx, 0, 4.85))

# Machine gun: forward is -Y, up is +Z, the grip at the origin
W = 4.0
MG, MGG = "MachineGun", "MachineGunGlow"
hero.shape(MG, "gun", "box", (W, -0.8, 0.6), (0.8, 3.0, 0.9), bevel=0.06)
hero.shape(MG, "gun", "cyl", (W, -3.5, 0.7), (0.35, 0.35, 2.6), rot=(90, 0, 0), seg=8)
hero.shape(MG, "gun", "cyl", (W, -4.85, 0.7), (0.48, 0.48, 0.3), rot=(90, 0, 0), seg=6)
hero.shape(MG, "brass", "cyl", (W, -1.1, 0), (1.1, 1.1, 0.6), rot=(0, 90, 0), seg=14)
hero.shape(MG, "wood", "box", (W, 1.2, 0.5), (0.5, 1.4, 0.7), taper=(1.0, 1.0), bevel=0.06)
hero.shape(MG, "gun", "box", (W, 0, -0.2), (0.4, 0.5, 1.0), rot=(15, 0, 0))
hero.shape(MG, "gun", "box", (W, -1.2, 1.25), (0.2, 0.9, 0.3))
hero.shape(MGG, "glow", "box", (W, -0.8, 1.1), (0.82, 2.4, 0.15))
hero.weapon(MG, grip=(W, 0, 0), extra=(MGG,))

tris = hero.finish()
print({"tris": hero.triangles(), "per_part": tris})
