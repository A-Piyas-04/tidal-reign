"""The Sovereign: a 26 m winged leviathan wearing the Crown. blender -b --python build_sovereign.py -- out.glb"""

import math
import os
import sys

import bpy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from shapes import Builder, export, material, reset

reset()
SKIN = material("Skin", (0.04, 0.09, 0.14), 0.0, 0.45)
HARD = material("Hard", (0.62, 0.60, 0.52), 0.0, 0.4)
EYE = material("Eye", (0.02, 0.05, 0.08), 0.0, 0.05, (0.4, 0.9, 1.0), 6.0)
STEEL = material("Steel", (0.10, 0.105, 0.115), 0.9, 0.42)
HAZARD = material("Hazard", (0.62, 0.17, 0.05), 0.5, 0.5)
CORE = material("Core", (0.1, 0.02, 0.0), 0.0, 0.3, (1.0, 0.36, 0.08), 9.0)


def runes(along, angle):
    """Long living lines down the flank and the throat pleats."""
    up = math.sin(angle)
    glow = 0.0
    for height, width, dash in ((0.30, 16, 23), (0.02, 20, 31), (0.58, 22, 17)):
        line = max(0.0, 1 - abs(up - height - 0.05 * math.sin(along * 22)) * width)
        glow = max(glow, line * (1.0 if (along * dash) % 1.0 < 0.78 else 0.0))
    return glow if 0.12 < along < 0.93 else 0.0


def surface(along, angle, x, z):
    up = math.sin(angle)
    spine = 1 + 0.10 * max(0.0, up) ** 10 * (0.5 + 0.5 * math.sin(along * 150)) * (1 if 0.2 < along < 0.9 else 0)
    pleats = 1 + (0.028 * math.sin(angle * 30) if up < -0.15 and along < 0.55 else 0.0)
    return x * pleats, z * spine * pleats


body = Builder("Body")
body.loft([
    (9.2, 0.55, 0.35, 0.22, 0.08, 2.2), (8.6, 0.60, 1.25, 0.62, 0.16, 2.6), (7.4, 0.68, 2.05, 1.12, 0.28, 2.7), (5.8, 0.70, 2.50, 1.62, 0.62, 2.6),
    (3.8, 0.55, 2.75, 1.95, 1.75, 2.4), (1.2, 0.35, 2.80, 2.00, 2.15, 2.3), (-1.8, 0.20, 2.35, 1.70, 1.80, 2.2), (-4.8, 0.10, 1.60, 1.25, 1.25, 2.1),
    (-8.0, 0.05, 0.92, 0.82, 0.75, 2.0), (-11.2, 0.05, 0.48, 0.48, 0.42, 2.0), (-14.0, 0.08, 0.22, 0.24, 0.20, 2.0), (-15.0, 0.08, 0.06, 0.08, 0.07, 2.0),
], 150, 72, runes, detail=surface)
# Manta wings.
body.fin([((2.3, 4.2, 0.1), (2.0, -3.6, 0.0)), ((4.6, 3.7, 0.25), (3.9, -2.8, 0.1)), ((7.2, 2.1, 0.35), (6.2, -2.2, 0.2)), ((9.6, -0.4, 0.25), (8.6, -2.4, 0.2)),
          ((11.4, -3.3, 0.0), (11.1, -3.8, 0.0))], 0.95, 44, 26, 1.0, mirror=True, thin_tip=0.05)
# Hind fins, dorsal crest and flukes.
body.fin([((0.9, -6.6, 0.0), (0.7, -8.6, 0.0)), ((2.1, -7.6, -0.2), (1.7, -8.9, -0.2)), ((3.3, -9.2, -0.45), (3.1, -9.6, -0.45))], 0.24, 14, 12, 0.8, mirror=True)
body.fin([((0, 1.0, 1.9), (0, -3.6, 1.6)), ((0, -0.8, 3.1), (0, -3.9, 2.6)), ((0, -2.6, 4.0), (0, -4.3, 3.6)), ((0, -4.4, 4.6), (0, -4.8, 4.5))], 0.36, 20, 14, 0.8)
body.fin([((0.1, -13.2, 0.08), (0.1, -15.0, 0.08)), ((1.5, -14.0, 0.12), (1.2, -15.5, 0.10)), ((3.0, -15.4, 0.2), (2.6, -16.2, 0.16)), ((4.2, -17.4, 0.3), (4.1, -17.5, 0.3))],
         0.26, 18, 12, 0.9, mirror=True)
# Horn-like head fins of a manta.
body.fin([((1.35, 8.5, 0.55), (1.75, 7.3, 0.45)), ((1.75, 9.6, 0.25), (2.05, 8.5, 0.15)), ((1.80, 10.6, -0.15), (1.95, 10.1, -0.2))], 0.32, 12, 10, 0.7, mirror=True)
for side in (1, -1):
    body.ball((2.18 * side, 6.7, 0.98), 0.24, (1, 0, 0, 1), 2, (0.7, 1.3, 0.85))
    body.ball((2.36 * side, 5.95, 1.02), 0.13, (1, 0, 0, 1), 2, (0.7, 1.3, 0.85))
    for i in range(20):
        t = i / 19
        y = 8.85 - t * 3.6
        x = (0.55 + 1.65 * math.sin(min(t * 1.2, 1) * math.pi / 2)) * side
        body.cone((x, y, 0.46), (x * 0.96, y - 0.06, -0.02 - 0.2 * (i % 3 == 0)), 0.095, 8)
