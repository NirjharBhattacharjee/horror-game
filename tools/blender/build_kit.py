"""Builds the house kit and exports it as assets/models/kit.glb.

Run by hand from the repo root when a piece changes (CI does not run it):

    Blender --background --factory-startup --python tools/blender/build_kit.py

Every piece is one object, made from boxes, extruded profiles and lathes, with
flat-colour materials. house.gd swaps the materials named "brick", "hearth"
and "tile_white" for its own procedural ones. Coordinates below are in Godot
space (x east, y up, z towards the back fence), converted to Blender's z-up on
the way in, so the numbers match house.gd. Units are metres.
"""

import math
import os

import bmesh
import bpy

OUT = os.path.join(os.getcwd(), "assets", "models", "kit.glb")

COLOURS = {
    "brick": (0.78, 0.76, 0.72),
    "hearth": (0.05, 0.05, 0.06),
    "iron": (0.04, 0.04, 0.045),
    "paint": (0.86, 0.85, 0.82),
    "plaster": (0.9, 0.9, 0.88),
    "cream": (0.86, 0.82, 0.68),
    "bench": (0.03, 0.03, 0.035),
    "tile_white": (0.9, 0.9, 0.9),
    "iron_sheet": (0.32, 0.33, 0.34),
    "mattress": (0.72, 0.7, 0.62),
    "stain": (0.3, 0.22, 0.14),
    "occupant": (0.015, 0.015, 0.018),
}

WALL_T = 0.1
DOOR_H = 2.1
WINDOW_H = 1.2  # sill 0.9 to head 2.1


class Piece:
    """Collects closed shells in Godot space, then becomes one Blender object."""

    def __init__(self, name):
        self.name = name
        self.verts = []
        self.faces = []
        self.mats = []

    def add(self, verts, faces, mat):
        base = len(self.verts)
        self.verts += verts
        self.faces += [tuple(base + i for i in f) for f in faces]
        self.mats += [mat] * len(faces)

    def box(self, x0, x1, y0, y1, z0, z1, mat):
        v = [(x, y, z) for x in (x0, x1) for y in (y0, y1) for z in (z0, z1)]
        f = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
        self.add(v, f, mat)

    def extrude(self, profile, x0, x1, mat):
        """A closed (z, y) profile swept along x from x0 to x1."""
        n = len(profile)
        v = [(x, y, z) for x in (x0, x1) for (z, y) in profile]
        f = [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)]
        f += [tuple(range(n)), tuple(range(2 * n - 1, n - 1, -1))]
        self.add(v, f, mat)

    def lathe(self, rings, segments, mat, scallop=0.0, lobes=12):
        """Rings of (radius, y) around the y axis, capped flat at both ends.
        scallop wobbles the radius into lobes, for the plaster rose's edge."""
        v = []
        for r, y in rings:
            for s in range(segments):
                a = 2.0 * math.pi * s / segments
                rr = r * (1.0 + scallop * math.cos(lobes * a))
                v.append((rr * math.cos(a), y, rr * math.sin(a)))
        f = []
        for k in range(len(rings) - 1):
            for s in range(segments):
                a, b = k * segments + s, k * segments + (s + 1) % segments
                f.append((a, b, b + segments, a + segments))
        f.append(tuple(range(segments)))
        last = (len(rings) - 1) * segments
        f.append(tuple(range(last + segments - 1, last - 1, -1)))
        self.add(v, f, mat)

    def build(self):
        names = sorted(set(self.mats))
        mesh = bpy.data.meshes.new(self.name)
        mesh.from_pydata([(x, -z, y) for (x, y, z) in self.verts], [], self.faces)
        for poly, mat in zip(mesh.polygons, self.mats):
            poly.material_index = names.index(mat)
        bm = bmesh.new()
        bm.from_mesh(mesh)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(mesh)
        bm.free()
        obj = bpy.data.objects.new(self.name, mesh)
        for name in names:
            obj.data.materials.append(material(name))
        bpy.context.scene.collection.objects.link(obj)
        return obj


def material(name):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name)
    rgba = (*COLOURS[name], 1.0)
    mat.diffuse_color = rgba
    bsdf = mat.node_tree.nodes.get("Principled BSDF") if mat.node_tree else None
    if bsdf:
        bsdf.inputs["Base Color"].default_value = rgba
        bsdf.inputs["Roughness"].default_value = 0.9
    return mat


