"""Theeb (ذيب), the wolf sniper: a grey wolf pelt over his head and shoulders with glowing green
eyes, green scarf, olive field jacket with leather straps and pouches, a backpack, and a long
rifle with a glowing green scope.
Reference: docs/HERO_REFERENCES.md (Theeb turnaround)."""
import importlib
import os
import sys

REPO = os.environ.get("KAFU_REPO", r"C:\Users\xxtro\Documents\mobablox")
sys.path.insert(0, os.path.join(REPO, "tools", "blender"))
import kafu_blender as K  # noqa: E402

importlib.reload(K)

PALETTE = {
    "skin": (172, 124, 90), "skin_shadow": (138, 96, 68), "eye_white": (236, 230, 220), "eye_dark": (25, 20, 18),
    "black": (22, 19, 18), "beard": (40, 32, 26), "fur": (132, 130, 128), "fur_dark": (96, 94, 92),
    "fur_light": (176, 174, 170), "jacket": (96, 98, 78), "jacket_dark": (74, 76, 60), "scarf": (82, 112, 60),
    "leather": (112, 72, 44), "boots": (120, 98, 76), "glow": (110, 255, 90), "gun": (52, 54, 56),
    "wood": (128, 74, 40), "wrap": (196, 180, 150),
}

hero = K.Hero("Theeb", PALETTE, os.path.join(REPO, "assets", "export"))
B = K.body(hero, {
    "skin": "skin", "width": 0.82, "depth": 0.8, "height": 1.0, "top": "jacket", "top_trim": "jacket_dark",
    "belt": "leather", "belt_trim": "leather", "pants": "jacket", "boots": "boots", "boots_trim": "leather",
    "sleeves": "jacket", "forearms": "leather", "gloves": None, "cuffs": "wrap",
    "beard": "beard", "beard_style": "short",
})
F, H = B["F"], B["H"]
S = F.shape

# Chest pockets, shoulder straps and belt pouches
for sx in (1, -1):
    S("UpperTorso", "jacket_dark", "box", (0.45 * sx, -0.69, 4.3), (0.5, 0.08, 0.45), bevel=0.03)
    S("UpperTorso", "leather", "box", (0.62 * sx, -0.68, 4.2), (0.14, 0.05, 1.6))
    S("LowerTorso", "leather", "box", (0.6 * sx, -0.66, 3.15), (0.42, 0.18, 0.4), bevel=0.04)
    S(f"{('Left' if sx > 0 else 'Right')}UpperLeg", "jacket_dark", "box", (0.85 * sx, -0.05, 2.1), (0.25, 0.5, 0.5),
      bevel=0.04)

# Wolf pelt: the wolf's head over his head, fur over shoulders and back
WP = "WolfPelt"
H.shape(WP, "fur", "ball", (0, 0.2, 5.92), (1.3, 1.3, 0.95), seg=14, rings=8)
H.shape(WP, "fur", "box", (0, -0.78, 6.05), (0.5, 0.36, 0.62), taper=(0.65, 0.7), rot=(90, 0, 0), bevel=0.05)
H.shape(WP, "black", "ball", (0, -1.1, 6.07), (0.16, 0.1, 0.12), seg=6, rings=4)
H.shape(WP, "fur_light", "box", (0, -0.8, 5.88), (0.34, 0.5, 0.08))
for sx in (1, -1):
    H.shape(WP, "fur", "cone", (0.38 * sx, 0.0, 6.48), (0.32, 0.22, 0.42), taper=(0.1, 0.1), seg=4)
    H.shape(WP, "glow", "ball", (0.2 * sx, -0.66, 6.22), (0.1, 0.05, 0.07), seg=6, rings=4)
    H.shape(WP, "fur", "ball", (0.66 * sx, 0.15, 5.3), (0.42, 0.9, 1.2), seg=10, rings=7)
S(WP, "fur", "ball", (0, 0.5, 4.75), (2.2, 0.9, 1.1), seg=14, rings=8)
S(WP, "fur_dark", "ball", (0, 0.66, 4.2), (1.8, 0.6, 1.3), seg=12, rings=7)
for sx in (1, -1):
    S(WP, "fur", "ball", (1.25 * sx, 0, 4.85), (0.8, 1.05, 0.55), seg=10, rings=6)
H.accessory(WP, "HatAttachment", (0, 0, 6.1))

# Green scarf around the neck, ends hanging in front
SC = "Scarf"
S(SC, "scarf", "ring", (0, -0.05, 4.95), (1.45, 1.2, 0.38), seg=14, rings=6)
S(SC, "scarf", "box", (0.3, -0.72, 3.9), (0.34, 0.08, 1.9), rot=(0, -4, 0), bevel=0.03)
S(SC, "scarf", "box", (-0.12, -0.7, 4.2), (0.3, 0.08, 1.2), rot=(0, 6, 0), bevel=0.03)
F.accessory(SC, "NeckAttachment", (0, 0, 4.95))

# Long coat tails over the trousers, and the backpack
CT = "CoatTails"
S(CT, "jacket", "box", (0, -0.6, 2.35), (1.9, 0.08, 1.5), taper=(1.05, 1.0), bevel=0.03)
S(CT, "wrap", "box", (0, -0.65, 1.7), (1.95, 0.06, 0.14))
for sx in (1, -1):
    S(CT, "jacket", "box", (1.0 * sx, 0, 2.35), (0.08, 1.2, 1.5))
F.accessory(CT, "WaistCenterAttachment", (0, 0, 3.0))
BP = "Backpack"
S(BP, "leather", "box", (0, 0.95, 3.7), (1.4, 0.6, 1.5), bevel=0.1)
S(BP, "leather", "box", (0, 1.27, 3.45), (1.0, 0.12, 0.6), bevel=0.04)
for sx in (1, -1):
    S(BP, "leather", "box", (0.85 * sx, 0.95, 3.3), (0.3, 0.5, 0.6), bevel=0.05)
F.accessory(BP, "BodyBackAttachment", (0, 0.66, 4.1))

# Sniper rifle: forward is -Y, up is +Z, the grip at the origin
W = 4.0
SN, SNG = "Sniper", "SniperGlow"
hero.shape(SN, "wood", "box", (W, 1.3, 0.45), (0.4, 1.8, 0.8), bevel=0.05)
hero.shape(SN, "wood", "box", (W, -1.4, 0.45), (0.42, 2.6, 0.42), bevel=0.04)
hero.shape(SN, "gun", "box", (W, -0.9, 0.7), (0.45, 2.6, 0.5), bevel=0.04)
hero.shape(SN, "gun", "cyl", (W, -4.6, 0.7), (0.2, 0.2, 4.2), rot=(90, 0, 0), seg=8)
hero.shape(SN, "gun", "cyl", (W, -6.75, 0.7), (0.3, 0.3, 0.3), rot=(90, 0, 0), seg=6)
hero.shape(SN, "gun", "cyl", (W, -1.0, 1.2), (0.38, 0.38, 1.6), rot=(90, 0, 0), seg=10)
hero.shape(SN, "gun", "box", (W, 0.05, -0.2), (0.3, 0.4, 0.8), rot=(15, 0, 0))
hero.shape(SNG, "glow", "cyl", (W, -1.82, 1.2), (0.32, 0.32, 0.05), rot=(90, 0, 0), seg=10)
hero.weapon(SN, grip=(W, 0, 0), extra=(SNG,))

tris = hero.finish()
print({"tris": hero.triangles(), "per_part": tris})
