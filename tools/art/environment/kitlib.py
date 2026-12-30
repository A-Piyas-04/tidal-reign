"""Modelling helpers shared by the kit scripts. Runs inside Blender (z is up, 1 unit = 1 m).

A Piece collects parts, then finish() joins them, unwraps them in metres, bakes soft
shading into vertex colours and queues the result. export(kit) writes one .glb and
.json per kit for build_kits.gd.
"""
import json
import math
import os
import random
import bpy
import bmesh
import numpy as np
from mathutils import Matrix, Vector, noise
from mathutils.bvhtree import BVHTree

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
BUILT = os.path.join(ROOT, "temp", "env_built")
TAU = math.tau
# Texture tiles per metre for each material. Others use 0.5.
TILES = {"hull_navy": 0.2, "hull_red": 0.2, "deck_plate": 0.9, "grating": 1.0, "screen_cyan": 1.0, "concrete": 0.35, "floor_concrete": 0.3, "wreck_steel": 0.2}

_done = []


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    _done.clear()


def material(name):
    return bpy.data.materials.get(name) or bpy.data.materials.new(name)


def link(name, mesh):
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def activate(obj):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj


def apply_modifier(obj, kind, **settings):
    activate(obj)
    modifier = obj.modifiers.new("m", kind)
    for key, value in settings.items():
        setattr(modifier, key, value)
    bpy.ops.object.modifier_apply(modifier=modifier.name)


def triangles(obj):
    return sum(len(p.vertices) - 2 for p in obj.data.polygons)


def turn(x=0.0, y=0.0, z=0.0):
    """Rotation from degrees."""
    return (Matrix.Rotation(math.radians(z), 4, "Z") @ Matrix.Rotation(math.radians(y), 4, "Y") @ Matrix.Rotation(math.radians(x), 4, "X"))


