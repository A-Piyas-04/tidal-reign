"""Blender: the Resolute, a 92 m control ship, and its wrecked bow.

    blender -b --python build_ship.py

Blender +y is the bow and becomes -z in Godot. The hull's origin is amidships on
the waterline, so main deck is at 6 m. Deck fittings have their origin at the base.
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
from kitlib import Piece, TAU, turn
from industrial_shared import FRONT, BACK, RIGHT, LEFT, gd

STERN, DECK, KEEL = -46.0, 6.0, -4.0
SLOT, SLOT_END, SILL = 2.5, -34.0, 0.6     # the boat ramp


def stem(z):
    h = max(0.0, (z - KEEL) / 10)
    return 39 + 7 * h ** 1.3


def breadth(y, z):
    """Half the width of the hull at a point along it and a height."""
    h = max(0.0, min(1.3, (z - KEEL) / 10))
    start, end = 6 + 16 * h, stem(z)
    side = 8.0 if y <= start else 8.0 * max(0.0, 1 - ((y - start) / (end - start)) ** (1.5 + 0.9 * h))
    if z < -2.4:
        t = (z - KEEL) / 1.6
        side *= 0.72 + 0.28 * math.sqrt(max(0.0, 1 - (1 - t) ** 2))
    if y < -30:
        side *= 1 - 0.10 * ((-30 - y) / 16) ** 2 * (1 if z < 2 else max(0.0, 1 - (z - 2) / 4))
    return side


def shell(p, z0, z1, mat, rows, start=STERN, columns=64, inset=0.0, flip=False, torn=None):
    for side in (-1, 1):
        def place(u, v, s=side):
            z = z0 + (z1 - z0) * v
            end = stem(z) - inset * 1.5
            first = start + (torn(v * (z1 - z0) + z0, s) if torn else 0.0)
            # More stations towards the bow, where the shape turns.
            y = first + (end - first) * (1 - (1 - u) ** 1.35)
            return (s * max(0.0, breadth(y, z) - inset), y, z)
        obj = p.grid(columns, rows, place, mat)
        if (side > 0) == flip:
            for polygon in obj.data.polygons:
                polygon.flip()


def rail_height(y):
    return 1.1 + max(0.0, (y - 26) / 20) ** 1.4 * 1.1


def ship_hull():
    p = Piece("ship_hull")
    shell(p, KEEL, -2.4, "hull_red", 4)
    shell(p, -2.4, 0.35, "hull_red", 3)
    shell(p, 0.35, 0.55, "ship_white", 1)
    shell(p, 0.55, DECK, "hull_navy", 6)
    for side in (-1, 1):      # flat bottom
        obj = p.grid(40, 1, lambda u, v, s=side: (s * v * breadth(STERN + (stem(KEEL) - STERN) * u, KEEL), STERN + (stem(KEEL) - STERN) * u, KEEL), "hull_red")
        for polygon in obj.data.polygons:
            if polygon.normal.z > 0:
                polygon.flip()
    # Bulwark, inside and out, with a cap rail
    for side in (-1, 1):
        for inset, mat in ((0.0, "hull_navy"), (0.14, "ship_white")):
            def place(u, v, s=side, i=inset):
                y = STERN + (stem(DECK) - i * 1.6 - STERN) * (1 - (1 - u) ** 1.35)
                return (s * max(0.0, breadth(y, DECK + v) - i), y, DECK + v * rail_height(y))
            obj = p.grid(64, 2, place, mat)
            if (side > 0) == (inset > 0):
                for polygon in obj.data.polygons:
                    polygon.flip()
        cap = []
        for i in range(41):
            y = STERN + (stem(DECK) - 0.1 - STERN) * (1 - (1 - i / 40) ** 1.35)
            cap.append((side * max(0.0, breadth(y, DECK) - 0.07), y, DECK + rail_height(y)))
        p.tube(cap, 0.1, "ship_white", sides=8)
        y = STERN + 1.4
        while y < 41:
            edge = breadth(y, DECK) - 0.14
            p.prism([(0, 0), (0.42, 0), (0.08, rail_height(y) - 0.1), (0, rail_height(y) - 0.1)], 0.05, (side * edge, y, DECK), "ship_white", rot=turn(z=180 if side > 0 else 0) @ turn(x=90))
            y += 2.0
        for y in range(-40, 22, 8):     # freeing ports and scuppers
            p.box((0.03, 1.5, 0.28), (side * (breadth(y, DECK) + 0.004), y, DECK + 0.22), "rubber_black", 0)
        # Rubbing strake, portholes, name
        for z, w in ((5.35, 0.16), (2.4, 0.12)):
            p.box((w, 60, 0.22), (side * (8.0 + w / 2 - 0.03), -9 if z > 3 else -8, z), "steel_dark", 0.03)
        for i in range(14):
            y = -28 + i * 3.4
            p.cylinder(0.24, 0.08, (side * 8.0, y, 4.1), "steel_worn", sides=20, rot=turn(y=90), bevel=0.02)
            p.cylinder(0.17, 0.09, (side * 8.0, y, 4.1), "window_lit" if i % 3 else "rubber_black", sides=16, rot=turn(y=90))
        p.text("MERIDIAN DEEPWORKS", 1.15, (side * 8.012, -14, 1.55), "lettering", RIGHT if side > 0 else LEFT, depth=0.01, spacing=1.25)
        p.text("RESOLUTE", 1.5, (side * 8.012, 13.5, 3.6), "lettering", RIGHT if side > 0 else LEFT, depth=0.01, spacing=1.1)
        for i in range(5):
            p.text(str(4 + i * 2), 0.32, (side * (breadth(-40, 0.8 + i * 0.7) + 0.01), -40, 0.9 + i * 0.7), "lettering", RIGHT if side > 0 else LEFT, depth=0.012)
        # Anchor in its pocket
        y = 38.2
        x = breadth(y, 4.2)
        lean = math.degrees(math.atan2(breadth(y - 1, 4.2) - breadth(y + 1, 4.2), 2))
        at = Matrix.Translation((side * x, y, 4.3)) @ turn(z=side * lean) @ turn(y=-side * 14)
        for size, offset, mat in (((0.3, 1.5, 1.7), (0, 0, 0), "steel_dark"), ((0.24, 0.24, 1.6), (0.24, 0, -0.1), "steel_worn"), ((0.3, 1.5, 0.3), (0.26, 0, -0.95), "steel_worn"), ((0.24, 0.26, 0.8), (0.3, 0.62, -0.62), "steel_worn"), ((0.24, 0.26, 0.8), (0.3, -0.62, -0.62), "steel_worn")):
            p.box(size, at @ Vector((side * offset[0], offset[1], offset[2])), mat, 0.05, rot=at.to_3x3().to_4x4())
    # Transom and the boat ramp
    for side in (-1, 1):
        obj = p.grid(4, 12, lambda u, v, s=side: (s * (SLOT + (breadth(STERN, KEEL + v * 10) - SLOT) * u), STERN, KEEL + v * 10), "hull_navy")
        for polygon in obj.data.polygons:
            if polygon.normal.y > 0:
                polygon.flip()
        p.box((0.3, SLOT_END - STERN, DECK - SILL + 1.6), (side * (SLOT + 0.13), (STERN + SLOT_END) / 2, (DECK + SILL - 1.0) / 2 + 0.31), "hull_navy", 0.03)
        p.box((0.34, SLOT_END - STERN + 0.1, 0.12), (side * (SLOT + 0.13), (STERN + SLOT_END) / 2, DECK + 0.6), "hazard_stripes", 0.02)
        p.box((0.12, 0.05, 3.4), (side * (SLOT + 0.5), STERN - 0.02, 3.6), "light_amber", 0)
        p.text("RESOLUTE", 0.62, (side * 5.2, STERN - 0.012, 4.6), "lettering", BACK, depth=0.01)
    p.box((SLOT * 2, 0.2, SILL - KEEL), (0, STERN + 0.1, (SILL + KEEL) / 2), "hull_red", 0.02)
    slope = math.atan2(DECK - SILL, SLOT_END - STERN)
    length = math.hypot(DECK - SILL, SLOT_END - STERN)
    ramp = Matrix.Translation((0, (STERN + SLOT_END) / 2, (DECK + SILL) / 2)) @ Matrix.Rotation(slope, 4, "X")
    p.box((SLOT * 2, length, 0.2), ramp @ Vector((0, 0, -0.1)), "deck_plate", 0, rot=Matrix.Rotation(slope, 4, "X"))
    for i in range(22):
        p.box((SLOT * 2 - 0.5, 0.06, 0.04), ramp @ Vector((0, -length / 2 + 0.4 + i * 0.6, 0.015)), "steel_worn", 0.01, rot=Matrix.Rotation(slope, 4, "X"), segments=1)
    for side in (-1, 1):
        p.box((0.16, length, 0.05), ramp @ Vector((side * (SLOT - 0.2), 0, 0.01)), "paint_orange", 0, rot=Matrix.Rotation(slope, 4, "X"))
    # Main deck
    def deck(u, v):
        y = SLOT_END + (stem(DECK) - 0.2 - SLOT_END) * (1 - (1 - v) ** 1.35)
        return ((u * 2 - 1) * max(0.02, breadth(y, DECK) - 0.08), y, DECK)
    p.grid(8, 40, deck, "ship_deck")
    for side in (-1, 1):
        obj = p.grid(3, 6, lambda u, v, s=side: (s * (SLOT + 0.2 + (breadth(STERN + v * 12, DECK) - SLOT - 0.28) * u), STERN + v * 12, DECK), "ship_deck")
        for polygon in obj.data.polygons:
            if polygon.normal.z < 0:
                polygon.flip()
        p.box((0.14, 56, 0.012), (side * 5.9, -6, DECK + 0.004), "paint_orange", 0)
        for y in range(-30, 22, 4):
            p.box((0.5, 0.5, 0.02), (side * 7.3, y, DECK + 0.008), "steel_worn", 0.004, segments=1)
    p.text("H", 3.0, (0, -27, DECK + 0.004), "lettering", turn(z=180), depth=0.003)
    # Solids: convex slices of the hull, then the bulwark
    p.solid_box((16, 56, 10), (0, -6, 1.0))
    stations = [22, 28, 33, 37, 40.5, 43.5, 45.6]
    for a, b in zip(stations, stations[1:]):
        points = []
        for y in (a, b):
            for z in (KEEL, -1.0, 2.5, DECK):
                w = breadth(min(y, stem(z) - 0.02), z)
                points += [(w, min(y, stem(z)), z), (-w, min(y, stem(z)), z)]
        p.solid_hull(points)
        for side in (-1, 1):
            wa, wb = breadth(a, DECK), breadth(b, DECK)
            p.solid_hull([(side * (w - i), y, DECK + h * 1.4 - 0.1) for y, w in ((a, wa), (b, wb)) for i in (0, 0.3) for h in (0, 1)])
    for side in (-1, 1):
        p.solid_box((8 - SLOT, 12, 10), (side * (8 + SLOT) / 2, -40, 1.0))
        p.solid_box((0.3, 68, 1.2), (side * 7.85, -12, DECK + 0.55))
    p.solid_hull([(s * SLOT, y, z) for s in (-1, 1) for y, z in ((STERN, SILL), (SLOT_END, DECK), (STERN, KEEL), (SLOT_END, KEEL))])
    p.finish(shade=0.8, smooth=32)


def railing_run(p, points, height=1.05, mat="ship_white"):
    points = [Vector(v) for v in points]
    for z in (height, height * 0.5):
        p.tube([v + Vector((0, 0, z)) for v in points], 0.024 if z == height else 0.016, mat, sides=8)
    for a, b in zip(points, points[1:]):
        count = max(1, round((b - a).length / 1.5))
        for i in range(count + 1):
            at = a.lerp(b, i / count)
            p.tube([at, at + Vector((0, 0, height))], 0.02, mat, sides=6)


def door(p, at, yaw):
    place = Matrix.Translation(at) @ turn(z=yaw)
    rot = turn(z=yaw)
    p.box((1.0, 0.1, 2.0), place @ Vector((0, 0.03, 1.05)), "steel_dark", 0.05, rot=rot)
    p.box((0.86, 0.1, 1.86), place @ Vector((0, 0.06, 1.05)), "ship_white", 0.12, rot=rot)
    p.cylinder(0.15, 0.04, place @ Vector((0, 0.12, 1.55)), "window_lit", sides=18, rot=rot @ turn(x=90))
    p.box((0.05, 0.08, 0.3), place @ Vector((0.32, 0.14, 1.0)), "paint_orange", 0.01, rot=rot)
    p.box((0.4, 0.12, 0.08), place @ Vector((0, 0.1, 2.25)), "light_amber", 0.02, rot=rot)


def ship_bridge():
    """13 x 12 m block, wheelhouse roof 9.4 m above its base. The front looks at the bow."""
    p = Piece("ship_bridge")
    tiers = [(13.0, 12.0, 0.0, 3.0, 0.0), (12.0, 10.0, 3.0, 2.8, -0.4), (12.6, 7.0, 5.8, 3.2, 0.6)]
    for i, (w, d, z, h, y) in enumerate(tiers):
        if i < 2:
            p.box((w, d, h), (0, y, z + h / 2), "ship_white", 0.12)
        p.box((w + 1.2 if i < 2 else w + 0.9, d + (1.0 if i < 2 else 1.2), 0.14), (0, y, z + h), "steel_dark", 0.03)
        p.box((w + 1.22 if i < 2 else w + 0.92, d + 1.02 if i < 2 else d + 1.22, 0.05), (0, y, z + h - 0.02), "paint_orange", 0.01, segments=1)
        p.box((w + 0.04, d + 0.04, 0.24), (0, y, z + 0.12), "steel_dark", 0.02)
    # Wheelhouse with a raked band of windows
    w, d, z, h, y = tiers[2]
    base, top = z + 1.15, z + 2.45
    p.box((w - 0.4, d - 0.4, h), (0, y, z + h / 2), "rubber_black", 0)
    p.box((w, d, 1.15), (0, y, z + 0.575), "ship_white", 0.06)
    p.box((w, d, h - 2.45), (0, y, z + (h + 2.45) / 2), "ship_white", 0.06)
    p.box((w - 0.2, d - 0.2, 1.3), (0, y, (base + top) / 2), "window_lit", 0)
    for i in range(10):
        x = -w / 2 + 0.12 + i * (w - 0.24) / 9
        for side in (-1, 1):
            p.box((0.16, 0.18, 1.34), (x, y + side * (d / 2 - 0.06), (base + top) / 2), "ship_white", 0.02)
    for i in range(6):
        yy = y - d / 2 + 0.12 + i * (d - 0.24) / 5
        for side in (-1, 1):
            p.box((0.18, 0.16, 1.34), (side * (w / 2 - 0.06), yy, (base + top) / 2), "ship_white", 0.02)
    p.box((w + 0.5, 0.5, 0.1), (0, y + d / 2 + 0.2, top + 0.12), "steel_dark", 0.02)
    # Lower windows and doors
    for z, count in ((1.75, 7), (4.5, 7)):
        for side in (-1, 1):
            tier = tiers[0] if z < 3 else tiers[1]
            for i in range(count):
                x = -tier[0] / 2 + 1.1 + i * (tier[0] - 2.2) / (count - 1)
                if side < 0 and i == 3 and z < 3:
                    continue
                if side > 0 and i == 3 and z < 3:
                    continue
                at = (x, tier[4] + side * (tier[1] / 2 + 0.01), z)
                p.box((0.78, 0.08, 0.66), at, "steel_dark", 0.08)
                p.box((0.62, 0.1, 0.5), at, "window_lit" if (i * 5 + int(z)) % 3 else "rubber_black", 0.05)
    door(p, (0, 6.0, 0.1), 0)
    door(p, (0, -6.0, 0.1), 180)
    door(p, (6.5, -2.6, 0.1), -90)
    door(p, (-6.5, 2.6, 0.1), 90)
    door(p, (6.0, -2.0, 3.1), -90)
    p.text("RESOLUTE", 0.95, (0, 4.62, 5.12), "steel_dark", FRONT, depth=0.02, spacing=1.2)
    p.box((5.6, 0.04, 0.1), (0, 4.62, 4.35), "paint_orange", 0)
    # Walkways
    railing_run(p, [(-6.9, 6.35, 3.05), (6.9, 6.35, 3.05), (6.9, -6.35, 3.05), (2.2, -6.35, 3.05)])
    railing_run(p, [(-2.2, -6.35, 3.05), (-6.9, -6.35, 3.05), (-6.9, 6.35, 3.05)])
    railing_run(p, [(-6.4, 4.6, 5.88), (-6.4, -5.7, 5.88), (6.4, -5.7, 5.88), (6.4, 4.6, 5.88)])
    railing_run(p, [(-6.4, 4.2, 9.08), (6.4, 4.2, 9.08), (6.4, -3.0, 9.08), (-6.4, -3.0, 9.08), (-6.4, 4.2, 9.08)])
    # Funnel aft with the company band
    p.box((2.6, 2.2, 4.4), (0, -3.6, 8.0), "ship_white", 0.35)
    p.box((2.66, 2.26, 1.0), (0, -3.6, 9.0), "paint_orange", 0.35)
    p.box((2.4, 2.0, 0.3), (0, -3.6, 10.3), "rubber_black", 0.2)
    for x in (-0.6, 0.6):
        p.cylinder(0.3, 0.9, (x, -3.6, 10.6), "steel_worn", sides=16, bevel=0.02)
    # Roof gear
    p.cylinder(0.65, 0.5, (-4.4, 0.4, 9.4), "steel_dark", sides=20, bevel=0.03)
    p.lathe([(0.7, 0.0), (0.95, 0.35), (0.85, 0.85), (0.45, 1.2), (0.0, 1.3)], (-4.4, 0.4, 9.6), "paint_white", 24)
    p.lathe([(0.4, 0.0), (0.55, 0.2), (0.45, 0.55), (0.0, 0.75)], (4.6, 1.6, 9.15), "paint_white", 20)
    p.box((2.4, 0.16, 0.18), (4.2, -1.4, 10.6), "paint_white", 0.04, rot=turn(z=25))
    p.cylinder(0.1, 1.5, (4.2, -1.4, 9.85), "steel_dark", sides=12)
    for x in (-2.2, 2.2):
        p.box((0.6, 0.3, 0.4), (x, 4.0, 9.5), "steel_dark", 0.04, rot=turn(x=-20))
        p.box((0.5, 0.04, 0.32), (x, 4.15, 9.46), "light_white", 0.01, rot=turn(x=-20))
    for i in range(5):
        p.tube([(5.5 - i * 0.3, -2.6, 9.1), (5.5 - i * 0.3, -2.6, 11.0 + (i % 3) * 0.8)], 0.015, "rubber_black", sides=5)
    # Lifebuoys, vents, pipes
    for x, y, yaw in ((3.4, 6.05, 0), (-3.4, 6.05, 0), (3.4, -6.05, 0), (-3.4, -6.05, 0)):
        ring = [(x + math.cos(i / 24 * TAU) * 0.32, y, 1.2 + math.sin(i / 24 * TAU) * 0.32) for i in range(24)]
        p.tube(ring, 0.07, "paint_orange", sides=8, closed=True)
    for y in (-4.2, 1.0):
        p.box((0.12, 1.4, 0.9), (6.52, y, 1.7), "steel_dark", 0.02)
        for i in range(7):
            p.box((0.06, 1.3, 0.05), (6.6, y, 1.32 + i * 0.12), "steel_galvanised", 0.008, rot=turn(y=-30), segments=1)
    p.pipe([(-6.6, -4, 0.1), (-6.6, -4, 2.7), (-6.6, 1, 2.7), (-6.6, 1, 2.95)], 0.07, "steel_galvanised", sides=10)
    # Outside stairs up the port side aft
    for level, (z0, z1, x) in enumerate(((0.0, 3.05, -1.1),)):
        a, b = Vector((-5.4, -7.6, z0)), Vector((-1.0, -7.6, z1))
        for i in range(14):
            at = a.lerp(b, (i + 0.5) / 14)
            p.box((0.34, 1.2, 0.04), (at.x, at.y, at.z + 0.1), "deck_plate", 0)
        for s in (-1, 1):
            p.bar(a + Vector((0, s * 0.62, 0)), b + Vector((0, s * 0.62, 0)), "steel_dark", (0.05, 0.24))
            railing_run(p, [a + Vector((0, s * 0.62, 0.1)), b + Vector((0, s * 0.62, 0.1))], 1.0)
    p.box((2.4, 1.5, 0.12), (0.2, -7.05, 3.0), "steel_dark", 0.02)
    p.solid_box((13.2, 12.2, 3.0), (0, 0, 1.5))
    p.solid_box((14.2, 13, 0.16), (0, 0, 3.0))
    p.solid_box((12, 10, 2.8), (0, -0.4, 4.4))
    p.solid_box((13.4, 11, 0.16), (0, -0.4, 5.8))
    p.solid_box((13.2, 7.8, 3.3), (0, 0.6, 7.4))
    p.solid_box((2.7, 2.4, 5), (0, -3.6, 8.3))
    tilt = math.degrees(math.atan2(3.05, 4.4))
    p.solid_box((5.4, 1.25, 0.12), (-3.2, -7.6, 1.55), turn(y=-tilt))
    p.solid_box((2.4, 1.5, 0.12), (0.2, -7.05, 3.02))
    p.finish(shade=0.7, extra={"children": [
        {"name": "DeckLightLeft", "light": "spot", "at": gd(-2.2, 4.4, 9.4), "turn": [-42, 0, 0], "angle": 48, "color": [0.85, 0.93, 1.0], "energy": 7, "reach": 34},
        {"name": "DeckLightRight", "light": "spot", "at": gd(2.2, -5.2, 6.4), "turn": [-28, 180, 0], "angle": 52, "color": [1.0, 0.82, 0.6], "energy": 6, "reach": 30}]})


def ship_mast():
    """17 m lattice mast. The platform is 5 x 5 m at 9 m, solid enough to stand on."""
    p = Piece("ship_mast")
    p.box((3.4, 3.4, 0.3), (0, 0, 0.15), "steel_dark", 0.05)

    def leg(sx, sy, z):
        t = z / 17
        r = 1.35 * (1 - t) + 0.28 * t
        return Vector((sx * r, sy * r, z))
    corners = [(1, 1), (-1, 1), (-1, -1), (1, -1)]
    levels = [0.3, 2.4, 4.5, 6.6, 8.8, 10.8, 12.6, 14.2, 15.6, 17]
    for sx, sy in corners:
        p.tube([leg(sx, sy, 0.2), leg(sx, sy, 17)], 0.085, "ship_white", sides=8)
    for a, b in zip(levels, levels[1:]):
        for (ax, ay), (bx, by) in zip(corners, corners[1:] + corners[:1]):
            p.tube([leg(ax, ay, a), leg(bx, by, b)], 0.04, "ship_white", sides=6)
            p.tube([leg(bx, by, a), leg(ax, ay, b)], 0.04, "ship_white", sides=6)
            p.tube([leg(ax, ay, b), leg(bx, by, b)], 0.045, "ship_white", sides=6)
    p.box((5, 5, 0.06), (0, 0, 8.97), "grating", 0)
    for s in (-1, 1):
        p.box((5, 0.12, 0.26), (0, s * 2.44, 8.88), "steel_dark", 0.02)
        p.box((0.12, 5, 0.26), (s * 2.44, 0, 8.88), "steel_dark", 0.02)
        p.beam((s * 1.0, -2.4, 8.82), (s * 1.0, 2.4, 8.82), "steel_dark", (0.14, 0.24), 0.014, 0.018)
        for sy in (-1, 1):
            p.bar((s * 1.1, sy * 1.1, 6.9), (s * 2.3, sy * 2.3, 8.75), "steel_dark", (0.12, 0.12))
    railing_run(p, [(-2.4, -2.4, 9.0), (2.4, -2.4, 9.0), (2.4, 2.4, 9.0), (-2.4, 2.4, 9.0), (-2.4, -2.4, 9.0)], mat="paint_orange")
    # Crosstree, radar, aerials, lamps
    for z, w in ((12.6, 4.4), (15.4, 3.0)):
        p.box((w, 0.16, 0.16), (0, 0, z), "ship_white", 0.03)
        for x in (-w / 2, -w / 4, w / 4, w / 2):
            p.tube([(x, 0, z), (x, 0, z + 1.5)], 0.022, "rubber_black", sides=6)
    p.cylinder(0.16, 0.5, (0, 0.9, 13.6), "steel_dark", sides=14)
    p.box((2.8, 0.2, 0.3), (0, 0.9, 13.98), "paint_white", 0.05)
    p.cylinder(0.05, 2.2, (0, 0, 18.0), "steel_galvanised", sides=8)
    for z in (17.2, 12.75):
        p.cylinder(0.12, 0.2, (0, 0.3 if z < 14 else 0, z), "light_red", sides=12, bevel=0.03)
    for i in range(24):      # ladder
        z = 0.6 + i * 0.34
        p.tube([(-0.22, 1.5 - z * 0.063, z), (0.22, 1.5 - z * 0.063, z)], 0.014, "steel_galvanised", sides=5)
    for s in (-1, 1):
        p.tube([(s * 0.23, 1.5, 0.3), (s * 0.23, 1.5 - 8.8 * 0.063, 9.0)], 0.02, "steel_galvanised", sides=6)
        p.pipe([(s * 0.5, -1.2, 0.3), (s * 0.4, -0.75, 8.8)], 0.05, "rubber_black", sides=8)
    p.solid_box((2.6, 2.6, 4.5), (0, 0, 2.25))
    p.solid_box((2.0, 2.0, 4.4), (0, 0, 6.6))
    p.solid_box((5, 5, 0.25), (0, 0, 8.88))
    for s in (-1, 1):
        p.solid_box((5, 0.1, 1.1), (0, s * 2.45, 9.55))
        p.solid_box((0.1, 5, 1.1), (s * 2.45, 0, 9.55))
    p.finish(shade=0.3)


def transmitter():
    """The Crown's relay, 3 m tall. Swap Intact for Broken when it is destroyed."""
    def cage(p, ruin):
        rng = random.Random(3)
        for i in range(6):
            if ruin and i in (1, 4):
                continue
            rot = turn(z=i * 60)
            bend = rng.uniform(8, 28) if ruin else 0
            for z, h, r in ((1.0, 0.9, 0.62), (1.95, 0.8, 0.56)):
                if ruin and rng.random() < 0.4:
                    continue
                tilt = rot @ turn(y=bend * rng.choice((-1, 1)))
                p.box((0.1, 0.52, h), rot @ Vector((r, 0, z)), "steel_dark", 0.03, rot=tilt)
                p.box((0.03, 0.34, h * 0.6), rot @ Vector((r + 0.06, 0, z)), "wreck_steel" if ruin else "paint_orange", 0.01, rot=tilt)
            p.bar(rot @ Vector((0.7, 0, 0.3)), rot @ Vector((0.5, 0, 1.5 if ruin and i % 2 else 2.6)), "steel_worn", (0.07, 0.07))

    p = Piece("transmitter_intact")
    p.cylinder(0.36, 1.9, (0, 0, 1.5), "beacon_glow", sides=24, caps=False)
    for z in (0.7, 1.5, 2.3):
        p.cylinder(0.44, 0.1, (0, 0, z), "steel_dark", sides=24, bevel=0.02)
    cage(p, False)
    p.lathe([(0.66, 2.45), (0.74, 2.55), (0.6, 2.78), (0.2, 2.9), (0.2, 3.0)], (0, 0, 0), "steel_dark", 24)
    for i in range(3):
        rot = turn(z=30 + i * 120)
        p.tube([rot @ Vector(v) for v in ((0.5, 0, 2.6), (0.95, 0, 2.9), (0.85, 0, 3.35), (0.3, 0, 3.5))], lambda t: 0.06 - 0.035 * t, "copper", sides=8)
        p.box((0.24, 0.2, 0.26), rot @ Vector((0.86, 0, 1.45)), "light_red", 0.03, rot=rot)
        p.box((0.3, 0.28, 0.34), rot @ Vector((0.78, 0, 1.45)), "steel_dark", 0.03, rot=rot)
    p.cylinder(0.1, 0.5, (0, 0, 3.2), "beacon_glow", sides=14)
    p.finish("none", shade=0.3, scene=False)

    p = Piece("transmitter_broken")
    cage(p, True)
    p.cylinder(0.4, 0.6, (0, 0, 0.6), "wreck_steel", sides=20, bevel=0.03)
    p.cylinder(0.2, 1.0, (0.06, 0.05, 1.2), "rubber_black", sides=10, rot=turn(x=12, y=8), top=0.1)
    p.lathe([(0.66, -0.15), (0.74, -0.05), (0.6, 0.18), (0.2, 0.3)], (0.75, 0.55, 0.62), "wreck_steel", 20, rot=turn(x=64, y=20))
    rng = random.Random(9)
    for i in range(9):
        a = rng.uniform(0, TAU)
        p.tube([(math.cos(a) * 0.3, math.sin(a) * 0.3, 0.8), (math.cos(a) * 0.5, math.sin(a) * 0.5, 1.5 + rng.random() * 0.5), (math.cos(a) * 0.8, math.sin(a) * 0.8, 1.0 + rng.random() * 0.5)], 0.018, "copper" if i % 3 else "rubber_black", sides=6)
    p.finish("none", shade=0.3, scene=False)

    p = Piece("transmitter")
    p.cylinder(0.95, 0.2, (0, 0, 0.1), "steel_dark", sides=28, bevel=0.04)
    p.cylinder(0.72, 0.16, (0, 0, 0.27), "hazard_stripes", sides=28, bevel=0.02)
    p.bolts([(math.cos(i / 10 * TAU) * 0.84, math.sin(i / 10 * TAU) * 0.84, 0.21) for i in range(10)], 0.035, "steel_galvanised", depth=0.05)
    p.solid_cylinder(0.85, 3.0, (0, 0, 1.5))
    p.finish(shade=0.2, extra={"children": [
        {"name": "Intact", "mesh": "transmitter_intact"}, {"name": "Broken", "mesh": "transmitter_broken", "visible": False},
        {"name": "Light", "light": "omni", "at": gd(0, 0, 1.7), "color": [1.0, 0.3, 0.08], "energy": 6, "reach": 16}]})


