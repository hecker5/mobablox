"""KAFU training ground (ميدان التدريب): a Najdi mud-brick fort, built by code in Blender.

Run inside Blender (through the Blender MCP):
    ns = {}
    exec(open(r"C:\\Users\\xxtro\\Documents\\mobablox\\tools\\blender\\maps\\training.py",
              encoding="utf-8-sig").read(), ns)
    info = ns["build"]()          # builds the whole map (kit + layout + preview look)
    ns["export"]()                # writes assets/export/maps/TrainingKit.fbx + Training.json

How the map is made (so Roblox stays light):
  * "parts": walls, houses, floors, steps, ramps are plain boxes / cylinders / wedges.
    In Roblox they become ordinary Parts (exact collisions, Roblox materials, no upload).
  * "pieces": detailed shapes (crenellations, towers, gate, doors, palms, props) are kit
    meshes, each made once and placed many times. Only the kit is exported to FBX, so
    Roblox uploads each mesh once; Training.json says where every copy goes.
  * "markers": gameplay spots (spawn, dummies, aim targets, the capture point ...).

Units: 1 Blender unit = 1 stud. Ground is z = 0. +Y is north, +X is east.
Roblox = (-x, z, y), the same convention as the hero exports.

Zones (see docs/phases/PHASE_5_menu_map.md):
  spawn courtyard (south centre, inside the gate)  | ally / healing majlis (south-east of spawn)
  firing range + aim lanes + moving rail (west)    | duel yard with dummies that shoot back (north-west)
  combat yard with moving dummies + capture point (centre)  | parkour quarter (east)
"""
import json
import math
import os
import random

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

REPO = r"C:\Users\xxtro\Documents\mobablox"
OUT_DIR = os.path.join(REPO, "assets", "export", "maps")
TEX_DIR = os.path.join(REPO, "assets", "map", "textures")

# name: (rgb, roblox material, preview shader kind)
MATERIALS = {
    "Plaster":     ((204, 156, 98), "Plaster", "plaster"),
    "PlasterDark": ((170, 124, 80), "Plaster", "plaster"),
    "PlasterLight": ((220, 182, 126), "Plaster", "plaster"),
    "Lime":        ((234, 222, 198), "Plaster", "plaster"),
    "Stone":       ((184, 158, 126), "Cobblestone", "stone"),
    "StoneDark":   ((160, 140, 116), "Slate", "stone"),
    "Earth":       ((182, 140, 98), "Sand", "sand"),
    "Sand":        ((216, 178, 128), "Sand", "sand"),
    "Rock":        ((176, 126, 94), "Rock", "rock"),
    "Mesa":        ((196, 150, 112), "Rock", "rock"),
    "Wood":        ((124, 84, 50), "WoodPlanks", "wood"),
    "WoodDark":    ((80, 54, 34), "Wood", "wood"),
    "Shadow":      ((62, 40, 28), "SmoothPlastic", "flat"),
    "Ochre":       ((198, 140, 52), "Wood", "flat"),
    "TealPaint":   ((44, 132, 128), "Wood", "flat"),
    "RedPaint":    ((150, 52, 38), "Wood", "flat"),
    "Iron":        ((52, 48, 46), "Metal", "metal"),
    "Brass":       ((196, 150, 66), "Metal", "metal"),
    "Turquoise":   ((48, 196, 190), "Neon", "glow"),
    "LampGlow":    ((255, 186, 104), "Neon", "glow"),
    "Flame":       ((255, 116, 32), "Neon", "glow"),
    "FlameCore":   ((255, 214, 120), "Neon", "glow"),
    "Ember":       ((120, 40, 20), "SmoothPlastic", "flat"),
    "TurquoiseTile": ((46, 150, 150), "Glass", "flat"),
    "Straw":       ((208, 170, 104), "Fabric", "fabric"),
    "Rope":        ((170, 136, 88), "Fabric", "fabric"),
    "Sadu":        ((150, 44, 40), "Fabric", "sadu"),
    "Cloth":       ((222, 206, 180), "Fabric", "fabric"),
    "Clay":        ((172, 94, 60), "Plaster", "plaster"),
    "ClayLight":   ((200, 170, 130), "Plaster", "plaster"),
    "PalmTrunk":   ((118, 86, 56), "Wood", "wood"),
    "PalmLeaf":    ((104, 124, 60), "Grass", "leaf"),
    "PalmDry":     ((150, 120, 70), "Grass", "leaf"),
    "Date":        ((176, 92, 34), "SmoothPlastic", "flat"),
    "Shrub":       ((120, 120, 72), "Grass", "leaf"),
}

# ----------------------------------------------------------------------------- mesh helpers


def _bm_box(bm, center, size, rot_z=0.0):
    geom = bmesh.ops.create_cube(bm, size=1.0)
    verts = geom["verts"]
    bmesh.ops.scale(bm, vec=Vector(size), verts=verts)
    if rot_z:
        bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Matrix.Rotation(rot_z, 3, "Z"), verts=verts)
    bmesh.ops.translate(bm, vec=Vector(center), verts=verts)
    return verts


def _bm_cyl(bm, center, radius, height, seg=12, taper=1.0, axis="Z", radius_y=None):
    geom = bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=seg,
                                 radius1=radius, radius2=radius * taper, depth=height)
    verts = geom["verts"]
    if radius_y is not None:
        bmesh.ops.scale(bm, vec=Vector((1, radius_y / radius, 1)), verts=verts)
    if axis == "X":
        bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Matrix.Rotation(math.pi / 2, 3, "Y"), verts=verts)
    elif axis == "Y":
        bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Matrix.Rotation(math.pi / 2, 3, "X"), verts=verts)
    bmesh.ops.translate(bm, vec=Vector(center), verts=verts)
    return verts


def _bm_ball(bm, center, size, seg=10, rings=6):
    geom = bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=rings, radius=0.5)
    verts = geom["verts"]
    bmesh.ops.scale(bm, vec=Vector(size), verts=verts)
    bmesh.ops.translate(bm, vec=Vector(center), verts=verts)
    return verts


def _bm_prism(bm, profile, thickness, center=(0, 0, 0), rot_z=0.0):
    """Extrudes a 2D profile [(x, z), ...] (counter-clockwise, seen from -Y) along Y."""
    h = thickness / 2
    front = [bm.verts.new((x, -h, z)) for x, z in profile]
    back = [bm.verts.new((x, h, z)) for x, z in profile]
    n = len(profile)
    bm.faces.new(front)
    bm.faces.new(list(reversed(back)))
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((front[i], back[i], back[j], front[j]))
    verts = front + back
    if rot_z:
        bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Matrix.Rotation(rot_z, 3, "Z"), verts=verts)
    bmesh.ops.translate(bm, vec=Vector(center), verts=verts)
    return verts


def _bm_rock(bm, center, size, seed, subdiv=2):
    geom = bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=0.5)
    verts = geom["verts"]
    rng = random.Random(seed)
    for v in verts:
        n = v.co.normalized()
        bump = 0.82 + 0.3 * rng.random() + 0.12 * math.sin(n.x * 7 + seed) * math.cos(n.y * 5)
        v.co = n * 0.5 * bump
        if v.co.z < -0.1:
            v.co.z = -0.1 - (v.co.z + 0.1) * 0.15  # flat-ish bottom so rocks sit on the sand
    bmesh.ops.scale(bm, vec=Vector(size), verts=verts)
    bmesh.ops.translate(bm, vec=Vector(center), verts=verts)
    return verts


def _box_uvs(bm, tile=8.0):
    """World-scale box projection: 1 UV unit = `tile` studs (Roblox materials tile on UVs)."""
    uv = bm.loops.layers.uv.verify()
    for f in bm.faces:
        n = f.normal
        ax = max(range(3), key=lambda i: abs(n[i]))
        for loop in f.loops:
            co = loop.vert.co
            if ax == 0:
                loop[uv].uv = (co.y / tile, co.z / tile)
            elif ax == 1:
                loop[uv].uv = (co.x / tile, co.z / tile)
            else:
                loop[uv].uv = (co.x / tile, co.y / tile)


# ----------------------------------------------------------------------------- the map builder