class Piece:
    def __init__(self, name):
        self.name = name
        self.parts = []
        self.solids = []

    # --- Hard-surface parts ---

    def take(self, bm, mat, place=None, bevel=0.0, segments=2):
        if bevel > 0:
            edges = [e for e in bm.edges if len(e.link_faces) == 2 and e.calc_face_angle(0) > 0.6]
            bm.normal_update()
            worn = bm.faces.layers.int.new("worn")
            sides = [(f.normal.copy(), f.normal.dot(f.calc_center_median())) for f in bm.faces]
            bmesh.ops.bevel(bm, geom=edges, offset=bevel, segments=segments, profile=0.6, affect="EDGES", clamp_overlap=True)
            bm.normal_update()
            for face in bm.faces:
                at = face.calc_center_median()
                if not any(face.normal.dot(n) > 0.999 and abs(n.dot(at) - d) < 0.0005 for n, d in sides):
                    face[worn] = 1
        if place is not None:
            bm.transform(place)
        mesh = bpy.data.meshes.new(self.name)
        bm.to_mesh(mesh)
        bm.free()
        mesh.materials.append(material(mat))
        obj = link(self.name + "_part", mesh)
        self.parts.append(obj)
        return obj

    def box(self, size, at, mat, bevel=0.02, rot=None, segments=2):
        """at is the centre."""
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1.0)
        bm.transform(Matrix.Diagonal((*size, 1)))
        limit = min(size) * 0.45
        return self.take(bm, mat, Matrix.Translation(at) @ (rot or Matrix()), min(bevel, limit), segments)

    def cylinder(self, radius, height, at, mat, top=None, sides=24, bevel=0.0, rot=None, caps=True):
        """at is the centre; the axis is z before rot."""
        bm = bmesh.new()
        bmesh.ops.create_cone(bm, cap_ends=caps, segments=sides, radius1=radius, radius2=radius if top is None else top, depth=height)
        return self.take(bm, mat, Matrix.Translation(at) @ (rot or Matrix()), bevel)

    def lathe(self, profile, at, mat, sides=32, rot=None, shape=None, caps=True):
        """profile: (radius, height) pairs from bottom to top. shape(angle, z) scales the radius."""
        bm = bmesh.new()
        rings = []
        for radius, z in profile:
            ring = []
            for i in range(sides):
                angle = i / sides * TAU
                r = max(radius, 0.0005) * (shape(angle, z) if shape else 1.0)
                ring.append(bm.verts.new((math.cos(angle) * r, math.sin(angle) * r, z)))
            rings.append(ring)
        for low, high in zip(rings, rings[1:]):
            for i in range(sides):
                j = (i + 1) % sides
                bm.faces.new((low[i], low[j], high[j], high[i]))
        if caps and profile[0][0] > 0.001:
            bm.faces.new(list(reversed(rings[0])))
        if caps and profile[-1][0] > 0.001:
            bm.faces.new(rings[-1])
        return self.take(bm, mat, Matrix.Translation(at) @ (rot or Matrix()))

    def tube(self, points, radius, mat, sides=12, closed=False, caps=True):
        """radius is a number or a function of 0-1 along the path."""
        points = [Vector(p) for p in points]
        bm = bmesh.new()
        rings = []
        count = len(points)
        normal = None
        for i, point in enumerate(points):
            before = points[i - 1] if i > 0 or closed else point
            after = points[(i + 1) % count] if i < count - 1 or closed else point
            along = (after - before).normalized()
            if normal is None:
                normal = along.orthogonal().normalized()
            normal = (normal - along * normal.dot(along)).normalized()
            side = along.cross(normal)
            r = radius(i / max(count - 1, 1)) if callable(radius) else radius
            rings.append([bm.verts.new(point + (normal * math.cos(k / sides * TAU) + side * math.sin(k / sides * TAU)) * r) for k in range(sides)])
        pairs = list(zip(rings, rings[1:])) + ([(rings[-1], rings[0])] if closed else [])
        for low, high in pairs:
            for i in range(sides):
                j = (i + 1) % sides
                bm.faces.new((low[i], low[j], high[j], high[i]))
        if caps and not closed:
            bm.faces.new(list(reversed(rings[0])))
            bm.faces.new(rings[-1])
        return self.take(bm, mat)

    def prism(self, outline, height, at, mat, bevel=0.0, rot=None):
        """Extrudes a flat outline of (x, y) points upwards."""
        bm = bmesh.new()
        base = bm.faces.new([bm.verts.new((x, y, 0)) for x, y in outline])
        if base.normal.z > 0 or base.calc_area() and _winding(outline) > 0:
            base.normal_flip()
        top = bmesh.ops.extrude_face_region(bm, geom=[base])
        bmesh.ops.translate(bm, vec=(0, 0, height), verts=[v for v in top["geom"] if isinstance(v, bmesh.types.BMVert)])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        return self.take(bm, mat, Matrix.Translation(at) @ (rot or Matrix()), bevel)

    def grid(self, columns, rows, place, mat, thickness=0.0):
        """place(u, v) returns a point. Used for curved sheets."""
        bm = bmesh.new()
        verts = [[bm.verts.new(place(x / columns, y / rows)) for x in range(columns + 1)] for y in range(rows + 1)]
        for y in range(rows):
            for x in range(columns):
                bm.faces.new((verts[y][x], verts[y][x + 1], verts[y + 1][x + 1], verts[y + 1][x]))
        obj = self.take(bm, mat)
        if thickness:
            apply_modifier(obj, "SOLIDIFY", thickness=thickness, offset=0.0)
        return obj

    def bolts(self, places, radius, mat, facing="Z", depth=0.02):
        rot = {"X": turn(y=90), "Y": turn(x=90), "Z": Matrix()}[facing]
        for place in places:
            self.cylinder(radius, depth, place, mat, sides=6, rot=rot, bevel=0)

    def beam(self, a, b, mat, size=(0.12, 0.16), web=0.018, flange=0.02, bevel=0.0):
        """An I-beam from a to b, upright web."""
        a, b = Vector(a), Vector(b)
        length = (b - a).length
        rot = (b - a).to_track_quat("X", "Z").to_matrix().to_4x4()
        middle = (a + b) / 2
        width, height = size
        for offset, part in ((0, (length, web, height - flange * 2)), ((height - flange) / 2, (length, width, flange)), (-(height - flange) / 2, (length, width, flange))):
            self.box(part, middle + rot @ Vector((0, 0, offset)), mat, bevel=0.004, rot=rot, segments=1)

    def bar(self, a, b, mat, size=(0.05, 0.05), bevel=0.004):
        """A square section from a to b."""
        a, b = Vector(a), Vector(b)
        rot = (b - a).to_track_quat("X", "Z").to_matrix().to_4x4()
        self.box(((b - a).length, size[0], size[1]), (a + b) / 2, mat, bevel=bevel, rot=rot, segments=1)

    def pipe(self, points, radius, mat, sides=14, bend=None, flanges=(), collar="steel_dark"):
        """A pipe with rounded corners. flanges: distances along the path for bolted collars."""
        points = [Vector(p) for p in points]
        bend = bend or radius * 2.6
        path = [points[0]]
        for before, corner, after in zip(points, points[1:], points[2:]):
            into, out = (before - corner), (after - corner)
            reach = min(bend, into.length * 0.48, out.length * 0.48)
            start, end = corner + into.normalized() * reach, corner + out.normalized() * reach
            for i in range(7):
                t = i / 6
                path.append(start.lerp(corner, t).lerp(corner.lerp(end, t), t))
        path.append(points[-1])
        self.tube(path, radius, mat, sides=sides)
        for want in flanges:
            done = 0.0
            for a, b in zip(path, path[1:]):
                step = (b - a).length
                if done + step >= want:
                    at, rot = a.lerp(b, (want - done) / max(step, 1e-6)), (b - a).to_track_quat("Z", "Y").to_matrix().to_4x4()
                    self.cylinder(radius * 1.38, radius * 0.5, at, collar, sides=sides, rot=rot, bevel=radius * 0.06)
                    for k in range(6):
                        angle = k / 6 * TAU
                        self.cylinder(radius * 0.09, radius * 0.66, at + rot @ Vector((math.cos(angle) * radius * 1.2, math.sin(angle) * radius * 1.2, 0)), "steel_galvanised", sides=6, rot=rot)
                    break
                done += step

    def text(self, words, height, at, mat, rot=None, depth=0.004, align="CENTER", spacing=1.05):
        """Raised lettering. Reads along +x and faces +z before rot."""
        curve = bpy.data.curves.new(self.name, "FONT")
        curve.body = words
        curve.size = height * 1.4
        curve.align_x = align
        curve.align_y = "CENTER"
        curve.space_character = spacing
        curve.resolution_u = 1
        curve.offset = height * 0.02
        curve.extrude = depth
        maker = bpy.data.objects.new(self.name, curve)
        bpy.context.scene.collection.objects.link(maker)
        bpy.context.view_layer.update()
        mesh = bpy.data.meshes.new_from_object(maker.evaluated_get(bpy.context.evaluated_depsgraph_get()))
        bpy.data.objects.remove(maker)
        mesh.transform(Matrix.Translation(at) @ (rot or Matrix()))
        mesh.materials.clear()
        mesh.materials.append(material(mat))
        obj = link(self.name + "_text", mesh)
        self.parts.append(obj)
        return obj

    def adopt(self, obj, mat=None):
        if mat:
            obj.data.materials.clear()
            obj.data.materials.append(material(mat))
        self.parts.append(obj)
        return obj

    # --- Collision ---

    def solid_box(self, size, at, rot=None):
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1.0)
        bm.transform(Matrix.Translation(at) @ (rot or Matrix()) @ Matrix.Diagonal((*size, 1)))
        self._solid(bm)

    def solid_cylinder(self, radius, height, at, sides=12, rot=None):
        bm = bmesh.new()
        bmesh.ops.create_cone(bm, cap_ends=True, segments=sides, radius1=radius, radius2=radius, depth=height)
        bm.transform(Matrix.Translation(at) @ (rot or Matrix()))
        self._solid(bm)

    def solid_hull(self, points):
        """A convex block round the points."""
        bm = bmesh.new()
        verts = [bm.verts.new(p) for p in points]
        bmesh.ops.convex_hull(bm, input=verts)
        self._solid(bm)

    def _solid(self, bm):
        mesh = bpy.data.meshes.new(self.name + "_solid")
        bm.to_mesh(mesh)
        bm.free()
        self.solids.append(link(self.name + "_solid", mesh))

    # --- Finish ---

    def finish(self, collision=None, smooth=38.0, shade=0.0, unwrap=True, scene=True, solid_triangles=1200, extra=None, flat=False):
        """collision: None uses the solid_ parts, or none / box / hull / mesh."""
        activate(self.parts[0])
        for part in self.parts:
            part.select_set(True)
        if len(self.parts) > 1:
            bpy.ops.object.join()
        obj = bpy.context.view_layer.objects.active
        obj.name = obj.data.name = self.name
        activate(obj)
        if flat:
            bpy.ops.object.shade_flat()
        else:
            bpy.ops.object.shade_smooth_by_angle(angle=math.radians(smooth))
            if smooth < 60:
                apply_modifier(obj, "WEIGHTED_NORMAL", keep_sharp=True, weight=60)
        if unwrap:
            unwrap_in_metres(obj)
        if shade > 0:
            bake_shading(obj, shade)
        elif not flat:
            paint(obj, lambda i: (1.0, 0.0, 0.0))
        if "worn" in obj.data.attributes:
            mark_worn(obj)
        if collision is None:
            collision = "hulls" if self.solids else "none"
        if collision == "mesh":
            copy = link(self.name + "__col", obj.data.copy())
            if triangles(copy) > solid_triangles:
                apply_modifier(copy, "DECIMATE", ratio=solid_triangles / triangles(copy))
        for i, solid in enumerate(self.solids):
            solid.name = "%s__col%d" % (self.name, i)
        low, high = np.array(obj.bound_box).min(0), np.array(obj.bound_box).max(0)
        entry = {"name": self.name, "collision": collision, "scene": scene, "size": [round(float(v), 3) for v in high - low]}
        entry.update(extra or {})
        _done.append(entry)
        print("PIECE", self.name, triangles(obj), "tris", entry["size"], collision, len(self.solids), flush=True)
        return obj