def winch():
    p = Piece("winch")
    p.box((2.6, 1.6, 0.16), (0, 0, 0.08), "steel_dark", 0.02)
    for x in (-0.95, 0.75):
        p.prism([(-0.6, 0), (0.6, 0), (0.45, 0.9), (0.15, 1.2), (-0.15, 1.2), (-0.45, 0.9)], 0.09, (x - 0.045, 0, 0.14), "paint_navy", 0.015, rot=turn(z=90) @ turn(x=90))
    p.cylinder(0.4, 1.6, (-0.1, 0, 0.82), "steel_worn", sides=28, rot=turn(y=90))
    for i in range(15):
        p.lathe([(0.4, -0.05), (0.455, 0), (0.4, 0.05)], (-0.8 + i * 0.1, 0, 0.82), "steel_galvanised", 24, rot=turn(y=90), caps=False)
    for x in (-0.88, 0.68):
        p.cylinder(0.62, 0.05, (x, 0, 0.82), "paint_orange", sides=32, rot=turn(y=90), bevel=0.012)
    p.cylinder(0.3, 0.7, (1.12, 0, 0.82), "paint_navy", sides=24, rot=turn(y=90), bevel=0.03)
    p.box((0.5, 0.7, 0.5), (1.05, 0, 0.42), "paint_navy", 0.03)
    p.box((0.3, 0.3, 0.9), (1.1, -0.6, 0.6), "paint_white", 0.03)
    for i in range(3):
        p.tube([(1.02 + i * 0.08, -0.6, 1.04), (1.02 + i * 0.08, -0.66, 1.24)], 0.012, "chrome", sides=6)
        p.cylinder(0.022, 0.05, (1.02 + i * 0.08, -0.665, 1.25), "paint_orange", sides=8)
    p.tube([(-0.3, 0.44, 0.9), (-0.3, 1.2, 0.5), (-0.3, 2.4, 0.03)], 0.022, "steel_galvanised", sides=6)
    p.solid_box((2.6, 1.5, 1.4), (0, 0, 0.7))
    p.finish(shade=0.35)


