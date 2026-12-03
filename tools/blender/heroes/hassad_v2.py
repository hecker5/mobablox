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
        # anything else out at arm distance (loose wraps, finger tips) goes to the nearest arm part
        arm_ids = [PARTS.index(f"{side}{k}") for k in ("UpperArm", "LowerArm", "Hand")]
        stray = (x * s > 1.0) & ~np.isin(part, arm_ids)
        nearest = np.argmin(np.stack([du, df, dh]), axis=0)
        part[stray] = np.array(arm_ids)[nearest[stray]]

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


# ------------------------------------------------------------------ build
LOW = "HassadLow"
ARM_DOWN = 10.0  # degrees between the arm and straight down after posing (A-pose had ~30)


def _tris(me):
    return sum(len(p.vertices) - 2 for p in me.polygons)


def _kind(name):
    return name.replace("Left", "").replace("Right", "")


def _collection(name):
    col = bpy.data.collections.get(name)
    if not col:
        col = bpy.data.collections.new(name)
        bpy.context.scene.collection.children.link(col)
    return col


def _boundary_loops(bm):
    """Closed loops of boundary edges."""
    left = {e for e in bm.edges if e.is_boundary}
    loops = []
    while left:
        e = left.pop()
        loop, stack = [e], [e]
        while stack:
            cur = stack.pop()
            for v in cur.verts:
                for n in v.link_edges:
                    if n in left:
                        left.discard(n)
                        loop.append(n)
                        stack.append(n)
        loops.append(loop)
    return loops


def _cap_loop(bm, loop):
    """Fills the opening a joint cut leaves (a small, nearly flat loop), so the inside of a
    limb never shows when it bends. Long loops (around the chest, along the cloak) stay
    open: filling them would lay flat faces over the outside."""
    verts = list({v for e in loop for v in e.verts})
    if len(verts) < 3:
        return []
    P = np.array([v.co[:] for v in verts])
    sv = np.linalg.svd(P - P.mean(0), compute_uv=False)
    span = float(np.ptp(P, axis=0).max())
    if span > 1.3 or sv[2] / max(sv[0], 1e-6) > 0.22:
        return []
    res = bmesh.ops.holes_fill(bm, edges=loop, sides=0)
    if not res["faces"]:
        return []
    return bmesh.ops.triangulate(bm, faces=res["faces"], quad_method="BEAUTY", ngon_method="BEAUTY")["faces"]


def _decimated_copy(total):
    """The whole source decimated as one piece (no cut boundaries yet, so nothing tears),
    keeping more of the face and hands."""
    src = bpy.data.objects[SRC]
    me = src.data
    me.polygons.foreach_set("material_index", np.zeros(len(me.polygons), np.int32))
    while len(me.materials) > 1:
        me.materials.pop()
    o = src.copy()
    o.data = me.copy()
    o.name = LOW
    o.data.name = LOW
    _collection("hassad_low").objects.link(o)
    co = np.empty(len(o.data.vertices) * 3, np.float32)
    o.data.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3)
    vg = o.vertex_groups.new(name="keep")
    head = (co[:, 2] > NECK_CUT - 0.05) & (np.hypot(co[:, 0], co[:, 1] - J["Neck"][1]) < HEAD_R + 0.03)
    hands = (np.abs(co[:, 0]) > 1.35) & (co[:, 2] < 3.45)
    vg.add(np.where(head)[0].tolist(), 0.7, "REPLACE")
    vg.add(np.where(hands)[0].tolist(), 0.5, "REPLACE")
    mod = o.modifiers.new("dec", "DECIMATE")
    mod.ratio = total / _tris(o.data)
    mod.vertex_group = "keep"
    mod.invert_vertex_group = True  # weighted vertices are spared
    mod.use_collapse_triangulate = True
    with bpy.context.temp_override(object=o, active_object=o):
        bpy.ops.object.modifier_apply(modifier="dec")
    o.vertex_groups.clear()
    return o


def cut(total=32000):
    """Decimates the source to `total` tris, gives each face its part, then cuts the mesh
    apart at the part borders and caps the joint openings. Result: LOW, one object,
    face attribute kafu_part."""
    col = _collection("hassad_low")
    for o in list(col.objects):
        bpy.data.objects.remove(o)
    low = _decimated_copy(total)
    me = low.data
    part = part_ids(me)
    attr = me.attributes.get("kafu_part") or me.attributes.new("kafu_part", "INT", "FACE")
    attr.data.foreach_set("value", part)
    bm = bmesh.new()
    bm.from_mesh(me)
    lay = bm.faces.layers.int.get("kafu_part")
    seam = [e for e in bm.edges if len(e.link_faces) == 2 and e.link_faces[0][lay] != e.link_faces[1][lay]]
    bmesh.ops.split_edges(bm, edges=seam)
    acc = {PARTS.index(a) for a in ACCESSORIES}
    uvl = bm.loops.layers.uv.active
    capped, caps = 0, set()
    for loop in _boundary_loops(bm):
        owner = loop[0].link_faces[0][lay]
        if owner in acc:
            continue
        new = _cap_loop(bm, loop)
        caps.update(new)
        for f in new:
            f[lay] = owner
            capped += 1
            for lp in f.loops:  # cap UVs: the rim's own texels, so a cut shows cloth, not a seam
                rim = next((o for o in lp.vert.link_loops if o.face not in caps), None)
                if rim:
                    lp[uvl].uv = rim[uvl].uv
    bm.to_mesh(me)
    bm.free()
    bpy.context.view_layer.objects.active = low
    bpy.data.objects[SRC].hide_set(True)
    return {p: int((part == i).sum()) for i, p in enumerate(PARTS)}, _tris(me), capped


