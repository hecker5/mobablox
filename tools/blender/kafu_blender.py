"""Helpers for building KAFU heroes in Blender (run inside Blender, through Blender MCP).

A hero is built from simple shapes. Every shape belongs to a "part":
  - the 15 R15 body parts (Head, UpperTorso, LowerTorso, LeftUpperArm, ...)
  - accessories (cape, mane, pauldrons ...): looks only, no hitbox in game
  - the weapon
Shapes are joined per part, coloured from one small palette texture, and
exported as one FBX plus a JSON file with every joint and attachment, which
Roblox Studio uses to rig the parts as an R15 character.

Units: 1 Blender unit = 1 Roblox stud. The hero stands on z = 0 and faces -Y
(Blender's front view); his left side is +X.
"""
import json
import math
import os
import random

import bmesh
import bpy
from mathutils import Euler, Vector

R15_PARTS = [
    "Head", "UpperTorso", "LowerTorso",
    "LeftUpperArm", "LeftLowerArm", "LeftHand",
    "RightUpperArm", "RightLowerArm", "RightHand",
    "LeftUpperLeg", "LeftLowerLeg", "LeftFoot",
    "RightUpperLeg", "RightLowerLeg", "RightFoot",
]

# Joints: name -> (part0, part1). Both parts get an Attachment "<Joint>RigAttachment".
R15_JOINTS = {
    "Root": ("HumanoidRootPart", "LowerTorso"),
    "Waist": ("LowerTorso", "UpperTorso"),
    "Neck": ("UpperTorso", "Head"),
    "LeftShoulder": ("UpperTorso", "LeftUpperArm"),
    "LeftElbow": ("LeftUpperArm", "LeftLowerArm"),
    "LeftWrist": ("LeftLowerArm", "LeftHand"),
    "RightShoulder": ("UpperTorso", "RightUpperArm"),
    "RightElbow": ("RightUpperArm", "RightLowerArm"),
    "RightWrist": ("RightLowerArm", "RightHand"),
    "LeftHip": ("LowerTorso", "LeftUpperLeg"),
    "LeftKnee": ("LeftUpperLeg", "LeftLowerLeg"),
    "LeftAnkle": ("LeftLowerLeg", "LeftFoot"),
    "RightHip": ("LowerTorso", "RightUpperLeg"),
    "RightKnee": ("RightUpperLeg", "RightLowerLeg"),
    "RightAnkle": ("RightLowerLeg", "RightFoot"),
}

COLS, ROWS, SWATCH = 8, 4, 32


