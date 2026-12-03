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
        dist = np.stack([du, df, dh])
        stray = (x * s > 1.0) & (z > 2.75) & (dist.min(0) < 0.5) & ~np.isin(part, arm_ids)
        nearest = np.argmin(dist, axis=0)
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


# ------------------------------------------------------------------ scythe
SCYTHE_LEN = 7.4      # studs, top of the blade to the pommel (the old one was 7.35)
GRIP_FROM_END = 1.75  # the fist sits this far above the pommel, as before
BLADE_T = 0.07        # blade thickness
WEAPON_X = 4.0        # the weapon is laid out beside the hero, grip at (4, 0, 0) like v1
GLOW = (190, 90, 255)


def _scythe_frame(prof):
    W, H = prof["size"]
    rows = prof["shaft"]
    x_c = float(np.median([r[1] for r in rows if r[0] > 600]))
    top = min(p[1] for p in prof["blade"])
    bottom = rows[-1][0] + rows[-1][2] * 0.2
    s = SCYTHE_LEN / (bottom - top)
    y_grip = bottom - GRIP_FROM_END / s

    def P(px, py, x=0.0):
        """Image pixel → weapon point (grip at origin, +Z up the shaft, -Y forward)."""
        return Vector((WEAPON_X + x, -(px - x_c) * s, (y_grip - py) * s))

    def UV(px, py):
        return (px / W, 1 - py / H)

    return P, UV, s, x_c


def _flat(bm, uvl, poly, P, UV, x):
    """One flat polygon (image outline, may be concave) at weapon x: constrained fill inside
    the outline, UVs from the image, facing +x or -x."""
    verts = [bm.verts.new(P(px, py, x)) for px, py in poly]
    pix = dict(zip(verts, poly))
    edges = [bm.edges.new((verts[i], verts[(i + 1) % len(verts)])) for i in range(len(verts))]
    faces = bmesh.ops.triangle_fill(bm, use_beauty=True, use_dissolve=False, edges=edges,
                                    normal=Vector((1 if x > 0 else -1, 0, 0)))["geom"]
    faces = [f for f in faces if isinstance(f, bmesh.types.BMFace)]
    for f in faces:
        if (f.normal.x > 0) != (x > 0):
            f.normal_flip()
        for lp in f.loops:
            lp[uvl].uv = UV(*pix[lp.vert])
    return faces, verts


