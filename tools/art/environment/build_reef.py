"""Blender: the reef kit. Corals, sponges, plants, crystals, ruins, rocks and the shrine.

    blender -b --python build_reef.py
"""
import math
import os
import random
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import bmesh
from mathutils import Matrix, Vector, noise
import kitlib as k
from kitlib import Piece, TAU


# --- Corals ---

def finish_coral(piece, obj, target, collision="hull", shade=0.35, tip=None, smooth=80):
    """Colours tips lighter than bases, which the coral shader turns into its two tints."""
    k.decimate(obj, target)
    piece.adopt(obj, "coral")
    result = piece.finish(collision=collision, smooth=smooth, unwrap=True)
    k.bake_shading(result, shade, rays=14, floor=0.3)
    layer = result.data.color_attributes["Color"]
    top = max(v.co.z for v in result.data.vertices)
    for vertex, item in zip(result.data.vertices, layer.data):
        occlusion = item.color[0]
        height = tip(vertex.co, top) if tip else max(0.0, vertex.co.z / top)
        # red: occlusion, green: how much of the tip colour, blue: unused
        item.color = (occlusion, max(0.0, min(1.0, height)), 0.0, 1.0)
    return result


def branches(rng, start, direction, length, radius, depth, spread, out, flat=0.0, shrink=0.72):
    points = [start]
    step = length / 4
    for _ in range(4):
        direction = (direction + Vector((rng.gauss(0, 0.13), rng.gauss(0, 0.13 * (1 - flat)), rng.gauss(0.05, 0.08)))).normalized()
        points.append(points[-1] + direction * step)
    out.append((points, radius, radius * (0.55 if depth == 0 else 0.8)))
    if depth == 0:
        return
    for i in range(rng.choice((2, 3, 3))):
        side = Vector((rng.gauss(0, 1), rng.gauss(0, 1) * (1 - flat), rng.uniform(0.0, 0.8))).normalized()
        branches(rng, points[rng.choice((2, 3, 4, 4))], (direction + side * spread).normalized(), length * rng.uniform(0.62, 0.86), radius * shrink, depth - 1, spread, out, flat, shrink)


def coral_staghorn(name, seed, flat=0.0, thick=0.05, trunks=5, depth=3, length=0.32, spread=0.75, target=6500):
    rng = random.Random(seed)
    piece = Piece(name)
    limbs = []
    for i in range(trunks):
        angle = i / trunks * TAU + rng.uniform(-0.3, 0.3)
        lean = Vector((math.cos(angle) * 0.55, math.sin(angle) * 0.55 * (1 - flat), 1)).normalized()
        branches(rng, Vector((math.cos(angle) * 0.06, math.sin(angle) * 0.06, -0.05)), lean, length, thick, depth, spread, limbs, flat)
    parts = []
    for points, start, end in limbs:
        helper = Piece(name)
        parts.append(helper.tube(points, lambda t, a=start, b=end: (a + (b - a) * t) * (0.55 if t > 0.98 else 1.0), "coral", sides=7))
    obj = k.merge(parts)
    k.remesh(obj, 0.018, 2)
    k.displace(obj, lambda p, n: k.fractal(p, 22, 2, seed) * 0.006)
    finish_coral(piece, obj, target)


def coral_table(name, seed, radius=0.9):
    rng = random.Random(seed)
    piece = Piece(name)
    build = Piece(name)

    def wobble(angle):
        return 1 + 0.14 * math.sin(angle * 3 + seed) + 0.07 * math.sin(angle * 7 + seed * 2)

    build.lathe([(0.2, -0.05), (0.13, 0.12), (0.12, 0.3), (0.3, 0.42), (radius * 0.75, 0.52), (radius, 0.58), (radius * 0.98, 0.62), (radius * 0.6, 0.575), (0.0, 0.53)], (0, 0, 0), "coral", sides=56, shape=lambda a, z: wobble(a) if z > 0.45 else 1)
    parts = build.parts
    for _ in range(150):
        r = math.sqrt(rng.random()) * radius * 0.93
        angle = rng.random() * TAU
        spot = Vector((math.cos(angle) * r * wobble(angle), math.sin(angle) * r * wobble(angle), 0.52 + 0.06 * (r / radius) ** 2))
        lean = Vector((math.cos(angle) * 0.4, math.sin(angle) * 0.4, 1)).normalized() * rng.uniform(0.06, 0.12)
        helper = Piece(name)
        parts.append(helper.tube([spot, spot + lean * 0.6, spot + lean], lambda t: 0.021 * (1.1 - 0.5 * t), "coral", sides=5))
    obj = k.merge(parts)
    k.remesh(obj, 0.019, 1)
    finish_coral(piece, obj, 7000, tip=lambda p, top: (p.z / top - 0.72) * 3.0 + (math.hypot(p.x, p.y) / radius) ** 3 * 0.5)