class Hero:
    def __init__(self, name, palette, out_dir):
        self.name = name
        self.out_dir = out_dir
        self.colors = list(palette.keys())
        self.palette = palette
        if len(self.colors) > COLS * ROWS:
            raise ValueError("palette has too many colours")
        self.parts = {}  # part -> {"kind": body|accessory|weapon, "attach": name}
        self.attachments = []  # {"part", "name", "pos", "rot"}
        self.shape_count = 0
        self._reset_scene()
        self._make_material()

    # ------------------------------------------------------------------ setup
    def _reset_scene(self):
        # One hero at a time: part names (Head, UpperTorso ...) must stay unique for the export
        for old in [c for c in bpy.data.collections if c.name.startswith("KAFU_")]:
            for obj in list(old.objects):
                mesh = obj.data
                bpy.data.objects.remove(obj, do_unlink=True)
                if mesh and mesh.users == 0:
                    bpy.data.meshes.remove(mesh)
            bpy.data.collections.remove(old)
        self.collection = bpy.data.collections.new(f"KAFU_{self.name}")
        bpy.context.scene.collection.children.link(self.collection)

    def _make_material(self):
        w, h = COLS * SWATCH, ROWS * SWATCH
        img_name = f"{self.name}_palette"
        img = bpy.data.images.get(img_name)
        if img:
            bpy.data.images.remove(img)
        img = bpy.data.images.new(img_name, w, h, alpha=False)
        pixels = [0.0] * (w * h * 4)
        for i, key in enumerate(self.colors):
            r, g, b = (c / 255 for c in self.palette[key])
            col, row = i % COLS, i // COLS
            for y in range(row * SWATCH, (row + 1) * SWATCH):
                for x in range(col * SWATCH, (col + 1) * SWATCH):
                    k = (y * w + x) * 4
                    pixels[k:k + 4] = (r, g, b, 1.0)
        img.pixels = pixels
        os.makedirs(self.out_dir, exist_ok=True)
        img.filepath_raw = os.path.join(self.out_dir, f"{img_name}.png")
        img.file_format = "PNG"
        img.save()
        self.image = img

        mat = bpy.data.materials.get(f"{self.name}_mat") or bpy.data.materials.new(f"{self.name}_mat")
        mat.use_nodes = True
        nodes = mat.node_tree.nodes
        bsdf = next(n for n in nodes if n.type == "BSDF_PRINCIPLED")
        tex = next((n for n in nodes if n.type == "TEX_IMAGE"), None) or nodes.new("ShaderNodeTexImage")
        tex.image = img
        tex.interpolation = "Closest"
        mat.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
        bsdf.inputs["Roughness"].default_value = 0.65
        self.material = mat

    def uv_for(self, color):
        i = self.colors.index(color)
        col, row = i % COLS, i // COLS
        return ((col + 0.5) / COLS, (row + 0.5) / ROWS)

    # ----------------------------------------------------------------- shapes
    def shape(self, part, color, kind, loc, size, rot=(0, 0, 0), seg=10, rings=8,
              bevel=0.0, taper=(1.0, 1.0), smooth=None, direction=None, seed=None):
        """Adds one shape to a part.

        kind: "box" | "ball" | "cyl" | "cone" | "rock" | "ring"
        size: (x, y, z) full size. For cyl/cone, x/y are the diameters at the bottom.
        taper: scale of the top (+z) end relative to the bottom, for box/cyl/cone.
        rot: Euler degrees, or direction: point the shape's +Z along this vector.
        """
        bm = bmesh.new()
        if kind == "box":
            bmesh.ops.create_cube(bm, size=1.0)
        elif kind == "ball":
            bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=rings, radius=0.5)
        elif kind in ("cyl", "cone"):
            bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=seg,
                                  radius1=0.5, radius2=0.5, depth=1.0)
        elif kind == "rock":
            # A lumpy low-poly stone; the same seed always gives the same rock
            bmesh.ops.create_icosphere(bm, subdivisions=1, radius=0.5)
            rng = random.Random(seed if seed is not None else self.shape_count)
            for v in bm.verts:
                v.co *= 0.8 + 0.35 * rng.random()
        elif kind == "ring":
            # Torus: size x/y = outer diameter, z = tube thickness
            tube = size[2] / max(size[0], 1e-6)
            verts = []
            for i in range(seg):
                a = 2 * math.pi * i / seg
                row = []
                for j in range(rings):
                    b = 2 * math.pi * j / rings
                    r = 0.5 - tube / 2 + tube / 2 * math.cos(b)
                    row.append(bm.verts.new((r * math.cos(a), r * math.sin(a), 0.5 * math.sin(b))))
                verts.append(row)
            for i in range(seg):
                for j in range(rings):
                    bm.faces.new((verts[i][j], verts[(i + 1) % seg][j],
                                  verts[(i + 1) % seg][(j + 1) % rings], verts[i][(j + 1) % rings]))
        else:
            raise ValueError(kind)

        if taper != (1.0, 1.0):
            for v in bm.verts:
                t = v.co.z + 0.5  # 0 at the bottom, 1 at the top
                v.co.x *= 1 + (taper[0] - 1) * t
                v.co.y *= 1 + (taper[1] - 1) * t
        bmesh.ops.scale(bm, vec=Vector(size), verts=bm.verts)
        if bevel > 0:
            bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=1,
                            affect="EDGES", profile=0.5, clamp_overlap=True)
        if direction is not None:
            q = Vector((0, 0, 1)).rotation_difference(Vector(direction).normalized())
            bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=q.to_matrix(), verts=bm.verts)
        elif any(rot):
            e = Euler([math.radians(a) for a in rot], "XYZ")
            bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=e.to_matrix(), verts=bm.verts)
        bmesh.ops.translate(bm, vec=Vector(loc), verts=bm.verts)
        self._finish_shape(bm, part, color, smooth if smooth is not None else kind in ("ball", "ring"))

    def sheet(self, part, color, rows_points, thickness=0.06):
        """A cloth sheet from a grid of points: rows_points[r][c] = (x, y, z)."""
        bm = bmesh.new()
        grid = [[bm.verts.new(p) for p in row] for row in rows_points]
        for r in range(len(grid) - 1):
            for c in range(len(grid[r]) - 1):
                bm.faces.new((grid[r][c], grid[r][c + 1], grid[r + 1][c + 1], grid[r + 1][c]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bmesh.ops.solidify(bm, geom=list(bm.faces), thickness=thickness)
        self._finish_shape(bm, part, color, True)

    def _finish_shape(self, bm, part, color, smooth):
        uv_layer = bm.loops.layers.uv.verify()
        uv = self.uv_for(color)
        for face in bm.faces:
            face.smooth = smooth
            for loop in face.loops:
                loop[uv_layer].uv = uv
        self.shape_count += 1
        self.part_colors = getattr(self, "part_colors", {})
        self.part_colors[part] = color
        name = f"{part}__{self.shape_count}"
        mesh = bpy.data.meshes.new(name)
        bm.to_mesh(mesh)
        bm.free()
        obj = bpy.data.objects.new(name, mesh)
        obj["kafu_part"] = part
        self.collection.objects.link(obj)
        if part not in self.parts:
            self.parts[part] = {"kind": "body" if part in R15_PARTS else "accessory"}

    # ------------------------------------------------------------- metadata
    def accessory(self, part, attachment, pos, body_part=None):
        """Marks a part as an Accessory worn on a body attachment (no hitbox in game).

        body_part: also adds the attachment to that body part, for attachment names
        R15 doesn't have (a shield on the forearm, a skirt at the waist ...).
        """
        self.parts.setdefault(part, {})
        self.parts[part].update({"kind": "accessory", "attach": attachment})
        self.attach(part, attachment, pos)
        if body_part:
            self.attach(body_part, attachment, pos)

    def weapon(self, part, grip, trail_a=None, trail_b=None, extra=(), forms=None, default_form=None):
        """The held weapon. The grip sits in the fist: the weapon's +Z (Blender) points up out of
        the fist and -Y points forward along the arm. extra: more weapon parts (glowing bits,
        other forms). forms: {part: "FormName"} for weapons that change shape (Sarim)."""
        for name in (part, *extra):
            self.parts.setdefault(name, {})
            self.parts[name].update({"kind": "weapon"})
            if forms and name in forms:
                self.parts[name]["form"] = forms[name]
        self.weapon_info = {"main": part, "default_form": default_form}
        self.attach(part, "Grip", grip)
        if trail_a:
            self.attach(part, "TrailA", trail_a)
            self.attach(part, "TrailB", trail_b)

    def frame(self, sx=1.0, sy=1.0, sz=1.0, origin=(0, 0, 0), to=None):
        """A scaled drawing frame: a point p given in it lands at to + (p - origin) * (sx, sy, sz).
        Lets one body plan fit a slim archer or a giant tank."""
        return Frame(self, (sx, sy, sz), origin, to if to is not None else origin)

    def attach(self, part, name, pos, rot=(0, 0, 0)):
        self.attachments.append({"part": part, "name": name, "pos": list(pos), "rot": list(rot)})

    def joints(self, joints):
        """joints: {JointName: (x, y, z)} for every R15 joint."""
        for joint, pos in joints.items():
            for part in R15_JOINTS[joint]:
                self.attach(part, f"{joint}RigAttachment", pos)

    # ---------------------------------------------------------------- build
    def finish(self):
        """Joins the shapes of each part into one object, centred on its bounds."""
        groups = {}
        for obj in list(self.collection.objects):
            part = obj.get("kafu_part")
            if part:
                groups.setdefault(part, []).append(obj)
        self.objects = {}
        for part, objs in groups.items():
            bm = bmesh.new()
            for obj in objs:
                bm.from_mesh(obj.data)
            lo = Vector((min(v.co[i] for v in bm.verts) for i in range(3)))
            hi = Vector((max(v.co[i] for v in bm.verts) for i in range(3)))
            centre = (lo + hi) / 2
            bmesh.ops.translate(bm, vec=-centre, verts=bm.verts)
            mesh = bpy.data.meshes.new(f"{self.name}_{part}")
            bm.to_mesh(mesh)
            bm.free()
            for obj in objs:
                old = obj.data
                bpy.data.objects.remove(obj, do_unlink=True)
                bpy.data.meshes.remove(old)
            obj = bpy.data.objects.new(part, mesh)
            obj.location = centre
            obj.data.materials.append(self.material)
            self.collection.objects.link(obj)
            self.objects[part] = obj
            self.parts[part]["centre"] = list(centre)
            self.parts[part]["size"] = list(hi - lo)
            self.parts[part]["tris"] = sum(len(p.vertices) - 2 for p in mesh.polygons)
            if part.endswith("Glow"):
                # Shown as Neon in Roblox, in the colour its shapes were drawn with
                self.parts[part]["glow"] = list(self.palette[self.part_colors[part]])
        return {p: self.parts[p]["tris"] for p in self.parts if "tris" in self.parts[p]}

    def triangles(self):
        return sum(p.get("tris", 0) for p in self.parts.values())

    def export(self):
        """Writes <Hero>.fbx (every part) and <Hero>_rig.json next to it."""
        bpy.ops.object.select_all(action="DESELECT")
        for obj in self.objects.values():
            obj.select_set(True)
        bpy.context.view_layer.objects.active = next(iter(self.objects.values()))
        fbx = os.path.join(self.out_dir, f"{self.name}.fbx")
        # Blender -Y (the hero's front) becomes Roblox -Z (forward); Blender +Z becomes +Y (up)
        bpy.ops.export_scene.fbx(
            filepath=fbx, use_selection=True, object_types={"MESH"},
            axis_forward="Z", axis_up="Y", apply_unit_scale=True,
            mesh_smooth_type="FACE", path_mode="COPY", embed_textures=True,
            use_mesh_modifiers=True, add_leaf_bones=False, bake_anim=False,
        )
        rig = {
            "hero": self.name,
            "units": "studs, Blender axes (z up, hero faces -Y, his left is +X)",
            "to_roblox": "roblox = (-x, z, y) before any fit",
            "parts": self.parts,
            "attachments": self.attachments,
            "palette": os.path.basename(self.image.filepath_raw),
            "colors": {k: list(v) for k, v in self.palette.items()},
            "weapon": getattr(self, "weapon_info", None),
        }
        path = os.path.join(self.out_dir, f"{self.name}_rig.json")
        with open(path, "w", encoding="utf-8") as f:
            json.dump(rig, f, indent=1)
        return {"fbx": fbx, "rig": path, "tris": self.triangles()}


class Frame:
    """See Hero.frame."""

    def __init__(self, hero, scale, origin, to):
        self.hero = hero
        self.s = Vector(scale)
        self.o = Vector(origin)
        self.to = Vector(to)

    def p(self, point):
        d = Vector(point) - self.o
        return tuple(self.to + Vector((d.x * self.s.x, d.y * self.s.y, d.z * self.s.z)))

    def shape(self, part, color, kind, loc, size, **kw):
        size = (size[0] * self.s.x, size[1] * self.s.y, size[2] * self.s.z)
        if kw.get("direction") is not None:
            d = kw["direction"]
            kw["direction"] = (d[0] * self.s.x, d[1] * self.s.y, d[2] * self.s.z)
        self.hero.shape(part, color, kind, self.p(loc), size, **kw)

    def attach(self, part, name, pos, rot=(0, 0, 0)):
        self.hero.attach(part, name, self.p(pos), rot)

    def accessory(self, part, attachment, pos, body_part=None):
        self.hero.accessory(part, attachment, self.p(pos), body_part)


SIDES = (("Left", 1), ("Right", -1))  # the hero's left is +X


def body(hero, p):
    """Builds the 15 R15 body parts, their joints and the standard accessory attachments.

    The plan is drawn for a big tank (Dirgham's build, about 6.2 studs tall) and stretched:
      width / depth / height: body scale (1 = tank); head: head size.
    Colours are palette names:
      skin, skin_shadow, eye_white, eye_dark (required in the palette)
      top, top_trim, belt, belt_trim, pants, boots, boots_trim
      sleeves (None = bare arms), forearms (None = like sleeves), gloves (None = bare hands)
      hair (None = none drawn), beard (None, or a colour), beard_style: "full" | "short"
      brows (default: beard or hair or skin_shadow), irises (default eye_dark)
    Returns handy points (in world studs) for placing the outfit.
    """
    w, d, s = p.get("width", 1.0), p.get("depth", p.get("width", 1.0)), p.get("height", 1.0)
    hs = p.get("head", 1.0)
    F = hero.frame(w, d, s)
    S = F.shape
    skin = p["skin"]
    sleeves = p.get("sleeves")
    forearms = p.get("forearms", sleeves)
    gloves = p.get("gloves")
    ARM, LEG, HIP = 1.6, 0.55, 0.52

    joints = {
        "Root": (0, 0, 2.95), "Waist": (0, 0, 3.32), "Neck": (0, 0, 4.95),
        "LeftShoulder": (1.2, 0, 4.6), "RightShoulder": (-1.2, 0, 4.6),
        "LeftElbow": (ARM, 0, 3.55), "RightElbow": (-ARM, 0, 3.55),
        "LeftWrist": (ARM, 0, 2.62), "RightWrist": (-ARM, 0, 2.62),
        "LeftHip": (HIP, 0, 2.8), "RightHip": (-HIP, 0, 2.8),
        "LeftKnee": (LEG, 0, 1.62), "RightKnee": (-LEG, 0, 1.62),
        "LeftAnkle": (LEG, 0, 0.46), "RightAnkle": (-LEG, 0, 0.46),
    }
    hero.joints({k: F.p(v) for k, v in joints.items()})

    for side, sx in SIDES:
        x = LEG * sx
        foot, lower, upper = f"{side}Foot", f"{side}LowerLeg", f"{side}UpperLeg"
        S(foot, p["boots"], "box", (x, -0.12, 0.27), (0.72, 1.15, 0.46), bevel=0.1)
        S(foot, p.get("boots_trim", p["boots"]), "box", (x, -0.56, 0.25), (0.74, 0.3, 0.4), bevel=0.08)
        S(foot, "black", "box", (x, -0.1, 0.04), (0.8, 1.22, 0.08))
        F.attach(foot, f"{side}FootAttachment", (x, -0.1, 0.0))
        shin = p["boots"] if p.get("tall_boots", True) else p["pants"]
        S(lower, shin, "cyl", (x, 0, 1.05), (0.68, 0.68, 1.2), taper=(1.2, 1.2), seg=10, smooth=True)
        S(lower, p.get("boots_trim", shin), "cyl", (x, 0, 1.56), (0.88, 0.88, 0.14), seg=10)
        S(upper, p["pants"], "cyl", (x, 0, 2.25), (0.92, 0.92, 1.3), taper=(1.15, 1.15), seg=10, smooth=True)
        S(upper, p["pants"], "ball", (x, 0.02, 1.68), (0.8, 0.8, 0.66), seg=10, rings=6)
        S(upper, p["pants"], "ball", (HIP * sx, 0, 2.85), (0.98, 0.98, 0.7), seg=10, rings=6)

    S("LowerTorso", p["pants"], "box", (0, 0, 2.95), (1.95, 1.15, 0.8), taper=(1.05, 1.0), bevel=0.15)
    S("LowerTorso", p["belt"], "box", (0, 0, 3.28), (2.08, 1.26, 0.3), bevel=0.05)
    S("LowerTorso", p.get("belt_trim", p["belt"]), "box", (0, -0.64, 3.28), (0.36, 0.06, 0.24), bevel=0.02)
    F.attach("LowerTorso", "WaistFrontAttachment", (0, -0.62, 3.0))
    F.attach("LowerTorso", "WaistBackAttachment", (0, 0.62, 3.0))
    F.attach("LowerTorso", "WaistCenterAttachment", (0, 0, 3.0))

    S("UpperTorso", p["top"], "box", (0, 0, 4.15), (2.05, 1.3, 1.75), taper=(1.15, 1.04), bevel=0.2)
    S("UpperTorso", p.get("top_trim", p["top"]), "box", (0, 0, 3.42), (1.95, 1.2, 0.25), bevel=0.05)
    S("UpperTorso", skin, "cyl", (0, 0, 4.95), (0.72, 0.72, 0.36), seg=10, smooth=True)
    F.attach("UpperTorso", "NeckAttachment", (0, 0, 4.95))
    F.attach("UpperTorso", "BodyFrontAttachment", (0, -0.66, 4.1))
    F.attach("UpperTorso", "BodyBackAttachment", (0, 0.66, 4.1))
    F.attach("UpperTorso", "LeftCollarAttachment", (1.0, 0, 4.95))
    F.attach("UpperTorso", "RightCollarAttachment", (-1.0, 0, 4.95))

    for side, sx in SIDES:
        x = ARM * sx
        upper, lower, hand = f"{side}UpperArm", f"{side}LowerArm", f"{side}Hand"
        S(upper, sleeves or skin, "ball", (1.55 * sx, 0, 4.5), (0.95, 0.9, 0.75), seg=12, rings=8)
        S(upper, sleeves or skin, "cyl", (x, 0, 4.05), (0.72, 0.72, 1.0), taper=(1.2, 1.2), seg=10, smooth=True)
        if not sleeves:
            S(upper, skin, "ball", (x, -0.12, 4.05), (0.7, 0.6, 0.7), seg=10, rings=6)
        S(upper, sleeves or skin, "ball", (x, 0, 3.56), (0.62, 0.62, 0.55), seg=10, rings=6)
        S(lower, forearms or skin, "cyl", (x, 0, 3.1), (0.66, 0.66, 0.9), taper=(1.18, 1.18), seg=10, smooth=True)
        if p.get("cuffs"):
            S(lower, p["cuffs"], "cyl", (x, 0, 2.72), (0.76, 0.76, 0.12), seg=10)
        S(hand, gloves or skin, "box", (x, -0.02, 2.37), (0.55, 0.6, 0.55), bevel=0.12)
        S(hand, "skin_shadow" if not gloves else gloves, "box", (x, -0.33, 2.34), (0.5, 0.06, 0.3), bevel=0.02)
        F.attach(hand, f"{side}GripAttachment", (x, 0, 2.37), rot=(-90, 0, 0))
        F.attach(upper, f"{side}ShoulderAttachment", (x, 0, 4.85))

    # Head, in its own frame so a slim hero keeps a normal-sized head
    neck = F.p((0, 0, 4.95))
    H = hero.frame(hs, hs, hs, origin=(0, 0, 4.95), to=neck)
    HS = H.shape
    HS("Head", skin, "ball", (0, 0.02, 5.55), (1.0, 1.0, 1.12), seg=14, rings=10)
    brows = p.get("brows") or p.get("beard") or p.get("hair") or "skin_shadow"
    if p.get("beard"):
        if p.get("beard_style", "full") == "full":
            HS("Head", p["beard"], "ball", (0, -0.1, 5.2), (0.86, 0.66, 0.44), seg=12, rings=8)
            HS("Head", p["beard"], "cone", (0, -0.28, 5.0), (0.5, 0.4, 0.28), taper=(0.35, 0.35), rot=(180, 0, 0), seg=8)
        else:
            HS("Head", p["beard"], "ball", (0, -0.2, 5.16), (0.46, 0.36, 0.3), seg=10, rings=6)
        HS("Head", p["beard"], "box", (0, -0.48, 5.37), (0.42, 0.08, 0.07), bevel=0.02)
    HS("Head", p.get("mouth", "skin_shadow"), "box", (0, -0.47, 5.31), (0.22, 0.05, 0.05), bevel=0.01)
    HS("Head", "skin_shadow", "box", (0, -0.5, 5.5), (0.16, 0.14, 0.22), taper=(0.7, 0.6))
    brow_size = p.get("brow_size", (0.26, 0.08, 0.07))
    for side, sx in SIDES:
        HS("Head", "eye_white", "ball", (0.2 * sx, -0.45, 5.66), (0.15, 0.06, 0.09), seg=8, rings=4)
        HS("Head", p.get("irises", "eye_dark"), "ball", (0.2 * sx, -0.48, 5.66), (0.07, 0.04, 0.07), seg=6, rings=4)
        HS("Head", brows, "box", (0.21 * sx, -0.47, 5.78), brow_size, rot=(0, -10 * sx, 0))
        HS("Head", skin, "ball", (0.5 * sx, 0, 5.55), (0.12, 0.2, 0.25), seg=8, rings=5)
    if p.get("hair"):
        HS("Head", p["hair"], "ball", (0, 0.08, 5.78), (1.04, 1.02, 0.78), seg=14, rings=8)
    H.attach("Head", "FaceFrontAttachment", (0, -0.5, 5.55))
    H.attach("Head", "FaceCenterAttachment", (0, 0, 5.55))
    H.attach("Head", "HairAttachment", (0, 0, 6.1))
    H.attach("Head", "HatAttachment", (0, 0, 6.1))

    return {"F": F, "H": H, "ARM": ARM, "LEG": LEG, "HIP": HIP,
            "head_top": H.p((0, 0, 6.1)), "neck": neck}

