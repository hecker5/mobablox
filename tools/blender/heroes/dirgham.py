"""Dirgham (ضرغام), the lion tank: golden lion helm and mane, gold pauldrons,
leather armour, red cape and a war hammer with glowing lion emblems.
Reference: docs/HERO_REFERENCES.md (Dirgham turnaround).

Run inside Blender:
    exec(open(r"<repo>/tools/blender/heroes/dirgham.py", encoding="utf-8").read())
"""
import importlib
import math
import os
import sys

REPO = os.environ.get("KAFU_REPO", r"C:\Users\xxtro\Documents\mobablox")
sys.path.insert(0, os.path.join(REPO, "tools", "blender"))
import kafu_blender  # noqa: E402

importlib.reload(kafu_blender)

PALETTE = {
    "skin": (150, 95, 62), "skin_shadow": (118, 72, 46), "beard": (42, 30, 24), "eye_white": (236, 230, 220),
    "eye_dark": (25, 20, 18), "mane": (205, 112, 42), "mane_dark": (150, 72, 26), "gold": (228, 176, 66),
    "gold_dark": (165, 116, 42), "glow": (255, 208, 96), "leather": (102, 66, 42), "leather_dark": (62, 41, 28),
    "armor": (94, 60, 42), "red": (160, 32, 34), "red_dark": (112, 24, 26), "iron": (74, 66, 62),
    "wood": (86, 54, 34), "black": (22, 19, 18),
}

hero = kafu_blender.Hero("Dirgham", PALETTE, os.path.join(REPO, "assets", "export"))
S = hero.shape
SIDES = (("Left", 1), ("Right", -1))  # his left is +X

# ---------------------------------------------------------------- joints
ARM_X, HIP_X = 1.6, 0.52
hero.joints({
    "Root": (0, 0, 2.95),
    "Waist": (0, 0, 3.32),
    "Neck": (0, 0, 4.95),
    "LeftShoulder": (1.2, 0, 4.6), "RightShoulder": (-1.2, 0, 4.6),
    "LeftElbow": (ARM_X, 0, 3.55), "RightElbow": (-ARM_X, 0, 3.55),
    "LeftWrist": (ARM_X, 0, 2.62), "RightWrist": (-ARM_X, 0, 2.62),
    "LeftHip": (HIP_X, 0, 2.8), "RightHip": (-HIP_X, 0, 2.8),
    "LeftKnee": (0.55, 0, 1.62), "RightKnee": (-0.55, 0, 1.62),
    "LeftAnkle": (0.55, 0, 0.46), "RightAnkle": (-0.55, 0, 0.46),
})

# ---------------------------------------------------------------- legs
for side, sx in SIDES:
    x = 0.55 * sx
    foot, lower, upper = f"{side}Foot", f"{side}LowerLeg", f"{side}UpperLeg"
    # Boot
    S(foot, "leather_dark", "box", (x, -0.12, 0.27), (0.72, 1.15, 0.46), bevel=0.1)
    S(foot, "gold", "box", (x, -0.56, 0.25), (0.76, 0.32, 0.42), bevel=0.08)
    S(foot, "black", "box", (x, -0.1, 0.04), (0.8, 1.22, 0.08))
    S(foot, "gold_dark", "cyl", (x, 0, 0.5), (0.8, 0.8, 0.16), seg=10)
    hero.attach(foot, f"{side}FootAttachment", (x, -0.1, 0.0))
    # Shin: boot shaft, golden greave and knee guard
    S(lower, "leather_dark", "cyl", (x, 0, 1.05), (0.68, 0.68, 1.2), taper=(1.2, 1.2), seg=10, smooth=True)
    S(lower, "gold", "box", (x, -0.36, 1.1), (0.34, 0.12, 0.85), rot=(-6, 0, 0), taper=(1.3, 1.0), bevel=0.04)
    S(lower, "gold", "ball", (x, -0.27, 1.62), (0.55, 0.36, 0.45), seg=10, rings=6)
    S(lower, "gold_dark", "cyl", (x, 0, 1.56), (0.9, 0.9, 0.14), seg=10)
    # Thigh: baggy red trousers, with balls over the knee and hip to hide the joints
    S(upper, "red_dark", "cyl", (x, 0, 2.25), (0.92, 0.92, 1.3), taper=(1.15, 1.15), seg=10, smooth=True)
    S(upper, "red_dark", "ball", (x, 0.02, 1.68), (0.8, 0.8, 0.66), seg=10, rings=6)
    S(upper, "red_dark", "ball", (HIP_X * sx, 0, 2.85), (0.98, 0.98, 0.7), seg=10, rings=6)

