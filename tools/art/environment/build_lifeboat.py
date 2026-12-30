"""Blender: the Resolute's lifeboat, washed up on the beach.

    blender -b --python build_lifeboat.py

Six metres long and lying over on its left side, so the name on the right side
(+x) can be read by someone standing. The bow points at Blender +y (Godot -z).
The origin is on the sand; the hull sinks a little below it.
"""
import math
import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mathutils import Matrix, Vector
import kitlib as k
from kitlib import Piece, TAU, turn
from industrial_shared import RIGHT, LEFT

BOW, STERN = 3.0, -2.95
HEEL, SINK = 24, 0.22


def beam(y):
    return 1.12 * ((1 - (y / BOW) ** 2.5) if y > 0 else (1 - 0.26 * (y / STERN) ** 2))


def keel(y):
    return 0.95 * max(0.0, (y - 1.1) / 1.9) ** 2.2 + 0.12 * max(0.0, (-1.8 - y))


def sheer(y):
    return 1.15 + 0.22 * max(0.0, y / BOW) ** 2


def hull_x(y, z):
    """Half the width of the hull at a height above the keel line."""
    r = min(1.0, max(0.0, (z - keel(y)) / (sheer(y) - keel(y))))
    c = (1 - r) ** (1 / 1.25)
    return beam(y) * math.sqrt(max(0.0, 1 - c * c)) ** 0.8


def hull(u, v):
    y = STERN + (BOW - STERN) * (1 - (1 - v) ** 1.25)
    a = (u * 2 - 1) * math.pi / 2
    z = keel(y) + (sheer(y) - keel(y)) * (1 - math.cos(a) ** 1.25)
    return (math.copysign(beam(y) * abs(math.sin(a)) ** 0.8, a), y, z)


FRONT_END, BACK_END = 2.35, -2.45


def roof(u, v):
    y = BACK_END + (FRONT_END - BACK_END) * v
    half = min((y - BACK_END) / 0.75, (FRONT_END - y) / 1.25, 1.0)
    rise = math.sqrt(max(0.0, 1 - (1 - half) ** 2))
    a = math.pi * (1 - u)
    wide = (beam(y) - 0.1) * (0.82 + 0.18 * rise)
    return (math.copysign(abs(math.cos(a)) ** 0.62, math.cos(a)) * wide, y, sheer(y) - 0.02 + 0.92 * rise * math.sin(a) ** 0.72)


def outward(p, obj, centre):
    wrong = sum(1 if q.normal.dot(q.center - Vector(centre)) < 0 else -1 for q in obj.data.polygons)
    if wrong > 0:
        for polygon in obj.data.polygons:
            polygon.flip()


k.reset()
p = Piece("lifeboat_beached")
outward(p, p.grid(36, 40, hull, "paint_orange"), (0, 0, 0.8))
outward(p, p.grid(40, 44, roof, "paint_orange"), (0, 0, 1.0))
# The flat stern, and the deck between hull and canopy.
stern = p.grid(36, 6, lambda u, v: tuple(Vector(hull(u, 0)).lerp(Vector((0, STERN, sheer(STERN))), v)), "paint_orange")
outward(p, stern, (0, 0, 0.8))
deck = p.grid(8, 40, lambda u, v: (hull(1, v)[0] * (u * 2 - 1), hull(1, v)[1], hull(1, v)[2] - 0.015), "panel_white")
outward(p, deck, (0, 0, -5))

rows = [i / 40 for i in range(41)]
for side in (-1, 1):
    # Rubber fender, white reflective band and grab rope.
    edge = [(side * (beam(hull(1, v)[1]) + 0.02), hull(1, v)[1], hull(1, v)[2]) for v in rows]
    p.tube(edge, 0.065, "rubber_black", sides=10)
    points, drops = [], 7
    for i in range(drops * 8 + 1):
        t = i / (drops * 8)
        y = -2.7 + 4.9 * t
        z = sheer(y) - 0.13 - 0.17 * abs(math.sin(t * drops * math.pi))
        points.append((side * (hull_x(y, z) + 0.03), y, z))
    p.tube(points, 0.014, "rope", sides=6)
    for i in range(drops + 1):
        y = -2.7 + 4.9 * i / drops
        p.box((0.05, 0.07, 0.07), (side * (hull_x(y, sheer(y) - 0.12) + 0.02), y, sheer(y) - 0.12), "steel_galvanised", 0.01)
    # Lettering, wrapped onto the hull.
    for words, height, at, rot in (("RESOLUTE", 0.34, (0, -0.55, 0.70), RIGHT if side > 0 else LEFT), ("R-01", 0.2, (0, 1.75, 0.86), RIGHT if side > 0 else LEFT)):
        name = p.text(words, height, at, "lettering", rot, depth=0.006)
        for vertex in name.data.vertices:
            x, y, z = vertex.co
            vertex.co.x = side * (hull_x(y, z) + 0.004 + max(0.0, side * x))
    # Portholes and the reflective patches between them.
    for y in (-1.75, -0.95, 0.75, 1.35):
        x = abs(roof(0.93, (y - BACK_END) / (FRONT_END - BACK_END))[0])
        z = roof(0.80, (y - BACK_END) / (FRONT_END - BACK_END))[2] - 0.12
        ring = turn(y=side * 74)
        p.lathe([(0.12, -0.05), (0.17, -0.05), (0.17, 0.035), (0.145, 0.05), (0.12, 0.04)], (side * (x - 0.02), y, z), "steel_galvanised", sides=24, rot=ring, caps=False)
        p.cylinder(0.125, 0.05, (side * (x - 0.02), y, z), "rubber_black", sides=24, rot=ring)
    for y in (-1.35, 1.05):
        x = abs(roof(0.93, (y - BACK_END) / (FRONT_END - BACK_END))[0])
        p.box((0.05, 0.2, 0.2), (side * (x + 0.012), y, 1.42), "paint_white", 0.004, rot=turn(y=side * -9))
    # The boarding hatch: a dark opening, its frame, and the door slid back on the high side.
    x = abs(roof(0.93, 0.5)[0])
    lean = turn(y=side * -13)
    p.box((0.05, 0.78, 0.74), (side * (x - 0.03), -0.1, 1.55), "steel_dark", 0.02, rot=lean)
    p.box((0.06, 0.64, 0.60), (side * (x - 0.025), -0.1, 1.55), "rubber_black", 0.06, rot=lean)
    if side < 0:
        p.box((0.05, 0.68, 0.66), (side * (x + 0.02), -0.1, 1.55), "paint_orange", 0.05, rot=lean)
    p.bar((side * (x + 0.02), -0.85, 1.97), (side * (x + 0.02), 0.65, 1.97), "steel_galvanised", (0.035, 0.035))