def scythe():
    """Scythe (blade slab + round shaft and collar, textured from the side view) and
    ScytheGlow (the violet lines as separate strips, Neon in Roblox)."""
    prof = json.load(open(os.path.join(HERO_DIR, "scythe_profile.json"), encoding="utf-8"))
    P, UV, s, x_c = _scythe_frame(prof)
    col = _collection("hassad_v2")
    for n in ("Scythe", "ScytheGlow"):
        if n in bpy.data.objects:
            bpy.data.objects.remove(bpy.data.objects[n])

    bm = bmesh.new()
    uvl = bm.loops.layers.uv.new("UVMap")
    # blade: two faces of the outline, joined round the rim
    blade = prof["blade"]
    _, front = _flat(bm, uvl, blade, P, UV, BLADE_T / 2)
    _, back = _flat(bm, uvl, blade, P, UV, -BLADE_T / 2)
    n = len(blade)
    for i in range(n):
        j = (i + 1) % n
        f = bm.faces.new((front[i], back[i], back[j], front[j]))
        for lp, k in zip(f.loops, (i, i, j, j)):
            lp[uvl].uv = UV(*blade[k])
    # shaft + collar: rings along the traced rows
    rows = prof["shaft"][::5] + [prof["shaft"][-1]]
    seg = 12
    rings = []
    for py, cx, hw in rows:
        ring = []
        for k in range(seg):
            a = 2 * math.pi * k / seg
            r_px = hw * 0.97
            px = cx + r_px * math.sin(a)
            v = bm.verts.new(P(px, py, r_px * s * math.cos(a)))
            ring.append((v, (px, py)))
        rings.append(ring)
    for r0, r1 in zip(rings, rings[1:]):
        for k in range(seg):
            q = (r0[k], r0[(k + 1) % seg], r1[(k + 1) % seg], r1[k])
            f = bm.faces.new([v for v, _ in q][::-1])
            for lp, (_, pix) in zip(f.loops, q[::-1]):
                lp[uvl].uv = UV(*pix)
    for ring, flip in ((rings[0], False), (rings[-1], True)):
        vs = [v for v, _ in ring]
        f = bm.faces.new(vs[::-1] if flip else vs)
        for lp, (_, pix) in zip(f.loops, ring[::-1] if flip else ring):
            lp[uvl].uv = UV(*pix)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("Hassad_Scythe")
    bm.to_mesh(mesh)
    bm.free()

    # glow strips: on both blade faces, and wrapped on the shaft surface
    gm = bmesh.new()
    guv = gm.loops.layers.uv.new("UVMap")
    for poly in prof["glow_blade"]:
        for x in (BLADE_T / 2 + 0.006, -BLADE_T / 2 - 0.006):
            _flat(gm, guv, poly, P, UV, x)
    shaft_rows = np.array(prof["shaft"], float)
    for poly in prof["glow_shaft"]:
        for side in (1, -1):
            verts = []
            for px, py in poly:
                cx = np.interp(py, shaft_rows[:, 0], shaft_rows[:, 1])
                hw = np.interp(py, shaft_rows[:, 0], shaft_rows[:, 2]) * 0.97
                dx = min(abs(px - cx), hw * 0.98)
                depth = (math.sqrt(hw * hw - dx * dx) + 2.0) * s * side
                verts.append(gm.verts.new(P(px, py, depth)))
            f = gm.faces.new(verts if side > 0 else verts[::-1])
            bmesh.ops.triangulate(gm, faces=[f], quad_method="BEAUTY", ngon_method="BEAUTY")
    gmesh = bpy.data.meshes.new("Hassad_ScytheGlow")
    gm.to_mesh(gmesh)
    gm.free()

    img = bpy.data.images.load(os.path.join(HERO_DIR, "scythe_texture.png"), check_existing=True)
    mat = bpy.data.materials.get("Hassad_v2_scythe") or bpy.data.materials.new("Hassad_v2_scythe")
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = next(nd for nd in nt.nodes if nd.type == "BSDF_PRINCIPLED")
    tex = next((nd for nd in nt.nodes if nd.type == "TEX_IMAGE"), None) or nt.nodes.new("ShaderNodeTexImage")
    tex.image = img
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.45
    gmat = bpy.data.materials.get("Hassad_v2_glow") or bpy.data.materials.new("Hassad_v2_glow")
    gmat.use_nodes = True
    gb = next(nd for nd in gmat.node_tree.nodes if nd.type == "BSDF_PRINCIPLED")
    c = tuple(v / 255 for v in GLOW) + (1,)
    gb.inputs["Base Color"].default_value = c
    gb.inputs["Emission Color"].default_value = c
    gb.inputs["Emission Strength"].default_value = 1.2

    objs = {}
    for name, me, m in (("Scythe", mesh, mat), ("ScytheGlow", gmesh, gmat)):
        me.materials.append(m)
        lo = Vector((min(v.co[k] for v in me.vertices) for k in range(3)))
        hi = Vector((max(v.co[k] for v in me.vertices) for k in range(3)))
        centre = (lo + hi) / 2
        me.transform(Matrix.Translation(-centre))
        o = bpy.data.objects.new(name, me)
        o.location = centre
        col.objects.link(o)
        objs[name] = o

    # markers, same meaning as v1: Grip in the fist, TrailA at the blade tip, TrailB at its heel
    tip = max(blade, key=lambda p: p[0])
    heel_px = x_c + 0.4 / s
    head_rows = [p[1] for p in blade if abs(p[0] - heel_px) < 12]
    heel = (heel_px, (min(head_rows) + max(head_rows)) / 2) if head_rows else (heel_px, 120)
    markers = {
        "Grip": Vector((WEAPON_X, 0, 0)),
        "TrailA": P(tip[0] - 12, tip[1] + 4),
        "TrailB": P(*heel),
    }
    objs["Scythe"]["kafu_markers"] = json.dumps({k: list(v) for k, v in markers.items()})
    return {n: _tris(o.data) for n, o in objs.items()}, {k: tuple(round(c, 3) for c in v) for k, v in markers.items()}, s


# ------------------------------------------------------------------ export
def _to_roblox_matrix(m3):
    """A rotation in Blender axes → the same rotation in Roblox axes (roblox = (-x, z, y))."""
    C = Matrix(((-1, 0, 0), (0, 0, 1), (0, 1, 0)))
    return C @ m3 @ C.inverted()


