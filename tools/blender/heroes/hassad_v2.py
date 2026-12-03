"""Hassad v2: turns the Tripo image-to-3D body (A-pose, 2M tris) into the KAFU hero
pipeline (15 R15 MeshParts + accessories + rig JSON, like kafu_blender.Hero.export),
plus the scythe weapon built from the traced side view.

Run inside Blender 5.2 (MCP), stage by stage:
    ns = {}; exec(open(r"...\\tools\\blender\\heroes\\hassad_v2.py", encoding="utf-8").read(), ns)
    ns["classify"]()        # parts as preview colours (work/hassad_v2_stage1.blend loaded)
    ns["build"]()           # split, pose arms down, cap, decimate, UV atlas
    ns["scythe"]()          # weapon from assets/heroes/hassad/scythe_profile.json
    ns["export"]()          # assets/export/Hassad_v2/Hassad.fbx + Hassad_rig.json + atlas

Units: 1 Blender unit = 1 stud, the hero faces -Y, his left is +X (same as kafu_blender).
Joint positions below are in the source frame (the Tripo mesh after it was turned to face -Y
and scaled to 6.4 studs); the body axis sits at y = BODY_Y and is moved to y = 0 at the end.
"""
import json
import math
import os

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

ROOT = r"C:\Users\xxtro\Documents\mobablox"
HERO_DIR = os.path.join(ROOT, "assets", "heroes", "hassad")
OUT_DIR = os.path.join(ROOT, "assets", "export", "Hassad_v2")
SRC = "HassadSrc"
BODY_Y = 0.25

# ---------------------------------------------------------------- joints (source frame)
J = {
    "Root": (0.0, BODY_Y, 3.15),
    "Waist": (0.0, BODY_Y, 3.55),
    "Neck": (0.0, 0.22, 5.30),
    "LeftShoulder": (0.80, 0.30, 4.80),
    "LeftElbow": (1.22, 0.30, 4.02),
    "LeftWrist": (1.56, 0.12, 3.38),
    "LeftHip": (0.40, 0.18, 3.00),
    "LeftKnee": (0.50, 0.20, 1.62),
    "LeftAnkle": (0.54, 0.25, 0.42),
}
HAND_END = (1.66, 0.05, 2.80)
for k in list(J):
    if k.startswith("Left"):
        x, y, z = J[k]
        J["Right" + k[4:]] = (-x, y, z)

PARTS = [
    "Head", "UpperTorso", "LowerTorso",
    "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand",
    "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot",
    "Cloak", "Flaps",
]
ACCESSORIES = {"Cloak": ("BodyBackAttachment", "UpperTorso"), "Flaps": ("WaistFrontAttachment", "LowerTorso")}
COLORS = [
    (0.95, 0.85, 0.2), (0.9, 0.2, 0.2), (0.6, 0.1, 0.1),
    (0.2, 0.5, 0.95), (0.1, 0.8, 0.9), (0.9, 0.9, 0.9), (0.2, 0.9, 0.3), (0.1, 0.5, 0.2), (0.7, 0.7, 0.7),
    (0.9, 0.5, 0.1), (0.95, 0.75, 0.5), (0.4, 0.2, 0.05), (0.7, 0.2, 0.9), (0.9, 0.6, 0.95), (0.3, 0.05, 0.4),
    (0.15, 0.15, 0.15), (1.0, 0.3, 0.6),
]

# Tuning for the split (studs)
NECK_CUT = 5.30      # Head = above this and near the head axis
HEAD_R = 0.62
WAIST_CUT = 3.50     # UpperTorso / LowerTorso
CROTCH_CUT = 2.80    # LowerTorso / legs
KNEE_CUT = 1.62
ANKLE_CUT = 0.45
ARM_R = (0.34, 0.27, 0.26)   # upper arm, forearm, hand
LEG_R_UP, LEG_R_LOW = 0.41, 0.31


def _seg_dist(p, a, b):
    """Distance from points p (N,3) to segment a-b, and the segment parameter t (unclamped)."""
    a, b = np.array(a), np.array(b)
    d = b - a
    L2 = float(d @ d)
    t = ((p - a) @ d) / L2
    q = a + np.clip(t, 0, 1)[:, None] * d
    return np.linalg.norm(p - q, axis=1), t


def _face_centres(me):
    n = len(me.polygons)
    c = np.empty(n * 3, np.float32)
    me.polygons.foreach_get("center", c)
    return c.reshape(n, 3)


