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
        name = f"KAFU_{self.name}"
        old = bpy.data.collections.get(name)
        if old:
            for obj in list(old.objects):
                mesh = obj.data
                bpy.data.objects.remove(obj, do_unlink=True)
                if mesh and mesh.users == 0:
                    bpy.data.meshes.remove(mesh)
            bpy.data.collections.remove(old)
        self.collection = bpy.data.collections.new(name)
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
              bevel=0.0, taper=(1.0, 1.0), smooth=None, direction=None, solid=None):
        """Adds one shape to a part.

        kind: "box" | "ball" | "cyl" | "cone" | "grid"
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
        self._finish_shape(bm, part, color, smooth if smooth is not None else kind == "ball")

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
    def accessory(self, part, attachment, pos):
        """Marks a part as an Accessory worn on a body attachment (no hitbox in game)."""
        self.parts.setdefault(part, {})
        self.parts[part].update({"kind": "accessory", "attach": attachment})
        self.attach(part, attachment, pos)

    def weapon(self, part, grip, trail_a=None, trail_b=None):
        self.parts.setdefault(part, {})
        self.parts[part].update({"kind": "weapon"})
        self.attach(part, "Grip", grip)
        if trail_a:
            self.attach(part, "TrailA", trail_a)
            self.attach(part, "TrailB", trail_b)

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
        return {p: self.parts[p]["tris"] for p in self.parts}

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
        }
        path = os.path.join(self.out_dir, f"{self.name}_rig.json")
        with open(path, "w", encoding="utf-8") as f:
            json.dump(rig, f, indent=1)
        return {"fbx": fbx, "rig": path, "tris": self.triangles()}
