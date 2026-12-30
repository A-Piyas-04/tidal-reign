"""Blender: the abyss kit. Pillars, trench walls, vents, ancient columns, whale bones.

    blender -b --python build_abyss.py
"""
import math
import os
import random
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
from mathutils import Matrix, Vector
import kitlib as k
from kitlib import Piece, TAU, turn
from industrial_shared import gd


def rock(name, blobs, voxel, target, seed, solid=1600, mat="abyss_rock", **more):
    obj = k.rock_shape(name, blobs, voxel, target, seed, **more)
    piece = Piece(name)
    piece.adopt(obj, mat)
    piece.finish(collision="mesh", smooth=70, unwrap=False, solid_triangles=solid)
    result = bpy.data.objects[name]
    k.bake_shading(result, max(result.dimensions) * 0.10, rays=14, floor=0.3)


def rocks():
    # Boss pillars: 4 to 5 m thick, 24 m tall, sunk 1 m
    for letter, seed, twist in (("a", 61.0, 0), ("b", 74.0, 50)):
        rock(f"rock_pillar_{letter}", [
            ((0, 0, 0.5), (6.0, 5.8, 5.5)), ((0.2, 0, 6), (4.2, 4.2, 9), "box", (0, 3, twist)), ((-0.2, 0.2, 13), (3.9, 3.9, 9), "box", (3, -3, twist + 30)),
            ((0.1, -0.1, 20), (4.3, 4.1, 8.5), "box", (-3, 2, twist + 70)), ((0.3, 0.2, 9), (4.6, 4.2, 5))], 0.24, 15000, seed, strata=0.35, chunky=0.45)
    # Cliff pieces for the arena bowl: 26 m wide, 22 m high, leaning back
    rock("bowl_cliff_a", [((0, -3.5, 7), (24, 9, 20), "box", (-14, 0, 0)), ((-8, -1.5, 3), (11, 8, 11), "box", (-8, 5, 12)), ((7.5, -2, 5), (12, 8, 14), "box", (-12, -4, -10)), ((1, -6, 16), (20, 8, 10), "box", (-18, 3, 4))], 0.42, 26000, 83.0, solid=2400, strata=0.7)
    rock("bowl_cliff_b", [((0, -4, 6), (25, 9, 17), "box", (-10, 0, 3)), ((-6, -1.8, 5), (9, 8, 16), "box", (-10, -5, 8)), ((9, -1.5, 1.5), (9, 8, 8)), ((4, -6, 15), (15, 8, 11), "box", (-20, -4, 0))], 0.42, 26000, 97.0, solid=2400, strata=0.7)
    rock("trench_wall", [((0, -5, 12), (38, 12, 34), "box", (-5, 0, 0)), ((-12, -1, 6), (14, 10, 26), "box", (-8, 6, 10)), ((11, -1, 14), (15, 10, 24), "box", (-3, -5, -8)), ((0, -2, 26), (30, 10, 7), "box", (0, 3, 3))], 0.62, 30000, 110.0, solid=2600, strata=0.85)
    rock("abyss_boulder", [((0, 0, 0.8), (3.4, 2.8, 3)), ((1.2, 0.5, 0.5), (2.4, 2.4, 2))], 0.12, 5000, 120.0, solid=300, chunky=0.8)
    # Floor rubble: a low spread to hide where cliffs meet the ground
    rock("rubble_drift", [((-3, 0, 0), (4.5, 2.6, 1.8)), ((0.4, 0.3, -0.1), (4.2, 3.0, 2.0)), ((3.4, -0.2, 0), (4, 2.6, 1.6)), ((-1.2, 0.8, 0.5), (1.8, 1.5, 1.4)), ((2, 0.6, 0.5), (1.5, 1.5, 1.3))], 0.12, 7000, 131.0, solid=500, chunky=1.1, rough=0.8)