def coral_brain(name, seed, size=(0.75, 0.7, 0.55)):
    piece = Piece(name)
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=6, radius=1.0)
    bm.transform(Matrix.Diagonal((*size, 1)))
    obj = piece.take(bm, "coral")
    piece.parts.clear()
    marks = {}

    def folds(point, normal):
        q = point * 3.6 + Vector((seed, 0, 0))
        warp = Vector((noise.noise(q * 0.9), noise.noise(q * 0.9 + Vector((7, 0, 0))), noise.noise(q * 0.9 + Vector((0, 9, 0)))))
        value = noise.noise(q * 1.25 + warp * 1.6)
        ridge = 1 - min(abs(value) * 5.5, 1.0)
        return -(ridge ** 1.5) * 0.045 + k.fractal(point, 1.4, 2, seed) * 0.07

    k.displace(obj, folds)
    for vertex in obj.data.vertices:
        vertex.co.z = max(vertex.co.z, -0.12)

    def tip(point, top):
        q = point * 3.6 + Vector((seed, 0, 0))
        return 0.75 + 0.2 * noise.noise(q)

    result = finish_coral(piece, obj, 11000, tip=tip, shade=0.1)


def coral_fingers(name, seed):
    rng = random.Random(seed)
    piece = Piece(name)
    parts = []
    for i in range(26):
        angle = rng.random() * TAU
        r = math.sqrt(rng.random()) * 0.36
        height = (0.75 - r * 1.1) * rng.uniform(0.7, 1.15)
        lean = Vector((math.cos(angle) * r * 0.6, math.sin(angle) * r * 0.6, 1)).normalized()
        start = Vector((math.cos(angle) * r, math.sin(angle) * r, -0.06))
        helper = Piece(name)
        width = rng.uniform(0.05, 0.075)
        points = [start + lean * height * t + Vector((math.sin(t * 5 + i) * 0.012, math.cos(t * 4 + i) * 0.012, 0)) for t in (0, 0.2, 0.4, 0.6, 0.8, 0.93, 1.0)]
        parts.append(helper.tube(points, lambda t, w=width: w * (0.8 + 0.35 * t) * (1 if t < 0.8 else (0.86 if t < 0.95 else 0.45)), "coral", sides=9))
    obj = k.merge(parts)
    k.remesh(obj, 0.02, 2)
    k.displace(obj, lambda p, n: k.fractal(p, 16, 2, seed) * 0.008)
    finish_coral(piece, obj, 6000)


def coral_lettuce(name, seed):
    rng = random.Random(seed)
    piece = Piece(name)
    parts = []
    for i in range(13):
        turn_by = i * 2.399 + rng.uniform(-0.2, 0.2)
        out = 0.06 + i * 0.026
        span = rng.uniform(1.5, 2.3)
        height = 0.52 - i * 0.012

        def place(u, v, turn_by=turn_by, out=out, span=span, height=height, i=i):
            angle = turn_by + (u - 0.5) * span
            ruffle = math.sin(u * 21 + i) * 0.035 * v * v
            r = out + v * v * 0.34 + ruffle
            edge = 1 - (abs(u - 0.5) * 2) ** 4 * 0.6
            return (math.cos(angle) * r, math.sin(angle) * r, -0.04 + height * v * edge + math.cos(u * 17 + i) * 0.02 * v)

        helper = Piece(name)
        parts.append(helper.grid(26, 8, place, "coral", thickness=0.018))
    obj = k.merge(parts)
    finish_coral(piece, obj, 11000, tip=lambda p, top: max(p.z / top, 0.0) ** 2)


def sponge_tubes(name, seed):
    rng = random.Random(seed)
    piece = Piece(name)
    parts = []
    for i in range(8):
        angle = i / 8 * TAU + rng.uniform(-0.3, 0.3)
        r = 0.0 if i == 0 else rng.uniform(0.12, 0.26)
        height = rng.uniform(0.45, 1.05) * (1.2 if i == 0 else 1)
        width = rng.uniform(0.075, 0.12)
        helper = Piece(name)
        profile = [(width * 0.75, 0), (width * 0.85, height * 0.2), (width * 1.05, height * 0.55), (width * 1.12, height * 0.85), (width * 1.05, height * 0.98),
                   (width * 0.92, height), (width * 0.78, height * 0.97), (width * 0.7, height * 0.7), (0.0, height * 0.55)]
        parts.append(helper.lathe(profile, (math.cos(angle) * r, math.sin(angle) * r, -0.05), "coral", sides=18, rot=k.turn(x=math.sin(angle) * -13 * (r > 0), y=math.cos(angle) * 13 * (r > 0)),
                                  shape=lambda a, z, i=i: 1 + 0.05 * math.sin(a * 3 + z * 9 + i)))
    obj = k.merge(parts)
    k.displace(obj, lambda p, n: k.fractal(p, 13, 3, seed) * 0.013)
    finish_coral(piece, obj, 5200, tip=lambda p, top: max(p.z / top, 0.0) ** 1.6, shade=0.3)