def _grip_rot(side):
    """CFrame.Angles degrees for the hand's grip: v1's (-90, 0, 0) turned with the arm, so the
    weapon sits in the fist exactly as it did when the arms hung straight down."""
    Jp, _ = posed_joints()
    arm = (Jp[f"{side}Wrist"] - Jp[f"{side}Shoulder"]).normalized()
    tilt = Vector((0, 0, -1)).rotation_difference(arm)  # straight down → this arm at rest
    r = _to_roblox_matrix(tilt.to_matrix()) @ Matrix.Rotation(math.radians(-90), 3, "X")
    e = r.to_euler("ZYX")  # R = Rx(x) Ry(y) Rz(z), the order CFrame.Angles uses
    return [round(math.degrees(a), 3) for a in e]


def rig(objs):
    """Attachments in kafu_blender's format (Blender studs, posed, body axis at y = 0)."""
    Jp, _ = posed_joints()
    att = []

    def A(part, name, pos, rot=(0, 0, 0)):
        att.append({"part": part, "name": name, "pos": [round(float(c), 4) for c in pos], "rot": list(rot)})

    for joint, (a, b) in R15_JOINTS.items():
        A(a, f"{joint}RigAttachment", Jp[joint])
        A(b, f"{joint}RigAttachment", Jp[joint])

    def bounds(name):
        o = objs[name]
        vs = [o.matrix_world @ v.co for v in o.data.vertices]
        return Vector([min(v[k] for v in vs) for k in range(3)]), Vector([max(v[k] for v in vs) for k in range(3)])

    lt_lo, lt_hi = bounds("LowerTorso")
    ut_lo, ut_hi = bounds("UpperTorso")
    hd_lo, hd_hi = bounds("Head")
    waist_z = Jp["Root"].z
    for side in ("Left", "Right"):
        an = Jp[f"{side}Ankle"]
        A(f"{side}Foot", f"{side}FootAttachment", (an.x, an.y - 0.1, 0.0))
    A("LowerTorso", "WaistFrontAttachment", (0, lt_lo.y * 0.9, waist_z))
    A("LowerTorso", "WaistBackAttachment", (0, lt_hi.y * 0.9, waist_z))
    A("LowerTorso", "WaistCenterAttachment", (0, 0, waist_z))
    neck = Jp["Neck"]
    chest_z = (Jp["Waist"].z + neck.z) / 2 + 0.15
    A("UpperTorso", "NeckAttachment", neck)
    A("UpperTorso", "BodyFrontAttachment", (0, ut_lo.y * 0.85, chest_z))
    A("UpperTorso", "BodyBackAttachment", (0, 0.45, chest_z))
    A("UpperTorso", "LeftCollarAttachment", (0.45, 0, neck.z))
    A("UpperTorso", "RightCollarAttachment", (-0.45, 0, neck.z))
    for side in ("Left", "Right"):
        w, e = Jp[f"{side}Wrist"], Jp[f"{side}HandEnd"]
        A(f"{side}Hand", f"{side}GripAttachment", w + (e - w) * 0.42, _grip_rot(side))
        A(f"{side}UpperArm", f"{side}ShoulderAttachment", Jp[f"{side}Shoulder"] + Vector((0, 0, 0.2)))
    eye_z = 5.78
    A("Head", "FaceFrontAttachment", (0, hd_lo.y + 0.12, eye_z))
    A("Head", "FaceCenterAttachment", (0, 0, eye_z))
    A("Head", "HairAttachment", (0, 0, 6.12))
    A("Head", "HatAttachment", (0, 0, 6.12))
    # accessories sit on the same point as their body attachment
    for acc, (name, body) in ACCESSORIES.items():
        pos = next(a["pos"] for a in att if a["part"] == body and a["name"] == name)
        A(acc, name, pos)
    markers = json.loads(objs["Scythe"]["kafu_markers"])
    for k in ("Grip", "TrailA", "TrailB"):
        A("Scythe", k, markers[k])
    return att


