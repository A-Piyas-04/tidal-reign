"""Blender: what the last level adds to the abyss kit. A third pillar, the Sovereign's
chains and their anchors, torn hull plates, and the loose cable of the Crown.

    blender -b --python build_abyss_extra.py
"""
import math
import os
import random
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
from mathutils import Vector, noise
import kitlib as k
from kitlib import Piece, TAU, turn


def pillar():
    """Two stems grown together, with a window of water between them."""
    obj = k.rock_shape("rock_pillar_c", [
        ((0, 0, 0.5), (6.2, 5.6, 5.0)), ((-0.5, 0, 5), (4.0, 4.2, 8), "box", (0, -4, 20)), ((0.5, 0.1, 11), (4.1, 3.6, 8), "box", (2, 5, 55)),
        ((-0.3, 0, 17), (4.0, 4.0, 8), "box", (-3, -4, 10)), ((0.1, 0, 22), (4.8, 4.4, 5), "box", (2, 3, 80)), ((0.9, 0.6, 8), (3.6, 3.4, 4))],
        0.24, 15000, 88.0, strata=0.4, chunky=0.45)
    piece = Piece("rock_pillar_c")
    piece.adopt(obj, "abyss_rock")
    piece.finish(collision="mesh", smooth=70, unwrap=False, solid_triangles=1600)
    result = bpy.data.objects["rock_pillar_c"]
    k.bake_shading(result, max(result.dimensions) * 0.10, rays=14, floor=0.3)


def chain():
    """One stud link, 1.1 m long, lying along y. Links repeat every 0.8 m."""
    p = Piece("chain_link")
    points = []
    for i in range(20):
        a = i / 20 * TAU
        points.append((math.cos(a) * 0.27, math.sin(a) * 0.27 + (0.17 if math.sin(a) > 0 else -0.17), 0))
    p.tube(points, 0.082, "steel_worn", sides=9, closed=True)
    p.cylinder(0.055, 0.46, (0, 0, 0), "steel_worn", sides=8, rot=turn(y=90), caps=False)
    p.finish("none", smooth=60, shade=0.25, scene=False)

    p = Piece("chain_anchor")
    outline = [(math.cos(i / 6 * TAU) * 1.55, math.sin(i / 6 * TAU) * 1.55) for i in range(6)]
    p.prism(outline, 0.75, (0, 0, -0.25), "concrete", bevel=0.09)
    p.cylinder(1.12, 0.12, (0, 0, 0.55), "steel_dark", sides=24, bevel=0.025)
    p.cylinder(1.18, 0.10, (0, 0, 0.47), "hazard_stripes", sides=24)
    p.bolts([(math.cos(i / 8 * TAU) * 0.95, math.sin(i / 8 * TAU) * 0.95, 0.64) for i in range(8)], 0.075, "steel_galvanised", depth=0.10)
    for x in (-0.3, 0.3):
        p.prism([(-0.42, 0), (0.42, 0), (0.26, 0.62), (0, 0.8), (-0.26, 0.62)], 0.12, (x + 0.06, 0, 0.6), "steel_worn", bevel=0.02, rot=turn(z=90) @ turn(x=90))
    p.cylinder(0.12, 0.95, (0, 0, 1.12), "steel_galvanised", sides=14, rot=turn(y=90), bevel=0.02)
    p.solid_hull([(x, y, z) for x, y in outline for z in (-0.25, 0.6)])
    p.finish(smooth=40, shade=0.5)