def chimney(name, seed, stacks):
    """Black smokers. Each stack is (x, y, height, radius); the first carries the plume."""
    parts = []
    for i, (x, y, height, radius) in enumerate(stacks):
        helper = Piece(name)
        def shape(angle, z, i=i, h=height):
            return 1 + 0.26 * k.noise.noise((math.cos(angle) * 1.6 + i * 7, math.sin(angle) * 1.6, z * 0.9 + seed)) + 0.16 * k.noise.noise((math.cos(angle) * 4, math.sin(angle) * 4 + i * 3, z * 3.0))
        profile = []
        for j in range(28):
            t = j / 27
            bulge = 1 + 0.16 * math.sin(t * 17 + i * 2)
            profile.append((radius * (1.7 * (1 - t) ** 2.2 + 0.42 + 0.12 * math.sin(t * 9 + i)) * bulge, -0.4 + t * (height + 0.4)))
        profile += [(radius * 0.32, height - 0.02), (radius * 0.24, height - 0.5)]
        parts.append(helper.lathe(profile, (x, y, 0), "abyss_rock", 26, rot=turn(x=(i * 37) % 9 - 4, y=(i * 53) % 9 - 4), shape=shape))
    obj = k.merge(parts)
    k.remesh(obj, 0.11, 1)
    k.displace(obj, lambda p, n: k.ridged(p, 1.8, 3, seed) * 0.05 + k.fractal(p, 5.0, 2, seed) * 0.05)
    k.decimate(obj, 11000)
    piece = Piece(name)
    piece.adopt(obj, "vent_rock")
    children = []
    for i, (x, y, height, radius) in enumerate(stacks):
        mouth = turn(x=(i * 37) % 9 - 4, y=(i * 53) % 9 - 4) @ Vector((0, 0, height)) + Vector((x, y, 0))
        if i < 2:
            children.append({"name": f"Plume{i + 1}", "scene": "res://scenes/effects/persistent/vent_plume.tscn", "at": gd(*(mouth - Vector((0, 0, 0.2))))})
        if i == 0:
            children.append({"name": "Light", "light": "omni", "at": gd(*(mouth + Vector((0, 0, 0.7)))), "color": [1.0, 0.42, 0.16], "energy": 2.6, "reach": 9})
    piece.finish(collision="mesh", smooth=75, unwrap=False, solid_triangles=700, extra={"children": children})
    result = bpy.data.objects[name]
    k.bake_shading(result, 0.7, rays=14, floor=0.3)
    # Green marks the hot throat
    layer = result.data.color_attributes["Color"]
    for vertex, item in zip(result.data.vertices, layer.data):
        hot = 0.0
        for i, (x, y, height, radius) in enumerate(stacks):
            mouth = turn(x=(i * 37) % 9 - 4, y=(i * 53) % 9 - 4) @ Vector((0, 0, height)) + Vector((x, y, 0))
            hot = max(hot, 1 - (vertex.co - mouth).length / (radius * 1.15 + 0.2))
        item.color = (item.color[0], max(0.0, hot), 0, 1)


def bone_tube(p, points, radius, sides=12):
    obj = p.tube(points, radius, "bone", sides=sides)
    k.displace(obj, lambda q, n: k.fractal(q, 1.2, 3, 4.0) * 0.05)
    return obj


def ribs():
    """One rib, 9 m tall, curving over towards +x. A pair faces each other to make an arch."""
    for name, height, lean in (("giant_rib_a", 9.0, 5.2), ("giant_rib_b", 7.2, 4.4)):
        p = Piece(name)
        points = []
        for i in range(25):
            t = i / 24
            a = t * 1.9
            points.append((lean * (1 - math.cos(a)) * 0.78 - 0.3 * math.sin(a * 3) * 0.2, 0.35 * math.sin(t * 3), -0.6 + height * math.sin(a) / math.sin(1.57) * (1 if a < 1.57 else 1)))
        bone_tube(p, points, lambda t: (0.40 + 0.10 * math.cos(t * 5)) * (1 - 0.62 * t ** 1.5) + (0.10 if t < 0.05 else 0), 14)
        p.finish(collision="mesh", smooth=70, solid_triangles=260)
        result = bpy.data.objects[name]
        k.bake_shading(result, 1.2, rays=12, floor=0.4)
    p = Piece("giant_vertebra")
    p.lathe([(0.7, -0.55), (0.86, -0.42), (0.68, -0.1), (0.68, 0.1), (0.86, 0.42), (0.7, 0.55)], (0, 0, 0.85), "bone", 26, rot=turn(x=90))
    bone_tube(p, [(0, 0, 1.4), (0, -0.25, 2.1), (0, -0.6, 2.9)], lambda t: 0.3 - 0.18 * t)
    for s in (-1, 1):
        bone_tube(p, [(s * 0.5, 0, 1.1), (s * 1.2, -0.1, 1.35), (s * 1.9, -0.3, 1.25)], lambda t: 0.28 - 0.16 * t)
    p.finish(collision="hull", smooth=70)
    k.bake_shading(bpy.data.objects["giant_vertebra"], 0.8, rays=12, floor=0.35)
    # A long skull, half buried: 7 m
    parts = []
    for centre, size in (((0, 0, 0.9), (2.8, 3.2, 2.2)), ((0, 2.6, 0.7), (1.7, 4.6, 1.2)), ((0, 4.6, 0.5), (0.9, 2.2, 0.7)), ((1.25, -0.4, 0.8), (1.1, 2.0, 1.4)), ((-1.25, -0.4, 0.8), (1.1, 2.0, 1.4)), ((0, -1.2, 1.5), (1.6, 1.8, 1.6))):
        bm = k.bmesh.new()
        k.bmesh.ops.create_icosphere(bm, subdivisions=4, radius=0.5)
        bm.transform(Matrix.Translation(centre) @ Matrix.Diagonal((*size, 1)))
        mesh = bpy.data.meshes.new("skull")
        bm.to_mesh(mesh)
        bm.free()
        parts.append(k.link("skull", mesh))
    obj = k.merge(parts)
    k.remesh(obj, 0.09, 4)

    def eyes(point, normal):
        d = min((point - Vector((s * 1.15, 0.75, 1.2))).length for s in (-1, 1))
        nose = (point - Vector((0, 1.6, 1.35))).length
        return -0.55 * max(0, 1 - (d / 0.62) ** 2) - 0.3 * max(0, 1 - (nose / 0.45) ** 2) + k.fractal(point, 1.1, 4, 2.0) * 0.07
    k.displace(obj, eyes)
    k.decimate(obj, 9000)
    p = Piece("giant_skull")
    p.adopt(obj, "bone")
    p.finish(collision="mesh", smooth=80, solid_triangles=400)
    k.bake_shading(bpy.data.objects["giant_skull"], 0.9, rays=16, floor=0.3)