# ---------------------------------------------------------------- hips
S("LowerTorso", "red_dark", "box", (0, 0, 2.95), (1.95, 1.15, 0.8), taper=(1.05, 1.0), bevel=0.15)
S("LowerTorso", "leather", "box", (0, 0, 3.28), (2.08, 1.26, 0.3), bevel=0.05)
S("LowerTorso", "gold", "cyl", (0, -0.66, 3.28), (0.52, 0.52, 0.1), rot=(90, 0, 0), seg=10)
S("LowerTorso", "glow", "cyl", (0, -0.71, 3.28), (0.3, 0.3, 0.05), rot=(90, 0, 0), seg=10)
for side, sx in SIDES:
    # Armoured leather flaps over the thighs, gold trim at the bottom
    S("LowerTorso", "armor", "box", (0.86 * sx, -0.05, 2.88), (0.5, 1.05, 0.7), rot=(0, -8 * sx, 0), bevel=0.04)
    S("LowerTorso", "gold", "box", (0.91 * sx, -0.05, 2.54), (0.54, 1.08, 0.1), rot=(0, -8 * sx, 0))
hero.attach("LowerTorso", "WaistFrontAttachment", (0, -0.62, 3.0))
hero.attach("LowerTorso", "WaistBackAttachment", (0, 0.62, 3.0))
hero.attach("LowerTorso", "WaistCenterAttachment", (0, 0, 3.0))

# ---------------------------------------------------------------- chest
S("UpperTorso", "armor", "box", (0, 0, 4.15), (2.05, 1.3, 1.75), taper=(1.15, 1.04), bevel=0.2)
S("UpperTorso", "red", "box", (0, 0, 3.42), (1.95, 1.2, 0.25), bevel=0.05)
S("UpperTorso", "gold", "cyl", (0, -0.68, 4.3), (0.84, 0.84, 0.08), rot=(90, 0, 0), seg=12)
S("UpperTorso", "glow", "cyl", (0, -0.72, 4.3), (0.6, 0.6, 0.06), rot=(90, 0, 0), seg=12)
for side, sx in SIDES:
    S("UpperTorso", "leather_dark", "box", (0.55 * sx, -0.7, 4.0), (0.16, 0.06, 1.5), rot=(0, -18 * sx, 0))
    S("UpperTorso", "gold", "ball", (0.62 * sx, -0.66, 4.75), (0.24, 0.14, 0.24), seg=8, rings=6)
S("UpperTorso", "skin", "cyl", (0, 0, 4.95), (0.72, 0.72, 0.36), seg=10, smooth=True)
hero.attach("UpperTorso", "NeckAttachment", (0, 0, 4.95))
hero.attach("UpperTorso", "BodyFrontAttachment", (0, -0.66, 4.1))
hero.attach("UpperTorso", "BodyBackAttachment", (0, 0.66, 4.1))
hero.attach("UpperTorso", "LeftCollarAttachment", (1.0, 0, 4.95))
hero.attach("UpperTorso", "RightCollarAttachment", (-1.0, 0, 4.95))

# ---------------------------------------------------------------- head
S("Head", "skin", "ball", (0, 0.02, 5.55), (1.0, 1.0, 1.12), seg=14, rings=10)
S("Head", "beard", "ball", (0, -0.1, 5.2), (0.86, 0.66, 0.44), seg=12, rings=8)
S("Head", "beard", "cone", (0, -0.28, 5.0), (0.5, 0.4, 0.28), taper=(0.35, 0.35), rot=(180, 0, 0), seg=8)
S("Head", "skin_shadow", "box", (0, -0.47, 5.31), (0.22, 0.05, 0.05), bevel=0.01)
S("Head", "beard", "box", (0, -0.48, 5.37), (0.44, 0.08, 0.08), bevel=0.02)
S("Head", "skin_shadow", "box", (0, -0.5, 5.5), (0.16, 0.14, 0.22), taper=(0.7, 0.6))
for side, sx in SIDES:
    S("Head", "eye_white", "ball", (0.2 * sx, -0.45, 5.66), (0.15, 0.06, 0.09), seg=8, rings=4)
    S("Head", "eye_dark", "ball", (0.2 * sx, -0.48, 5.66), (0.07, 0.04, 0.07), seg=6, rings=4)
    S("Head", "beard", "box", (0.21 * sx, -0.47, 5.77), (0.26, 0.08, 0.07), rot=(0, -10 * sx, 0))
    S("Head", "skin", "ball", (0.5 * sx, 0, 5.55), (0.12, 0.2, 0.25), seg=8, rings=5)
hero.attach("Head", "FaceFrontAttachment", (0, -0.5, 5.55))
hero.attach("Head", "FaceCenterAttachment", (0, 0, 5.55))
hero.attach("Head", "HairAttachment", (0, 0, 6.1))
hero.attach("Head", "HatAttachment", (0, 0, 6.1))

