"""Sakhr (صخر), the stone tank: bald with a grey beard and glowing eyes, stone pauldrons and
gauntlets with glowing cracks, brown wrap robe with a red sash, and stones floating over his
shoulders. His right stone fist is the weapon; the left one is part of his hand.
Reference: docs/HERO_REFERENCES.md (Sakhr turnaround)."""
import importlib
import os
import sys

REPO = os.environ.get("KAFU_REPO", r"C:\Users\xxtro\Documents\mobablox")
sys.path.insert(0, os.path.join(REPO, "tools", "blender"))
import kafu_blender as K  # noqa: E402

importlib.reload(K)

PALETTE = {
    "skin": (112, 74, 50), "skin_shadow": (88, 57, 38), "eye_white": (236, 230, 220), "eye_dark": (25, 20, 18),
    "black": (22, 19, 18), "beard": (122, 116, 110), "robe": (98, 54, 36), "robe_dark": (70, 39, 27),
    "sash": (142, 52, 42), "stone": (112, 100, 92), "stone_dark": (80, 72, 66), "lava": (255, 132, 42),
    "trim": (150, 100, 70),
}

hero = K.Hero("Sakhr", PALETTE, os.path.join(REPO, "assets", "export"))
B = K.body(hero, {
    "skin": "skin", "width": 1.1, "depth": 1.08, "height": 1.04, "top": "robe", "top_trim": "robe_dark",
    "belt": "sash", "belt_trim": "sash", "pants": "robe_dark", "boots": "stone", "boots_trim": "stone_dark",
    "sleeves": "robe", "forearms": "stone", "gloves": "stone", "beard": "beard", "irises": "lava",
})
F, H = B["F"], B["H"]
S = F.shape


def cracks(part, centre, spread, n, seed):
    """Glowing lava lines across a stone."""
    import random
    rng = random.Random(seed)
    for _ in range(n):
        x = centre[0] + rng.uniform(-spread[0], spread[0])
        z = centre[2] + rng.uniform(-spread[2], spread[2])
        S(part, "lava", "box", (x, centre[1], z), (0.06, 0.04, rng.uniform(0.25, 0.5)), rot=(0, rng.uniform(-60, 60), 0))


# Robe wrap across the chest, a stone plate over the heart
for sx in (1, -1):
    S("UpperTorso", "robe_dark", "box", (0.25 * sx, -0.69, 4.1), (0.12, 0.05, 1.5), rot=(0, 30 * sx, 0))
S("UpperTorso", "stone", "rock", (0, -0.55, 4.75), (1.5, 0.5, 0.7), seed=3)
S("UpperTorso", "lava", "cone", (0, -0.79, 4.6), (0.3, 0.05, 0.4), taper=(0.1, 1), rot=(180, 0, 0), seg=4)
cracks("UpperTorso", (0, -0.74, 4.8), (0.5, 0, 0.12), 3, 5)

# Stone gauntlets, the big left fist and stone boots
for side, sx in K.SIDES:
    x = 1.6 * 1.1 * sx
    S(f"{side}LowerArm", "stone", "rock", (1.6 * sx, 0, 3.15), (1.05, 1.05, 0.95), seed=11 + sx)
    cracks(f"{side}LowerArm", (1.6 * sx, -0.44, 3.15), (0.2, 0, 0.2), 2, 20 + sx)
    S(f"{side}Foot", "stone", "rock", (0.55 * sx, -0.25, 0.38), (0.95, 1.2, 0.6), seed=31 + sx)
    S(f"{side}LowerLeg", "stone", "rock", (0.55 * sx, -0.05, 1.0), (0.9, 0.9, 0.9), seed=41 + sx)
    cracks(f"{side}LowerLeg", (0.55 * sx, -0.37, 1.0), (0.15, 0, 0.2), 1, 50 + sx)
S("LeftHand", "stone", "rock", (1.6, -0.05, 2.32), (1.3, 1.4, 1.25), seed=61)
S("LeftHand", "lava", "box", (1.6, -0.62, 2.32), (0.8, 0.05, 0.08))
cracks("LeftHand", (1.6, -0.6, 2.4), (0.25, 0, 0.2), 2, 62)

# Brow band of stone
H.shape("Head", "stone_dark", "box", (0, -0.47, 5.86), (0.86, 0.12, 0.12), bevel=0.03)

# Stone pauldrons with cracks, and the floating stones above them
for side, sx in K.SIDES:
    name = f"{side}Pauldron"
    S(name, "stone", "rock", (1.62 * sx, 0, 4.85), (1.5, 1.35, 0.95), seed=71 + sx)
    S(name, "stone_dark", "rock", (1.85 * sx, 0, 4.45), (1.0, 1.1, 0.6), seed=81 + sx)
    cracks(name, (1.62 * sx, -0.56, 4.85), (0.35, 0, 0.15), 3, 90 + sx)
    F.accessory(name, f"{side}ShoulderAttachment", (1.6 * sx, 0, 4.85))
FS = "FloatingStones"
for k, (x, z, size) in enumerate(((1.35, 5.7, 0.42), (1.75, 5.95, 0.34), (1.55, 5.45, 0.26))):
    for sx in (1, -1):
        S(FS, "stone_dark", "rock", (x * sx, 0.05, z), (size, size, size * 0.9), seed=100 + k * 2 + sx)
        S(FS, "lava", "box", (x * sx, -size / 2 + 0.03, z), (size * 0.6, 0.04, 0.05), rot=(0, 25 * sx, 0))
F.accessory(FS, "NeckAttachment", (0, 0, 4.95))

# Layered robe skirt with a patterned hem, and the sash ends
RB = "Robe"
S(RB, "robe", "cone", (0, 0, 2.1), (2.3, 1.62, 2.0), taper=(0.86, 0.8), seg=12, smooth=True)
S(RB, "trim", "ring", (0, 0, 1.14), (2.34, 1.66, 0.12), seg=16, rings=4)
for sx in (1, -1):
    S(RB, "sash", "box", (0.38 * sx, -0.75, 2.4), (0.36, 0.05, 1.3), rot=(0, 6 * sx, 0))
F.accessory(RB, "WaistCenterAttachment", (0, 0, 3.0))

# Right stone fist (the weapon): sits over the hand; knuckles forward (-Y), +Z out of the fist
W = 4.0
FI, FIG = "StoneFists", "StoneFistsGlow"
hero.shape(FI, "stone", "rock", (W, -0.05, 0), (1.45, 1.6, 1.4), seed=121)
for i in (-1, 0, 1):
    hero.shape(FI, "stone_dark", "rock", (W + 0.42 * i, -0.78, 0.25), (0.42, 0.4, 0.46), seed=130 + i)
hero.shape(FIG, "lava", "box", (W, -0.84, 0.02), (1.0, 0.05, 0.08))
hero.shape(FIG, "lava", "box", (W + 0.3, -0.82, -0.2), (0.06, 0.05, 0.5), rot=(0, 30, 0))
hero.shape(FIG, "lava", "box", (W - 0.73, 0.0, 0.1), (0.05, 0.9, 0.08))
hero.weapon(FI, grip=(W, 0, 0), trail_a=(W, -0.9, 0.5), trail_b=(W, -0.9, -0.5), extra=(FIG,))

tris = hero.finish()
print({"tris": hero.triangles(), "per_part": tris})