def frame(p, width, height, sill):
    """Lining and architraves round an opening: origin at the bottom centre,
    on the wall's centre line, opening along x."""
    hw, t, a = width / 2.0, WALL_T / 2.0, 0.07
    p.box(-hw, -hw + 0.025, 0.0, height, -t, t, "paint")
    p.box(hw - 0.025, hw, 0.0, height, -t, t, "paint")
    p.box(-hw, hw, height - 0.025, height, -t, t, "paint")
    for z0, z1 in ((-t - 0.015, -t), (t, t + 0.015)):
        p.box(-hw - a, -hw, -a if sill else 0.0, height + a, z0, z1, "paint")
        p.box(hw, hw + a, -a if sill else 0.0, height + a, z0, z1, "paint")
        p.box(-hw - a, hw + a, height, height + a, z0, z1, "paint")
        if sill:
            p.box(-hw - a, hw + a, -a, 0.0, z0, z1, "paint")
    if sill:
        p.box(-hw - 0.03, hw + 0.03, -0.03, 0.0, -t - 0.05, t + 0.05, "paint")


def fireplace():
    """Painted brick chimney breast, bricked up, with a hearth and mantel.
    Origin: the grey box's centre (0.5 x 1.2 x 1.4, back against x = +0.25)."""
    p = Piece("Fireplace")
    p.box(-0.25, 0.25, -0.6, 2.1, -0.7, 0.7, "brick")
    p.box(-0.34, 0.25, 0.3, 0.36, -0.82, 0.82, "paint")
    p.box(-0.3, -0.25, 0.22, 0.3, -0.75, 0.75, "paint")
    p.box(-0.6, 0.25, -0.6, -0.56, -0.85, 0.85, "hearth")
    p.box(-0.27, -0.25, -0.43, 0.03, -0.25, 0.25, "iron")  # the hatch's surround
    return p.build()


def hatch():
    """Small iron door. Origin: the Hatch node's centre, facing -x."""
    p = Piece("Hatch")
    p.box(-0.02, 0.02, -0.19, 0.19, -0.19, 0.19, "iron")
    p.box(-0.04, -0.02, -0.17, 0.17, -0.17, -0.15, "iron")
    p.box(-0.04, -0.02, -0.17, 0.17, 0.15, 0.17, "iron")
    p.box(-0.07, -0.02, 0.0, 0.03, 0.11, 0.14, "iron")  # latch
    return p.build()


def ceiling_rose():
    """Plaster rose hanging from y = 0."""
    p = Piece("CeilingRose")
    rings = [(0.3, 0.0), (0.3, -0.012), (0.26, -0.02), (0.21, -0.035), (0.15, -0.03)]
    rings += [(0.11, -0.045), (0.06, -0.05), (0.04, -0.09), (0.01, -0.1)]
    p.lathe(rings, 48, "plaster", scallop=0.06)
    return p.build()


def cornice():
    """1 m of cornice along +x: back on the wall (z = 0), top on the ceiling (y = 0)."""
    p = Piece("Cornice")
    profile = [(0.0, 0.0), (0.0, -0.13), (0.015, -0.12), (0.025, -0.095), (0.05, -0.08)]
    profile += [(0.06, -0.055), (0.085, -0.04), (0.1, -0.02), (0.13, -0.012), (0.13, 0.0)]
    p.extrude(profile, 0.0, 1.0, "plaster")
    return p.build()


def skirting():
    """1 m of skirting board along +x: back on the wall (z = 0), on the floor."""
    p = Piece("Skirting")
    p.extrude([(0.0, 0.0), (0.018, 0.0), (0.018, 0.09), (0.01, 0.11), (0.0, 0.115)], 0.0, 1.0, "paint")
    return p.build()


def door_frame():
    p = Piece("DoorFrame")
    frame(p, 0.9, DOOR_H, sill=False)
    return p.build()


def window(width):
    """Sash window frame, origin at the sill's centre on the wall line."""
    p = Piece("Window%d" % round(width * 10))
    frame(p, width, WINDOW_H, sill=True)
    panes = max(1, round(width / 0.6))
    for i in range(1, panes):
        x = -width / 2.0 + width * i / panes
        p.box(x - 0.015, x + 0.015, 0.0, WINDOW_H, -0.015, 0.015, "paint")
    p.box(-width / 2.0, width / 2.0, 0.58, 0.62, -0.02, 0.02, "paint")  # meeting rail
    return p.build()