def _winding(outline):
    return sum((b[0] - a[0]) * (b[1] + a[1]) for a, b in zip(outline, outline[1:] + outline[:1]))


def unwrap_in_metres(obj):
    """Projects every face along its main axis, so textures keep one real-world size."""
    mesh = obj.data
    layer = mesh.uv_layers.new(name="UVMap") if not mesh.uv_layers else mesh.uv_layers[0]
    names = [m.name if m else "" for m in mesh.materials]
    coords = np.empty(len(mesh.vertices) * 3, np.float32)
    mesh.vertices.foreach_get("co", coords)
    coords = coords.reshape(-1, 3)
    out = np.zeros((len(mesh.loops), 2), np.float32)
    for polygon in mesh.polygons:
        normal = polygon.normal
        axis = max(range(3), key=lambda k: abs(normal[k]))
        scale = TILES.get(names[polygon.material_index] if names else "", 0.5)
        for loop in polygon.loop_indices:
            x, y, z = coords[mesh.loops[loop].vertex_index]
            if axis == 0:
                uv = (y if normal.x > 0 else -y, z)
            elif axis == 1:
                uv = (-x if normal.y > 0 else x, z)
            else:
                uv = (x, y if normal.z > 0 else -y)
            out[loop] = (uv[0] * scale, uv[1] * scale)
    layer.data.foreach_set("uv", out.ravel())