def bollard():
    p = Piece("bollard")
    p.box((1.5, 0.62, 0.06), (0, 0, 0.03), "steel_dark", 0.015)
    for x in (-0.42, 0.42):
        p.lathe([(0.17, 0.05), (0.15, 0.12), (0.15, 0.52), (0.21, 0.57), (0.21, 0.63), (0.12, 0.67)], (x, 0, 0), "paint_navy", 22)
        p.bolts([(x + a * 0.24, b * 0.24, 0.07) for a in (-1, 1) for b in (-1, 1)], 0.022, "steel_galvanised", depth=0.03)
    for i in range(5):
        path = []
        for j in range(33):
            a = j / 32 * TAU
            path.append((math.cos(a) * 0.61, math.sin(a) * (0.165 + 0.02 * (i % 2)), 0.16 + i * 0.05 + 0.02 * math.sin(a * 2)))
        p.tube(path[:-1], 0.026, "rope", sides=6, closed=True)
    p.solid_box((1.4, 0.45, 0.67), (0, 0, 0.33))
    p.finish(shade=0.15)


def hatch():
    """A cargo hatch, 5 x 4 m, 0.9 m high: cover on the mid deck."""
    p = Piece("hatch")
    p.box((5, 4, 0.7), (0, 0, 0.35), "paint_navy", 0.04)
    p.box((5.2, 4.2, 0.1), (0, 0, 0.68), "steel_dark", 0.03)
    for x in (-1.72, 0, 1.72):
        p.box((1.66, 4.0, 0.16), (x, 0, 0.82), "ship_deck", 0.04)
        for y in (-1.2, 0, 1.2):
            p.box((1.5, 0.1, 0.05), (x, y, 0.91), "steel_dark", 0.01, segments=1)
        for y in (-1.98, 1.98):
            p.box((0.2, 0.14, 0.2), (x, y, 0.8), "paint_orange", 0.02)
    for x in (-1.9, -0.65, 0.65, 1.9):
        for s in (-1, 1):
            p.prism([(0, 0), (0.16, 0), (0.02, 0.62)], 0.05, (x, s * 2.0, 0), "steel_dark", rot=turn(z=90 * s) @ turn(x=90))
    p.box((5.02, 0.02, 0.16), (0, 2.0, 0.2), "hazard_stripes", 0)
    p.box((5.02, 0.02, 0.16), (0, -2.0, 0.2), "hazard_stripes", 0)
    p.solid_box((5.1, 4.1, 0.9), (0, 0, 0.45))
    p.finish(shade=0.3)