def export():
    """assets/export/Hassad_v2/Hassad.fbx + Hassad_rig.json + textures."""
    os.makedirs(OUT_DIR, exist_ok=True)
    tex = textures()
    col = bpy.data.collections["hassad_v2"]
    objs = {o.name: o for o in col.objects}
    missing = [p for p in PARTS + ["Scythe", "ScytheGlow"] if p not in objs]
    assert not missing, missing
    # body material: the 1K colour only, so the FBX carries what Roblox will use
    color = bpy.data.images.load(tex[("color", 1024)], check_existing=True)
    body = bpy.data.materials.get("Hassad_v2_body") or bpy.data.materials.new("Hassad_v2_body")
    body.use_nodes = True
    nt = body.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    t = next((n for n in nt.nodes if n.type == "TEX_IMAGE"), None) or nt.nodes.new("ShaderNodeTexImage")
    t.image = color
    nt.links.new(t.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.8
    for name in PARTS:
        objs[name].data.materials.clear()
        objs[name].data.materials.append(body)
    scy_png = os.path.join(OUT_DIR, "Hassad_scythe.png")
    import shutil
    shutil.copyfile(os.path.join(HERO_DIR, "scythe_texture.png"), scy_png)
    smat = bpy.data.materials["Hassad_v2_scythe"]
    st = next(n for n in smat.node_tree.nodes if n.type == "TEX_IMAGE")
    st.image = bpy.data.images.load(scy_png, check_existing=True)

    parts = {}
    for name, o in objs.items():
        vs = [o.matrix_world @ v.co for v in o.data.vertices]
        lo = Vector([min(v[k] for v in vs) for k in range(3)])
        hi = Vector([max(v[k] for v in vs) for k in range(3)])
        kind = "weapon" if name.startswith("Scythe") else ("accessory" if name in ACCESSORIES else "body")
        info = {"kind": kind, "centre": list(o.location), "size": list(hi - lo), "tris": _tris(o.data)}
        if kind == "accessory":
            info["attach"] = ACCESSORIES[name][0]
        if name.endswith("Glow"):
            info["glow"] = list(GLOW)
        parts[name] = info
    order = PARTS + ["Scythe", "ScytheGlow"]
    parts = {k: parts[k] for k in order}

    bpy.ops.object.select_all(action="DESELECT")
    for n in order:
        objs[n].hide_set(False)
        objs[n].select_set(True)
    bpy.context.view_layer.objects.active = objs["UpperTorso"]
    fbx = os.path.join(OUT_DIR, "Hassad.fbx")
    bpy.ops.export_scene.fbx(
        filepath=fbx, use_selection=True, object_types={"MESH"},
        axis_forward="Z", axis_up="Y", apply_unit_scale=True,
        mesh_smooth_type="FACE", path_mode="COPY", embed_textures=True,
        use_mesh_modifiers=True, add_leaf_bones=False, bake_anim=False,
    )
    rig_data = {
        "hero": "Hassad",
        "version": 2,
        "units": "studs, Blender axes (z up, hero faces -Y, his left is +X)",
        "to_roblox": "roblox = (-x, z, y) before any fit",
        "parts": parts,
        "attachments": rig(objs),
        "texture": "Hassad_color.png",
        "weapon_texture": "Hassad_scythe.png",
        "weapon": {"main": "Scythe", "default_form": None},
    }
    path = os.path.join(OUT_DIR, "Hassad_rig.json")
    with open(path, "w", encoding="utf-8") as f:
        json.dump(rig_data, f, indent=1)
    return {"fbx": fbx, "rig": path, "tris": {k: v["tris"] for k, v in parts.items()},
            "total": sum(v["tris"] for v in parts.values())}


# ------------------------------------------------------------------ previews
PREV_DIR = os.path.join(ROOT, "assets", "export", "previews")
V1_FBX = os.path.join(ROOT, "assets", "export", "Hassad.fbx")
V1_X = -3.4  # where the old model stands in the comparison shots


def _studio():
    sc = bpy.context.scene
    for o in [o for o in sc.objects if o.name.startswith("prev_")]:
        bpy.data.objects.remove(o)
    sc.render.engine = "BLENDER_EEVEE"
    sc.render.film_transparent = False
    sc.view_settings.view_transform = "AgX"
    sc.view_settings.look = "None"
    w = sc.world or bpy.data.worlds.new("World")
    sc.world = w
    w.use_nodes = True
    bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs["Color"].default_value = (0.13, 0.12, 0.14, 1)
    bg.inputs["Strength"].default_value = 0.6
    for name, loc, energy, size, color in (
        ("prev_key", (-4, -6, 8), 1400, 4, (1.0, 0.95, 0.9)),
        ("prev_fill", (5, -5, 4), 500, 5, (0.85, 0.85, 1.0)),
        ("prev_rim", (1, 6, 7), 1100, 3, (0.85, 0.7, 1.0)),
    ):
        L = bpy.data.lights.new(name, "AREA")
        L.energy, L.size, L.color = energy, size, color
        o = bpy.data.objects.new(name, L)
        o.location = loc
        o.rotation_euler = (Vector((0, 0, 3)) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
        sc.collection.objects.link(o)
    floor = bpy.data.meshes.new("prev_floor")
    bm = bmesh.new()
    bmesh.ops.create_circle(bm, cap_ends=True, radius=12, segments=48)
    bm.to_mesh(floor)
    bm.free()
    fo = bpy.data.objects.new("prev_floor", floor)
    fm = bpy.data.materials.get("prev_floor") or bpy.data.materials.new("prev_floor")
    fm.use_nodes = True
    next(n for n in fm.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value = (0.09, 0.085, 0.1, 1)
    floor.materials.append(fm)
    sc.collection.objects.link(fo)
    cam = bpy.data.objects.get("PrevCam") or bpy.data.objects.new("PrevCam", bpy.data.cameras.new("PrevCam"))
    if cam.name not in sc.collection.objects:
        sc.collection.objects.link(cam)
    sc.camera = cam
    return cam


def _aim(cam, loc, target, lens):
    cam.location = Vector(loc)
    cam.rotation_euler = (Vector(target) - cam.location).to_track_quat("-Z", "Y").to_euler()
    cam.data.type = "PERSP"
    cam.data.lens = lens


def _load_v1():
    col = bpy.data.collections.get("hassad_v1")
    if col and col.objects:
        return col
    col = col or _collection("hassad_v1")
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=V1_FBX)
    for o in set(bpy.data.objects) - before:
        for c in list(o.users_collection):
            c.objects.unlink(o)
        col.objects.link(o)
        if o.parent is None:
            o.location.x += V1_X
    return col


def _hold_scythe():
    """Preview only: the scythe upright in the right fist (the game poses it by SwingStyles)."""
    Jp, _ = posed_joints()
    w, e = Jp["RightWrist"], Jp["RightHandEnd"]
    grip = w + (e - w) * 0.42
    slide = 1.45  # the fist further up the shaft than the game grip, like the concept art
    rot = Matrix.Rotation(math.radians(-35), 4, "Z")
    for n in ("Scythe", "ScytheGlow"):
        o = bpy.data.objects[n]
        base = o.get("kafu_base")
        if base is None:
            o["kafu_base"] = list(o.location)
            base = o["kafu_base"]
        local = Vector(base) - Vector((WEAPON_X, 0, 0)) - Vector((0, 0, slide))
        o.location = grip + rot @ local
        o.rotation_euler = (0, 0, math.radians(-35))


def _release_scythe():
    for n in ("Scythe", "ScytheGlow"):
        o = bpy.data.objects[n]
        if o.get("kafu_base") is not None:
            o.location = Vector(o["kafu_base"])
            o.rotation_euler = (0, 0, 0)


def _render(path, w, h):
    sc = bpy.context.scene
    sc.render.resolution_x, sc.render.resolution_y = w, h
    sc.render.resolution_percentage = 100
    sc.render.image_settings.file_format = "PNG"
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)
    return path


def previews():
    os.makedirs(PREV_DIR, exist_ok=True)
    cam = _studio()
    v1 = _load_v1()
    new = bpy.data.collections["hassad_v2"]
    out = []
    try:
        _hold_scythe()
        v1.hide_render = True
        for name, loc, tgt, lens in (
            ("front", (0, -17, 3.6), (0, 0, 3.4), 45),
            ("three_quarter", (9.5, -13, 4.6), (0.3, 0, 3.5), 45),
            ("back", (-1.5, 17, 3.8), (0, 0, 3.4), 45),
        ):
            _aim(cam, loc, tgt, lens)
            out.append(_render(os.path.join(PREV_DIR, f"Hassad_v2_{name}.png"), 1200, 1500))
        _aim(cam, (0.9, -2.6, 6.0), (0, -0.2, 5.75), 70)
        out.append(_render(os.path.join(PREV_DIR, "Hassad_v2_face.png"), 1000, 1000))
        b = bpy.data.objects["Scythe"]
        top = b.matrix_world @ Vector((0, -0.35, 2.85))
        _aim(cam, top + Vector((3.4, -3.0, 0.5)), top, 50)
        out.append(_render(os.path.join(PREV_DIR, "Hassad_v2_scythe.png"), 1200, 900))
        # old next to new
        _release_scythe()
        for o in bpy.data.objects:
            if o.name.startswith("Scythe") and o.users_collection and o.users_collection[0] in (new,):
                o.hide_render = True
        v1.hide_render = False
        for o in v1.objects:
            if "Scythe" in o.name:
                o.hide_render = True
        _aim(cam, (V1_X / 2 + 5.5, -17, 4.2), (V1_X / 2, 0, 3.2), 40)
        out.append(_render(os.path.join(PREV_DIR, "Hassad_v2_vs_v1.png"), 1600, 1100))
    finally:
        v1.hide_render = True
        for n in ("Scythe", "ScytheGlow"):
            bpy.data.objects[n].hide_render = False
        _release_scythe()
    return out
