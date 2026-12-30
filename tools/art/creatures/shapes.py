"""Mesh helpers for creature building. Blender axes: +Y forward, +Z up."""

import math

import bmesh
import bpy
import numpy as np


def spline(table, count):
    """Smooth resampling of a table of control rows (Catmull-Rom)."""
    rows = np.array(table, dtype=float)
    keys = np.linspace(0, len(rows) - 1, count)
    out = []
    for key in keys:
        i = min(int(key), len(rows) - 2)
        t = key - i
        p0, p1, p2, p3 = rows[max(i - 1, 0)], rows[i], rows[i + 1], rows[min(i + 2, len(rows) - 1)]
        out.append(0.5 * (2 * p1 + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t ** 2 + (3 * p1 - p0 - 3 * p2 + p3) * t ** 3))
    return np.array(out)


class Builder:
    """Collects parts into one mesh. Vertex colour: R glow, G mouth or lens, B fin."""

    def __init__(self, name):
        self.name = name
        self.vertices, self.faces, self.colors, self.uvs, self.materials = [], [], [], [], []

    def add(self, vertices, faces, colors, uvs, material=0):
        start = len(self.vertices)
        self.vertices += [tuple(v) for v in vertices]
        self.colors += colors
        self.uvs += uvs
        self.faces += [tuple(start + i for i in face) for face in faces]
        self.materials += [material] * len(faces)

    def loft(self, table, rings, sides=40, glow=None, inside=0.0, material=0, detail=None):
        """Rows: y, centre z, half width, height up, height down, squareness (2 = ellipse)."""
        rows = spline(table, rings)
        vertices, colors, uvs, faces = [], [], [], []
        for r, (y, z, width, up, down, square) in enumerate(rows):
            for s in range(sides):
                angle = math.tau * s / sides
                cx, cz = math.cos(angle), math.sin(angle)
                power = 2.0 / max(square, 1.2)
                px = math.copysign(abs(cx) ** power, cx) * max(width, 0.001)
                pz = math.copysign(abs(cz) ** power, cz) * max(up if cz > 0 else down, 0.001)
                along = r / (rings - 1)
                if detail:
                    px, pz = detail(along, angle, px, pz)
                vertices.append((px, y, z + pz))
                colors.append((glow(along, angle) if glow else 0.0, inside, 0.0, 1.0))
                uvs.append((s / sides, along))
        for r in range(rings - 1):
            for s in range(sides):
                a, b = r * sides + s, r * sides + (s + 1) % sides
                faces.append((a, a + sides, b + sides, b))
        first, last = len(vertices), len(vertices) + 1
        for row, ring in ((rows[0], 0), (rows[-1], rings - 1)):
            vertices.append((0, row[0], row[1]))
            colors.append((0, inside, 0, 1))
            uvs.append((0.5, ring / (rings - 1)))
        for s in range(sides):
            n = (s + 1) % sides
            faces.append((first, s, n))
            faces.append((last, (rings - 1) * sides + n, (rings - 1) * sides + s))
        self.add(vertices, faces, colors, uvs, material)

    def fin(self, sections, thickness, spans=14, chords=12, glow_edge=0.0, mirror=False, material=0, thin_tip=0.15):
        """A fin through sections of (leading edge point, trailing edge point)."""
        table = [tuple(a) + tuple(b) for a, b in sections]
        rows = spline(table, spans)
        sides = [1, -1] if mirror else [1]
        for side in sides:
            vertices, colors, uvs, faces = [], [], [], []
            for r, row in enumerate(rows):
                lead, trail = np.array(row[:3]), np.array(row[3:])
                chord = trail - lead
                along = r / (spans - 1)
                ahead = rows[min(r + 1, spans - 1)][:3] - rows[max(r - 1, 0)][:3]
                normal = np.cross(chord, ahead)
                normal = normal / (np.linalg.norm(normal) + 1e-9)
                thick = thickness * (1 - along * (1 - thin_tip))
                for c in range(chords * 2):
                    t = c / chords if c <= chords else 2 - c / chords
                    face = 1 if c <= chords else -1
                    bulge = math.sqrt(max(t, 0)) * (1 - t) * 2.6
                    point = lead + chord * t + normal * face * thick * bulge * 0.5
                    vertices.append((point[0] * side, point[1], point[2]))
                    ray = 0.5 + 0.5 * math.cos(along * spans * 1.2 * math.pi)
                    colors.append((glow_edge * max(0.0, 1 - abs(t - 0.93) * 12) + glow_edge * 0.0 * ray, 0.0, along, 1.0))
                    uvs.append((t, along))
            n = chords * 2
            for r in range(spans - 1):
                for c in range(n):
                    quad = (r * n + c, r * n + (c + 1) % n, (r + 1) * n + (c + 1) % n, (r + 1) * n + c)
                    faces.append(quad if side > 0 else quad[::-1])
            faces.append(tuple(range((spans - 1) * n, spans * n)) if side > 0 else tuple(range((spans - 1) * n, spans * n))[::-1])
            self.add(vertices, faces, colors, uvs, material)

    def cone(self, base, tip, radius, sides=7, color=(0, 0, 0, 1), material=1):
        base, tip = np.array(base, float), np.array(tip, float)
        axis = (tip - base) / np.linalg.norm(tip - base)
        side = np.cross(axis, (0, 0, 1) if abs(axis[2]) < 0.9 else (1, 0, 0))
        side /= np.linalg.norm(side)
        other = np.cross(axis, side)
        vertices = [base + radius * (side * math.cos(math.tau * i / sides) + other * math.sin(math.tau * i / sides)) for i in range(sides)] + [tip]
        faces = [(i, (i + 1) % sides, sides) for i in range(sides)]
        self.add(vertices, faces, [color] * (sides + 1), [(0, 0)] * (sides + 1), material)

    def ball(self, center, radius, color=(0, 0, 0, 1), material=1, scale=(1, 1, 1), rings=10, sides=16):
        vertices, faces = [], []
        for r in range(rings + 1):
            lat = math.pi * r / rings
            for s in range(sides):
                lon = math.tau * s / sides
                direction = (math.sin(lat) * math.cos(lon), math.sin(lat) * math.sin(lon), math.cos(lat))
                vertices.append([center[i] + direction[i] * radius * scale[i] for i in range(3)])
        for r in range(rings):
            for s in range(sides):
                a, b = r * sides + s, r * sides + (s + 1) % sides
                faces.append((a, a + sides, b + sides, b))
        self.add(vertices, faces, [color] * len(vertices), [(0, 0)] * len(vertices), material)

    def build(self, materials, origin=(0, 0, 0)):
        mesh = bpy.data.meshes.new(self.name)
        shifted = [tuple(v[i] - origin[i] for i in range(3)) for v in self.vertices]
        mesh.from_pydata(shifted, [], self.faces)
        layer = mesh.color_attributes.new("Color", "BYTE_COLOR", "POINT")
        layer.data.foreach_set("color_srgb", np.clip(np.array(self.colors, dtype=np.float32), 0, 1).ravel())
        uv = mesh.uv_layers.new(name="UVMap")
        for loop in mesh.loops:
            uv.data[loop.index].uv = self.uvs[loop.vertex_index]
        for material in materials:
            mesh.materials.append(material)
        for polygon, index in zip(mesh.polygons, self.materials):
            polygon.material_index = index
            polygon.use_smooth = True
        bm = bmesh.new()
        bm.from_mesh(mesh)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0004)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(mesh)
        bm.free()
        thing = bpy.data.objects.new(self.name, mesh)
        thing.location = origin
        bpy.context.scene.collection.objects.link(thing)
        return thing


def material(name, color, metallic=0.0, roughness=0.5, emission=None, strength=0.0):
    made = bpy.data.materials.new(name)
    made.use_nodes = True
    node = made.node_tree.nodes["Principled BSDF"]
    node.inputs["Base Color"].default_value = (*color, 1)
    node.inputs["Metallic"].default_value = metallic
    node.inputs["Roughness"].default_value = roughness
    if emission:
        node.inputs["Emission Color"].default_value = (*emission, 1)
        node.inputs["Emission Strength"].default_value = strength
    return made


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def export(path):
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_apply=True, export_yup=True, export_animations=False,
                              export_vertex_color="ACTIVE", export_all_vertex_colors=True)
    triangles = sum(len(o.data.loop_triangles) if o.data.loop_triangles or not o.data.calc_loop_triangles() else len(o.data.loop_triangles)
                    for o in bpy.data.objects if o.type == "MESH")
    print("BUILT", path, triangles, "triangles")