def ship_crane():
    """Pedestal crane for the aft deck; the folded boom reaches 9 m to the front."""
    p = Piece("ship_crane")
    p.lathe([(1.0, 0), (1.0, 0.12), (0.72, 0.25), (0.65, 3.2), (0.85, 3.3), (0.85, 3.55)], (0, 0, 0), "paint_navy", 32)
    for i in range(12):
        rot = turn(z=i * 30)
        p.cylinder(0.05, 0.1, rot @ Vector((0.87, 0, 0.15)), "steel_galvanised", sides=6)
    p.box((1.8, 2.2, 0.3), (0, -0.2, 3.7), "steel_dark", 0.04)
    p.box((1.0, 1.4, 1.5), (-0.85, 0.2, 4.6), "paint_white", 0.08)
    p.box((0.9, 0.06, 0.9), (-0.85, 0.9, 4.8), "rubber_black", 0.03)
    for s in (-1, 1):
        p.prism([(-0.8, 0), (0.7, 0), (0.3, 2.0), (-0.1, 2.0)], 0.12, (0.45 + s * 0.35 - 0.06, 0, 3.8), "paint_orange", 0.02, rot=turn(z=90) @ turn(x=90))
    a, b, c = Vector((0.45, 0.1, 5.6)), Vector((0.45, 5.2, 7.4)), Vector((0.45, 9.0, 6.0))
    p.bar(a, b, "paint_orange", (0.5, 0.62), 0.04)
    p.bar(b, c, "paint_orange", (0.38, 0.46), 0.04)
    p.cylinder(0.26, 0.7, b, "steel_dark", sides=20, rot=turn(y=90), bevel=0.02)
    p.tube([(0.45, 0.6, 4.3), (0.45, 2.7, 6.3)], 0.15, "steel_dark", sides=14)
    p.tube([(0.45, 2.0, 5.6), (0.45, 3.2, 6.5)], 0.09, "chrome", sides=12)
    p.tube([(0.45, 8.9, 5.9), (0.45, 8.9, 3.6)], 0.018, "steel_galvanised", sides=6)
    p.box((0.22, 0.3, 0.42), (0.45, 8.9, 3.4), "hazard_stripes", 0.03)
    hook = [(0.45, 8.9 + math.sin(t) * 0.13, 3.06 - math.cos(t) * 0.13) for t in [i * 0.4 - 0.4 for i in range(11)]]
    p.tube(hook, 0.032, "steel_worn", sides=8)
    p.box((1.2, 0.8, 0.9), (0.4, -1.2, 4.3), "steel_worn", 0.06)
    p.solid_cylinder(0.85, 3.6, (0, 0, 1.8))
    p.solid_box((2.4, 2.8, 2.2), (0, -0.2, 4.7))
    p.finish(shade=0.4)