# ---------------------------------------------------------------- arms
for side, sx in SIDES:
    x = ARM_X * sx
    upper, lower, hand = f"{side}UpperArm", f"{side}LowerArm", f"{side}Hand"
    S(upper, "skin", "ball", (1.55 * sx, 0, 4.5), (0.95, 0.9, 0.75), seg=12, rings=8)
    S(upper, "skin", "cyl", (x, 0, 4.05), (0.72, 0.72, 1.0), taper=(1.2, 1.2), seg=10, smooth=True)
    S(upper, "skin", "ball", (x, -0.12, 4.05), (0.7, 0.6, 0.7), seg=10, rings=6)
    S(upper, "red", "cyl", (1.58 * sx, 0, 4.5), (1.0, 1.0, 0.3), seg=12)
    S(upper, "skin", "ball", (x, 0, 3.56), (0.62, 0.62, 0.55), seg=10, rings=6)
    # Forearm with a leather bracer and gold rings
    S(lower, "skin", "cyl", (x, 0, 3.1), (0.64, 0.64, 0.9), taper=(1.18, 1.18), seg=10, smooth=True)
    S(lower, "leather_dark", "cyl", (x, 0, 3.05), (0.74, 0.74, 0.7), taper=(1.16, 1.16), seg=10, smooth=True)
    S(lower, "gold", "cyl", (x, 0, 3.42), (0.9, 0.9, 0.1), seg=10)
    S(lower, "gold", "cyl", (x, 0, 2.72), (0.8, 0.8, 0.1), seg=10)
    S(lower, "gold", "box", (x, -0.4, 3.07), (0.36, 0.06, 0.5), bevel=0.02)
    S(lower, "glow", "box", (x, -0.43, 3.07), (0.12, 0.03, 0.22), rot=(0, 45, 0))
    # Fist
    S(hand, "skin", "box", (x, -0.02, 2.37), (0.55, 0.6, 0.55), bevel=0.12)
    S(hand, "skin_shadow", "box", (x, -0.33, 2.34), (0.5, 0.06, 0.3), bevel=0.02)
    hero.attach(hand, f"{side}GripAttachment", (x, 0, 2.37), rot=(-90, 0, 0))
    hero.attach(upper, f"{side}ShoulderAttachment", (x, 0, 4.85))

# ---------------------------------------------------------------- accessories
# Lion helm with the mane (worn on the head)
HELM = "LionHelm"
S(HELM, "gold", "ball", (0, 0.1, 5.95), (1.14, 1.12, 0.72), seg=14, rings=8)
S(HELM, "gold", "box", (0, -0.47, 6.05), (0.46, 0.36, 0.3), taper=(0.75, 0.8), bevel=0.05)
S(HELM, "gold_dark", "ball", (0, -0.66, 6.02), (0.17, 0.1, 0.12), seg=8, rings=5)
for side, sx in SIDES:
    S(HELM, "gold", "cone", (0.4 * sx, -0.02, 6.34), (0.26, 0.2, 0.24), taper=(0.1, 0.1), seg=6)
    S(HELM, "glow", "ball", (0.14 * sx, -0.6, 6.13), (0.09, 0.04, 0.05), seg=6, rings=4)
    S(HELM, "gold", "box", (0.52 * sx, -0.14, 5.45), (0.12, 0.55, 0.55), rot=(0, 0, 12 * sx), bevel=0.03)
    S(HELM, "eye_white", "cone", (0.15 * sx, -0.6, 5.86), (0.1, 0.1, 0.16), taper=(0.1, 0.1), rot=(180, 0, 0), seg=6)
S(HELM, "mane", "ball", (0, 0.42, 5.6), (1.78, 1.2, 1.62), seg=14, rings=9)
S(HELM, "mane_dark", "ball", (0, 0.62, 4.85), (1.5, 0.75, 1.45), seg=12, rings=8)
for side, sx in SIDES:
    S(HELM, "mane", "ball", (0.74 * sx, 0.12, 5.4), (0.55, 0.75, 1.0), seg=10, rings=7)
# Long mane falling down his back, over the cape
S(HELM, "mane", "ball", (0, 0.82, 4.55), (1.4, 0.55, 1.75), seg=12, rings=8)
S(HELM, "mane_dark", "ball", (0, 0.86, 4.1), (1.0, 0.45, 1.0), seg=10, rings=6)
for k, x in enumerate((-0.4, 0.0, 0.4)):
    S(HELM, "mane", "cone", (x, 0.9, 3.75 + 0.1 * (k % 2)), (0.38, 0.3, 0.5), taper=(0.05, 0.05),
      rot=(180, 0, 0), seg=6)
for i, a in enumerate((-75, -45, -15, 15, 45, 75)):
    r = math.radians(a)
    d = (math.sin(r), math.cos(r), 0.15 + 0.1 * (i % 2))
    S(HELM, "mane_dark", "cone", (0.8 * d[0], 0.42 + 0.55 * d[1], 5.55 + 0.25 * (i % 2)), (0.5, 0.5, 0.7),
      taper=(0.05, 0.05), seg=6, direction=d)