def ancient(name, height, broken, seed):
    """Fluted columns far older and larger than the ones on the reef, with a rune band."""
    p = Piece(name)
    p.box((3.4, 3.4, 0.7), (0, 0, 0.1), "abyss_stone", 0.10)
    p.lathe([(1.55, 0.45), (1.62, 0.65), (1.5, 0.9), (1.38, 1.0)], (0, 0, 0), "abyss_stone", 40)
    count = 12
    flute = lambda a, z: 1 - 0.075 * abs(math.sin(a * count / 2)) ** 0.6
    rings = int(height * 1.4)
    profile = [(1.32 - 0.16 * i / rings, 1.0 + (height - 1.0) * i / rings) for i in range(rings + 1)]
    shaft = p.lathe(profile, (0, 0, 0), "abyss_stone", 72, shape=flute)
    if broken:
        for vertex in shaft.data.vertices:
            cut = height - 1.4 + 1.2 * k.noise.noise((vertex.co.x * 0.9, vertex.co.y * 0.9, seed)) + vertex.co.x * 0.5
            if vertex.co.z > cut:
                vertex.co.z = cut + 0.12 * k.noise.noise((vertex.co.x * 4, vertex.co.y * 4, seed))
    else:
        p.lathe([(1.16, height), (1.35, height + 0.2), (1.75, height + 0.75), (1.8, height + 0.95)], (0, 0, 0), "abyss_stone", 40)
        p.box((3.8, 3.8, 0.6), (0, 0, height + 1.2), "abyss_stone", 0.12)
    p.lathe([(1.33, 2.7), (1.42, 2.75), (1.42, 3.65), (1.33, 3.7)], (0, 0, 0), "abyss_stone", 40, caps=False)
    rng = random.Random(seed)
    for i in range(12):
        rot = turn(z=i * 30)
        kind = rng.randrange(4)
        strokes = {0: [((0, -0.3), (0, 0.3)), ((0, 0.05), (0.14, 0.28))], 1: [((-0.12, -0.28), (0.12, 0.0)), ((0.12, 0.0), (-0.12, 0.28))],
            2: [((-0.12, 0.28), (-0.12, -0.1)), ((-0.12, -0.1), (0.12, -0.28)), ((0.12, -0.28), (0.12, 0.2))], 3: [((0, -0.3), (0, 0.0)), ((0, 0), (0.13, 0.26)), ((0, 0), (-0.13, 0.26))]}[kind]
        for (ay, az), (by, bz) in strokes:
            p.bar(rot @ Vector((1.415, ay, 3.2 + az)), rot @ Vector((1.415, by, 3.2 + bz)), "rune_glow", (0.045, 0.045), 0)
    p.finish(collision="hull", smooth=40, shade=0.8, unwrap=False)


def glow_plants():
    """Bioluminescent stalks for lighting the dark cheaply."""
    for name, count, seed in (("glow_stalks_a", 9, 3), ("glow_stalks_b", 6, 8)):
        rng = random.Random(seed)
        p = Piece(name)
        for i in range(count):
            a, r = rng.uniform(0, TAU), rng.uniform(0.05, 0.55)
            x, y, h = math.cos(a) * r, math.sin(a) * r, rng.uniform(0.6, 2.0)
            bend = Vector((rng.uniform(-0.3, 0.3), rng.uniform(-0.3, 0.3), 0))
            points = [Vector((x, y, -0.1)) + bend * (t * t) + Vector((0, 0, h * t)) for t in (0, 0.25, 0.5, 0.75, 1)]
            p.tube(points, lambda t: 0.035 - 0.018 * t, "glow_flesh", sides=7)
            tip = points[-1]
            p.lathe([(0.0, -0.08), (0.075, -0.03), (0.095, 0.05), (0.06, 0.13), (0.0, 0.16)], tip, "glow_flesh", 12)
        obj = p.finish("none", smooth=80)
        top = max(v.co.z for v in obj.data.vertices)
        k.paint(obj, lambda i: (1.0, max(0.0, min(1.0, obj.data.vertices[i].co.z / top)), 0.0))


k.reset()
rocks()
chimney("vent_chimney_a", 3.0, [(0, 0, 5.4, 0.62), (0.95, 0.5, 3.4, 0.46), (-0.8, 0.7, 2.3, 0.42), (0.2, -0.95, 1.7, 0.4)])
chimney("vent_chimney_b", 9.0, [(0, 0, 3.2, 0.5), (-0.7, -0.4, 2.2, 0.36), (0.6, -0.5, 1.2, 0.36)])
ribs()
ancient("ancient_column", 13.0, False, 5)
ancient("ancient_column_broken", 8.0, True, 6)
glow_plants()
k.export("abyss")