def kitchen_run():
    """Cream base and wall cabinets, black bench, white tiled splashback.
    Origin: the grey bench box's centre (3.3 x 0.9 x 0.5, wall at z = +0.3)."""
    p = Piece("KitchenRun")
    p.box(-1.65, 1.65, -0.45, -0.37, -0.17, 0.25, "bench")  # toe kick
    p.box(-1.65, 1.65, -0.37, 0.43, -0.23, 0.25, "cream")
    for i in range(4):
        x = -1.65 + 0.825 * i
        p.box(x + 0.01, x + 0.815, -0.36, 0.42, -0.25, -0.23, "cream")
        p.box(x + 0.69, x + 0.71, 0.1, 0.3, -0.28, -0.25, "iron")
    p.box(-1.67, 1.67, 0.43, 0.47, -0.28, 0.3, "bench")
    p.box(-1.65, 1.65, 0.47, 1.05, 0.29, 0.3, "tile_white")
    p.box(-1.65, 1.65, 1.05, 1.75, 0.0, 0.3, "cream")
    for i in range(4):
        x = -1.65 + 0.825 * i
        p.box(x + 0.01, x + 0.815, 1.06, 1.74, -0.02, 0.0, "cream")
        p.box(x + 0.69, x + 0.71, 1.1, 1.3, -0.05, -0.02, "iron")
    return p.build()


def shed_roof():
    """Corrugated iron roof, sloping to the back. Origin: the shed's centre at eave height."""
    p = Piece("ShedRoof")
    w, d, waves = 3.4, 2.5, 24
    xs = [-w / 2.0 + w * i / (waves * 2) for i in range(waves * 2 + 1)]
    for z0, z1 in ((-d / 2.0, d / 2.0),):
        top = [(x, 0.25 - 0.2 * k + 0.02 * (i % 2), z) for i, x in enumerate(xs) for k, z in enumerate((z0, z1))]
    n = len(xs)
    bottom = [(x, y - 0.01, z) for (x, y, z) in top]
    v = top + bottom
    f = []
    for i in range(n - 1):
        a, b = 2 * i, 2 * (i + 1)
        f.append((a, b, b + 1, a + 1))
        f.append((2 * n + a + 1, 2 * n + b + 1, 2 * n + b, 2 * n + a))
        f.append((a, 2 * n + a, 2 * n + b, b))
        f.append((a + 1, b + 1, 2 * n + b + 1, 2 * n + a + 1))
    f.append((0, 1, 2 * n + 1, 2 * n))
    f.append((2 * n - 2, 2 * n + 2 * n - 2, 2 * n + 2 * n - 1, 2 * n - 1))
    p.add(v, f, "iron_sheet")
    return p.build()


def mattress():
    """Old mattress lying flat, stained. Origin: bottom centre."""
    p = Piece("Mattress")
    p.box(-0.95, 0.95, 0.0, 0.2, -0.68, 0.68, "mattress")
    p.box(-0.4, 0.15, 0.2, 0.203, -0.3, 0.2, "stain")
    p.box(0.1, 0.45, 0.2, 0.203, -0.1, 0.35, "stain")
    return p.build()


def occupant():
    """The Occupant's figure: about 2.3 m tall and too thin. Origin: between the feet."""
    p = Piece("OccupantFigure")
    for s in (-1, 1):
        p.box(s * 0.11 - 0.035, s * 0.11 + 0.035, 0.0, 1.1, -0.04, 0.04, "occupant")  # legs
        p.box(s * 0.2 - 0.03, s * 0.2 + 0.03, 0.75, 1.75, -0.03, 0.03, "occupant")  # arms
        p.box(s * 0.2 - 0.025, s * 0.2 + 0.025, 0.55, 0.75, -0.06, 0.01, "occupant")  # hands
    p.box(-0.16, 0.16, 1.1, 1.8, -0.07, 0.07, "occupant")
    p.box(-0.04, 0.04, 1.8, 1.95, -0.04, 0.04, "occupant")
    p.lathe([(0.0, 1.95), (0.08, 2.0), (0.1, 2.12), (0.08, 2.25), (0.0, 2.3)], 10, "occupant")
    return p.build()


def main():
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj)
    pieces = [
        fireplace(),
        hatch(),
        ceiling_rose(),
        cornice(),
        skirting(),
        door_frame(),
        window(2.2),
        window(1.2),
        kitchen_run(),
        shed_roof(),
        mattress(),
        occupant(),
    ]
    for i, obj in enumerate(pieces):  # spread out, so a render of the kit is readable
        obj.location.x += 0.0 * i
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_apply=True)
    verts = sum(len(o.data.vertices) for o in pieces)
    print("kit: %d pieces, %d vertices, %d bytes" % (len(pieces), verts, os.path.getsize(OUT)))


main()