def lifeboat():
    """An enclosed 6 m lifeboat on its davits. It hangs over the front (put that side outboard)."""
    p = Piece("lifeboat")

    def body(u, v):
        x = (u * 2 - 1) * 3.0
        w = 1.15 * max(0.0, 1 - abs(x / 3.0) ** 3.2)
        a = v * TAU
        height = 0.95 if math.sin(a) < 0 else 1.05
        return (x, 0.9 + math.cos(a) * w, 2.3 + math.sin(a) * height * (1 - abs(x / 3.0) ** 4 * 0.6))
    obj = p.grid(24, 24, body, "paint_orange")
    if obj.data.polygons[300].normal.dot(obj.data.polygons[300].center - Vector((0, 0.9, 2.3))) < 0:
        for polygon in obj.data.polygons:
            polygon.flip()
    p.box((5.0, 2.42, 0.12), (0, 0.9, 2.3), "rubber_black", 0.05)
    p.box((1.5, 1.2, 0.6), (-0.9, 0.9, 3.5), "paint_orange", 0.15)
    p.box((1.56, 0.9, 0.24), (-0.9, 0.9, 3.55), "rubber_black", 0.04)
    p.text("R-01", 0.4, (1.0, 2.0, 2.75), "lettering", turn(x=-22) @ FRONT, depth=0.01)
    for x in (-1.9, 1.9):
        p.pipe([(x, -0.9, 0.1), (x, -0.9, 3.6), (x, 0.9, 4.4), (x, 1.05, 4.2)], 0.12, "steel_dark", sides=12, bend=0.7)
        p.bar((x, -0.2, 0.1), (x, -0.9, 2.2), "steel_dark", (0.14, 0.14))
        p.box((0.5, 1.4, 0.1), (x, -0.5, 0.05), "steel_dark", 0.02)
        p.tube([(x, 0.98, 4.3), (x, 0.95, 3.1)], 0.02, "steel_galvanised", sides=6)
        p.box((0.3, 1.0, 0.14), (x, 0.5, 1.3), "steel_dark", 0.03)
        p.bar((x, -0.85, 1.0), (x, 0.7, 1.25), "steel_dark", (0.12, 0.14))
    p.solid_box((6, 2.3, 2.3), (0, 0.9, 2.4))
    for x in (-1.9, 1.9):
        p.solid_box((0.3, 0.8, 3.6), (x, -0.7, 1.8))
    p.finish(shade=0.4, smooth=50)