def sponge_barrel(name, seed):
    piece = Piece(name)
    build = Piece(name)
    build.lathe([(0.34, -0.06), (0.42, 0.12), (0.55, 0.4), (0.62, 0.75), (0.6, 1.02), (0.53, 1.18), (0.45, 1.21), (0.4, 1.12), (0.38, 0.8), (0.3, 0.45), (0, 0.38)], (0, 0, 0), "coral", sides=88,
                shape=lambda a, z: 1 + (0.055 * abs(math.sin(a * 11 + math.sin(z * 3) * 0.4)) if z > 0.02 else 0) + 0.04 * math.sin(a * 2 + 1))
    obj = k.merge(build.parts)
    k.apply_modifier(obj, "SUBSURF", levels=1, render_levels=1)
    k.displace(obj, lambda p, n: k.fractal(p, 6, 3, seed) * 0.03 + k.ridged(p, 14, 2, seed) * 0.008)
    finish_coral(piece, obj, 7000, tip=lambda p, top: max(p.z / top, 0.0) ** 3, shade=0.4)


def anemone(name, seed):
    rng = random.Random(seed)
    piece = Piece(name)
    piece.lathe([(0.12, -0.03), (0.13, 0.05), (0.17, 0.12), (0.14, 0.15), (0, 0.14)], (0, 0, 0), "coral_sway", sides=20)
    for i in range(64):
        angle = i * 2.399
        r = 0.02 + math.sqrt(i / 64) * 0.135
        out = Vector((math.cos(angle), math.sin(angle), 0))
        start = out * r + Vector((0, 0, 0.13))
        reach = rng.uniform(0.16, 0.25)
        lean = 0.25 + r * 6
        points = [start + (out * lean * t * t + Vector((0, 0, 1)) * t * (1.05 - 0.35 * t)) * reach for t in (0, 0.33, 0.66, 0.93, 1.0)]
        piece.tube(points, lambda t: 0.0125 * (1.1 - 0.35 * t) if t < 0.7 else (0.016 if t < 0.99 else 0.008), "coral_sway", sides=6)
    obj = piece.finish(collision="none", smooth=80)
    k.paint(obj, lambda i: (0.45 + 0.55 * min(1, max(0, obj.data.vertices[i].co.z - 0.05) * 3.5), max(0.0, (obj.data.vertices[i].co.z - 0.24) * 6), 0.0))


# --- Plants. Sway shaders bend them by height. ---

def blade(piece, base, heading, length, width, bend, mat, segments=6, twist=0.6):
    side = Vector((math.cos(heading + math.pi / 2), math.sin(heading + math.pi / 2), 0))
    out = Vector((math.cos(heading), math.sin(heading), 0))

    def place(u, v):
        spine = base + Vector((0, 0, 1)) * length * v * (1 - 0.25 * bend * v) + out * bend * length * v * v * 0.6
        across = (side * math.cos(twist * v) + out * math.sin(twist * v)) * (u - 0.5) * width * (1 - (v * 1.02) ** 3) * (0.45 + min(v * 4, 1) * 0.55)
        return spine + across + Vector((0, 0, 0))

    return piece.grid(1, segments, place, mat)


def plant_colours(obj, height):
    heights = [vertex.co.z / height for vertex in obj.data.vertices]
    k.paint(obj, lambda i: (0.35 + 0.65 * min(1, max(0, heights[i]) * 1.6), max(0.0, min(1.0, heights[i])), 0))


def seagrass(name, seed, count=44, radius=0.32, height=0.75):
    rng = random.Random(seed)
    piece = Piece(name)
    for _ in range(count):
        angle, r = rng.random() * TAU, math.sqrt(rng.random()) * radius
        blade(piece, Vector((math.cos(angle) * r, math.sin(angle) * r, -0.03)), rng.random() * TAU, height * rng.uniform(0.5, 1.1), rng.uniform(0.016, 0.028), rng.uniform(0.1, 0.55), "seagrass", 5)
    obj = piece.finish(collision="none", smooth=180, unwrap=True)
    plant_colours(obj, height)