body.build([SKIN, HARD, EYE])

jaw = Builder("Jaw")
jaw.loft([(8.75, 0.22, 0.30, 0.05, 0.10, 2.2), (8.1, 0.16, 1.15, 0.07, 0.30, 2.5), (6.8, 0.05, 1.90, 0.08, 0.62, 2.6), (5.2, -0.10, 2.30, 0.20, 1.05, 2.5),
          (3.8, -0.30, 2.25, 0.45, 1.25, 2.3), (3.0, -0.35, 1.5, 0.3, 0.9, 2.0)], 44, 56, lambda a, g: max(0.0, 1 - abs(math.sin(g) + 0.45) * 14) if 0.1 < a < 0.9 else 0.0,
         detail=lambda a, g, x, z: (x, z * (1 + (0.04 * math.sin(g * 26) if math.sin(g) < 0 else 0))))
for side in (1, -1):
    for i in range(16):
        t = i / 15
        y = 8.35 - t * 2.9
        x = (0.5 + 1.45 * math.sin(min(t * 1.2, 1) * math.pi / 2)) * side
        jaw.cone((x, y, 0.2), (x * 0.96, y - 0.05, 0.58 + 0.16 * (i % 3 == 1)), 0.085, 8)
jaw.build([SKIN, HARD, EYE], (0, 3.8, 0.0))


def box(size, location, rotation=(0, 0, 0), skin=STEEL, bevel=0.05):
    bpy.ops.mesh.primitive_cube_add(size=1, location=location, rotation=rotation)
    made = bpy.context.object
    made.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    modifier = made.modifiers.new("Bevel", "BEVEL")
    modifier.width, modifier.segments = bevel, 2
    made.data.materials.append(skin)
    return made


def tube(radius, length, location, rotation=(0, 0, 0), skin=STEEL, sides=20, top=None):
    bpy.ops.mesh.primitive_cone_add(vertices=sides, radius1=radius, radius2=radius if top is None else top, depth=length, location=location, rotation=rotation)
    made = bpy.context.object
    modifier = made.modifiers.new("Bevel", "BEVEL")
    modifier.width, modifier.segments = min(radius, length) * 0.12, 2
    made.data.materials.append(skin)
    return made


def join(name, parts, origin):
    bpy.ops.object.select_all(action="DESELECT")
    for part in parts:
        part.select_set(True)
        bpy.context.view_layer.objects.active = part
        for modifier in list(part.modifiers):
            bpy.ops.object.modifier_apply(modifier=modifier.name)
    bpy.ops.object.join()
    made = bpy.context.object
    made.name = made.data.name = name
    bpy.context.scene.cursor.location = origin
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(40))
    return made


# The Crown: a riveted collar bolted round the skull, with three pylons.
parts = []
for i in range(26):
    a = math.pi * (i / 25)
    x, z = math.cos(a) * 2.72, 0.75 + math.sin(a) * 1.85
    parts.append(box((0.62, 1.7, 0.30), (x, 5.2, z), (0, math.pi / 2 - a, 0)))
    if i % 3 == 1:
        parts.append(box((0.5, 0.34, 0.12), (math.cos(a) * 2.88, 5.75, 0.75 + math.sin(a) * 2.01), (0, math.pi / 2 - a, 0), HAZARD, 0.02))
        for dy in (-0.62, 0.62):
            parts.append(tube(0.09, 0.2, (math.cos(a) * 2.92, 5.2 + dy, 0.75 + math.sin(a) * 2.05), (0, math.pi / 2 - a, 0), STEEL, 8))
for y in (6.6, 3.7):
    for side in (1, -1):
        parts.append(box((0.34, 2.0, 0.22), (1.35 * side, y, 2.32 + (0.05 if y < 5 else -0.12)), (0.10 if y > 5 else -0.05, 0.45 * side, 0)))
for side in (1, -1):
    parts.append(box((0.42, 1.9, 1.0), (2.72 * side, 5.2, 0.35)))
    parts.append(tube(0.13, 3.4, (2.75 * side, 3.6, 0.7), (math.pi / 2 - 0.1, 0, 0.12 * side), STEEL, 10))
join("Crown", parts, (0, 5.2, 0.75))
for number, (x, lean) in enumerate(((0.0, 0.0), (1.55, 0.5), (-1.55, -0.5)), 1):
    base = (x, 5.2, 2.55 - abs(x) * 0.27)
    def up(d):
        return (x + math.sin(lean) * d, 5.2, base[2] + math.cos(lean) * d)
    turn = (0, lean, 0)
    pieces = [tube(0.52, 0.5, up(0.2), turn), tube(0.30, 2.3, up(1.35), turn, STEEL, 16, 0.2)]
    pieces += [tube(0.46 - i * 0.05, 0.16, up(0.75 + i * 0.42), turn, HAZARD if i % 2 else STEEL) for i in range(4)]
    pieces += [tube(0.24, 0.9, up(2.75), turn, CORE, 16, 0.16)]
    for k in range(3):
        a = math.tau * k / 3
        off = (math.cos(a) * 0.32, math.sin(a) * 0.32)
        tip = up(2.8)
        pieces.append(box((0.1, 0.1, 1.2), (tip[0] + off[0] * math.cos(lean), tip[1] + off[1], tip[2] - off[0] * math.sin(lean)), turn, STEEL, 0.02))
    join("Pylon%d" % number, pieces, base)
export(sys.argv[-1])