def ship_bow_wreck():
    """The last 30 m of the bow, torn off and rotting. Same axes as the hull; origin at the keel under the break."""
    p = Piece("ship_bow_wreck")
    start = 14.0

    def torn(z, side):
        return 2.6 * noise.noise((z * 0.45, side * 3.1, 1.0)) + 1.3 * noise.noise((z * 1.7, side * 5.0, 7.0)) + (z - 1) * 0.25
    for z0, z1, rows in ((KEEL, -1.0, 6), (-1.0, DECK, 12)):
        shell(p, z0, z1, "wreck_steel", rows, start=start, columns=40, torn=torn)
        shell(p, z0, z1, "wreck_steel", rows, start=start + 0.3, columns=40, inset=0.18, flip=True, torn=torn)
    for z, mat, back in ((DECK - 0.02, "wreck_steel", 1.0), (1.6, "wreck_steel", 3.0), (KEEL + 0.12, "wreck_steel", 0.0)):
        for flip in (False, True):
            def deck(u, v, zz=z, b=back):
                first = start + b + 2.2 * noise.noise((u * 6.0, zz, 3.0)) + 1.0 * noise.noise((u * 19.0, zz, 9.0))
                y = first + (stem(zz) - 0.4 - first) * (1 - (1 - v) ** 1.35)
                sag = max(0.0, 1 - (y - first) / 5) ** 2 * 1.1 if zz > 0 else 0
                return ((u * 2 - 1) * max(0.02, breadth(y, zz) - 0.15), y, zz - sag - (0.12 if flip else 0))
            obj = p.grid(24, 24, deck, mat)
            if flip:
                for polygon in obj.data.polygons:
                    polygon.flip()
    # Frames showing at the break
    for i in range(6):
        y = start + 1.6 + i * 2.6
        for side in (-1, 1):
            path = [(side * max(0.05, breadth(y, z) - 0.32), y, z) for z in [KEEL + 0.3 + j * 0.95 for j in range(11)]]
            path = path[:rng_cut(i, side)]
            for a, b in zip(path, path[1:]):
                p.bar(a, b, "wreck_steel", (0.10, 0.34), 0)
    for side in (-1, 1):
        def place(u, v, s=side):
            y = start + 5 + (stem(DECK) - start - 5) * (1 - (1 - u) ** 1.35)
            gone = 0.35 + 0.65 * min(1, max(0, noise.noise((y * 0.5, s, 2.0)) + 0.8))
            return (s * max(0.0, breadth(y, DECK)), y, DECK + v * rail_height(y) * gone)
        obj = p.grid(32, 2, place, "wreck_steel", 0.08)
        p.text("RESOLUTE", 1.5, (side * 8.03, 19.4, 3.9), "lettering", RIGHT if side > 0 else LEFT, depth=0.02, spacing=1.1)
        p.tube([(side * 3, 24, DECK), (side * 5.2, 20, DECK + 0.3), (side * 7.6, 17, DECK + 1.0), (side * 8.5, 14, 2.0)], 0.06, "wreck_steel", sides=6)
    p.box((2.2, 1.6, 1.2), (0, 34, DECK + 0.6), "wreck_steel", 0.1)
    p.cylinder(0.5, 2.6, (0, 34, DECK + 0.9), "wreck_steel", sides=16, rot=turn(y=90))
    stations = [17, 24, 30, 35, 39, 43, 45.6]
    for a, b in zip(stations, stations[1:]):
        points = []
        for y in (a, b):
            for z in (KEEL, -1.0, 2.5, DECK):
                w = breadth(min(y, stem(z) - 0.02), z)
                points += [(w, min(y, stem(z)), z), (-w, min(y, stem(z)), z)]
        p.solid_hull(points)
    for part in p.parts + p.solids:
        part.data.transform(Matrix.Translation((0, -30, 4)))
    p.finish(shade=1.6, smooth=40, extra={"surface": "metal"})


def rng_cut(i, side):
    return {0: 5, 1: 8}.get(i, 11) + (1 if side > 0 and i < 2 else 0)


k.reset()
for make in (ship_hull, ship_bridge, ship_mast, transmitter, winch, bollard, hatch, ship_crane, lifeboat, ship_bow_wreck):
    make()
k.export("industrial", "ship")