def kelp(name, seed, height):
    rng = random.Random(seed)
    piece = Piece(name)
    for stalk in range(3):
        lean = rng.random() * TAU
        foot = Vector((math.cos(stalk * 2.1) * 0.16, math.sin(stalk * 2.1) * 0.16, -0.05))
        tall = height * rng.uniform(0.72, 1.0)
        spine = [foot + Vector((math.sin(t * 7 + stalk) * 0.10 + math.cos(lean) * t * 0.4, math.cos(t * 6 + stalk * 2) * 0.10 + math.sin(lean) * t * 0.4, tall * t)) for t in [i / 12 for i in range(13)]]
        piece.tube(spine, lambda t: 0.022 * (1.15 - 0.75 * t), "kelp", sides=5)
        count = int(tall * 4.2)
        for i in range(count):
            t = 0.08 + 0.92 * i / count
            at = min(int(t * 12), 11)
            spot = spine[at].lerp(spine[at + 1], t * 12 - at)
            heading = i * 2.2 + stalk
            size = rng.uniform(0.55, 0.85) * (1 - 0.35 * t)
            out = Vector((math.cos(heading), math.sin(heading), 0.0))
            side = Vector((-math.sin(heading), math.cos(heading), 0.0))

            def place(u, v, spot=spot, out=out, side=side, size=size, i=i):
                droop = Vector((0, 0, 0.35 * v - 0.62 * v * v))
                width = 0.14 * size * math.sin(min(v * 1.05 + 0.06, 1.0) * math.pi) ** 0.7
                ruffle = math.sin(v * 15 + i + (3 if u > 0.5 else 0)) * 0.016 * abs(u - 0.5) * 2
                return spot + out * size * v + droop * size + side * (u - 0.5) * 2 * width + Vector((0, 0, ruffle - abs(u - 0.5) * 0.04))

            piece.grid(2, 6, place, "kelp")
            piece.lathe([(0, 0), (0.018, 0.02), (0.022, 0.045), (0, 0.075)], spot, "kelp", sides=5)
    obj = piece.finish(collision="none", smooth=180, unwrap=True)
    plant_colours(obj, height)


def sea_fan(name, seed, width=1.3):
    """A flat network of real branches, thin enough to read as lace."""
    rng = random.Random(seed)
    piece = Piece(name)
    limbs = []

    def grow(start, angle, length, radius, depth):
        points = [start]
        for _ in range(3):
            angle += rng.gauss(0, 0.10)
            points.append(points[-1] + Vector((math.sin(angle), 0, math.cos(angle))) * length / 3)
        curve = lambda p: Vector((p.x, 0.10 * p.x * p.x + 0.05 * math.sin(p.z * 4 + seed), p.z))
        limbs.append(([curve(p) for p in points], radius))
        if depth == 0:
            return
        for side in (-1, 1):
            grow(points[-1], angle * 0.9 + side * rng.uniform(0.2, 0.46), length * rng.uniform(0.72, 0.9), radius * 0.72, depth - 1)
        if rng.random() < 0.75:
            grow(points[2], angle + rng.choice((-1, 1)) * rng.uniform(0.5, 0.8), length * 0.66, radius * 0.6, max(depth - 2, 0))

    grow(Vector((0, 0, -0.04)), 0.0, 0.30 * width, 0.026 * width, 6)
    for points, radius in limbs:
        piece.tube(points, lambda t, r=radius: max(r * (1 - 0.25 * t), 0.0035), "coral_sway", sides=4 if radius > 0.008 else 3, caps=False)
    obj = piece.finish(collision="none", smooth=80)
    top = max(v.co.z for v in obj.data.vertices)
    k.paint(obj, lambda i: (1.0, min(1.0, max(0.0, obj.data.vertices[i].co.z / top) ** 1.4), 0.0))


# --- Crystals ---

def crystal_cluster(name, seed, count, size, spread):
    rng = random.Random(seed)
    piece = Piece(name)
    for i in range(count):
        big = 1.0 if i == 0 else rng.uniform(0.32, 0.72)
        height, radius = size * big, size * 0.155 * big * rng.uniform(0.85, 1.2)
        angle = i * 2.399 + rng.uniform(-0.3, 0.3)
        lean = 0 if i == 0 else rng.uniform(18, 48)
        place = Matrix.Translation((math.cos(angle) * spread * (i > 0), math.sin(angle) * spread * (i > 0), -0.05 * size)) @ k.turn(z=math.degrees(angle)) @ k.turn(y=lean)
        bm = bmesh.new()
        sides = 6
        off = Vector((rng.uniform(-0.3, 0.3), rng.uniform(-0.3, 0.3), 0)) * radius
        low = [bm.verts.new((math.cos(j / sides * TAU) * radius * 0.8, math.sin(j / sides * TAU) * radius * 0.8, 0)) for j in range(sides)]
        mid = [bm.verts.new((math.cos(j / sides * TAU) * radius * rng.uniform(0.9, 1.1), math.sin(j / sides * TAU) * radius * rng.uniform(0.9, 1.1), height * rng.uniform(0.66, 0.78))) for j in range(sides)]
        tip = bm.verts.new(off + Vector((0, 0, height)))
        for j in range(sides):
            n = (j + 1) % sides
            bm.faces.new((low[j], low[n], mid[n], mid[j]))
            bm.faces.new((mid[j], mid[n], tip))
        piece.take(bm, "crystal", place, bevel=radius * 0.05, segments=1)
    obj = piece.finish(collision="hull", smooth=12)
    top = max(v.co.z for v in obj.data.vertices)
    k.paint(obj, lambda i: (max(0.0, min(1.0, obj.data.vertices[i].co.z / top)),) * 3)


# --- Ruins, after the drowned arches in the character reference ---

FLUTES = 20


def fluted(angle, z):
    return 1.0 - 0.055 * (0.5 + 0.5 * math.cos(angle * FLUTES)) ** 0.6