def bake_shading(obj, reach, rays=20, floor=0.25):
    """Darkens creases. Stored in vertex colour, multiplied into the material."""
    mesh = obj.data
    tree = BVHTree.FromObject(obj, bpy.context.evaluated_depsgraph_get())
    rng = random.Random(5)
    directions = []
    for i in range(rays):
        z = 1 - (i + 0.5) / rays
        angle = i * 2.399963
        directions.append(Vector((math.cos(angle) * math.sqrt(1 - z * z), math.sin(angle) * math.sqrt(1 - z * z), z)))
    values = np.ones(len(mesh.vertices), np.float32)
    for vertex in mesh.vertices:
        normal = vertex.normal
        frame = normal.to_track_quat("Z", "Y")
        start = vertex.co + normal * 0.01
        hits = 0.0
        for direction in directions:
            hit = tree.ray_cast(start, frame @ direction, reach)
            if hit[0] is not None:
                hits += 1.0 - hit[3] / reach * 0.7
        values[vertex.index] = max(floor, 1.0 - hits / rays * 1.15)
    paint(obj, lambda i: (values[i],) * 3)


def paint(obj, colour_of):
    mesh = obj.data
    layer = mesh.color_attributes.get("Color") or mesh.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
    for i, item in enumerate(layer.data):
        r, g, b = colour_of(i)
        item.color = (r, g, b, 1.0)
    mesh.color_attributes.active_color = layer


def mark_worn(obj):
    """Moves vertex colour to face corners, with green set on bevelled edges."""
    mesh = obj.data
    shade = [item.color[0] for item in mesh.color_attributes["Color"].data]
    worn = [item.value for item in mesh.attributes["worn"].data]
    mesh.color_attributes.remove(mesh.color_attributes["Color"])
    layer = mesh.color_attributes.new("Color", "FLOAT_COLOR", "CORNER")
    colors = np.ones((len(mesh.loops), 4), np.float32)
    colors[:, 2] = 0
    for polygon in mesh.polygons:
        for loop in polygon.loop_indices:
            colors[loop, 0] = shade[mesh.loops[loop].vertex_index]
            colors[loop, 1] = worn[polygon.index]
    layer.data.foreach_set("color", colors.ravel())
    mesh.color_attributes.active_color_index = mesh.color_attributes.render_color_index = 0
    mesh.attributes.remove(mesh.attributes["worn"])


# --- Organic shapes ---

def remesh(obj, voxel, smooth=0):
    activate(obj)
    obj.data.remesh_voxel_size = voxel
    bpy.ops.object.voxel_remesh()
    if smooth:
        apply_modifier(obj, "SMOOTH", iterations=smooth, factor=0.5)