def part_ids(me):
    """One part index per face (index into PARTS)."""
    P = _face_centres(me).astype(np.float64)
    x, y, z = P[:, 0], P[:, 1], P[:, 2]
    part = np.full(len(P), PARTS.index("UpperTorso"), np.int32)

    # lower body: LowerTorso core, legs, front flap, the rest is cloak
    low = z < WAIST_CUT
    part[low] = PARTS.index("Cloak")
    # what hangs in front of the hips belongs to the belt (Flaps); the back and sides to the cloak
    front = low & (z > 1.7) & (y < BODY_Y - 0.22) & (np.abs(x) < 0.72)
    part[front] = PARTS.index("Flaps")
    core = low & (z >= CROTCH_CUT) & (np.hypot(x / 0.80, (y - BODY_Y) / 0.68) < 1.0)
    part[core] = PARTS.index("LowerTorso")
    for side, s in (("Left", 1), ("Right", -1)):
        hip, knee, ank = (np.array(J[f"{side}{k}"]) for k in ("Hip", "Knee", "Ankle"))
        # horizontal distance to the leg axis at this height
        dxy_up = np.hypot(x - (hip[0] + (knee[0] - hip[0]) * (hip[2] - z) / (hip[2] - knee[2])), y - hip[1])
        dxy_lo = np.hypot(x - (knee[0] + (ank[0] - knee[0]) * (knee[2] - z) / (knee[2] - ank[2])), y - knee[1])
        leg_up = (z < CROTCH_CUT) & (z >= KNEE_CUT) & (dxy_up < LEG_R_UP) & (x * s > 0.05)
        leg_lo = (z < KNEE_CUT) & (dxy_lo < LEG_R_LOW + np.where(z < ANKLE_CUT, 0.35, 0.0)) & (x * s > 0.05)
        part[leg_up] = PARTS.index(f"{side}UpperLeg")
        part[leg_lo & (z >= ANKLE_CUT)] = PARTS.index(f"{side}LowerLeg")
        part[leg_lo & (z < ANKLE_CUT)] = PARTS.index(f"{side}Foot")
    flap = (z < CROTCH_CUT + 0.25) & (z > 1.5) & (np.abs(x) < 0.24) & (y < BODY_Y - 0.30)
    part[flap] = PARTS.index("Flaps")
    skirt = (z < CROTCH_CUT) & (z > 1.7) & (y < BODY_Y - 0.55) & (np.abs(x) < 0.72)
    part[skirt] = PARTS.index("Flaps")

    # arms (win over the torso)
    for side, s in (("Left", 1), ("Right", -1)):
        S, E, W = (np.array(J[f"{side}{k}"]) for k in ("Shoulder", "Elbow", "Wrist"))
        Hn = np.array((HAND_END[0] * s, HAND_END[1], HAND_END[2]))
        du, tu = _seg_dist(P, S, E)
        df, tf = _seg_dist(P, E, W)
        dh, th = _seg_dist(P, W, Hn)
        side_ok = (x * s > 0.58) & (y < 0.62)
        upper = side_ok & (tu > -0.35) & (tu <= 1.0) & (du < ARM_R[0]) & (z < 5.12)
        fore = side_ok & (tf > 0.0) & (tf <= 1.0) & (df < ARM_R[1])
        hand = side_ok & (th > 0.0) & (dh < ARM_R[2])
        part[upper] = PARTS.index(f"{side}UpperArm")
        part[fore] = PARTS.index(f"{side}LowerArm")
        part[hand] = PARTS.index(f"{side}Hand")

    # head
    head = (z > NECK_CUT) & (np.hypot(x, y - J["Neck"][1]) < HEAD_R)
    part[head] = PARTS.index("Head")
    return part


def classify():
    """Stores the part of every face and shows it as preview colours (material slots 1..)."""
    o = bpy.data.objects[SRC]
    me = o.data
    part = part_ids(me)
    attr = me.attributes.get("kafu_part") or me.attributes.new("kafu_part", "INT", "FACE")
    attr.data.foreach_set("value", part)
    while len(me.materials) > 1:
        me.materials.pop()
    for i, name in enumerate(PARTS):
        mat = bpy.data.materials.get("prev_" + name) or bpy.data.materials.new("prev_" + name)
        mat.use_nodes = True
        bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        bsdf.inputs["Base Color"].default_value = (*COLORS[i], 1)
        mat.diffuse_color = (*COLORS[i], 1)
        me.materials.append(mat)
    me.polygons.foreach_set("material_index", (part + 1).astype(np.int32))
    me.update()
    return {p: int((part == i).sum()) for i, p in enumerate(PARTS)}