def column_profile(height, r):
    base = [(r * 1.55, 0), (r * 1.55, 0.22), (r * 1.42, 0.27), (r * 1.46, 0.36), (r * 1.38, 0.46), (r * 1.2, 0.5), (r * 1.24, 0.6), (r * 1.1, 0.68)]
    shaft = [(r * (1.0 - 0.12 * t), 0.72 + (height - 1.72) * t) for t in [i / 14 for i in range(15)]]
    top = [(r * 0.98, height - 0.95), (r * 1.04, height - 0.88), (r * 0.95, height - 0.8), (r * 0.98, height - 0.62), (r * 1.25, height - 0.42), (r * 1.45, height - 0.32), (r * 1.48, height - 0.22)]
    return base, shaft, top


def column(name, height=8.0, r=0.62, cut=None, seed=1, lay=False):
    piece = Piece(name)
    base, shaft, top = column_profile(height, r)
    sides = FLUTES * 5
    piece.lathe(base, (0, 0, 0), "ruin_stone", sides=48)
    body = piece.lathe(shaft, (0, 0, 0), "ruin_stone", sides=sides, shape=fluted)
    if cut is None:
        piece.lathe(top, (0, 0, 0), "ruin_stone", sides=48)
        piece.box((r * 3.1, r * 3.1, 0.24), (0, 0, height - 0.12), "ruin_stone", bevel=0.05)
    for band in (0.3, 0.62):
        z = 0.72 + (height - 1.72) * band
        if cut is None or z < cut - 0.6:
            piece.lathe([(r * 0.9, z - 0.13), (r * 1.09, z - 0.11), (r * 1.13, z), (r * 1.09, z + 0.11), (r * 0.9, z + 0.13)], (0, 0, 0), "ruin_stone", sides=48)
    obj = k.merge(piece.parts)
    piece.parts = [obj]
    if cut is not None:
        for vertex in obj.data.vertices:
            limit = cut + k.fractal((vertex.co.x, vertex.co.y, 0), 1.3, 3, seed) * 0.9 + vertex.co.x * 0.35
            if vertex.co.z > limit:
                flat = Vector((vertex.co.x, vertex.co.y, 0)) * 0.94
                vertex.co = Vector((flat.x, flat.y, limit + k.ridged((flat.x, flat.y, 0), 3.0, 3, seed) * 0.07))
    wear(obj, seed)
    if lay:
        obj.data.transform(k.turn(y=90))
        lift = -min(v.co.z for v in obj.data.vertices) - 0.12
        obj.data.transform(Matrix.Translation((-height * 0.3, 0, lift)))
    k.unwrap_in_metres(obj)
    piece.finish(collision="hull", smooth=50, unwrap=False, shade=0.6)


def wear(obj, seed, amount=1.0):
    """Chips edges and roughens faces without losing the design."""
    def push(point, normal):
        chips = k.fractal(point, 1.7, 3, seed)
        return (-max(0.0, chips - 0.38) * 0.35 + k.fractal(point, 7.0, 2, seed + 3) * 0.008) * amount
    k.displace(obj, push)


def arch(name, broken=False, seed=3):
    """A round arch on two piers, 6 m wide inside and 9.5 m tall."""
    piece = Piece(name)
    inner, outer, spring, deep = 3.0, 4.0, 5.2, 1.5
    for side in (-1, 1):
        x = side * (inner + outer) / 2
        piece.box((1.15, deep, spring), (x, 0, spring / 2), "ruin_stone", bevel=0.07)
        piece.box((1.5, deep + 0.35, 0.5), (x, 0, 0.25), "ruin_stone", bevel=0.06)
        piece.box((1.34, deep + 0.2, 0.2), (x, 0, 0.6), "ruin_stone", bevel=0.05)
        piece.box((1.42, deep + 0.28, 0.32), (x, 0, spring - 0.12), "ruin_stone", bevel=0.06)
        piece.box((1.26, deep + 0.14, 0.16), (x, 0, spring - 0.42), "ruin_stone", bevel=0.05)
        for front in (-1, 1):
            piece.lathe([(0.27, 0.7), (0.25, 1.0), (0.23, spring - 0.6), (0.3, spring - 0.45)], (side * (inner + 0.1), front * (deep / 2 - 0.05), 0), "ruin_stone", sides=16)
    stones = 17
    for i in range(stones):
        if broken and 9 <= i <= 12:
            continue
        a, b = math.pi * i / stones + 0.007, math.pi * (i + 1) / stones - 0.007
        rise = 0.30 if i == stones // 2 else 0.0
        outline = [(math.cos(a) * inner, math.sin(a) * inner), (math.cos(a) * (outer + rise), math.sin(a) * (outer + rise)), (math.cos(b) * (outer + rise), math.sin(b) * (outer + rise)), (math.cos(b) * inner, math.sin(b) * inner)]
        piece.prism(outline, deep + (0.16 if i % 2 else 0.0) + rise, (0, (deep + (0.16 if i % 2 else 0.0) + rise) / 2, spring), "ruin_stone", bevel=0.05, rot=k.turn(x=90))
        ring = [(math.cos(t) * r, math.sin(t) * r) for t, r in ((a, outer + 0.02), (a, outer + 0.32), (b, outer + 0.32), (b, outer + 0.02))]
        piece.prism(ring, deep + 0.5, (0, (deep + 0.5) / 2, spring), "ruin_stone", bevel=0.05, rot=k.turn(x=90))
    for part in piece.parts:
        k.apply_modifier(part, "SUBSURF", levels=1, render_levels=1, subdivision_type="SIMPLE")
    obj = k.merge(piece.parts)
    piece.parts = [obj]
    wear(obj, seed, 1.2)
    piece.finish(collision="mesh", smooth=40, shade=0.7, solid_triangles=1500)