def merge(objects):
    activate(objects[0])
    for obj in objects:
        obj.select_set(True)
    if len(objects) > 1:
        bpy.ops.object.join()
    return bpy.context.view_layer.objects.active


def decimate(obj, target):
    count = triangles(obj)
    if count > target:
        apply_modifier(obj, "DECIMATE", ratio=target / count)


def displace(obj, amount_of):
    """amount_of(point, normal) returns how far to push each vertex out."""
    mesh = obj.data
    moves = [vertex.normal * amount_of(vertex.co, vertex.normal) for vertex in mesh.vertices]
    for vertex, move in zip(mesh.vertices, moves):
        vertex.co += move
    mesh.update()


def fractal(point, scale, octaves=4, seed=0.0):
    return noise.fractal(Vector(point) * scale + Vector((seed, seed * 1.7, seed * 0.3)), 1.0, 2.0, octaves, noise_basis="PERLIN_ORIGINAL")


def ridged(point, scale, octaves=4, seed=0.0):
    return noise.ridged_multi_fractal(Vector(point) * scale + Vector((seed, seed * 1.7, seed * 0.3)), 0.9, 2.0, octaves, 0.9, 2.0) - 1.0


def cells(point, scale, seed=0.0):
    distances, _ = noise.voronoi(Vector(point) * scale + Vector((seed, seed, seed)))
    return distances[1] - distances[0]


def rock_shape(name, blobs, voxel, target, seed=0.0, strata=0.25, rough=0.5, chunky=0.6, floor=None):
    """Builds a cliff-like rock from (centre, size) boxes and ellipsoids.

    strata adds level bands, chunky adds angular blocks, rough adds small breakup.
    """
    parts = []
    for i, (centre, size, *rest) in enumerate(blobs):
        bm = bmesh.new()
        if rest and rest[0] == "box":
            bmesh.ops.create_cube(bm, size=1.0)
        else:
            bmesh.ops.create_icosphere(bm, subdivisions=3, radius=0.5)
        tilt = turn(*(rest[1] if len(rest) > 1 else (0, 0, i * 37)))
        bm.transform(Matrix.Translation(centre) @ tilt @ Matrix.Diagonal((*size, 1)))
        mesh = bpy.data.meshes.new(name)
        bm.to_mesh(mesh)
        bm.free()
        parts.append(link(name, mesh))
    obj = merge(parts)
    remesh(obj, voxel * 1.6, 2)
    remesh(obj, voxel)
    span = max(max(b[1]) for b in blobs)

    def push(point, normal):
        level = point.z * (1.9 / max(span * 0.12, 0.6)) + fractal(point, 0.35 / max(span * 0.1, 1.0), 2, seed) * 1.4
        band = abs((level % 1.0) - 0.5) * 2.0
        ledge = (band ** 0.5 - 0.6) * strata * (1.0 - abs(normal.z)) * span * 0.055
        blocks = (min(cells(point, 1.6 / max(span * 0.1, 0.8), seed), 0.5) - 0.22) * chunky * span * 0.085
        broad = fractal(point, 0.55 / max(span * 0.12, 0.8), 3, seed + 9) * span * 0.075
        small = ridged(point, 2.4 / max(span * 0.12, 0.8), 3, seed + 4) * rough * span * 0.012
        return ledge + blocks + broad + small

    displace(obj, push)
    decimate(obj, target)
    if floor is not None:
        for vertex in obj.data.vertices:
            vertex.co.z = max(vertex.co.z, floor)
    obj.name = name
    return obj


def variant(name, of, **extra):
    """A second scene that shares the mesh and collision of a finished piece."""
    source = next(entry for entry in _done if entry["name"] == of)
    entry = {key: value for key, value in source.items() if key != "children"}
    entry.update(name=name, uses=of, **extra)
    _done.append(entry)


# --- Output ---

def export(kit, base=None):
    folder = os.path.join(BUILT, kit)
    os.makedirs(folder, exist_ok=True)
    base = base or kit + "_kit"
    bpy.ops.export_scene.gltf(filepath=os.path.join(folder, base + ".glb"), export_format="GLB", export_image_format="NONE",
        export_yup=True, export_apply=True, export_animations=False, export_normals=True, export_tangents=False,
        export_vertex_color="ACTIVE", export_all_vertex_colors=True, export_active_vertex_color_when_no_material=True)
    with open(os.path.join(folder, base + ".json"), "w") as handle:
        json.dump({"kit": kit, "pieces": _done, "materials": {}}, handle, indent=1)
    print("EXPORTED", kit, len(_done), flush=True)