# The steering cupola, lifting hooks, mast and strobe.
p.box((0.95, 0.85, 0.5), (0, -1.45, 2.13), "paint_orange", 0.12)
for at, size in (((0, -1.02, 2.2), (0.72, 0.04, 0.2)), ((0.475, -1.45, 2.2), (0.04, 0.56, 0.2)), ((-0.475, -1.45, 2.2), (0.04, 0.56, 0.2))):
    p.box(size, at, "rubber_black", 0.015)
p.box((1.02, 0.92, 0.05), (0, -1.45, 2.385), "panel_white", 0.02)
p.tube([(0.25, -1.65, 2.4), (0.25, -1.65, 2.95), (0.34, -1.65, 3.05)], 0.018, "steel_galvanised", sides=8)
p.cylinder(0.05, 0.1, (0.25, -1.65, 3.0), "light_amber", sides=12)
for y in (2.05, -2.62):
    z = sheer(y)
    p.box((0.26, 0.3, 0.1), (0, y, z + 0.05), "steel_dark", 0.02)
    p.tube([(0, y + 0.1 * math.sin(a), z + 0.2 + 0.1 * math.cos(a)) for a in [i / 14 * TAU * 0.8 for i in range(15)]], 0.026, "steel_galvanised", sides=8)
# Keel, propeller in its guard, rudder.
p.box((0.1, 4.3, 0.2), (0, -0.55, -0.03), "steel_dark", 0.02)
p.pipe([(0, -1.9, 0.25), (0, -2.75, 0.13)], 0.045, "steel_dark", sides=10)
p.lathe([(0.27, -0.07), (0.3, -0.07), (0.3, 0.07), (0.27, 0.07)], (0, -2.85, 0.14), "steel_worn", sides=28, rot=turn(x=90), caps=False)
for i in range(3):
    blade = Matrix.Rotation(TAU * i / 3, 4, "Y")
    p.box((0.13, 0.02, 0.21), Vector((0, -2.83, 0.14)) + blade @ Vector((0, 0, 0.13)), "copper", 0.008, rot=blade @ turn(z=32))
p.cylinder(0.05, 0.14, (0, -2.83, 0.14), "copper", sides=14, rot=turn(x=90))
p.box((0.035, 0.3, 0.52), (0, -3.14, 0.3), "steel_dark", 0.012)
# The painter it broke loose from.
p.tube([(0, 2.92, 1.2), (0.12, 3.05, 0.9), (0.3, 3.1, 0.45), (0.62, 3.0, 0.16)], 0.02, "rope", sides=8)

p.solid_hull([hull(u, v) for u in [i / 10 for i in range(11)] for v in (0, 0.25, 0.5, 0.7, 0.85, 1)])
p.solid_hull([roof(u, v) for u in [i / 8 for i in range(9)] for v in (0.03, 0.15, 0.5, 0.8, 0.97)])
p.solid_box((0.95, 0.85, 0.6), (0, -1.45, 2.1))
place = Matrix.Translation((0, 0, -SINK)) @ Matrix.Rotation(math.radians(3), 4, "X") @ Matrix.Rotation(math.radians(-HEEL), 4, "Y")
low = min((place @ Vector(hull(u / 20, 0.45))).z for u in range(21))
place = Matrix.Translation((0, 0, -SINK - low - SINK)) @ place
for part in p.parts + p.solids:
    part.data.transform(place)
p.finish(shade=0.5, smooth=50, extra={"surface": "metal"})
k.export("industrial", "lifeboat")