def ruin_wall(name, seed):
    rng = random.Random(seed)
    piece = Piece(name)
    for row in range(6):
        x = -3.0 + (0.45 if row % 2 else 0)
        while x < 3.0:
            wide = rng.uniform(0.75, 1.25)
            if row < 3 + 3 * (0.5 + 0.5 * math.sin(x * 1.3 + seed)) - 0.3:
                piece.box((min(wide, 3.2 - x) - 0.02, 0.85 + rng.uniform(-0.05, 0.05), 0.58), (x + wide / 2, rng.uniform(-0.03, 0.03), 0.3 + row * 0.6), "ruin_stone", bevel=0.045)
            x += wide
    for part in piece.parts:
        k.apply_modifier(part, "SUBSURF", levels=1, render_levels=1, subdivision_type="SIMPLE")
    obj = k.merge(piece.parts)
    piece.parts = [obj]
    wear(obj, seed)
    piece.finish(collision="mesh", smooth=40, shade=0.5, solid_triangles=600)


def ruin_floor(name, seed):
    rng = random.Random(seed)
    piece = Piece(name)
    for x in range(4):
        for y in range(4):
            if rng.random() < 0.16:
                continue
            tilt = k.turn(rng.uniform(-3, 3), rng.uniform(-3, 3), rng.uniform(-2, 2))
            piece.box((0.97, 0.97, 0.3), (x - 1.5, y - 1.5, -0.05 + rng.uniform(-0.05, 0.03)), "ruin_stone", bevel=0.04, rot=tilt)
    piece.finish(collision="mesh", smooth=40, shade=0.4, solid_triangles=400)


def ruin_steps(name):
    piece = Piece(name)
    for i in range(6):
        piece.box((4.0, 0.62, 0.3 * (i + 1)), (0, i * 0.5 - 1.5, 0.15 * (i + 1)), "ruin_stone", bevel=0.045)
    for part in piece.parts:
        k.apply_modifier(part, "SUBSURF", levels=1, render_levels=1, subdivision_type="SIMPLE")
    obj = k.merge(piece.parts)
    piece.parts = [obj]
    wear(obj, 5)
    piece.finish(collision="mesh", smooth=40, shade=0.4, solid_triangles=300)