class TrainingMap:
    def __init__(self):
        self.parts = []        # {"kind", "mat", "pos", "size", "rot"}
        self.instances = []    # {"piece", "pos", "rot", "scale"}
        self.markers = {}      # name -> list of dicts
        self.pieces = {}       # name -> {"objects": [...], "tris": n}
        self.unit_meshes = {}
        self._reset()
        self._make_textures()
        self._make_materials()

    # ------------------------------------------------------------------ scene
    def _reset(self):
        for name in ("KAFU_Map", "KAFU_MapKit", "KAFU_MapMarkers", "KAFU_MapPreview", "KAFU_MapExport"):
            col = bpy.data.collections.get(name)
            if col:
                for child in list(col.children_recursive):
                    for obj in list(child.objects):
                        bpy.data.objects.remove(obj, do_unlink=True)
                    bpy.data.collections.remove(child)
                for obj in list(col.objects):
                    bpy.data.objects.remove(obj, do_unlink=True)
                bpy.data.collections.remove(col)
        for mesh in [m for m in bpy.data.meshes if m.users == 0]:
            bpy.data.meshes.remove(mesh)
        scene = bpy.context.scene
        self.col = bpy.data.collections.new("KAFU_Map")
        self.kit = bpy.data.collections.new("KAFU_MapKit")
        self.mark = bpy.data.collections.new("KAFU_MapMarkers")
        self.prev = bpy.data.collections.new("KAFU_MapPreview")
        for c in (self.col, self.kit, self.mark, self.prev):
            scene.collection.children.link(c)
        # The kit only exists to be instanced: keep it out of the view layer
        bpy.context.view_layer.layer_collection.children["KAFU_MapKit"].exclude = True
        self.mark.hide_render = True
        self.sub = {}
        for name in ("Parts", "Pieces"):
            c = bpy.data.collections.new(f"KAFU_Map_{name}")
            self.col.children.link(c)
            self.sub[name] = c

    def _make_textures(self):
        """Sadu weave: bands of red, black and cream with a diamond row in the middle."""
        os.makedirs(TEX_DIR, exist_ok=True)
        w, h = 256, 128
        red, dark, cream, ochre = (0.55, 0.10, 0.08), (0.06, 0.05, 0.05), (0.88, 0.80, 0.66), (0.78, 0.52, 0.18)
        px = [0.0] * (w * h * 4)
        for y in range(h):
            v = y / h
            for x in range(w):
                u = x / w
                if v < 0.06 or v > 0.94:
                    c = dark
                elif v < 0.12 or v > 0.88:
                    c = cream if (x // 4 + y // 4) % 2 == 0 else dark  # chequered border
                elif v < 0.24 or v > 0.76:
                    c = red
                elif v < 0.28 or v > 0.72:
                    c = cream
                else:
                    # diamond row
                    cell = 32
                    cx = (x % cell) - cell / 2
                    cy = (y - h / 2)
                    d = abs(cx) / (cell / 2) + abs(cy) / (h * 0.22)
                    if d < 0.35:
                        c = ochre
                    elif d < 0.6:
                        c = cream
                    elif d < 0.85:
                        c = dark
                    else:
                        c = red if (x // 2) % 2 == 0 or d > 1.0 else dark
                k = (y * w + x) * 4
                px[k:k + 4] = (*c, 1.0)
        img = bpy.data.images.get("KafuSadu") or bpy.data.images.new("KafuSadu", w, h, alpha=False)
        if tuple(img.size) != (w, h):
            img.scale(w, h)
        img.pixels = px
        img.filepath_raw = os.path.join(TEX_DIR, "sadu.png")
        img.file_format = "PNG"
        img.save()
        self.sadu_image = img

    def _make_materials(self):
        self.mats = {}
        for name, (rgb, _rb, kind) in MATERIALS.items():
            mat_name = f"Map_{name}"
            mat = bpy.data.materials.get(mat_name) or bpy.data.materials.new(mat_name)
            try:
                mat.use_nodes = True
            except Exception:
                pass
            nt = mat.node_tree
            for n in list(nt.nodes):
                nt.nodes.remove(n)
            out = nt.nodes.new("ShaderNodeOutputMaterial")
            bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
            nt.links.new(bsdf.outputs[0], out.inputs[0])
            col = tuple(c / 255 for c in rgb)
            # sRGB -> linear for the shader
            lin = tuple(((c + 0.055) / 1.055) ** 2.4 if c > 0.04045 else c / 12.92 for c in col)
            bsdf.inputs["Base Color"].default_value = (*lin, 1.0)
            bsdf.inputs["Roughness"].default_value = 0.85
            mat.diffuse_color = (*lin, 1.0)
            geo = nt.nodes.new("ShaderNodeNewGeometry")

            def noise(scale, detail=6.0, rough=0.6):
                n = nt.nodes.new("ShaderNodeTexNoise")
                n.inputs["Scale"].default_value = scale
                n.inputs["Detail"].default_value = detail
                n.inputs["Roughness"].default_value = rough
                nt.links.new(geo.outputs["Position"], n.inputs["Vector"])
                return n

            def tint(fac_socket, lo, hi):
                ramp = nt.nodes.new("ShaderNodeValToRGB")
                ramp.color_ramp.elements[0].color = (*(c * lo for c in lin), 1.0)
                ramp.color_ramp.elements[1].color = (*(min(1.0, c * hi) for c in lin), 1.0)
                nt.links.new(fac_socket, ramp.inputs["Fac"])
                nt.links.new(ramp.outputs["Color"], bsdf.inputs["Base Color"])

            def bump(height_socket, strength, dist=0.2):
                b = nt.nodes.new("ShaderNodeBump")
                b.inputs["Strength"].default_value = strength
                b.inputs["Distance"].default_value = dist
                nt.links.new(height_socket, b.inputs["Height"])
                nt.links.new(b.outputs["Normal"], bsdf.inputs["Normal"])

            if kind == "plaster":
                big = noise(0.08, 4, 0.5)
                tint(big.outputs["Fac"], 0.82, 1.12)
                fine = noise(1.6, 8, 0.7)
                bump(fine.outputs["Fac"], 0.35)
                bsdf.inputs["Roughness"].default_value = 0.92
            elif kind == "stone":
                vor = nt.nodes.new("ShaderNodeTexVoronoi")
                vor.feature = "DISTANCE_TO_EDGE"
                vor.inputs["Scale"].default_value = 1.1
                nt.links.new(geo.outputs["Position"], vor.inputs["Vector"])
                ramp = nt.nodes.new("ShaderNodeValToRGB")
                ramp.color_ramp.elements[0].position = 0.0
                ramp.color_ramp.elements[0].color = (*(c * 0.62 for c in lin), 1.0)
                ramp.color_ramp.elements[1].position = 0.05
                ramp.color_ramp.elements[1].color = (*lin, 1.0)
                nt.links.new(vor.outputs["Distance"], ramp.inputs["Fac"])
                nt.links.new(ramp.outputs["Color"], bsdf.inputs["Base Color"])
                bump(vor.outputs["Distance"], 0.5, 0.1)
                bsdf.inputs["Roughness"].default_value = 0.9
            elif kind == "sand":
                big = noise(0.05, 3, 0.5)
                tint(big.outputs["Fac"], 0.88, 1.08)
                fine = noise(3.0, 4, 0.6)
                bump(fine.outputs["Fac"], 0.15)
                bsdf.inputs["Roughness"].default_value = 1.0
            elif kind == "rock":
                big = noise(0.03, 6, 0.65)
                tint(big.outputs["Fac"], 0.7, 1.15)
                bump(noise(0.4, 8, 0.7).outputs["Fac"], 0.6, 1.0)
            elif kind == "wood":
                mapping = nt.nodes.new("ShaderNodeMapping")
                mapping.inputs["Scale"].default_value = (0.4, 0.4, 6.0)
                nt.links.new(geo.outputs["Position"], mapping.inputs["Vector"])
                n = nt.nodes.new("ShaderNodeTexNoise")
                n.inputs["Scale"].default_value = 2.0
                n.inputs["Detail"].default_value = 6.0
                n.inputs["Distortion"].default_value = 1.5
                nt.links.new(mapping.outputs["Vector"], n.inputs["Vector"])
                tint(n.outputs["Fac"], 0.7, 1.2)
                bump(n.outputs["Fac"], 0.2)
                bsdf.inputs["Roughness"].default_value = 0.8
            elif kind == "metal":
                bsdf.inputs["Metallic"].default_value = 1.0
                bsdf.inputs["Roughness"].default_value = 0.4
            elif kind == "glow":
                bsdf.inputs["Emission Color"].default_value = (*lin, 1.0)
                bsdf.inputs["Emission Strength"].default_value = 4.0
            elif kind == "leaf":
                big = noise(0.6, 3, 0.5)
                tint(big.outputs["Fac"], 0.75, 1.2)
                bsdf.inputs["Roughness"].default_value = 0.7
            elif kind == "sadu":
                tex = nt.nodes.new("ShaderNodeTexImage")
                tex.image = self.sadu_image
                tex.interpolation = "Closest"
                nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
                bsdf.inputs["Roughness"].default_value = 1.0
            elif kind == "fabric":
                fine = noise(6.0, 3, 0.5)
                tint(fine.outputs["Fac"], 0.85, 1.1)
                bsdf.inputs["Roughness"].default_value = 1.0
            self.mats[name] = mat

    # ---------------------------------------------------------------- parts (Roblox Parts)
    def _unit_mesh(self, kind, mat):
        key = (kind, mat)
        if key in self.unit_meshes:
            return self.unit_meshes[key]
        bm = bmesh.new()
        if kind == "box":
            bmesh.ops.create_cube(bm, size=1.0)
        elif kind == "cyl":  # vertical cylinder, unit diameter and height
            bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=20,
                                  radius1=0.5, radius2=0.5, depth=1.0)
        elif kind == "wedge":  # rises toward +Y: low edge at -Y, high edge at +Y
            _bm_prism(bm, [(-0.5, -0.5), (0.5, -0.5), (0.5, 0.5)], 1.0)
            bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Matrix.Rotation(-math.pi / 2, 3, "Z"),
                             verts=bm.verts)
        mesh = bpy.data.meshes.new(f"unit_{kind}_{mat}")
        bm.to_mesh(mesh)
        bm.free()
        mesh.materials.append(self.mats[mat])
        self.unit_meshes[key] = mesh
        return mesh

    def part(self, kind, mat, pos, size, rot=0.0):
        """A Roblox Part. pos = centre, size = (x, y, z) studs, rot = degrees about Z."""
        mesh = self._unit_mesh(kind, mat)
        obj = bpy.data.objects.new(f"P_{kind}_{mat}", mesh)
        obj.location = pos
        obj.scale = size
        obj.rotation_euler = (0, 0, math.radians(rot))
        self.sub["Parts"].objects.link(obj)
        self.parts.append({"kind": kind, "mat": mat, "pos": [round(c, 3) for c in pos],
                           "size": [round(c, 3) for c in size], "rot": round(rot, 2)})
        return obj

    def box(self, mat, x0, y0, z0, x1, y1, z1, rot=0.0):
        """Box from corners (axis aligned before rot)."""
        return self.part("box", mat, ((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2),
                         (abs(x1 - x0), abs(y1 - y0), abs(z1 - z0)), rot)

    # ---------------------------------------------------------------- pieces (kit meshes)
    def piece(self, name, build):
        """Makes one kit piece. build(P) adds shapes with P.box/cyl/... per material."""
        P = _PieceBuilder()
        build(P)
        col = bpy.data.collections.new(f"kit_{name}")
        self.kit.children.link(col)
        info = {"objects": [], "tris": 0}
        for mat, bm in P.meshes.items():
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
            if mat == "Sadu":
                P.sadu_uvs(bm)
            else:
                _box_uvs(bm)
            mesh = bpy.data.meshes.new(f"{name}__{mat}")
            bm.to_mesh(mesh)
            bm.free()
            mesh.materials.append(self.mats[mat])
            for poly in mesh.polygons:
                poly.use_smooth = mat in P.smooth
            obj = bpy.data.objects.new(f"{name}__{mat}", mesh)
            col.objects.link(obj)
            tris = sum(len(p.vertices) - 2 for p in mesh.polygons)
            info["tris"] += tris
            info["objects"].append({"name": obj.name, "material": mat, "tris": tris})
        info["lights"] = P.lights
        for i, L in enumerate(P.lights):
            ld = bpy.data.lights.new(f"{name}_Light_{i}", "POINT")
            ld.color = tuple(c / 255 for c in L["color"])
            ld.energy = L["brightness"] * L["range"] * 60
            ld.shadow_soft_size = 0.3
            if hasattr(ld, "use_custom_distance"):
                ld.use_custom_distance = True
                ld.cutoff_distance = L["range"] * 1.5
            lo = bpy.data.objects.new(f"Light_{name}_{i}", ld)
            lo.location = L["offset"]
            col.objects.link(lo)
        info["collection"] = col
        self.pieces[name] = info
        return info

    def put(self, piece, pos, rot=0.0, scale=1.0):
        """Places a copy of a kit piece. rot = degrees about Z; scale = number or (x, y, z)."""
        col = self.pieces[piece]["collection"]
        empty = bpy.data.objects.new(f"I_{piece}", None)
        empty.instance_type = "COLLECTION"
        empty.instance_collection = col
        empty.location = pos
        empty.rotation_euler = (0, 0, math.radians(rot))
        s = (scale, scale, scale) if isinstance(scale, (int, float)) else scale
        empty.scale = s
        self.sub["Pieces"].objects.link(empty)
        self.instances.append({"piece": piece, "pos": [round(c, 3) for c in pos], "rot": round(rot, 2),
                               "scale": [round(c, 3) for c in s]})
        return empty

    def preview(self, piece, pos, rot=0.0):
        """Like put, but only for the preview renders (not exported as map geometry)."""
        empty = self.put(piece, pos, rot)
        self.instances.pop()
        self.sub["Pieces"].objects.unlink(empty)
        self.prev.objects.link(empty)
        return empty

    def marker(self, marker_type, pos, **data):
        kind = marker_type
        e = bpy.data.objects.new(f"M_{kind}", None)
        e.empty_display_type = "SPHERE"
        e.empty_display_size = 1.5
        e.location = pos
        self.mark.objects.link(e)
        entry = {"pos": [round(c, 3) for c in pos], **data}
        self.markers.setdefault(kind, []).append(entry)
        return entry

    # ---------------------------------------------------------------- composite helpers
    def merlons(self, x0, y0, x1, y1, z, piece="merlons8"):
        """A row of crenellations from (x0, y0) to (x1, y1) with its base at height z."""
        length = math.hypot(x1 - x0, y1 - y0)
        n = max(1, round(length / 8))
        stretch = length / (n * 8)
        ang = math.degrees(math.atan2(y1 - y0, x1 - x0))
        for i in range(n):
            t = (i + 0.5) / n
            self.put(piece, (x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, z), ang, (stretch, 1, 1))

    def wall(self, x0, y0, x1, y1, height, thick=4.0, mat="Plaster", crown=True, beams=True,
             vents=True, base=True):
        """A straight mud wall with a darker base course, crenellations, beam ends and vents."""
        length = math.hypot(x1 - x0, y1 - y0)
        ang = math.degrees(math.atan2(y1 - y0, x1 - x0))
        cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
        self.part("box", mat, (cx, cy, height / 2), (length, thick, height), ang)
        if base:
            self.part("box", "PlasterDark", (cx, cy, 1.0), (length + 0.4, thick + 0.5, 2.0), ang)
        self.part("box", "Lime", (cx, cy, height + 0.15), (length + 0.2, thick + 0.2, 0.3), ang)
        if crown:
            self.merlons(x0, y0, x1, y1, height + 0.3)
        a = math.radians(ang)
        ux, uy = math.cos(a), math.sin(a)
        nx, ny = -uy, ux
        if beams:
            n = int(length // 8)
            for i in range(n):
                t = (i + 0.5) / n
                px, py = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t
                for side in (1, -1):
                    self.put("beam_end", (px + nx * side * thick / 2, py + ny * side * thick / 2,
                                          height - 3.0), ang + (0 if side > 0 else 180))
        if vents:
            n = int(length // 24)
            for i in range(n):
                t = (i + 0.5) / n
                px, py = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t
                for side in (1, -1):
                    self.put("vents", (px + nx * side * thick / 2, py + ny * side * thick / 2,
                                       height - 6.5), ang + (0 if side > 0 else 180))

    def house(self, x0, y0, x1, y1, h, crown_edges="nsew", door=None, vents=True, mat="Plaster"):
        """A flat-roofed mud house (solid block) with a roof lip and crenellations on chosen edges.
        door: (side, offset) e.g. ("s", 0) puts a door on the south face, offset along it."""
        self.box(mat, x0, y0, 0, x1, y1, h)
        self.box("PlasterDark", x0 - 0.2, y0 - 0.2, 0, x1 + 0.2, y1 + 0.2, 1.4)
        self.box("PlasterLight", x0 - 0.15, y0 - 0.15, h, x1 + 0.15, y1 + 0.15, h + 0.3)
        edges = {"s": (x0, y0, x1, y0), "n": (x1, y1, x0, y1), "w": (x0, y1, x0, y0), "e": (x1, y0, x1, y1)}
        for e in crown_edges:
            ax0, ay0, ax1, ay1 = edges[e]
            # pull the row half a stud inside so it sits on the roof edge
            inset = 0.6
            dx, dy = (0, inset) if e == "s" else (0, -inset) if e == "n" else (inset, 0) if e == "w" else (-inset, 0)
            self.merlons(ax0 + dx, ay0 + dy, ax1 + dx, ay1 + dy, h + 0.3, piece="merlons8_small")
        # face -> (centre x, centre y, rotation that turns a piece's local +Y outward)
        faces = {"s": ((x0 + x1) / 2, y0, 180), "n": ((x0 + x1) / 2, y1, 0),
                 "w": (x0, (y0 + y1) / 2, 90), "e": (x1, (y0 + y1) / 2, -90)}
        if vents and h >= 9:
            for e, (fx, fy, fa) in faces.items():
                if e in "ns":
                    self.put("vents", (fx, fy, h - 4.0), fa)
        door_at = None
        if door:
            side, off = door
            fx, fy, fa = faces[side]
            if side in "ns":
                fx += off
            else:
                fy += off
            self.put("door_small", (fx, fy, 0), fa)
            door_at = (side, fx, fy)
        rows = [z for z in (h * 0.55, h * 0.55 + 9) if z + 2.5 < h - 2 and z > 5]
        for e, (fx, fy, fa) in faces.items():
            span = (x1 - x0) if e in "ns" else (y1 - y0)
            n = int((span - 4) // 7)
            for z in rows:
                for i in range(n):
                    t = (i + 0.5) / n - 0.5
                    px = fx + (span - 4) * t if e in "ns" else fx
                    py = fy + (span - 4) * t if e in "ew" else fy
                    if door_at and door_at[0] == e and z < 9 and math.hypot(px - door_at[1], py - door_at[2]) < 3.5:
                        continue
                    if (i + int(z)) % 3 == 2:
                        continue  # leave some wall blank so faces don't look like a grid
                    self.put("window", (px, py, z), fa)
        # beam ends under the roof on long faces
        for e, (fx, fy, fa) in faces.items():
            span = (x1 - x0) if e in "ns" else (y1 - y0)
            n = max(1, int(span // 6))
            for i in range(n):
                t = (i + 0.5) / n - 0.5
                px = fx + (span * t if e in "ns" else 0)
                py = fy + (span * t if e in "ew" else 0)
                self.put("beam_end_small", (px, py, h - 1.2), fa)

    def stairs(self, x, y, rot, rise, width=4.0, step=1.0, run=1.3, mat="PlasterLight"):
        """A straight flight of solid steps going up toward local +Y from (x, y)."""
        n = max(1, round(rise / step))
        a = math.radians(rot)
        for i in range(n):
            d = run * (i + 0.5)
            px, py = x - math.sin(a) * d, y + math.cos(a) * d
            self.part("box", mat, (px, py, step * (i + 1) / 2), (width, run, step * (i + 1)), rot)
        return n * run


class _PieceBuilder:
    """Collects shapes for one kit piece, one bmesh per material."""

    def __init__(self):
        self.meshes = {}
        self.smooth = set()
        self.sadu_faces = {}
        self.lights = []

    def light(self, offset, kind="lamp", range_=16.0, brightness=1.5, color=(255, 170, 90), shadows=False):
        """A light point (Roblox puts a PointLight here). kind: lamp | fire (fire flickers)."""
        self.lights.append({"offset": [round(c, 3) for c in offset], "kind": kind, "range": range_,
                            "brightness": brightness, "color": list(color), "shadows": shadows})

    def bm(self, mat):
        if mat not in self.meshes:
            self.meshes[mat] = bmesh.new()
        return self.meshes[mat]

    def box(self, mat, center, size, rot_z=0.0):
        return _bm_box(self.bm(mat), center, size, rot_z)

    def cyl(self, mat, center, radius, height, seg=12, taper=1.0, axis="Z", radius_y=None, smooth=False):
        if smooth:
            self.smooth.add(mat)
        return _bm_cyl(self.bm(mat), center, radius, height, seg, taper, axis, radius_y)

    def ball(self, mat, center, size, seg=10, rings=6):
        self.smooth.add(mat)
        return _bm_ball(self.bm(mat), center, size, seg, rings)

    def prism(self, mat, profile, thickness, center=(0, 0, 0), rot_z=0.0):
        return _bm_prism(self.bm(mat), profile, thickness, center, rot_z)

    def rock(self, mat, center, size, seed, subdiv=2):
        self.smooth.add(mat)
        return _bm_rock(self.bm(mat), center, size, seed, subdiv)

    def strip(self, mat, rows):
        """A surface from a grid of points rows[r][c] (no thickness)."""
        bm = self.bm(mat)
        grid = [[bm.verts.new(p) for p in row] for row in rows]
        for r in range(len(grid) - 1):
            for c in range(len(grid[r]) - 1):
                bm.faces.new((grid[r][c], grid[r][c + 1], grid[r + 1][c + 1], grid[r + 1][c]))
        return grid

    def sadu_uvs(self, bm):
        """Planar UVs along each Sadu sheet's long side: the pattern bands run along it."""
        uv = bm.loops.layers.uv.verify()
        bm.verts.ensure_lookup_table()
        if not bm.verts:
            return
        lo = Vector((min(v.co[i] for v in bm.verts) for i in range(3)))
        hi = Vector((max(v.co[i] for v in bm.verts) for i in range(3)))
        size = hi - lo
        axes = sorted(range(3), key=lambda i: -size[i])
        a, b = axes[0], axes[1]
        for f in bm.faces:
            for loop in f.loops:
                co = loop.vert.co
                u = (co[a] - lo[a]) / max(size[a], 1e-6)
                v = (co[b] - lo[b]) / max(size[b], 1e-6)
                loop[uv].uv = (u * max(1.0, round(size[a] / max(size[b], 1e-6))), v)


# ----------------------------------------------------------------------------- kit pieces


def make_kit(M):
    shadow = "Shadow"

    def merlon_row(P, count, width, height, thick, spacing):
        for i in range(count):
            x = (i - (count - 1) / 2) * spacing
            prof = [(-width / 2, 0), (width / 2, 0), (width / 2, 0.35), (width * 0.18, height * 0.82),
                    (0, height), (-width * 0.18, height * 0.82), (-width / 2, 0.35)]
            P.prism("Lime", [(x + px, pz) for px, pz in prof], thick)

    M.piece("merlons8", lambda P: merlon_row(P, 4, 1.7, 2.6, 1.3, 2.0))
    M.piece("merlons8_small", lambda P: merlon_row(P, 5, 1.25, 1.9, 0.9, 1.6))

    def beam_end(P, length=1.8, r=0.38):
        P.cyl("WoodDark", (0, 0, 0), r, length, seg=7, axis="Y", smooth=True)
        P.cyl(shadow, (0, length / 2 - 0.02, 0), r * 0.75, 0.05, seg=7, axis="Y")

    # beam ends point out of a wall face along local +Y (put() rotates them)
    M.piece("beam_end", lambda P: beam_end(P))
    M.piece("beam_end_small", lambda P: beam_end(P, 1.2, 0.26))

    def vents(P):
        # three small triangular openings in a triangle, set into the wall face (local +Y out)
        for (x, z) in ((-0.9, 0), (0.9, 0), (0, 1.5)):
            prof = [(x - 0.55, z), (x + 0.55, z), (x, z + 1.0)]
            P.prism(shadow, prof, 0.12, center=(0, 0.02, 0))
    M.piece("vents", vents)

    def tower(P):
        r, h = 9.0, 24.0
        P.cyl("Plaster", (0, 0, h / 2), r, h, seg=24, taper=0.84, smooth=True)
        P.cyl("PlasterDark", (0, 0, 1.2), r + 0.35, 2.4, seg=24, taper=0.98, smooth=True)
        rt = r * 0.84
        P.cyl("Lime", (0, 0, h + 0.2), rt + 0.25, 0.4, seg=24, smooth=True)
        P.cyl("Plaster", (0, 0, h + 1.4), rt, 2.2, seg=24, smooth=True)
        n = 16
        for i in range(n):
            a = 2 * math.pi * i / n
            cx, cy = math.cos(a) * (rt - 0.5), math.sin(a) * (rt - 0.5)
            prof = [(-0.85, 0), (0.85, 0), (0.85, 0.3), (0.15, 2.1), (0, 2.4), (-0.15, 2.1), (-0.85, 0.3)]
            P.prism("Lime", prof, 1.0, center=(cx, cy, h + 2.5), rot_z=a + math.pi / 2)
        for i in range(10):
            a = 2 * math.pi * (i + 0.5) / 10
            rr = r * (1 - 0.16 * (h - 4) / h)
            v = _bm_cyl(P.bm("WoodDark"), (0, 0, 0), 0.4, 2.2, seg=7, axis="X")
            bmesh.ops.rotate(P.bm("WoodDark"), cent=(0, 0, 0), matrix=Matrix.Rotation(a, 3, "Z"), verts=v)
            bmesh.ops.translate(P.bm("WoodDark"), vec=Vector((math.cos(a) * rr, math.sin(a) * rr, h - 4)), verts=v)
        for i in range(3):
            a = 2 * math.pi * i / 3 + 0.5
            rr = r * (1 - 0.16 * 0.55) + 0.02
            for (x, z) in ((-0.8, 0), (0.8, 0), (0, 1.4)):
                v = _bm_prism(P.bm(shadow), [(x - 0.5, z), (x + 0.5, z), (x, z + 0.9)], 0.3)
                bmesh.ops.rotate(P.bm(shadow), cent=(0, 0, 0), matrix=Matrix.Rotation(a + math.pi / 2, 3, "Z"), verts=v)
                bmesh.ops.translate(P.bm(shadow), vec=Vector((math.cos(a) * rr, math.sin(a) * rr, h * 0.55)), verts=v)
    M.piece("tower_round", tower)

    def door_leaves(P, w, h, y, z0=0.0, studs=True):
        """A carved Najdi double door in the XZ plane at depth y, facing -Y."""
        P.box("Wood", (0, y, z0 + h / 2), (w, 0.4, h))
        cols, rows = 2, 4
        leaf = w / 2
        paints = ["Ochre", "TealPaint", "RedPaint", "Ochre"]
        for side in (-1, 1):
            cx0 = side * leaf / 2
            pw, ph = leaf / cols * 0.72, h / rows * 0.7
            for c in range(cols):
                for r in range(rows):
                    px = cx0 + (c - (cols - 1) / 2) * leaf / cols
                    pz = z0 + (r + 0.5) * h / rows
                    P.box("WoodDark", (px, y - 0.22, pz), (pw, 0.08, ph))
                    paint = paints[(r + c) % len(paints)]
                    # carved diamond in the panel
                    d = min(pw, ph) * 0.42
                    P.prism(paint, [(px, pz - d), (px + d * 0.8, pz), (px, pz + d), (px - d * 0.8, pz)], 0.1,
                            center=(0, y - 0.3, 0))
            if studs:
                for r in range(rows + 1):
                    pz = z0 + r * h / rows
                    for c in range(3):
                        px = cx0 + (c - 1) * leaf * 0.42
                        P.box("Iron", (px, y - 0.25, max(z0 + 0.3, min(z0 + h - 0.3, pz))), (0.18, 0.1, 0.18))
            # ring handle
            P.cyl("Iron", (side * 0.6, y - 0.35, z0 + h * 0.5), 0.35, 0.08, seg=10, axis="Y")
        P.box("WoodDark", (0, y - 0.25, z0 + h / 2), (0.15, 0.1, h))

    def gate(P):
        W, D, H = 24.0, 12.0, 22.0
        P.box("Plaster", (0, 0, H / 2), (W, D, H))
        P.box("PlasterDark", (0, 0, 1.2), (W + 0.4, D + 0.4, 2.4))
        P.box("Lime", (0, 0, H + 0.15), (W + 0.3, D + 0.3, 0.3))
        for face in (-1, 1):
            y = face * D / 2
            for i in range(6):
                x = (i - 2.5) * 4.0
                prof = [(x - 1.0, 0), (x + 1.0, 0), (x + 1.0, 0.35), (x + 0.2, 2.6), (x, 3.0), (x - 0.2, 2.6), (x - 1.0, 0.35)]
                P.prism("Lime", prof, 1.3, center=(0, y - face * 0.7, H + 0.3))
            # door recess frame + lintel log + steps
            P.box("Lime", (0, y + face * 0.05, 7.0), (10.4, 0.3, 14.0))
            P.cyl("WoodDark", (0, y + face * 0.6, 14.4), 0.55, 12.5, seg=8, axis="X", smooth=True)
            door_leaves_face(P, y, face)
            for i in range(5):
                x = (i - 2) * 5.0
                v = _bm_cyl(P.bm("WoodDark"), (x, y + face * 0.9, H - 4), 0.42, 1.8, seg=7, axis="Y")
            for (vx, vz) in ((-7.5, 17), (7.5, 17), (0, 18.5)):
                for (x, z) in ((-0.8, 0), (0.8, 0), (0, 1.4)):
                    P.prism(shadow, [(vx + x - 0.5, vz + z), (vx + x + 0.5, vz + z), (vx + x, vz + z + 0.9)], 0.2,
                            center=(0, y + face * 0.02, 0))

    def door_leaves_face(P, y, face):
        if face < 0:
            door_leaves(P, 9.0, 13.0, y - 0.15)
        else:
            # same door on the back face, mirrored to face +Y
            tmp = _PieceBuilder()
            door_leaves(tmp, 9.0, 13.0, -0.15)
            for mat, bm in tmp.meshes.items():
                bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Matrix.Rotation(math.pi, 3, "Z"), verts=bm.verts)
                bmesh.ops.translate(bm, vec=Vector((0, y, 0)), verts=bm.verts)
                _merge_into(P.bm(mat), bm)
    M.piece("gate", gate)

    def door_small(P):
        # a single house door set into a wall face (local +Y = out of the wall)
        tmp = _PieceBuilder()
        door_leaves(tmp, 3.6, 6.6, 0.0, 0.0, studs=True)
        for mat, bm in tmp.meshes.items():
            bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Matrix.Rotation(math.pi, 3, "Z"), verts=bm.verts)
            bmesh.ops.translate(bm, vec=Vector((0, 0.05, 0)), verts=bm.verts)
            _merge_into(P.bm(mat), bm)
        P.box("Lime", (0, -0.05, 3.4), (4.6, 0.3, 7.4))
        P.box("WoodDark", (0, 0.35, 7.0), (5.0, 0.7, 0.6))
    M.piece("door_small", door_small)

    def palm(P, height, lean, seed, fronds=16):
        rng = random.Random(seed)
        segs = 7
        pts = []
        for i in range(segs + 1):
            t = i / segs
            pts.append(Vector((lean * t * t, lean * 0.3 * t * t, height * t)))
        for i in range(segs):
            a, b = pts[i], pts[i + 1]
            r0 = 0.75 - 0.3 * (i / segs)
            r1 = 0.75 - 0.3 * ((i + 1) / segs)
            mid = (a + b) / 2
            d = b - a
            v = _bm_cyl(P.bm("PalmTrunk"), (0, 0, 0), r0 * 1.12, d.length, seg=9, taper=r1 / r0 * 0.9)
            q = Vector((0, 0, 1)).rotation_difference(d.normalized())
            bmesh.ops.rotate(P.bm("PalmTrunk"), cent=(0, 0, 0), matrix=q.to_matrix(), verts=v)
            bmesh.ops.translate(P.bm("PalmTrunk"), vec=mid, verts=v)
        P.smooth.add("PalmTrunk")
        top = pts[-1]
        P.ball("PalmTrunk", top + Vector((0, 0, 0.2)), (1.4, 1.4, 1.2), seg=8, rings=5)
        for k in range(fronds + 6):
            dry = k >= fronds
            ang = 2 * math.pi * k / fronds + rng.uniform(-0.2, 0.2)
            if dry:
                rise = rng.uniform(-1.4, -1.0)
            else:
                rise = rng.uniform(0.35, 0.9) if k % 3 == 0 else rng.uniform(-0.25, 0.4)
            length = rng.uniform(5.0, 6.5) if dry else rng.uniform(6.5, 8.8)
            dirv = Vector((math.cos(ang), math.sin(ang), 0))
            side = Vector((-math.sin(ang), math.cos(ang), 0))
            rows = []
            n = 7
            for j in range(n + 1):
                t = j / n
                pos = top + dirv * (length * t) + Vector((0, 0, length * (rise * t - 0.55 * t * t)))
                w = (0.85 if not dry else 0.6) * math.sin(math.pi * min(1.0, t * 1.1)) + 0.04
                fold = 0.55 * w
                rows.append([pos + side * w + Vector((0, 0, -fold)), pos, pos - side * w + Vector((0, 0, -fold))])
            P.strip("PalmDry" if dry else "PalmLeaf", rows)
        for k in range(4):
            ang = 2 * math.pi * k / 4 + 0.4
            P.ball("Date", top + Vector((math.cos(ang) * 0.9, math.sin(ang) * 0.9, -0.9)), (0.8, 0.8, 1.2), seg=6, rings=4)
        P.smooth.add("PalmLeaf")
        P.smooth.add("PalmDry")

    M.piece("palm_tall", lambda P: palm(P, 22.0, 1.6, 3, fronds=24))
    M.piece("palm_mid", lambda P: palm(P, 16.0, -1.2, 7, fronds=22))
    M.piece("palm_young", lambda P: palm(P, 8.0, 0.5, 11, fronds=18))

    def crate(P, s=3.0):
        P.box("Wood", (0, 0, s / 2), (s, s, s))
        for (dx, dy) in ((1, 0), (0, 1)):
            for side in (-1, 1):
                c = (dx * side * (s / 2 + 0.04), dy * side * (s / 2 + 0.04), s / 2)
                size = (0.1 if dx else s, 0.1 if dy else s, s)
                # frame
                P.box("WoodDark", (c[0], c[1], 0.15), (size[0] or 0.1, size[1] or 0.1, 0.3))
                P.box("WoodDark", (c[0], c[1], s - 0.15), (size[0] or 0.1, size[1] or 0.1, 0.3))
                # diagonal brace
                rot = math.atan2(s, s)
                if dx:
                    v = _bm_box(P.bm("WoodDark"), (0, 0, 0), (0.1, s * 1.3, 0.3))
                    bmesh.ops.rotate(P.bm("WoodDark"), cent=(0, 0, 0), matrix=Matrix.Rotation(rot, 3, "X"), verts=v)
                else:
                    v = _bm_box(P.bm("WoodDark"), (0, 0, 0), (s * 1.3, 0.1, 0.3))
                    bmesh.ops.rotate(P.bm("WoodDark"), cent=(0, 0, 0), matrix=Matrix.Rotation(rot, 3, "Y"), verts=v)
                bmesh.ops.translate(P.bm("WoodDark"), vec=Vector(c), verts=v)
        P.box("WoodDark", (0, 0, s + 0.05), (s, s, 0.1))

    M.piece("crate", lambda P: crate(P))

    def crate_stack(P):
        crate(P)
        tmp = _PieceBuilder()
        crate(tmp)
        for mat, bm in tmp.meshes.items():
            bmesh.ops.translate(bm, vec=Vector((3.4, 0.3, 0)), verts=bm.verts)
            _merge_into(P.bm(mat), bm)
        tmp = _PieceBuilder()
        crate(tmp, 2.6)
        for mat, bm in tmp.meshes.items():
            bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Matrix.Rotation(0.3, 3, "Z"), verts=bm.verts)
            bmesh.ops.translate(bm, vec=Vector((1.6, 0.1, 3.1)), verts=bm.verts)
            _merge_into(P.bm(mat), bm)
    M.piece("crate_stack", crate_stack)

    def jar(P, h, mat, band="TealPaint"):
        prof = [(0.0, 0), (0.55, 0), (0.95, 0.25), (1.0, 0.5), (0.85, 0.8), (0.42, 0.95), (0.4, 1.0)]
        bm = P.bm(mat)
        seg = 14
        rings = []
        for (r, z) in prof:
            rings.append([bm.verts.new((math.cos(2 * math.pi * i / seg) * r * h * 0.5,
                                        math.sin(2 * math.pi * i / seg) * r * h * 0.5, z * h)) for i in range(seg)])
        for a, b in zip(rings[:-1], rings[1:]):
            for i in range(seg):
                j = (i + 1) % seg
                bm.faces.new((a[i], a[j], b[j], b[i]))
        P.smooth.add(mat)
        P.cyl(band, (0, 0, h * 0.62), h * 0.49, h * 0.06, seg=14, smooth=True)
    M.piece("jar_big", lambda P: jar(P, 3.4, "Clay"))
    M.piece("jar_small", lambda P: jar(P, 2.2, "ClayLight", "RedPaint"))

    def basket(P):
        P.cyl("Straw", (0, 0, 0.7), 0.9, 1.4, seg=12, taper=1.15, smooth=True)
        P.cyl("Rope", (0, 0, 1.4), 1.05, 0.15, seg=12, smooth=True)
    M.piece("basket", basket)

    def sadu_canopy(P, w=12.0, d=9.0, h=7.0):
        for sx in (-1, 1):
            for sy in (-1, 1):
                P.cyl("WoodDark", (sx * w / 2, sy * d / 2, h / 2), 0.25, h, seg=7, smooth=True)
        for sy in (-1, 1):
            P.cyl("WoodDark", (0, sy * d / 2, h), 0.2, w + 0.6, seg=7, axis="X")
        rows = []
        n, m = 6, 8
        for i in range(n + 1):
            y = -d / 2 + d * i / n
            row = []
            for j in range(m + 1):
                x = -w / 2 + w * j / m
                sag = 0.9 * math.sin(math.pi * i / n)
                row.append((x, y, h - sag + 0.1))
            rows.append(row)
        P.strip("Sadu", rows)
        # hanging edge flaps on the long sides
        for sy in (-1, 1):
            flap = [[(-w / 2 + w * j / m, sy * d / 2, h + 0.1 - k * 0.6) for j in range(m + 1)] for k in range(2)]
            P.strip("Sadu", flap)
    M.piece("canopy", lambda P: sadu_canopy(P))
    M.piece("canopy_big", lambda P: sadu_canopy(P, 18.0, 13.0, 9.0))

    def banner(P, w=2.6, h=6.0):
        P.cyl("WoodDark", (0, 0, 0), 0.15, w + 0.8, seg=6, axis="X")
        rows = [[(-w / 2 + w * j / 2, -0.05 - 0.04 * math.sin(math.pi * k / 4), -h * k / 4) for j in range(3)] for k in range(5)]
        P.strip("Sadu", rows)
        for j in range(7):
            x = -w / 2 + w * j / 6
            P.box("Cloth", (x, -0.05, -h - 0.35), (0.12, 0.08, 0.7))
    # hangs from its rod at the origin, cloth facing -Y
    M.piece("banner", lambda P: banner(P))

    def rug(P, w=8.0, d=5.0):
        P.box("Sadu", (0, 0, 0.03), (w, d, 0.06))
        for side in (-1, 1):
            for j in range(9):
                P.box("Cloth", (side * (w / 2 + 0.25), -d / 2 + d * (j + 0.5) / 9, 0.02), (0.5, 0.12, 0.04))
    M.piece("rug", lambda P: rug(P))
    M.piece("rug_long", lambda P: rug(P, 14.0, 4.0))

    def pergola(P, w=10.0, d=8.0, h=7.0):
        for sx in (-1, 1):
            for sy in (-1, 1):
                P.cyl("PalmTrunk", (sx * w / 2, sy * d / 2, h / 2), 0.3, h, seg=7, smooth=True)
        for sy in (-1, 1):
            P.cyl("PalmTrunk", (0, sy * d / 2, h), 0.25, w + 0.8, seg=7, axis="X")
        for i in range(9):
            x = -w / 2 + w * i / 8
            P.cyl("WoodDark", (x, 0, h + 0.3), 0.14, d + 1.2, seg=5, axis="Y")
        P.box("Straw", (0, 0, h + 0.55), (w + 1.0, d + 1.0, 0.25))
    M.piece("pergola", lambda P: pergola(P))

    def mannequin(P):
        """Woven palm-fibre training dummy on a wooden stand (preview stand-in for dummies)."""
        P.box("WoodDark", (0, 0, 0.15), (2.4, 0.4, 0.3))
        P.box("WoodDark", (0, 0, 0.15), (0.4, 2.4, 0.3))
        P.cyl("WoodDark", (0, 0, 1.6), 0.18, 3.0, seg=7)
        P.cyl("Straw", (0, 0, 3.0), 0.75, 1.1, seg=10, taper=1.15, smooth=True)
        P.cyl("Straw", (0, 0, 4.3), 0.95, 1.8, seg=10, taper=1.2, smooth=True)
        P.cyl("Straw", (0, 0, 5.4), 1.0, 0.8, seg=10, taper=0.7, smooth=True)
        P.cyl("Straw", (0, 0, 4.9), 0.32, 4.6, seg=8, axis="X", smooth=True)
        P.ball("Straw", (0, 0, 6.4), (1.1, 1.0, 1.3), seg=10, rings=7)
        P.cyl("Rope", (0, 0, 3.6), 0.98, 0.25, seg=10, smooth=True)
        P.cyl("Rope", (0, 0, 5.85), 0.42, 0.25, seg=8, smooth=True)
    M.piece("mannequin", mannequin)

    def target(P):
        """Wooden frame with a hanging woven bullseye (aim lanes); faces -Y."""
        for sx in (-1, 1):
            P.box("WoodDark", (sx * 2.4, 0, 3.0), (0.4, 0.4, 6.0))
            P.box("WoodDark", (sx * 2.4, 0, 0.2), (0.6, 2.4, 0.4))
        P.box("WoodDark", (0, 0, 6.0), (5.6, 0.45, 0.45))
        P.box("WoodDark", (0, 0, 1.1), (5.2, 0.35, 0.35))
        for sx in (-1, 1):
            P.cyl("Rope", (sx * 0.9, 0, 5.5), 0.06, 1.0, seg=5)
        P.cyl("Straw", (0, 0, 3.6), 1.75, 0.35, seg=20, axis="Y", smooth=True)
        P.cyl("RedPaint", (0, -0.19, 3.6), 1.3, 0.04, seg=20, axis="Y")
        P.cyl("Straw", (0, -0.21, 3.6), 0.95, 0.04, seg=20, axis="Y")
        P.cyl("RedPaint", (0, -0.23, 3.6), 0.5, 0.04, seg=16, axis="Y")
    M.piece("target", target)

    def popup_post(P):
        """Low post for a pop-up head-sized aim target (the target itself is made in Roblox)."""
        P.box("StoneDark", (0, 0, 0.25), (1.6, 1.6, 0.5))
        P.box("WoodDark", (0, 0, 2.0), (0.35, 0.35, 3.0))
        P.box("Brass", (0, 0, 3.55), (0.7, 0.7, 0.1))
    M.piece("popup_post", popup_post)

    def dummy_pad(P):
        P.cyl("StoneDark", (0, 0, 0.15), 1.8, 0.3, seg=16, smooth=True)
        P.cyl("Brass", (0, 0, 0.32), 1.5, 0.05, seg=16, smooth=True)
    M.piece("dummy_pad", dummy_pad)

    def ally_pad(P):
        P.cyl("StoneDark", (0, 0, 0.15), 1.8, 0.3, seg=16, smooth=True)
        P.cyl("TurquoiseTile", (0, 0, 0.32), 1.5, 0.05, seg=16, smooth=True)
    M.piece("ally_pad", ally_pad)

    def rail(P, length=8.0):
        for sy in (-0.7, 0.7):
            P.box("Iron", (0, sy, 0.35), (length, 0.18, 0.25))
        for i in range(5):
            P.box("WoodDark", (-length / 2 + length * (i + 0.5) / 5, 0, 0.12), (0.5, 2.2, 0.24))
    M.piece("rail8", lambda P: rail(P))

    def cart(P):
        P.box("Wood", (0, 0, 0.9), (2.6, 2.0, 0.3))
        for sx in (-1, 1):
            for sy in (-0.7, 0.7):
                P.cyl("Iron", (sx * 0.9, sy, 0.55), 0.4, 0.15, seg=10, axis="Y")
    M.piece("cart", cart)

    def numeral(P, text):
        curve = bpy.data.curves.new(f"num_{text}", "FONT")
        curve.body = text
        curve.align_x = "CENTER"
        curve.size = 3.0
        curve.extrude = 0.03
        obj = bpy.data.objects.new(f"tmp_num_{text}", curve)
        bpy.context.scene.collection.objects.link(obj)
        dg = bpy.context.evaluated_depsgraph_get()
        mesh = bpy.data.meshes.new_from_object(obj.evaluated_get(dg))
        bm = P.bm("Lime")
        tmp = bmesh.new()
        tmp.from_mesh(mesh)
        bmesh.ops.translate(tmp, vec=Vector((0, -0.9, 0.05)), verts=tmp.verts)
        _merge_into(bm, tmp)
        bpy.data.objects.remove(obj, do_unlink=True)
        bpy.data.curves.remove(curve)
        bpy.data.meshes.remove(mesh)
    for n in ("10", "20", "30", "50"):
        M.piece(f"num_{n}", lambda P, n=n: numeral(P, n))

    def dist_post(P):
        P.box("WoodDark", (0, 0, 1.6), (1.6, 1.0, 3.2))
        P.box("Iron", (0, 0, 3.25), (1.7, 1.1, 0.12))
    M.piece("dist_post", dist_post)

    def capture_ring(P, r=14.0):
        seg = 48
        bm = P.bm("Brass")
        for (r0, r1, z, mat) in ((r - 0.4, r + 0.6, 0.12, "Brass"), (r - 2.6, r - 0.4, 0.1, "TurquoiseTile"),
                                 (r - 3.2, r - 2.6, 0.12, "Brass")):
            bm = P.bm(mat)
            inner = [bm.verts.new((math.cos(2 * math.pi * i / seg) * r0, math.sin(2 * math.pi * i / seg) * r0, z)) for i in range(seg)]
            outer = [bm.verts.new((math.cos(2 * math.pi * i / seg) * r1, math.sin(2 * math.pi * i / seg) * r1, z)) for i in range(seg)]
            for i in range(seg):
                j = (i + 1) % seg
                bm.faces.new((inner[i], outer[i], outer[j], inner[j]))
        # glowing inner line (Neon in Roblox)
        bm = P.bm("Turquoise")
        r0, r1 = r - 1.6, r - 1.3
        inner = [bm.verts.new((math.cos(2 * math.pi * i / seg) * r0, math.sin(2 * math.pi * i / seg) * r0, 0.14)) for i in range(seg)]
        outer = [bm.verts.new((math.cos(2 * math.pi * i / seg) * r1, math.sin(2 * math.pi * i / seg) * r1, 0.14)) for i in range(seg)]
        for i in range(seg):
            j = (i + 1) % seg
            bm.faces.new((inner[i], outer[i], outer[j], inner[j]))
        for k in range(4):
            a = math.pi / 2 * k
            cx, cy = math.cos(a) * (r - 1.4), math.sin(a) * (r - 1.4)
            prof = [(-1.4, 0), (0, -1.4), (1.4, 0), (0, 1.4)]
            v = _bm_prism(P.bm("Brass"), [(x, z) for x, z in prof], 0.3)
            bmesh.ops.rotate(P.bm("Brass"), cent=(0, 0, 0), matrix=Matrix.Rotation(math.pi / 2, 3, "X"), verts=v)
            bmesh.ops.translate(P.bm("Brass"), vec=Vector((cx, cy, 0.15)), verts=v)
            v = _bm_prism(P.bm("TurquoiseTile"), [(x * 0.55, z * 0.55) for x, z in prof], 0.34)
            bmesh.ops.rotate(P.bm("TurquoiseTile"), cent=(0, 0, 0), matrix=Matrix.Rotation(math.pi / 2, 3, "X"), verts=v)
            bmesh.ops.translate(P.bm("TurquoiseTile"), vec=Vector((cx, cy, 0.17)), verts=v)
    M.piece("capture_ring", lambda P: capture_ring(P))

    def lever(P):
        """Stone pedestal with a wooden lever: toggles the dummies that shoot back."""
        P.box("StoneDark", (0, 0, 1.6), (2.2, 2.2, 3.2))
        P.box("Lime", (0, 0, 3.3), (2.5, 2.5, 0.25))
        P.box("Brass", (0, -1.12, 2.2), (1.4, 0.06, 1.4))
        v = _bm_box(P.bm("WoodDark"), (0, 0, 1.2), (0.3, 0.3, 2.4))
        bmesh.ops.rotate(P.bm("WoodDark"), cent=(0, 0, 0), matrix=Matrix.Rotation(-0.5, 3, "X"), verts=v)
        bmesh.ops.translate(P.bm("WoodDark"), vec=Vector((0, 0, 3.4)), verts=v)
        P.ball("RedPaint", (0, -1.15, 5.5), (0.7, 0.7, 0.7), seg=8, rings=5)
    M.piece("lever", lever)

    def board(P, w=8.0, h=4.5):
        """Wooden notice board on two posts (Roblox puts the text / score on it); faces -Y."""
        for sx in (-1, 1):
            P.box("WoodDark", (sx * (w / 2 - 0.3), 0.1, (h + 3.5) / 2), (0.45, 0.45, h + 3.5))
        P.box("Wood", (0, 0, 3.5 + h / 2), (w, 0.3, h))
        P.box("WoodDark", (0, -0.05, 3.5 + h + 0.2), (w + 0.6, 0.5, 0.4))
        P.box("WoodDark", (0, -0.05, 3.3), (w + 0.2, 0.45, 0.35))
    M.piece("board", lambda P: board(P))

    def flag_goal(P):
        P.cyl("WoodDark", (0, 0, 4.0), 0.18, 8.0, seg=7)
        rows = [[(0.1 + 3.0 * j / 2, 0, 7.8 - 2.0 * k / 2 - 0.2 * math.sin(math.pi * j / 2)) for j in range(3)] for k in range(3)]
        P.strip("Sadu", rows)
        P.ball("Brass", (0, 0, 8.1), (0.5, 0.5, 0.5), seg=8, rings=5)
    M.piece("flag_goal", flag_goal)

    def flames(P, z, size=1.0):
        rng = random.Random(int(z * 10) + int(size * 7))
        for k in range(5):
            a = 2 * math.pi * k / 5
            r = 0.35 * size
            h = size * rng.uniform(1.3, 2.0)
            P.cyl("Flame", (math.cos(a) * r, math.sin(a) * r, z + h / 2), 0.32 * size, h, seg=6, taper=0.05)
        P.cyl("FlameCore", (0, 0, z + 0.9 * size), 0.38 * size, 1.8 * size, seg=6, taper=0.05)
        P.cyl("Ember", (0, 0, z + 0.05), 0.75 * size, 0.2, seg=10)

    def brazier(P, legs=True):
        """Fire bowl (منقل) on an iron tripod; its light point flickers in Roblox."""
        top = 3.2 if legs else 0.9
        if legs:
            for k in range(3):
                a = 2 * math.pi * k / 3
                foot = Vector((math.cos(a) * 0.95, math.sin(a) * 0.95, 0.0))
                head = Vector((math.cos(a) * 0.4, math.sin(a) * 0.4, top - 0.5))
                d = head - foot
                v = _bm_cyl(P.bm("Iron"), (0, 0, 0), 0.1, d.length, seg=5)
                q = Vector((0, 0, 1)).rotation_difference(d.normalized())
                bmesh.ops.rotate(P.bm("Iron"), cent=(0, 0, 0), matrix=q.to_matrix(), verts=v)
                bmesh.ops.translate(P.bm("Iron"), vec=(foot + head) / 2, verts=v)
        else:
            P.cyl("StoneDark", (0, 0, 0.3), 1.0, 0.6, seg=10, smooth=True)
        P.cyl("Iron", (0, 0, top - 0.35), 0.75, 0.7, seg=12, taper=1.55, smooth=True)
        P.cyl("Brass", (0, 0, top + 0.02), 1.18, 0.1, seg=12, smooth=True)
        flames(P, top - 0.05)
        P.light((0, 0, top + 1.6), "fire", 26.0, 2.2, (255, 150, 70), shadows=True)
    M.piece("brazier", lambda P: brazier(P))
    M.piece("brazier_low", lambda P: brazier(P, legs=False))

    def lantern_body(P, center, s=1.0):
        x, y, z = center
        P.cyl("Iron", (x, y, z - 0.75 * s), 0.42 * s, 0.15 * s, seg=6)
        P.cyl("LampGlow", (x, y, z), 0.33 * s, 1.3 * s, seg=6)
        for k in range(6):
            a = 2 * math.pi * k / 6
            P.box("Iron", (x + math.cos(a) * 0.36 * s, y + math.sin(a) * 0.36 * s, z), (0.07 * s, 0.07 * s, 1.35 * s))
        P.cyl("Iron", (x, y, z + 0.85 * s), 0.48 * s, 0.45 * s, seg=6, taper=0.2)

    def lantern_wall(P):
        """Wall lantern (فانوس) on an iron bracket; the wall face is local y = 0, +Y out."""
        P.box("Iron", (0, 0.05, 0.6), (0.5, 0.1, 1.4))
        P.box("Iron", (0, 0.65, 1.15), (0.1, 1.3, 0.1))
        P.cyl("Iron", (0, 1.2, 0.95), 0.03, 0.35, seg=4)
        lantern_body(P, (0, 1.2, -0.4))
        P.light((0, 1.2, -0.4), "lamp", 18.0, 1.4, (255, 176, 96))
    M.piece("lantern_wall", lantern_wall)

    def lantern_hang(P):
        """Hanging lantern: the hook is at the origin, the lantern hangs below it."""
        P.cyl("Iron", (0, 0, -0.5), 0.04, 1.0, seg=4)
        lantern_body(P, (0, 0, -1.75))
        P.light((0, 0, -1.75), "lamp", 16.0, 1.3, (255, 176, 96))
    M.piece("lantern_hang", lantern_hang)

    def lamp_post(P):
        """Wooden post with an arm and a hanging lantern (on the -Y side), for paths."""
        P.box("StoneDark", (0, 0, 0.3), (1.2, 1.2, 0.6))
        P.box("WoodDark", (0, 0, 4.5), (0.45, 0.45, 8.4))
        P.box("WoodDark", (0, -0.9, 8.4), (0.3, 2.2, 0.3))
        P.cyl("Iron", (0, -1.7, 7.9), 0.03, 0.8, seg=4)
        lantern_body(P, (0, -1.7, 6.6))
        P.light((0, -1.7, 6.6), "lamp", 20.0, 1.6, (255, 176, 96))
    M.piece("lamp_post", lamp_post)

    def window(P):
        """Small Najdi window set into a wall face (local +Y out): dark opening, wood frame, lintel."""
        P.box(shadow, (0, 0.03, 0), (1.5, 0.1, 2.0))
        P.box("WoodDark", (0, 0.12, 1.1), (2.1, 0.3, 0.25))
        P.box("WoodDark", (0, 0.12, -1.1), (1.9, 0.3, 0.2))
        for sx in (-1, 1):
            P.box("WoodDark", (sx * 0.85, 0.12, 0), (0.2, 0.25, 2.1))
        for k in range(3):
            P.box("Wood", ((k - 1) * 0.4, 0.1, 0), (0.12, 0.12, 1.9))
        P.cyl("WoodDark", (0, 0.4, 1.55), 0.18, 2.6, seg=6, axis="X")
    M.piece("window", window)

    def well(P):
        """Najdi well: round mud curb, two posts, a beam with a pulley and a bucket."""
        P.cyl("Plaster", (0, 0, 1.25), 2.6, 2.5, seg=18, smooth=True)
        P.cyl("PlasterLight", (0, 0, 2.6), 2.75, 0.3, seg=18, smooth=True)
        P.cyl(shadow, (0, 0, 2.62), 1.9, 0.3, seg=18)
        for sx in (-1, 1):
            P.cyl("PalmTrunk", (sx * 2.3, 0, 3.6), 0.3, 7.2, seg=7, smooth=True)
        P.cyl("WoodDark", (0, 0, 7.0), 0.22, 5.4, seg=7, axis="X")
        P.cyl("Wood", (0, 0, 7.0), 0.6, 0.4, seg=10, axis="X")
        P.cyl("Rope", (0, -0.6, 5.4), 0.05, 3.2, seg=4)
        P.cyl("WoodDark", (0, -0.6, 3.6), 0.45, 0.7, seg=10, taper=1.2)
    M.piece("well", well)

    def ledge(P):
        """A plank ledge on two beams sticking out of a wall face (local +Y out), top at z = 0."""
        P.box("Wood", (0, 1.0, -0.15), (4.0, 2.0, 0.3))
        for sx in (-1.4, 1.4):
            P.box("WoodDark", (sx, 0.9, -0.55), (0.4, 2.2, 0.5))
    M.piece("ledge", ledge)

    def bridge(P, length=12.0, w=4.0):
        """Plank bridge along X, walking surface at z = 0."""
        n = int(length / 0.9)
        for i in range(n):
            x = -length / 2 + length * (i + 0.5) / n
            P.box("Wood", (x, 0, -0.15 - 0.03 * (i % 2)), (length / n * 0.92, w, 0.3))
        for sy in (-1, 1):
            P.cyl("PalmTrunk", (0, sy * (w / 2 - 0.2), -0.5), 0.35, length + 1.0, seg=8, axis="X", smooth=True)
            P.cyl("Rope", (0, sy * (w / 2), 1.6), 0.07, length, seg=5, axis="X")
            for k in range(3):
                x = -length / 2 + length * k / 2
                P.cyl("WoodDark", (x, sy * (w / 2), 0.8), 0.15, 1.8, seg=6)
    M.piece("bridge12", lambda P: bridge(P))

    def ladder(P, h=14.0):
        for sx in (-0.8, 0.8):
            P.box("WoodDark", (sx, 0.6, h / 2), (0.3, 0.3, h))
        for i in range(int(h / 1.2)):
            P.cyl("Wood", (0, 0.6, 0.8 + i * 1.2), 0.11, 1.6, seg=5, axis="X")
    M.piece("ladder14", lambda P: ladder(P))

    def rock(P, seed):
        P.rock("Rock", (0, 0, 0.4), (1.0, 0.8, 0.8), seed)
    for i in range(3):
        M.piece(f"rock{i + 1}", lambda P, i=i: rock(P, 17 + i * 13))

    def mesa(P, seed):
        """Distant flat-topped escarpment chunk (backdrop)."""
        rng = random.Random(seed)
        bm = P.bm("Mesa")
        seg = 16
        seg = 28
        prof = [(1.0, 0.0), (0.93, 0.18), (0.9, 0.42), (0.83, 0.55), (0.8, 0.82), (0.74, 0.94), (0.7, 1.0), (0.0, 1.0)]
        rings = []
        jag = [0.8 + 0.35 * rng.random() for _ in range(seg)]
        for (r, z) in prof:
            ring = []
            for i in range(seg):
                a = 2 * math.pi * i / seg
                rr = r * (jag[i] * 0.7 + 0.3 * (0.85 + 0.3 * rng.random())) if r > 0 else 0
                ring.append(bm.verts.new((math.cos(a) * rr * 0.5, math.sin(a) * rr * 0.5 * 0.45, z)))
            rings.append(ring)
        for a, b in zip(rings[:-1], rings[1:]):
            for i in range(seg):
                j = (i + 1) % seg
                bm.faces.new((a[i], a[j], b[j], b[i]))
    M.piece("mesa", lambda P: mesa(P, 5))

    def dune(P):
        P.rock("Sand", (0, 0, 0), (1.0, 1.0, 0.35), 3, subdiv=2)
    M.piece("dune", dune)

    def shrub(P):
        for k in range(5):
            a = 2 * math.pi * k / 5
            P.rock("Shrub", (math.cos(a) * 0.5, math.sin(a) * 0.5, 0.4), (1.2, 1.2, 0.9), 40 + k, subdiv=1)
    M.piece("shrub", shrub)


def _merge_into(dst, src):
    """Copies all geometry of bmesh src into bmesh dst, then frees src."""
    mesh = bpy.data.meshes.new("_tmp_merge")
    src.to_mesh(mesh)
    src.free()
    dst.from_mesh(mesh)
    bpy.data.meshes.remove(mesh)


# ----------------------------------------------------------------------------- the layout


def make_layout(M):
    # Fort: inner yard x -108..108, y -78..78. Walls on x = ±110, y = ±80.
    WX, WY, WH = 110.0, 80.0, 16.0

    # --- ground
    M.box("Sand", -700, -700, -2, 700, 700, 0)
    M.box("Earth", -WX, -WY, -0.4, WX, WY, 0.02)

    # --- outer walls (gate gap in the south wall: x -12..12)
    M.wall(-WX, WY, WX, WY, WH)                  # north
    M.wall(-WX, -WY, -WX, WY, WH)                # west
    M.wall(WX, WY, WX, -WY, WH)                  # east
    M.wall(-WX, -WY, -12, -WY, WH)               # south-west
    M.wall(12, -WY, WX, -WY, WH)                 # south-east
    for sx in (-1, 1):
        for sy in (-1, 1):
            M.put("tower_round", (sx * WX, sy * WY, 0), 0)
    M.put("gate", (0, -WY, 0), 0)

    # --- 1. spawn courtyard (south centre, inside the gate)
    M.box("Stone", -22, -74, 0, 22, -48, 0.3)
    M.box("Stone", -7, -71, 0.3, 7, -63, 1.3)                    # hero-select dais
    M.box("Lime", -7.3, -71.3, 1.3, 7.3, -62.7, 1.5)
    M.stairs(0, -61.4, 180, 1.2, width=6, step=0.6, run=0.8, mat="Stone")
    M.marker("spawn", (0, -58, 0.3), facing=0)
    M.marker("hero_select", (0, -67, 1.5), facing=0)
    M.put("rug_long", (0, -56, 0.3), 90)
    M.put("banner", (-8.5, -73.8, 12), 180)
    M.put("banner", (8.5, -73.8, 12), 180)
    for sx in (-1, 1):
        M.box("Plaster", sx * 18 - 2.5, -54.5, 0.3, sx * 18 + 2.5, -49.5, 1.6)   # palm planter
        M.put("palm_mid", (sx * 18, -52, 1.6), sx * 40)
        M.put("jar_big", (sx * 20.5, -72, 0.3), 0)
        M.put("jar_small", (sx * 18, -73, 0.3), 30)
    M.put("board", (-14, -70, 0.3), 30)                           # training guide / controls
    M.marker("board", (-14, -70, 0.3), id="guide", facing=30)

    # --- 2. ally / healing majlis (south-east of spawn)
    M.box("Stone", 26, -76, 0, 46, -48, 0.5)
    M.box("Plaster", 26, -48.6, 0.5, 32, -47.4, 3.0)              # low wall with an opening
    M.box("Plaster", 38, -48.6, 0.5, 46, -47.4, 3.0)
    M.box("Plaster", 45.4, -76, 0.5, 46.6, -48, 3.0)
    M.put("canopy_big", (34, -67, 0.5), 0)
    M.box("Stone", 38, -58, 0.5, 44, -50, 3.5)                    # raised dais for range practice
    M.stairs(41, -63, 0, 3.5, width=4, step=0.7, run=1.0, mat="Stone")
    allies = [((30, -71, 0.5), 0.35, 0), ((36, -69, 0.5), 0.6, 0), ((42, -71, 0.5), 0.2, 0),
              ((30, -56, 0.5), 0.5, 12), ((41, -53, 3.5), 0.3, 0), ((20, -44, 0.3), 0.45, 15)]
    for pos, start, bleed in allies:
        M.put("ally_pad", pos, 0)
        M.preview("mannequin", pos, 180)
        M.marker("ally_dummy", pos, start_health=start, bleed=bleed)
    M.put("rug", (34, -66, 0.5), 0)
    M.put("jar_big", (28.5, -50.5, 0.5), 0)
    M.put("basket", (30.5, -50.5, 0.5), 0)

    # --- west of spawn: armoury corner
    M.put("crate_stack", (-34, -72, 0), 0)
    M.put("crate", (-27, -73, 0), 15)
    M.put("jar_big", (-40, -73, 0), 0)
    M.put("canopy", (-33, -66, 0), 0)

    # --- 3. firing range + aim lanes (west). Shooting line y = -44, lanes run north.
    RX0, RX1, LINE = -106.0, -46.0, -44.0
    M.box("StoneDark", RX0, LINE - 6, 0, RX1, LINE, 0.3)                # shooting platform
    M.box("Lime", RX0, LINE - 0.3, 0.3, RX1, LINE, 0.36)
    lanes = [-100.0, -88.0, -76.0, -64.0, -52.0]
    for x in (-94.0, -82.0, -70.0, -58.0):
        M.box("Plaster", x - 0.75, LINE, 0, x + 0.75, 4.0, 2.2)         # lane dividers
        M.box("PlasterLight", x - 0.85, LINE, 2.2, x + 0.85, 4.0, 2.4)
    M.box("PlasterLight", RX1 - 0.75, LINE, 0, RX1 + 0.75, 22, 3.0)    # range east side
    M.box("Lime", RX1 - 0.85, LINE, 3.0, RX1 + 0.85, 22, 3.2)
    for dist in (10, 20, 30, 50):
        y = LINE + dist
        M.box("Lime", RX0, y - 0.25, 0.02, RX1 - 1, y + 0.25, 0.06)
        for lx in lanes:
            M.put(f"num_{dist}", (lx, y - 2.6, 0.04), 0)
        M.put("dist_post", (RX0 - 0.6, y, 0), 0)
    # lanes 1-2: static dummies at 10/30 and 20/50
    for lx, dists in ((lanes[0], (10, 30)), (lanes[1], (20, 50))):
        for d in dists:
            pos = (lx, LINE + d + 1.5, 0)
            M.put("dummy_pad", pos, 0)
            M.preview("mannequin", pos, 180)
            M.marker("static_dummy", pos, distance=d, facing=180)
    # lanes 3-4: woven bullseye targets + pop-up head targets at 10/20/30/50
    for lx, dists in ((lanes[2], (10, 30)), (lanes[3], (20, 50))):
        for d in dists:
            M.put("target", (lx, LINE + d + 2.0, 0), 0)
            M.marker("aim_target", (lx, LINE + d + 2.0, 3.6), distance=d, style="bullseye")
    # lane 5: timed aim drill, 8 pop-up posts at mixed distances + a score board at the line
    rng = random.Random(4)
    for i in range(8):
        d = [12, 18, 24, 30, 36, 42, 48, 54][i]
        px = lanes[4] + rng.uniform(-3.5, 3.5)
        M.put("popup_post", (px, LINE + d, 0), 0)
        M.marker("popup", (px, LINE + d, 4.6), distance=d)
    M.put("board", (lanes[4], LINE - 4.5, 0.3), 0)
    M.marker("board", (lanes[4], LINE - 4.5, 0.3), id="aim_score", facing=0)
    M.put("board", (lanes[2] + 6, LINE - 4.5, 0.3), 0)
    M.marker("board", (lanes[2] + 6, LINE - 4.5, 0.3), id="range_info", facing=0)
    # back strip: a rail across the lanes with a moving dummy cart
    for i in range(7):
        M.put("rail8", (RX0 + 6 + i * 8, 14, 0), 0)
    M.preview("cart", (-80, 14, 0), 0)
    M.preview("mannequin", (-80, 14, 1.05), 180)
    M.marker("rail_dummy", (-80, 14, 1.05), path=[[RX0 + 4, 14, 1.05], [RX1 - 4, 14, 1.05]], speed=14)
    M.wall(RX0 - 2, 22, RX1 + 2, 22, 7.0, thick=2.0, beams=False, vents=False)   # range back wall
    M.put("banner", (-76, 20.9, 6.8), 0)
    M.put("crate_stack", (-100, -54, 0), 90)
    M.put("jar_big", (-90, -52, 0), 0)

    # --- 4. duel yard: dummies that shoot back (north-west), entered from the combat yard
    DX0, DX1 = -106.0, -44.0
    M.box("Stone", DX0, 24, 0, DX1, 76, 0.2)
    for x, y in ((-96, 68), (-75, 72), (-54, 68)):
        M.box("Plaster", x - 4, y - 3, 0.2, x + 4, y + 3, 5.0)           # shooter platforms
        M.box("Lime", x - 4.2, y - 3.2, 5.0, x + 4.2, y + 3.2, 5.3)
        M.box("Plaster", x - 4, y - 3.4, 5.3, x + 4, y - 2.6, 7.0)       # breastwork they peek over
        M.stairs(x + 6, y - 3, 0, 5.0, width=3, step=1.0, run=1.2)
        M.preview("mannequin", (x, y + 0.5, 5.3), 180)
        M.marker("shooter_dummy", (x, y + 0.5, 5.3), facing=180, damage=8, interval=1.2)
    for x, y, w in ((-95, 48, 8), (-75, 44, 10), (-56, 50, 8), (-86, 34, 6), (-64, 34, 6)):
        M.box("PlasterLight", x - w / 2, y - 0.8, 0.2, x + w / 2, y + 0.8, 3.6)   # waist-high cover
        M.box("PlasterLight", x - w / 2 - 0.1, y - 0.9, 3.6, x + w / 2 + 0.1, y + 0.9, 3.8)
    M.put("crate_stack", (-100, 40, 0.2), 0)
    M.put("crate", (-50, 40, 0.2), 20)
    M.wall(DX1 + 1, 32, DX1 + 1, 78, 5.0, thick=2.0, beams=False, vents=False)   # east side, opening at y 22..32
    M.put("lever", (-40, 30, 0), 90)
    M.marker("lever", (-40, 30, 0), controls="shooter_dummy", facing=90)
    M.put("board", (-40, 36, 0), 90)
    M.marker("board", (-40, 36, 0), id="duel_info", facing=90)
    M.put("banner", (-75, 77.9, 13.0), 0)

    # --- 5. combat yard + capture point (centre)
    PX, PY, PR = 0.0, 36.0, 14.0
    M.part("cyl", "Stone", (PX, PY, 0.15), (2 * PR + 4, 2 * PR + 4, 0.3), 0)
    M.put("capture_ring", (PX, PY, 0.3), 0)
    M.marker("capture_point", (PX, PY, 0.3), radius=PR)
    for ang in (30, 150, 270):
        a = math.radians(ang)
        cx, cy = PX + math.cos(a) * (PR + 7), PY + math.sin(a) * (PR + 7)
        M.part("box", "PlasterLight", (cx, cy, 1.9), (8, 1.6, 3.8), ang + 90)
        M.part("box", "PlasterLight", (cx, cy, 3.9), (8.2, 1.8, 0.2), ang + 90)
    M.put("crate_stack", (PX - 12, PY + 18, 0), 30)
    M.put("crate", (PX + 14, PY - 16, 0), 10)
    M.put("crate", (PX + 17, PY - 15, 0), 50)
    # moving dummies: slow loop round the point, fast strafe in the north, medium in the south
    loop = [[PX + math.cos(2 * math.pi * k / 8) * (PR + 3), PY + math.sin(2 * math.pi * k / 8) * (PR + 3), 0] for k in range(8)]
    M.marker("moving_dummy", tuple(loop[0]), path=loop, speed=8, loop=True)
    M.preview("mannequin", tuple(loop[0]), 90)
    M.marker("moving_dummy", (-28, 62, 0), path=[[-30, 62, 0], [30, 62, 0]], speed=18)
    M.preview("mannequin", (-10, 62, 0), 180)
    M.marker("moving_dummy", (-28, 6, 0), path=[[-32, 6, 0], [32, 6, 0]], speed=12)
    M.preview("mannequin", (12, 6, 0), 180)
    for x, y in ((-34, 72), (34, 72), (-34, 0), (34, 0), (-30, 46), (30, 26)):
        M.put("palm_tall" if (x + y) % 3 else "palm_mid", (x, y, 0), x * 3 + y)
        M.put("shrub", (x + 2.5, y - 1.5, 0), x)
    M.put("well", (-24, 22, 0), 0)
    M.put("jar_small", (-21, 19.5, 0), 0)
    M.put("rug", (24, 50, 0.02), 30)
    M.put("crate", (-36, 54, 0), 35)
    M.put("jar_big", (-37, 58, 0), 0)
    M.put("pergola", (0, 70, 0), 0)
    M.put("rug_long", (0, 70, 0.02), 0)
    M.put("canopy", (-20, -30, 0), 90)
    M.put("jar_big", (-22, -26, 0), 0)
    M.put("jar_small", (-19, -25, 0), 0)
    M.put("palm_young", (14, -30, 0), 0)
    M.put("palm_young", (-8, -34, 0), 90)
    M.put("banner", (0, 77.9, 13.0), 0)

    # --- 6. parkour quarter (east). Route south -> north, every step reachable by a normal jump;
    #        two gaps (G1 6 studs, G2 10 studs) and the wall-top run reward mobility heroes.
    M.box("Stone", 48, -76, 0, 106, 76, 0.2)
    M.marker("parkour_start", (54, -70, 0.2), facing=0)
    M.put("board", (52, -74, 0.2), 0)
    M.marker("board", (52, -74, 0.2), id="parkour_info", facing=0)
    M.box("PlasterLight", 56, -64, 0.2, 60, -60, 3.2)                       # step 3
    M.box("PlasterLight", 60, -64, 0.2, 64, -60, 6.2)                       # step 6
    M.house(66, -72, 80, -56, 10, crown_edges="s", door=("s", -3))           # A roof 10
    M.stairs(82, -74, 0, 10, width=4)                                       # stairs for everyone
    M.house(84, -66, 104, -46, 16, crown_edges="se", door=("w", 4))          # B roof 16
    M.put("ledge", (84, -61, 13.0), 90)                                     # ledge from A to B
    M.house(84, -40, 104, -24, 16, crown_edges="e")                         # C roof 16 (gap G1 = 6)
    M.house(56, -38, 72, -22, 16, crown_edges="w", door=("s", 0))            # D roof 16
    M.put("bridge12", (78, -30, 16.0), 0)                                    # bridge C <-> D
    M.part("wedge", "PlasterLight", (70, -50, 5.2), (6, 12, 10), 180)       # ramp up to roof A
    M.house(56, -14, 76, 6, 22, crown_edges="nw", door=("s", 4))             # E roof 22
    for i, z in enumerate((18.5, 21.0)):
        M.put("ledge", (62 + i * 6, -14, z - 0.2), 180)                      # beam climb D -> E
    M.stairs(78, -22.6, 0, 22, width=4)                                     # long stair to E
    M.house(86, 0, 104, 20, 20, crown_edges="e")                            # F roof 20 (gap G2 = 10)
    M.box("Plaster", 92, 20, 0, 96, 50, 20)                                 # wall-top run, 4 wide
    M.box("Lime", 91.8, 20, 20, 96.2, 50, 20.3)
    M.house(86, 50, 104, 74, 34, crown_edges="nesw")                        # goal tower
    M.put("ladder14", (94, 50, 20.3), 180)                                  # ladder 20 -> 34
    M.put("flag_goal", (95, 62, 34.3), 0)
    M.marker("parkour_goal", (95, 62, 34.3))
    M.house(56, 30, 74, 46, 12, crown_edges="nw", door=("e", 0))             # side house, lower route
    M.stairs(66, 61.6, 180, 12, width=4)
    M.put("pergola", (66, 20, 0.2), 0)
    for x, y, h in ((52, -40, 3), (52, -30, 4), (52, -20, 3), (52, -6, 5), (52, 10, 4)):
        M.box("PlasterLight", x - 2, y - 2, 0.2, x + 2, y + 2, h)           # vault blocks along the lane
    M.put("banner", (100, 49.8, 30.0), 0)
    M.put("palm_tall", (80, 60, 0.2), 20)
    M.put("palm_mid", (100, -14, 0.2), 70)
    M.put("crate_stack", (57, 62, 0.2), 0)
    M.put("jar_big", (84, -76 + 2.5, 0.2), 0)

    # --- outside the walls: palms, rocks, dunes, distant mesas
    rng = random.Random(9)
    for i in range(14):
        a = rng.uniform(0, 2 * math.pi)
        r = rng.uniform(135, 175)
        M.put(rng.choice(["palm_tall", "palm_mid", "palm_young"]), (math.cos(a) * r, math.sin(a) * r * 0.85, 0), rng.uniform(0, 360))
    for i in range(10):
        a = rng.uniform(0, 2 * math.pi)
        r = rng.uniform(125, 200)
        s = rng.uniform(4, 9)
        M.put(f"rock{i % 3 + 1}", (math.cos(a) * r, math.sin(a) * r, 0), rng.uniform(0, 360), (s, s * 0.8, s * 0.7))
    for i in range(14):
        a = 2 * math.pi * i / 14 + rng.uniform(-0.1, 0.1)
        r = rng.uniform(230, 300)
        s = rng.uniform(50, 90)
        M.put("dune", (math.cos(a) * r, math.sin(a) * r, -1), rng.uniform(0, 360), (s, s * 0.6, s * 0.25))
    for i in range(12):
        a = math.radians(25 + i * 11)
        r = 560 + rng.uniform(-20, 40)
        M.put("mesa", (math.cos(a) * r, math.sin(a) * r, -2), math.degrees(a) + 90, (190, 190, rng.uniform(38, 62)))
    for i in range(6):
        M.put("shrub", (rng.uniform(-125, 125), -rng.uniform(88, 120), 0), rng.uniform(0, 360))
    place_lights(M)
    M.put("canopy", (-24, -92, 0), 0)
    M.put("rug", (0, -92, 0.02), 0)
    M.put("jar_big", (-6, -88, 0), 0)
    M.put("jar_big", (6, -88, 0), 0)


def place_lights(M):
    """Lanterns, braziers and lamp posts for the dusk mood (each carries a light point)."""
    WX, WY = 110.0, 80.0
    # braziers on the four corner towers and at the gate (inside and outside)
    for sx in (-1, 1):
        for sy in (-1, 1):
            M.put("brazier_low", (sx * WX, sy * WY, 26.5), 0)
        M.put("brazier", (sx * 9.5, -70.5, 0.3), 0)
        M.put("brazier", (sx * 8.0, -89.0, 0), 0)
        M.put("lantern_wall", (sx * 6.5, -74.0, 9.5), 0)       # inner face of the gate
        M.put("lantern_wall", (sx * 6.5, -86.0, 9.5), 180)     # outer face
    # wall lanterns on the inner faces of the fort walls
    for x in (-84, -56, -28, 28, 56, 84):
        M.put("lantern_wall", (x, 78.0, 9.0), 180)             # north wall
    for y in (-30, 0, 30, 60):
        M.put("lantern_wall", (-108.0, y, 9.0), -90)           # west wall
        M.put("lantern_wall", (108.0, y - 10, 9.0), 90)        # east wall
    for x in (-60, -30, 30, 60):
        M.put("lantern_wall", (x, -78.0, 9.0), 0)              # south wall
    # spawn: lamp posts along the rug
    for sx in (-1, 1):
        M.put("lamp_post", (sx * 6.0, -50.5, 0.3), -90 * sx)
    # healing majlis: lanterns under the big canopy
    for x in (29.0, 39.0):
        M.put("lantern_hang", (x, -67.0, 9.0), 0)
    M.put("brazier", (44.0, -74.0, 0.5), 0)
    # firing range: lamp posts behind the shooting line, lanterns on the back wall
    for x in (-100.0, -76.0, -52.0):
        M.put("lamp_post", (x + 3, -49.0, 0.3), 180)
        M.put("lantern_wall", (x, 21.0, 5.0), 180)
    # duel yard: braziers beside the shooter platforms (keeps the shooters readable)
    for x, y in ((-96, 68), (-75, 72), (-54, 68)):
        M.put("brazier", (x - 6.0, y - 4.0, 0.2), 0)
    M.put("lamp_post", (-40.0, 27.0, 0), 0)
    # combat yard: lamp posts around the capture point, lantern in the pergola, by the well
    for ang in (90, 210, 330):
        a = math.radians(ang)
        M.put("lamp_post", (math.cos(a) * 19.5, 36.0 + math.sin(a) * 19.5, 0), ang - 90)
    M.put("lantern_hang", (0, 70.0, 7.3), 0)
    M.put("brazier", (-20.0, 26.0, 0), 0)
    # parkour: lanterns by the house doors, a brazier on top of the goal tower
    for pos, rot in (((67.2, -72.0, 7.5), 180), ((67.2, -38.0, 7.5), 180), ((74.0, 41.5, 7.5), -90),
                     ((84.0, -48.6, 7.5), 90), ((73.4, -14.0, 7.5), 180)):
        M.put("lantern_wall", pos, rot)
    M.put("brazier_low", (88.0, 72.0, 34.3), 0)
    M.put("brazier_low", (102.0, 52.0, 34.3), 0)
    M.put("lamp_post", (52.0, -66.0, 0.2), 90)
    # the strip between the combat yard and the parkour quarter sits in the houses' dusk shadow
    for y in (-34.0, -4.0, 26.0, 56.0):
        M.put("lamp_post", (44.0, y, 0), 90)
    # outside the gate
    M.put("lantern_hang", (-24.0, -92.0, 7.3), 0)


# ----------------------------------------------------------------------------- look + output


def setup_look():
    scene = bpy.context.scene
    for eng in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT"):
        try:
            scene.render.engine = eng
            break
        except TypeError:
            continue
    scene.unit_settings.system = "NONE"
    try:
        scene.view_settings.view_transform = "AgX"
        scene.view_settings.look = "AgX - Medium High Contrast"
    except Exception:
        pass
    ee = getattr(scene, "eevee", None)
    if ee is not None:
        for attr, val in (("use_gtao", True), ("use_shadows", True), ("use_raytracing", True),
                          ("gtao_distance", 2.0), ("shadow_resolution_scale", 1.0)):
            if hasattr(ee, attr):
                try:
                    setattr(ee, attr, val)
                except Exception:
                    pass
    # sun: warm late-afternoon light from the west
    sun = bpy.data.objects.get("KAFU_Sun")
    if not sun:
        sun = bpy.data.objects.new("KAFU_Sun", bpy.data.lights.new("KAFU_Sun", "SUN"))
        scene.collection.objects.link(sun)
    sun.data.energy = 6.5
    sun.data.color = (1.0, 0.74, 0.5)
    sun.data.angle = math.radians(1.5)
    sun.rotation_euler = Euler((math.radians(62), 0, math.radians(-70)), "XYZ")
    # soft warm bounce from the opposite side, so shaded walls stay warm (no shadows)
    fill = bpy.data.objects.get("KAFU_Fill")
    if not fill:
        fill = bpy.data.objects.new("KAFU_Fill", bpy.data.lights.new("KAFU_Fill", "SUN"))
        scene.collection.objects.link(fill)
    fill.data.energy = 0.9
    fill.data.color = (1.0, 0.72, 0.5)
    if hasattr(fill.data, "use_shadow"):
        fill.data.use_shadow = False
    fill.rotation_euler = Euler((math.radians(70), 0, math.radians(110)), "XYZ")
    # sky: physical sky matched to the sun lamp
    world = bpy.data.worlds.get("KAFU_Sky") or bpy.data.worlds.new("KAFU_Sky")
    scene.world = world
    try:
        world.use_nodes = True
    except Exception:
        pass
    nt = world.node_tree
    for n in list(nt.nodes):
        nt.nodes.remove(n)
    out = nt.nodes.new("ShaderNodeOutputWorld")
    bg = nt.nodes.new("ShaderNodeBackground")
    sky = nt.nodes.new("ShaderNodeTexSky")
    types = [i.identifier for i in sky.bl_rna.properties["sky_type"].enum_items]
    sky.sky_type = "MULTIPLE_SCATTERING" if "MULTIPLE_SCATTERING" in types else types[0]
    to_sun = sun.rotation_euler.to_matrix() @ Vector((0, 0, 1))
    if hasattr(sky, "sun_elevation"):
        sky.sun_elevation = math.asin(max(0.01, to_sun.z))
        sky.sun_rotation = math.atan2(to_sun.x, to_sun.y) % (2 * math.pi)
        sky.sun_disc = False
    for attr, val in (("air_density", 1.0), ("aerosol_density", 2.5), ("altitude", 300.0)):
        if hasattr(sky, attr):
            try:
                setattr(sky, attr, val)
            except Exception:
                pass
    nt.links.new(sky.outputs["Color"], bg.inputs["Color"])
    bg.inputs["Strength"].default_value = 0.14
    nt.links.new(bg.outputs[0], out.inputs["Surface"])
    scene.render.resolution_x = 1920
    scene.render.resolution_y = 1080


CAMERAS = {
    # name: (location, look-at, lens)
    "overview": ((150, -215, 135), (5, 5, 0), 30),
    "range": ((-49, -41, 8.0), (-88, 18, 1.0), 22),
    "parkour_capture": ((-14, -6, 30), (80, 10, 10), 22),
    "spawn": ((4, -72.5, 10), (0, 20, 3), 22),
    "duel": ((-48, 28, 9), (-84, 72, 4), 22),
}


def set_camera(name):
    loc, target, lens = CAMERAS[name]
    scene = bpy.context.scene
    cam = bpy.data.objects.get("KAFU_Cam")
    if not cam:
        cam = bpy.data.objects.new("KAFU_Cam", bpy.data.cameras.new("KAFU_Cam"))
        scene.collection.objects.link(cam)
    cam.location = loc
    d = Vector(target) - Vector(loc)
    cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = lens
    cam.data.clip_end = 2000
    scene.camera = cam
    return cam


def render(name, path):
    set_camera(name)
    scene = bpy.context.scene
    scene.render.filepath = path
    scene.render.image_settings.file_format = "PNG"
    bpy.ops.render.render(write_still=True)
    return path


MAP = None


def build():
    global MAP
    M = TrainingMap()
    make_kit(M)
    make_layout(M)
    setup_look()
    MAP = M
    piece_tris = {k: v["tris"] for k, v in M.pieces.items()}
    used = {}
    for inst in M.instances:
        used[inst["piece"]] = used.get(inst["piece"], 0) + 1
    scene_tris = sum(piece_tris[p] * n for p, n in used.items()) + 12 * len(M.parts)
    return {"parts": len(M.parts), "instances": len(M.instances), "pieces": len(M.pieces),
            "kit_tris": sum(piece_tris.values()), "scene_tris": scene_tris,
            "markers": {k: len(v) for k, v in M.markers.items()}}


def export():
    """Writes TrainingKit.fbx (each kit piece once, laid out in a row) and Training.json."""
    M = MAP
    os.makedirs(OUT_DIR, exist_ok=True)
    exp = bpy.data.collections.new("KAFU_MapExport")
    bpy.context.scene.collection.children.link(exp)
    bpy.ops.object.select_all(action="DESELECT")
    pieces = {}
    renamed = []
    x = 0.0
    for name, info in M.pieces.items():
        objs = [o for o in info["collection"].objects if o.type == "MESH"]
        lo = min((min((o.matrix_world @ Vector(c)).x for c in o.bound_box) for o in objs), default=0)
        hi = max((max((o.matrix_world @ Vector(c)).x for c in o.bound_box) for o in objs), default=0)
        offset = x - lo
        def bounds(obj):
            vs = [v.co for v in obj.data.vertices]
            lo3 = [min(v[i] for v in vs) for i in range(3)]
            hi3 = [max(v[i] for v in vs) for i in range(3)]
            return ([round((lo3[i] + hi3[i]) / 2, 4) for i in range(3)], [round(hi3[i] - lo3[i], 4) for i in range(3)])

        by_name = {o.name: o for o in objs}
        entries = []
        for o in info["objects"]:
            c, sz = bounds(by_name[o["name"]])
            entries.append({"name": o["name"], "material": o["material"], "center": c, "size": sz})
        pieces[name] = {"offset": [offset, 0, 0], "tris": info["tris"], "lights": info["lights"], "objects": entries}
        for o in objs:
            clean = o.name
            o.name = clean + "_src"  # free the name: Roblox MeshParts are named after the FBX objects
            copy = bpy.data.objects.new(clean, o.data)
            copy.location = (offset, 0, 0)
            exp.objects.link(copy)
            copy.select_set(True)
            renamed.append((o, clean))
        x += (hi - lo) + 4.0
    bpy.context.view_layer.objects.active = exp.objects[0]
    fbx = os.path.join(OUT_DIR, "TrainingKit.fbx")
    bpy.ops.export_scene.fbx(
        filepath=fbx, use_selection=True, object_types={"MESH"},
        axis_forward="Z", axis_up="Y", apply_unit_scale=True,
        mesh_smooth_type="FACE", path_mode="COPY", embed_textures=True,
        use_mesh_modifiers=True, add_leaf_bones=False, bake_anim=False,
    )
    for o in list(exp.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    bpy.data.collections.remove(exp)
    for o, clean in renamed:
        o.name = clean
    data = {
        "map": "Training",
        "units": "studs, Blender axes (z up, +y north, +x east)",
        "to_roblox": "roblox = (-x, z, y); rot is degrees about Blender +Z",
        "materials": {k: {"rgb": list(v[0]), "roblox": v[1]} for k, v in MATERIALS.items()},
        "pieces": pieces,
        "parts": M.parts,
        "instances": M.instances,
        "markers": M.markers,
    }
    path = os.path.join(OUT_DIR, "Training.json")
    with open(path, "w", encoding="utf-8") as f:
        json.dump(data, f, indent=1, ensure_ascii=False)
    return {"fbx": fbx, "json": path, "pieces": len(pieces)}