def textures():
    """The Tripo maps, kept on Tripo's own UV charts (about 100 texels per stud at 1K, face
    included): colour, normal and ORM at 1K (Roblox) and 2K."""
    os.makedirs(OUT_DIR, exist_ok=True)
    out = {}
    for prefix, key in (("Color_", "color"), ("NormalGL_", "normal"), ("ORM_", "orm")):
        src = next(i for i in bpy.data.images if i.name.startswith(prefix))
        for size, folder in ((1024, OUT_DIR), (2048, os.path.join(HERO_DIR, "work"))):
            img = src.copy()
            img.scale(size, size)
            path = os.path.join(folder, f"Hassad_{key}{'' if size == 1024 else '_2k'}.png")
            img.filepath_raw = path
            img.file_format = "PNG"
            img.save()
            out[(key, size)] = path
            bpy.data.images.remove(img)
    return out


# ------------------------------------------------------------------ pose + parts
R15_JOINTS = {
    "Root": ("HumanoidRootPart", "LowerTorso"), "Waist": ("LowerTorso", "UpperTorso"),
    "Neck": ("UpperTorso", "Head"),
    "LeftShoulder": ("UpperTorso", "LeftUpperArm"), "RightShoulder": ("UpperTorso", "RightUpperArm"),
    "LeftElbow": ("LeftUpperArm", "LeftLowerArm"), "RightElbow": ("RightUpperArm", "RightLowerArm"),
    "LeftWrist": ("LeftLowerArm", "LeftHand"), "RightWrist": ("RightLowerArm", "RightHand"),
    "LeftHip": ("LowerTorso", "LeftUpperLeg"), "RightHip": ("LowerTorso", "RightUpperLeg"),
    "LeftKnee": ("LeftUpperLeg", "LeftLowerLeg"), "RightKnee": ("RightUpperLeg", "RightLowerLeg"),
    "LeftAnkle": ("LeftLowerLeg", "LeftFoot"), "RightAnkle": ("RightLowerLeg", "RightFoot"),
}


def _arm_rotation(side):
    """Rotation (about the shoulder) that brings the A-pose arm to ARM_DOWN degrees from down,
    keeping its outward/forward direction."""
    S, W = Vector(J[f"{side}Shoulder"]), Vector(J[f"{side}Wrist"])
    d0 = (W - S).normalized()
    h = Vector((d0.x, d0.y, 0)).normalized()
    a = math.radians(ARM_DOWN)
    d1 = (h * math.sin(a) + Vector((0, 0, -math.cos(a)))).normalized()
    return S, d0.rotation_difference(d1)


def posed_joints():
    """Joint positions after the arms come down and the body axis moves to y = 0."""
    out = {}
    rot = {s: _arm_rotation(s) for s in ("Left", "Right")}
    for k, p in J.items():
        p = Vector(p)
        for side in ("Left", "Right"):
            if k.startswith(side) and k[len(side):] in ("Elbow", "Wrist"):
                S, q = rot[side]
                p = S + q @ (p - S)
        out[k] = p - Vector((0, BODY_Y, 0))
    for side, s in (("Left", 1), ("Right", -1)):
        S, q = rot[side]
        out[f"{side}HandEnd"] = S + q @ (Vector((HAND_END[0] * s, HAND_END[1], HAND_END[2])) - S) - Vector((0, BODY_Y, 0))
    return out, rot


def assemble():
    """LOW → one object per part, arms posed down, centred like kafu_blender (object at its
    bounds centre). Returns {part: tris}."""
    low = bpy.data.objects[LOW]
    col = _collection("hassad_v2")
    for o in list(col.objects):
        bpy.data.objects.remove(o)
    _, rot = posed_joints()
    base = bmesh.new()
    base.from_mesh(low.data)
    shift = Matrix.Translation((0, -BODY_Y, 0))
    objs = {}
    for i, name in enumerate(PARTS):
        bm = base.copy()
        lay = bm.faces.layers.int.get("kafu_part")
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if f[lay] != i], context="FACES")
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
        for side in ("Left", "Right"):
            if name.startswith(side) and _kind(name) in ("UpperArm", "LowerArm", "Hand"):
                S, q = rot[side]
                m = Matrix.Translation(S) @ q.to_matrix().to_4x4() @ Matrix.Translation(-S)
                bmesh.ops.transform(bm, matrix=m, verts=bm.verts)
        bmesh.ops.transform(bm, matrix=shift, verts=bm.verts)
        lo = Vector((min(v.co[k] for v in bm.verts) for k in range(3)))
        hi = Vector((max(v.co[k] for v in bm.verts) for k in range(3)))
        centre = (lo + hi) / 2
        bmesh.ops.translate(bm, vec=-centre, verts=bm.verts)
        mesh = bpy.data.meshes.new(f"Hassad_{name}")
        bm.to_mesh(mesh)
        bm.free()
        for a in list(mesh.attributes):
            if a.name == "kafu_part":
                mesh.attributes.remove(a)
        obj = bpy.data.objects.new(name, mesh)
        obj.location = centre
        for m in low.data.materials:
            mesh.materials.append(m)
        col.objects.link(obj)
        objs[name] = obj
    base.free()
    low.hide_set(True)
    return {n: _tris(o.data) for n, o in objs.items()}