def shrine():
    """Stepped dais, three curved fins and engraved channels. The crystal is a separate piece."""
    piece = Piece("resonance_shrine_base")
    piece.lathe([(3.1, -0.3), (3.1, 0.22), (3.02, 0.28), (2.55, 0.28), (2.52, 0.5), (2.44, 0.56), (1.95, 0.56)], (0, 0, 0), "ruin_stone", sides=72)
    piece.lathe([(1.95, 0.5), (1.95, 0.52), (1.78, 0.52), (1.78, 0.5)], (0, 0, 0), "rune_glow", sides=72)
    piece.lathe([(1.8, 0.4), (1.79, 0.56), (1.25, 0.56), (1.22, 0.76), (1.14, 0.82), (0.5, 0.82), (0.46, 0.92), (0.52, 1.02), (0.44, 1.12), (0.2, 1.05), (0, 1.02)], (0, 0, 0), "ruin_stone", sides=60)
    for i in range(3):
        angle = i / 3 * 360

        def spine(t):
            return Vector((1.62 - 1.05 * math.sin(t * 2.0) ** 2 * t * 0.9 + 0.42 * math.sin(t * math.pi), 0, 0.4 + 3.5 * t))

        def place(u, v):
            around = u * TAU
            centre = spine(v)
            thick = 0.17 * (1 - 0.72 * v)
            wide = 0.52 * (1 - 0.82 * v ** 1.6)
            return k.turn(z=angle) @ (centre + Vector((math.cos(around) * wide * 0.62, math.sin(around) * thick, 0)))

        piece.grid(18, 22, place, "ruin_stone")
        piece.tube([k.turn(z=angle) @ (spine(t) + Vector((-0.52 * (1 - 0.82 * t ** 1.6) * 0.62, 0, 0))) for t in [0.12 + j / 14 * 0.78 for j in range(15)]], lambda t: 0.032 * (1.05 - 0.75 * t), "rune_glow", sides=6)
    # Channels run out from the altar between the fins.
    for i in range(6):
        piece.box((0.55, 0.045, 0.03), (0, 0, 0), "rune_glow", bevel=0)
        obj = piece.parts[-1]
        obj.data.transform(k.turn(z=i * 60 + 30) @ Matrix.Translation((1.52, 0, 0.555)))
    for i in range(12):
        obj = piece.box((0.035, 0.3, 0.05), (0, 0, 0), "rune_glow", bevel=0)
        obj.data.transform(k.turn(z=i * 30 + 15) @ Matrix.Translation((2.54, 0, 0.4)))
    piece.finish(collision="mesh", smooth=42, shade=0.7, solid_triangles=1500)
    crystal = Piece("resonance_crystal")
    bm = bmesh.new()
    rng = random.Random(4)
    ring = [bm.verts.new((math.cos(j / 6 * TAU) * 0.2 * rng.uniform(0.9, 1.1), math.sin(j / 6 * TAU) * 0.2 * rng.uniform(0.9, 1.1), 0.12 * rng.uniform(0.7, 1.3))) for j in range(6)]
    under = [bm.verts.new((v.co.x * 0.92, v.co.y * 0.92, -0.18 * rng.uniform(0.7, 1.2))) for v in ring]
    top, bottom = bm.verts.new((0.02, 0, 0.62)), bm.verts.new((0, 0.01, -0.62))
    for j in range(6):
        n = (j + 1) % 6
        bm.faces.new((ring[j], ring[n], top))
        bm.faces.new((under[j], under[n], ring[n], ring[j]))
        bm.faces.new((under[n], under[j], bottom))
    crystal.take(bm, "crystal", bevel=0.012, segments=1)
    obj = crystal.finish(collision="none", smooth=12, scene=False)
    k.paint(obj, lambda i: (0.8, 0.8, 0.8))


# --- Rocks ---

def rocks():
    def add(name, blobs, voxel, target, seed, mat="reef_rock", solid=1400, **more):
        obj = k.rock_shape(name, blobs, voxel, target, seed, **more)
        piece = Piece(name)
        piece.adopt(obj, mat)
        piece.finish(collision="mesh", smooth=70, unwrap=False, solid_triangles=solid)
        result = bpy.data.objects[name]
        k.bake_shading(result, max(result.dimensions) * 0.12, rays=14, floor=0.35)

    add("reef_mound_a", [((0, 0, 0.6), (7, 6, 4)), ((2.5, 1, 0.8), (4, 5, 4.5)), ((-2.2, -1, 0.3), (5, 4, 3))], 0.13, 9000, 1.0, strata=0.1, chunky=0.9)
    add("reef_mound_b", [((0, 0, 1.5), (4, 4, 6)), ((1.4, 0.6, 3.6), (3.6, 3, 2.4)), ((-1.2, 0.4, 0.4), (4, 5, 3))], 0.13, 9000, 5.0, strata=0.1, chunky=0.9)
    add("reef_mound_c", [((0, 0, 0.2), (10, 3.4, 3)), ((3, 0.6, 0.6), (4, 3, 3.6)), ((-3.6, -0.5, 0.4), (3.6, 3.4, 3))], 0.14, 9000, 8.0, strata=0.1, chunky=0.9)
    add("reef_overhang", [((0, 2.2, 2.6), (9, 4, 7)), ((0.5, -0.5, 5.4), (8.5, 6, 2.2)), ((-3.8, 0.4, 1.6), (3, 4, 4.4))], 0.17, 12000, 12.0, strata=0.2)
    add("sea_arch", [((-7.5, 0, 0), (6.5, 7, 20), "box", (0, 5, 8)), ((7.8, 0.4, -0.5), (6, 7.5, 19), "box", (0, -6, -10)), ((0, 0.3, 8.6), (19, 6.4, 5.2), "box", (0, 3, 4)), ((-2, 0, 10.4), (11, 6, 3.5)), ((8.6, 0.6, 7.0), (5, 6, 6))], 0.30, 26000, 21.0, mat="cliff_rock", solid=3000, strata=0.75)
    add("sea_stack_a", [((0, 0, -3), (13, 12, 22), "box", (2, 3, 15)), ((0.6, 0.4, 8), (9.5, 9, 13), "box", (0, -4, 40)), ((-3.6, 2, 1), (6, 7, 12)), ((3.6, -3, -4), (8, 8, 11))], 0.33, 26000, 33.0, mat="cliff_rock", solid=3000, strata=0.9)
    add("sea_stack_b", [((0, 0, -4), (10, 9, 18), "box", (0, 5, 0)), ((1, 0.2, 5.2), (7.5, 7, 9), "box", (4, 0, 25)), ((-4.4, 0.6, -5), (6.5, 7, 11))], 0.28, 22000, 41.0, mat="cliff_rock", solid=2600, strata=0.9)
    add("sea_stack_c", [((0, 0, -6), (18, 14, 17), "box", (0, 0, 10)), ((-2, 1, 2.4), (13, 11, 5), "box", (2, 2, 30)), ((7, -3, -7), (9, 9, 12))], 0.36, 26000, 52.0, mat="cliff_rock", solid=3000, strata=0.9)
    add("cliff_wall_a", [((0, 1.5, 6), (22, 8, 20), "box", (6, 0, 3)), ((-6, -1.5, 3.5), (9, 6, 13), "box", (0, 5, 12)), ((6.4, -1, 5), (8, 7, 16), "box", (0, -4, -8)), ((0, 0.5, 14), (20, 7, 5))], 0.36, 28000, 63.0, mat="cliff_rock", solid=3000, strata=0.9)
    add("cliff_wall_b", [((0, 2, 5), (16, 8, 18), "box", (4, 0, -5)), ((4.4, -1.6, 2), (8, 6, 11), "box", (0, 6, 20)), ((-5, -0.6, 6), (7, 6, 14), "box", (0, 3, -12))], 0.32, 24000, 74.0, mat="cliff_rock", solid=2600, strata=0.9)