hero.accessory(HELM, "HatAttachment", (0, 0, 6.1))

# Golden lion-paw pauldrons (worn on each upper arm)
for side, sx in SIDES:
    name = f"{side}Pauldron"
    S(name, "gold", "ball", (1.62 * sx, 0, 4.86), (1.25, 1.15, 0.78), seg=12, rings=7)
    S(name, "gold_dark", "cyl", (1.62 * sx, 0, 4.6), (1.22, 1.12, 0.12), seg=12)
    S(name, "mane", "ball", (1.3 * sx, 0.05, 5.02), (0.5, 0.95, 0.32), seg=8, rings=5)
    for k, o in enumerate((-0.32, 0.0, 0.32)):
        S(name, "eye_white", "cone", ((1.62 + 0.42) * sx, o, 4.5), (0.14, 0.14, 0.26), taper=(0.1, 0.1),
          rot=(180, 0, 0), seg=6)
    hero.accessory(name, f"{side}ShoulderAttachment", (ARM_X * sx, 0, 4.85))

# Red cape with a gold hem (worn on the back)
CAPE = "Cape"
rows = []
for r in range(8):
    t = r / 7
    z = 4.85 - t * 3.25
    half = 1.0 + 0.4 * t
    row = []
    for c in range(7):
        u = c / 6 * 2 - 1
        y = 0.7 + 0.45 * t * t + 0.18 * u * u
        row.append((u * half, y, z))
    rows.append(row)
hero.sheet(CAPE, "red", rows, thickness=0.06)
S(CAPE, "gold", "box", (0, 1.17, 1.62), (2.85, 0.1, 0.14), bevel=0.02)
S(CAPE, "gold", "box", (0, 0.68, 4.85), (2.05, 0.12, 0.12), bevel=0.02)
hero.accessory(CAPE, "BodyBackAttachment", (0, 0.66, 4.1))

# Front tabard (worn at the waist)
TAB = "Tabard"
S(TAB, "gold", "box", (0, -0.64, 2.45), (0.86, 0.04, 1.6), taper=(1.35, 1.0))
S(TAB, "red", "box", (0, -0.67, 2.47), (0.7, 0.04, 1.5), taper=(1.35, 1.0))
S(TAB, "gold", "box", (0, -0.7, 2.25), (0.3, 0.03, 0.3), rot=(0, 45, 0))
hero.accessory(TAB, "WaistFrontAttachment", (0, -0.62, 3.0))

# ---------------------------------------------------------------- hammer
# Built beside him at x = 4; the grip is where the fist holds it, the handle runs up +Z
W = 4.0
H = "Hammer"
S(H, "wood", "cyl", (W, 0, 0.8), (0.32, 0.32, 5.2), seg=8, smooth=True)
S(H, "leather", "cyl", (W, 0, 0.0), (0.38, 0.38, 1.1), seg=8)
for z in (1.5, 2.2, 2.9, -1.0):
    S(H, "glow", "cyl", (W, 0, z), (0.35, 0.35, 0.12), seg=8)
S(H, "gold", "cone", (W, 0, -2.0), (0.52, 0.52, 0.4), taper=(0.45, 0.45), rot=(180, 0, 0), seg=6)
S(H, "gold_dark", "ball", (W, 0, -1.78), (0.4, 0.4, 0.3), seg=8, rings=5)
S(H, "gold", "cyl", (W, 0, 3.45), (0.56, 0.56, 0.25), seg=8)
S(H, "iron", "box", (W, 0, 4.15), (1.25, 2.2, 1.3), bevel=0.1)
for sy in (1, -1):
    S(H, "gold", "cyl", (W, 1.15 * sy, 4.15), (1.56, 1.56, 0.3), rot=(90, 0, 22.5), seg=8)
    S(H, "gold_dark", "cyl", (W, 1.33 * sy, 4.15), (1.2, 1.2, 0.08), rot=(90, 0, 22.5), seg=8)
for sx in (1, -1):
    S(H, "gold", "cyl", (W + 0.63 * sx, 0, 4.15), (1.0, 1.0, 0.04), rot=(0, 90, 0), seg=10)
    S(H, "glow", "cyl", (W + 0.66 * sx, 0, 4.15), (0.8, 0.8, 0.05), rot=(0, 90, 0), seg=10)
for z in (4.82, 3.48):
    S(H, "gold", "box", (W, 0, z), (1.32, 2.25, 0.12))
hero.weapon(H, grip=(W, 0, 0.0), trail_a=(W, -1.4, 4.75), trail_b=(W, -1.4, 3.55))

tris = hero.finish()
print({"parts": len(tris), "tris": hero.triangles(), "per_part": tris})