def torn_plate(name, width, height, bend, seed, ribs):
    """A curved piece of hull with a ragged edge and the frames still on it."""
    p = Piece(name)
    rng = random.Random(seed)

    def surface(x, y):
        curl = bend * (x / width) ** 2 * width + 0.22 * noise.noise((x * 0.7, y * 0.7, seed)) + 0.35 * max(0, abs(y) / height - 0.33) * math.sin(x * 2.1 + seed)
        return Vector((x, y, curl))
    bm_plate = p.grid(52, 46, lambda u, v: surface((u - 0.5) * width, (v - 0.5) * height), "wreck_steel")
    # Bites out of the edge
    mesh = bm_plate.data
    bm = k.bmesh.new()
    bm.from_mesh(mesh)
    gone = []
    for face in bm.faces:
        c = face.calc_center_median()
        edge = max(abs(c.x) / width, abs(c.y) / height) * 2
        limit = 0.80 + 0.34 * noise.noise((c.x * 1.5, c.y * 1.5, seed + 7))
        hole = noise.noise((c.x * 0.9 + 9, c.y * 0.9, seed * 3))
        if edge > limit or hole > 0.52:
            gone.append(face)
    k.bmesh.ops.delete(bm, geom=gone, context="FACES")
    loose = [v for v in bm.verts if not v.link_faces]
    k.bmesh.ops.delete(bm, geom=loose, context="VERTS")
    for vertex in bm.verts:
        if any(len(e.link_faces) == 1 for e in vertex.link_edges):
            vertex.co += Vector((rng.uniform(-0.02, 0.02), rng.uniform(-0.02, 0.02), rng.uniform(-0.04, 0.04)))
    bm.to_mesh(mesh)
    bm.free()
    k.apply_modifier(bm_plate, "SOLIDIFY", thickness=0.05, offset=0.0)
    for i in range(ribs):
        y = ((i + 0.5) / ribs - 0.5) * height * 0.72
        reach = width * rng.uniform(0.30, 0.42)
        steps = [surface(-reach + reach * 2 * j / 5, y) - Vector((0, 0, 0.13)) for j in range(6)]
        for a, b in zip(steps, steps[1:]):
            p.beam(a, b + (b - a) * 0.06, "wreck_steel", size=(0.10, 0.2), web=0.02, flange=0.02)
    x = width * 0.18
    p.beam(surface(x, -height * 0.46) - Vector((0, 0, 0.18)), surface(x, height * 0.40) - Vector((0, 0, 0.18)), "steel_worn", size=(0.12, 0.24))
    p.tube([surface(-x, -height * 0.3) - Vector((0, 0, 0.22)), surface(-x * 1.2, 0) - Vector((0, 0, 0.25)), surface(-x, height * 0.38) - Vector((0, 0, 0.2)), surface(-x * 0.4, height * 0.58) - Vector((0, 0, 0.5))], 0.055, "paint_rust_red", sides=10)
    p.finish("hull", smooth=40, shade=0.6, solid_triangles=120)


def cable():
    """3.4 m of armoured cable standing on its root. Green is the way up to the torn tip."""
    p = Piece("crown_cable")
    count, height = 44, 3.4
    points = [(0, 0, height * i / count) for i in range(count + 1)]
    p.tube(points, lambda t: 0.125 + 0.018 * (round(t * count) % 2) - 0.02 * t, "steel_dark", sides=12)
    # Bare strands at the torn end
    for i in range(7):
        a = i / 7 * TAU
        tip = Vector((math.cos(a) * 0.07, math.sin(a) * 0.07, height - 0.02))
        out = Vector((math.cos(a), math.sin(a), 0))
        p.tube([tip, tip + out * 0.05 + Vector((0, 0, 0.16)), tip + out * 0.17 + Vector((0, 0, 0.30 + 0.05 * (i % 3)))], 0.016, "copper", sides=5)
    obj = p.finish("none", smooth=50, scene=False)
    k.paint(obj, lambda i: (1.0, max(0.0, min(1.0, obj.data.vertices[i].co.z / height)), 0.0))


k.reset()
pillar()
chain()
torn_plate("hull_shard_a", 3.0, 2.4, 0.16, 3.0, 3)
torn_plate("hull_shard_b", 2.4, 3.2, -0.22, 11.0, 3)
torn_plate("hull_shard_c", 3.4, 1.9, 0.30, 19.0, 2)
cable()
k.export("abyss", "abyss_extra")