def cave_tunnel():
    """A 14 m swim-through: a rock tube open at both ends, 5 m across inside."""
    piece = Piece("cave_tunnel")
    length, around, along = 14.0, 40, 34

    def shell(radius, seed, rough):
        def place(u, v):
            angle = u * TAU
            y = (v - 0.5) * length
            r = radius * (1 + 0.12 * math.sin(y * 0.5 + seed))
            point = Vector((math.cos(angle) * r * 1.12, y, math.sin(angle) * r * 0.92))
            push = k.fractal((point.x, y, point.z), 0.4, 4, seed) * rough + min(k.cells((point.x, y, point.z), 0.6, seed), 0.5) * rough * 0.8
            return Vector((point.x * (1 + push / radius) + math.sin(y * 0.28) * 0.9, y, point.z * (1 + push / radius)))
        return place

    inside, outside = shell(2.6, 4.0, 0.55), shell(4.3, 9.0, 0.9)
    piece.grid(around, along, lambda u, v: inside(1 - u, v), "cliff_rock")
    piece.grid(around, along, outside, "cliff_rock")
    for end in (0.0, 1.0):
        piece.grid(around, 3, lambda u, v, end=end: inside(u, end).lerp(outside(u, end), v if end == 1.0 else 1 - v) + Vector((0, (0.35 if end else -0.35) * math.sin(v * math.pi), 0)), "cliff_rock")
    obj = k.merge(piece.parts)
    piece.parts = [obj]
    k.activate(obj)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.remove_doubles(threshold=0.01)
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    piece.finish(collision="mesh", smooth=80, unwrap=False, shade=1.6, solid_triangles=3200)


def main():
    k.reset()
    coral_staghorn("coral_staghorn_a", 1)
    coral_staghorn("coral_staghorn_b", 5, trunks=7, depth=2, length=0.22, thick=0.045, spread=0.6, target=5000)
    coral_staghorn("coral_elkhorn", 11, flat=0.75, thick=0.075, trunks=3, depth=3, length=0.36, spread=0.95, target=6000)
    coral_table("coral_table_a", 2.0)
    coral_table("coral_table_b", 4.4, 0.6)
    coral_brain("coral_brain_a", 1.5)
    coral_brain("coral_brain_b", 7.7, (0.42, 0.45, 0.34))
    coral_fingers("coral_fingers", 3)
    coral_lettuce("coral_lettuce", 6)
    sponge_tubes("sponge_tubes", 2)
    sponge_barrel("sponge_barrel", 4)
    anemone("anemone", 1)
    sea_fan("sea_fan_a", 3)
    sea_fan("sea_fan_b", 9, 0.85)
    seagrass("seagrass_a", 1)
    seagrass("seagrass_b", 2, 30, 0.22, 0.5)
    kelp("kelp_tall", 1, 8.0)
    kelp("kelp_medium", 2, 5.0)
    kelp("kelp_short", 3, 2.6)
    crystal_cluster("crystal_large", 1, 9, 1.7, 0.34)
    crystal_cluster("crystal_medium", 2, 7, 0.95, 0.2)
    crystal_cluster("crystal_small", 3, 5, 0.5, 0.1)
    column("ruin_column", 8.0)
    column("ruin_column_broken_a", 8.0, cut=4.6, seed=2)
    column("ruin_column_broken_b", 8.0, cut=2.2, seed=4)
    column("ruin_column_fallen", 8.0, cut=5.6, seed=6, lay=True)
    arch("ruin_arch")
    arch("ruin_arch_broken", True, 7)
    ruin_wall("ruin_wall", 2)
    ruin_floor("ruin_floor", 2)
    ruin_steps("ruin_steps")
    shrine()
    rocks()
    cave_tunnel()
    k.export("reef")


main()
