"""Blender: facility modules of the industrial kit, on a 4 m grid.

    blender -b --python build_facility.py

Blender +y is the front and becomes -z in Godot. Walls are 0.4 m thick and centred
on y = 0; their dressed side is the front, and the back is plainer but finished.
"""
import math
import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mathutils import Matrix, Vector
import kitlib as k
from kitlib import Piece, TAU, turn
from industrial_shared import FRONT, BACK, gd


# --- Shared wall dressing ---

def skirting(p, x0, x1, side=1, y=0.2):
    w, c = x1 - x0, (x0 + x1) / 2
    p.box((w, 0.05, 0.3), (c, side * (y + 0.02), 0.15), "steel_dark", 0.01)
    p.box((w, 0.03, 0.05), (c, side * (y + 0.045), 0.33), "paint_orange", 0.006, segments=1)


def cornice(p, x0, x1, side=1, y=0.2):
    w, c = x1 - x0, (x0 + x1) / 2
    p.box((w, 0.16, 0.26), (c, side * (y + 0.02), 3.87), "steel_dark", 0.012)
    p.pipe([(x0, side * (y + 0.17), 3.62), (x1, side * (y + 0.17), 3.62)], 0.045, "steel_galvanised", sides=10)
    p.pipe([(x0, side * (y + 0.12), 3.50), (x1, side * (y + 0.12), 3.50)], 0.02, "rubber_black", sides=8)
    for x in (x0 + 0.4, x1 - 0.4):
        p.box((0.05, 0.22, 0.18), (x, side * (y + 0.09), 3.6), "steel_dark", 0.005, segments=1)


def panels(p, x0, x1, z0, z1, columns, rows, side=1, y=0.2, mat="panel_white", gap=0.025, thick=0.035):
    """A field of bevelled panels with shadow gaps and corner screws."""
    w, h = (x1 - x0) / columns, (z1 - z0) / rows
    for c in range(columns):
        for r in range(rows):
            x, z = x0 + (c + 0.5) * w, z0 + (r + 0.5) * h
            p.box((w - gap, thick, h - gap), (x, side * (y + thick / 2), z), mat, 0.012)
            for a in (-1, 1):
                for b in (-1, 1):
                    p.cylinder(0.012, 0.008, (x + a * (w / 2 - 0.07), side * (y + thick + 0.002), z + b * (h / 2 - 0.07)), "steel_dark", sides=6, rot=turn(x=90))


def wall_core(p, x0=-2.0, x1=2.0):
    p.box((x1 - x0, 0.4, 4.0), ((x0 + x1) / 2, 0, 2.0), "panel_dark", 0)


def wall_face(p, side):
    """The standard dressing: dark ribs, a lower and an upper panel row."""
    skirting(p, -2, 2, side)
    cornice(p, -2, 2, side)
    panels(p, -1.9, 1.9, 0.38, 1.28, 2, 1, side)
    p.box((4.0, 0.07, 0.12), (0, side * 0.225, 1.37), "steel_dark", 0.012)
    p.box((3.8, 0.012, 0.025), (0, side * 0.262, 1.37), "light_cyan", 0)
    panels(p, -1.9, 1.9, 1.46, 3.4, 3, 1, side)
    for x in (-1.96, 1.96):
        p.box((0.08, 0.13, 3.4), (x, side * 0.22, 2.0), "steel_dark", 0.012)


def wall_4x4():
    p = Piece("wall_4x4")
    wall_core(p)
    wall_face(p, 1)
    wall_face(p, -1)
    p.box((0.52, 0.04, 0.34), (1.27, 0.25, 2.7), "steel_dark", 0.01)
    for i in range(6):
        p.box((0.44, 0.03, 0.014), (1.27, 0.275, 2.57 + i * 0.05), "rubber_black", 0)
    p.text("B2", 0.34, (-1.27, 0.237, 2.72), "steel_dark", FRONT, depth=0.003)
    p.solid_box((4, 0.5, 4), (0, 0, 2))
    p.finish(shade=0.35)


def wall_4x4_pipes():
    p = Piece("wall_4x4_pipes")
    wall_core(p)
    wall_face(p, -1)
    skirting(p, -2, 2)
    p.box((4.0, 0.1, 0.3), (0, 0.22, 3.85), "steel_dark", 0.012)
    panels(p, -1.9, 1.9, 0.38, 3.65, 4, 2, 1, mat="panel_dark")
    p.pipe([(-2, 0.48, 2.95), (2, 0.48, 2.95)], 0.17, "paint_teal", sides=20, flanges=(0.5, 3.5))
    p.pipe([(-2, 0.42, 2.45), (-0.55, 0.42, 2.45), (-0.55, 0.42, 0.75), (2, 0.42, 0.75)], 0.11, "steel_galvanised", sides=16, bend=0.3, flanges=(0.4, 2.4, 4.0))
    p.pipe([(2, 0.40, 2.35), (0.55, 0.40, 2.35), (0.55, 0.40, 0.0)], 0.075, "copper", sides=14, bend=0.22, flanges=(0.5, 2.5))
    p.pipe([(1.2, 0.48, 2.95), (1.2, 0.48, 1.6), (1.2, 0.2, 1.6)], 0.055, "paint_orange", sides=12, bend=0.14, flanges=(0.45,))
    for i, z in enumerate((2.02, 1.94, 1.86)):
        p.pipe([(-2, 0.3, z), (2, 0.3, z)], 0.022, "rubber_black", sides=8)
    for x in (-1.6, 0.05, 1.7):
        p.box((0.09, 0.12, 3.3), (x, 0.27, 2.0), "steel_dark", 0.01)
        p.box((0.12, 0.09, 0.44), (x, 0.36, 2.95), "steel_dark", 0.008)
    # A gate valve and a gauge on the big line
    ring = [(0.05 + math.cos(i / 24 * TAU) * 0.17, 0.80, 2.95 + math.sin(i / 24 * TAU) * 0.17) for i in range(24)]
    p.tube(ring, 0.018, "paint_orange", sides=8, closed=True)
    p.bar((-0.11, 0.8, 2.95), (0.21, 0.8, 2.95), "paint_orange", (0.025, 0.02))
    p.bar((0.05, 0.8, 2.79), (0.05, 0.8, 3.11), "paint_orange", (0.025, 0.02))
    p.cylinder(0.028, 0.22, (0.05, 0.7, 2.95), "chrome", sides=10, rot=turn(x=90))
    p.cylinder(0.21, 0.24, (0.05, 0.48, 2.95), "steel_dark", sides=20, rot=turn(y=90), bevel=0.02)
    p.cylinder(0.09, 0.05, (-0.55, 0.56, 1.65), "steel_dark", sides=20, rot=turn(x=90), bevel=0.008)
    p.cylinder(0.075, 0.056, (-0.55, 0.562, 1.65), "lettering", sides=20, rot=turn(x=90))
    p.bar((-0.55, 0.594, 1.65), (-0.51, 0.594, 1.70), "paint_orange", (0.008, 0.004), 0)
    p.text("SEAWATER", 0.09, (-1.0, 0.655, 2.95), "lettering", FRONT, depth=0.003)
    p.solid_box((4, 0.6, 4), (0, 0.05, 2))
    p.finish(shade=0.4)


def wall_4x4_window():
    p = Piece("wall_4x4_window")
    x, z0, z1 = 1.45, 1.15, 3.15
    p.box((4, 0.4, z0), (0, 0, z0 / 2), "panel_dark", 0)
    p.box((4, 0.4, 4 - z1), (0, 0, (4 + z1) / 2), "panel_dark", 0)
    for s in (-1, 1):
        p.box((2 - x, 0.4, z1 - z0), (s * (2 + x) / 2, 0, (z0 + z1) / 2), "panel_dark", 0)
    corner = 0.3
    outline = lambda w, h: [(-w + corner, -h), (w - corner, -h), (w, -h + corner), (w, h - corner), (w - corner, h), (-w + corner, h), (-w, h - corner), (-w, -h + corner)]
    middle = (z0 + z1) / 2
    path = [(a, 0, middle + b) for a, b in outline(x + 0.02, (z1 - z0) / 2 + 0.02)]
    for side in (-1, 1):
        skirting(p, -2, 2, side)
        cornice(p, -2, 2, side)
        panels(p, -1.9, 1.9, 0.38, z0 - 0.1, 3, 1, side)
        p.box((3.8, 0.035, 0.2), (0, side * 0.218, 3.32), "panel_white", 0.01)
        for s in (-1, 1):
            p.box((0.36, 0.035, 2.0), (s * 1.74, side * 0.218, middle), "panel_white", 0.01)
        frame = [Vector((v[0], side * 0.22, v[2])) for v in path]
        for a, b in zip(frame, frame[1:] + frame[:1]):
            p.bar(a, b, "steel_dark", (0.1, 0.13), 0.012)
        for v in frame:
            p.cylinder(0.07, 0.12, v, "steel_dark", sides=10, rot=turn(x=90), bevel=0.01)
        for i in range(8):
            a, b = frame[i], frame[(i + 1) % 8]
            for t in (0.25, 0.75) if (a - b).length > 1 else (0.5,):
                p.cylinder(0.022, 0.03, a.lerp(b, t) + Vector((0, side * 0.06, 0)), "steel_galvanised", sides=6, rot=turn(x=90))
        p.box((2.4, 0.02, 0.03), (0, side * 0.29, z0 - 0.06), "light_cyan", 0)
    p.box((0.09, 0.14, z1 - z0), (0, 0, middle), "steel_dark", 0.015)
    p.box((x * 2, 0.05, z1 - z0), (0, 0, middle), "glass", 0)
    p.solid_box((4, 0.5, 4), (0, 0, 2))
    p.finish(shade=0.35)


def wall_corner():
    """Fills the 0.4 m square where two walls meet, with a round pilaster and a light strip."""
    p = Piece("wall_corner")
    p.box((0.62, 0.62, 4), (0, 0, 2), "steel_dark", 0.06)
    for z, h in ((0.16, 0.32), (3.86, 0.28), (1.37, 0.14)):
        p.box((0.7, 0.7, h), (0, 0, z), "steel_dark", 0.05)
    p.box((0.72, 0.72, 0.05), (0, 0, 0.34), "paint_orange", 0.04)
    for r in range(4):
        rot = turn(z=r * 90)
        p.box((0.4, 0.02, 1.9), rot @ Vector((0, 0.315, 2.42)), "panel_white", 0.008, rot=rot)
        p.box((0.05, 0.02, 1.5), rot @ Vector((0, 0.33, 2.42)), "light_white", 0, rot=rot)
    p.solid_box((0.66, 0.66, 4), (0, 0, 2))
    p.finish(shade=0.25)


# --- Floors and ceiling ---

def floor_4x4():
    p = Piece("floor_4x4")
    p.box((4, 4, 0.2), (0, 0, -0.13), "steel_dark", 0)
    for x in (-1, 1):
        for y in (-1, 1):
            p.box((1.975, 1.975, 0.05), (x, y, -0.025), "floor_rubber", 0.01)
    p.box((0.5, 0.5, 0.05), (1.4, -1.4, -0.018), "steel_galvanised", 0.012)
    p.cylinder(0.045, 0.02, (1.4, -1.28, 0.006), "steel_dark", sides=14)
    p.solid_box((4, 4, 0.24), (0, 0, -0.12))
    p.finish(shade=0.2)


def floor_4x4_grate():
    p = Piece("floor_4x4_grate")
    p.box((4, 4, 0.05), (0, 0, -0.62), "panel_dark", 0)
    for s in (-1, 1):
        p.box((4, 0.36, 0.22), (0, s * 1.82, -0.11), "steel_dark", 0.012)
        p.box((0.36, 3.28, 0.22), (s * 1.82, 0, -0.11), "steel_dark", 0.012)
        p.box((3.3, 0.05, 0.012), (0, s * 1.68, 0.002), "hazard_stripes", 0)
        p.box((0.05, 3.3, 0.012), (s * 1.68, 0, 0.002), "hazard_stripes", 0)
        p.box((4, 0.06, 0.6), (0, s * 1.97, -0.32), "panel_dark", 0)
        p.box((0.06, 4, 0.6), (s * 1.97, 0, -0.32), "panel_dark", 0)
    p.box((3.3, 3.3, 0.03), (0, 0, -0.02), "grating", 0)
    for i in range(3):
        x = -0.83 + i * 0.83
        p.beam((x, -1.65, -0.12), (x, 1.65, -0.12), "steel_dark", (0.08, 0.15), 0.012, 0.014)
    p.pipe([(-2, -0.7, -0.42), (2, -0.7, -0.42)], 0.12, "paint_teal", sides=14, flanges=(1, 3))
    p.pipe([(-2, 0.2, -0.46), (0.5, 0.2, -0.46), (0.5, 2, -0.46)], 0.08, "copper", sides=12)
    p.pipe([(-2, 0.75, -0.5), (2, 0.75, -0.5)], 0.04, "rubber_black", sides=8)
    p.box((2.4, 0.06, 0.04), (0, 1.25, -0.55), "light_amber", 0.008, segments=1)
    p.solid_box((4, 4, 0.24), (0, 0, -0.12))
    p.finish(shade=0.5)


def ceiling_4x4():
    """The underside is at the origin; everything else is above or hangs 0.3 m into the room."""
    p = Piece("ceiling_4x4")
    p.box((4, 4, 0.1), (0, 0, 0.35), "panel_dark", 0)
    for s in (-1, 1):
        p.beam((-2, s * 1.9, 0.14), (2, s * 1.9, 0.14), "steel_dark", (0.2, 0.28), 0.016, 0.02)
        p.beam((s * 1.9, -1.8, 0.14), (s * 1.9, 1.8, 0.14), "steel_dark", (0.2, 0.28), 0.016, 0.02)
    p.beam((-1.8, 0, 0.2), (1.8, 0, 0.2), "steel_dark", (0.12, 0.2), 0.012, 0.014)
    for x in (-1.05, 1.05):
        p.box((1.3, 3.3, 0.04), (x, 0, 0.28), "panel_white", 0.012)
    p.box((0.5, 0.16, 0.12), (0, 1.0, 0.1), "steel_dark", 0.015)
    p.box((0.5, 0.16, 0.12), (0, -1.0, 0.1), "steel_dark", 0.015)
    p.box((0.3, 2.6, 0.09), (0, 0, 0.0), "steel_dark", 0.02)
    p.box((0.2, 2.5, 0.02), (0, 0, -0.048), "light_white", 0.004, segments=1)
    p.pipe([(-1.35, -2, 0.02), (-1.35, 2, 0.02)], 0.14, "steel_galvanised", sides=18, flanges=(1, 3))
    p.pipe([(1.3, -2, 0.08), (1.3, 2, 0.08)], 0.06, "paint_orange", sides=12, flanges=(2,))
    for i, x in enumerate((0.85, 0.93, 1.01)):
        p.pipe([(x, -2, 0.12), (x, 2, 0.12)], 0.022, "rubber_black", sides=8)
    p.solid_box((4, 4, 0.4), (0, 0, 0.2))
    p.finish(shade=0.5, extra={"children": [{"name": "Light", "light": "omni", "at": gd(0, 0, -0.35), "color": [0.82, 0.93, 1.0], "energy": 1.6, "reach": 7.5}]})


def column_4m():
    p = Piece("column_4m")
    outline = [(math.cos((i + 0.5) / 8 * TAU) * 0.36, math.sin((i + 0.5) / 8 * TAU) * 0.36) for i in range(8)]
    p.prism(outline, 4.0, (0, 0, 0), "panel_white", 0.02)
    wide = [(x * 1.32, y * 1.32) for x, y in outline]
    for z, h, m in ((0, 0.34, "steel_dark"), (0.36, 0.06, "paint_orange"), (1.3, 0.12, "steel_dark"), (3.4, 0.6, "steel_dark")):
        p.prism([(x * (1.1 if h < 0.2 else 1.32), y * (1.1 if h < 0.2 else 1.32)) for x, y in outline], h, (0, 0, z), m, 0.02)
    for r in range(4):
        rot = turn(z=r * 90)
        p.box((0.05, 0.02, 1.6), rot @ Vector((0, 0.334, 2.35)), "light_cyan" if r % 2 == 0 else "steel_dark", 0, rot=rot)
        p.box((0.12, 0.03, 1.7), rot @ Vector((0, 0.322, 2.35)), "steel_dark", 0.008, rot=rot)
    p.text("07", 0.2, (0, 0.34, 1.0), "steel_dark", FRONT, depth=0.004)
    p.solid_cylinder(0.42, 4, (0, 0, 2), sides=8)
    p.finish(shade=0.35)


# --- Doors ---

DOOR_W, DOOR_H = 2.2, 2.9


def doorway_4x4():
    """Opening 2.2 x 2.9 m. door_leaf stands in the middle of it."""
    p = Piece("doorway_4x4")
    half = DOOR_W / 2
    side_w = 2 - half
    for s in (-1, 1):
        p.box((side_w, 0.4, 4), (s * (half + side_w / 2), 0, 2), "panel_dark", 0)
    p.box((DOOR_W, 0.4, 4 - DOOR_H), (0, 0, (4 + DOOR_H) / 2), "panel_dark", 0)
    for side in (-1, 1):
        cornice(p, -2, 2, side)
        for s in (-1, 1):
            a, b = sorted((s * (half + 0.22), s * 2))
            skirting(p, a, b, side)
            p.box((side_w - 0.32, 0.035, 2.95), (s * (half + side_w / 2 + 0.09), side * 0.218, 1.9), "panel_white", 0.012)
            p.box((0.24, 0.16, DOOR_H + 0.1), (s * (half + 0.1), side * 0.24, (DOOR_H + 0.1) / 2), "steel_dark", 0.025)
            p.box((0.05, 0.02, 1.7), (s * (half + 0.1), side * 0.325, 1.7), "light_cyan", 0)
            p.box((0.24, 0.17, 0.4), (s * (half + 0.1), side * 0.24, 0.25), "hazard_stripes", 0.02)
        p.box((DOOR_W + 0.44, 0.2, 0.3), (0, side * 0.25, DOOR_H + 0.13), "steel_dark", 0.03)
        p.box((DOOR_W + 0.1, 0.02, 0.1), (0, side * 0.355, DOOR_H + 0.13), "hazard_stripes", 0)
        p.box((0.26, 0.05, 0.36), (half + 0.55, side * 0.25, 1.35), "steel_dark", 0.015)
        p.box((0.18, 0.02, 0.14), (half + 0.55, side * 0.28, 1.43), "screen_cyan", 0)
        for i in range(3):
            p.box((0.04, 0.02, 0.03), (half + 0.49 + i * 0.06, side * 0.28, 1.28), "light_amber" if i == 0 else "rubber_black", 0)
    for s in (-1, 1):
        p.box((0.02, 0.36, DOOR_H), (s * (half - 0.005), 0, DOOR_H / 2), "steel_worn", 0)
    p.box((DOOR_W, 0.5, 0.03), (0, 0, 0.0), "steel_worn", 0.008, segments=1)
    for s in (-1, 1):
        p.solid_box((side_w, 0.5, 4), (s * (half + side_w / 2), 0, 2))
    p.solid_box((DOOR_W, 0.5, 4 - DOOR_H), (0, 0, (4 + DOOR_H) / 2))
    p.finish(shade=0.35)


def door_leaf():
    """One leaf, 2.2 x 2.9 m. Slide it 2.1 m sideways into the wall, or up."""
    p = Piece("door_leaf")
    p.box((DOOR_W, 0.12, DOOR_H), (0, 0, DOOR_H / 2), "steel_dark", 0.015)
    for side in (-1, 1):
        for z, h in ((0.55, 0.72), (2.32, 0.72)):
            p.box((DOOR_W - 0.22, 0.04, h), (0, side * 0.07, z), "paint_white", 0.03)
        p.box((DOOR_W - 0.22, 0.05, 0.86), (0, side * 0.065, 1.44), "steel_dark", 0.03)
        p.box((0.9, 0.02, 0.3), (0.35, side * 0.085, 1.55), "glass", 0)
        p.box((1.0, 0.03, 0.4), (0.35, side * 0.075, 1.55), "rubber_black", 0.01)
        p.box((DOOR_W - 0.22, 0.012, 0.09), (0, side * 0.092, 1.08), "hazard_stripes", 0)
        p.box((0.06, 0.09, 0.5), (-0.75, side * 0.12, 1.5), "paint_orange", 0.015)
        p.text("PUMP HALL", 0.12, (0, side * 0.092, 2.45), "steel_dark", FRONT if side > 0 else BACK, depth=0.002, spacing=1.2)
        for z in (0.25, 0.85, 2.02, 2.62):
            for x in (-0.92, 0.92):
                p.cylinder(0.022, 0.02, (x, side * 0.095, z), "steel_galvanised", sides=6, rot=turn(x=90))
    p.solid_box((DOOR_W, 0.24, DOOR_H), (0, 0, DOOR_H / 2))
    p.finish(shade=0.2)


def corridor_4x4x4():
    """Floor, walls and roof. Open along z; clear inside: 3.3 m wide, 3.4 m high."""
    p = Piece("corridor_4x4x4")
    p.box((4, 4, 0.2), (0, 0, -0.13), "steel_dark", 0)
    for y in (-1, 1):
        p.box((2.4, 1.97, 0.05), (0, y, -0.025), "floor_rubber", 0.01)
    p.box((3.6, 4, 0.1), (0, 0, 3.75), "panel_dark", 0)
    for s in (-1, 1):
        rot = turn(z=90 if s < 0 else -90)
        at = Matrix.Translation((s * 1.85, 0, 0)) @ rot @ Matrix.Rotation(math.pi, 4, "Z")
        p.box((0.3, 4, 4), (s * 1.95, 0, 1.9), "panel_dark", 0)
        p.box((0.5, 3.96, 0.03), (s * 1.45, 0, -0.014), "grating", 0)
        for y in (-1, 1):
            p.box((0.05, 1.95, 1.15), (s * 1.78, y, 0.75), "panel_white", 0.015)
            p.box((0.05, 1.95, 1.25), (s * 1.78, y, 2.15), "panel_white", 0.015)
            p.box((0.05, 1.95, 0.75), (s * 1.62, y, 3.08), "panel_white", 0.015, rot=turn(y=s * -28))
        p.box((0.06, 4, 0.12), (s * 1.77, 0, 1.43), "steel_dark", 0.01)
        p.box((0.012, 3.9, 0.025), (s * 1.735, 0, 1.43), "light_cyan", 0)
        p.box((0.07, 4, 0.18), (s * 1.77, 0, 0.09), "steel_dark", 0.01)
        p.pipe([(s * 1.2, -2, 3.5), (s * 1.2, 2, 3.5)], 0.09 if s > 0 else 0.06, "steel_galvanised" if s > 0 else "paint_orange", sides=14, flanges=(1.0, 3.0))
        for y in (-1.94, 0, 1.94):
            p.box((0.16, 0.12, 2.9), (s * 1.72, y, 1.4), "steel_dark", 0.02)
            p.box((0.16, 0.12, 1.0), (s * 1.52, y, 3.15), "steel_dark", 0.02, rot=turn(y=s * -28))
    for y in (-1.94, 0, 1.94):
        p.box((2.9, 0.12, 0.16), (0, y, 3.6), "steel_dark", 0.02)
    p.box((0.34, 2.8, 0.08), (0, 0, 3.52), "steel_dark", 0.02)
    p.box((0.24, 2.7, 0.02), (0, 0, 3.475), "light_white", 0.004, segments=1)
    p.solid_box((4, 4, 0.24), (0, 0, -0.12))
    p.solid_box((4, 4, 0.4), (0, 0, 3.75))
    for s in (-1, 1):
        p.solid_box((0.4, 4, 4), (s * 1.9, 0, 1.9))
    p.finish(shade=0.6, extra={"children": [{"name": "Light", "light": "omni", "at": gd(0, 0, 2.9), "color": [0.82, 0.93, 1.0], "energy": 1.5, "reach": 6.5}]})


def tank_wall_30():
    """A 30 degree arc of glass, inner radius 12 m, 4 m high. The origin is the centre of the ring
    and the piece stands towards the front. Twelve make a circle: turn each by 30 degrees."""
    p = Piece("tank_wall_30")
    inner = 12.0

    def arc(radius, z0, z1, thick, mat, steps=12, bevel=0.0):
        a0, a1 = math.radians(75), math.radians(105)
        points = [a0 + (a1 - a0) * i / steps for i in range(steps + 1)]
        outline = [(math.cos(a) * radius, math.sin(a) * radius) for a in points] + [(math.cos(a) * (radius + thick), math.sin(a) * (radius + thick)) for a in reversed(points)]
        p.prism(outline, z1 - z0, (0, 0, z0), mat, bevel)

    arc(inner - 0.12, 0, 0.55, 0.62, "steel_dark", bevel=0.03)
    arc(inner - 0.15, 0.10, 0.42, 0.03, "panel_white", bevel=0.006)
    arc(inner - 0.16, 0.46, 0.5, 0.05, "paint_orange")
    arc(inner - 0.1, 3.5, 4.0, 0.58, "steel_dark", bevel=0.03)
    arc(inner - 0.13, 3.6, 3.88, 0.03, "panel_white", bevel=0.006)
    arc(inner - 0.115, 3.47, 3.5, 0.06, "light_cyan")
    arc(inner + 0.14, 0.55, 3.5, 0.07, "glass", steps=16)
    for degrees in (75, 90, 105):
        angle = math.radians(degrees)
        rot = turn(z=degrees)
        out = rot @ Vector((inner + 0.17, 0, 0))
        half = 0.5 if degrees == 90 else 0.45
        p.box((0.52, 0.16 * half * 2, 2.98), (out.x, out.y, 2.02), "steel_dark", 0.03, rot=rot)
        front = rot @ Vector((inner - 0.1, 0, 0))
        for z in (0.9, 2.0, 3.1):
            p.cylinder(0.035, 0.04, (front.x, front.y, z), "steel_galvanised", sides=6, rot=rot @ turn(y=90))
    for i in range(4):
        rot = turn(z=78.75 + i * 7.5)
        at = rot @ Vector((inner + 0.18, 0, 2.0))
        p.solid_box((0.6, 1.62, 4), (at.x, at.y, 2.0), rot)
    p.finish(shade=0.3)


# --- Machines ---

def pump_core():
    """The centrepiece: 9 m high, 5 m wide. Impeller turns about y, Glow is the lit column."""
    p = Piece("pump_core_impeller")
    p.cylinder(0.55, 0.9, (0, 0, 0), "steel_dark", sides=28, bevel=0.05)
    for i in range(8):
        rot = turn(z=i * 45)
        def blade(u, v, r=rot):
            radius = 0.5 + u * 1.02
            twist = v * 0.55 + u * 0.35
            return r @ Vector((math.cos(twist) * radius, math.sin(twist) * radius, -0.36 + v * 0.72))
        p.grid(6, 4, blade, "copper", 0.035)
    ring = [(math.cos(i / 48 * TAU) * 1.56, math.sin(i / 48 * TAU) * 1.56, 0) for i in range(48)]
    p.tube(ring, 0.06, "steel_galvanised", sides=10, closed=True)
    p.finish("none", shade=0.4, scene=False)

    p = Piece("pump_core_glow")
    p.cylinder(1.02, 2.3, (0, 0, 0), "core_glow", sides=36, caps=False)
    p.finish("none", scene=False)

    p = Piece("pump_core")
    # Foot and intake
    p.lathe([(2.5, 0.0), (2.5, 0.35), (2.2, 0.55), (2.05, 0.6), (2.05, 1.15), (2.25, 1.25), (2.25, 1.45), (1.9, 1.55)], (0, 0, 0), "steel_dark", 48)
    p.lathe([(2.08, 0.62), (2.1, 0.64), (2.1, 1.1), (2.08, 1.12)], (0, 0, 0), "panel_white", 48)
    for i in range(16):
        rot = turn(z=i * 22.5)
        p.box((0.4, 0.09, 0.62), rot @ Vector((2.2, 0, 0.85)), "steel_dark", 0.02, rot=rot)
        p.cylinder(0.055, 0.1, rot @ Vector((2.36, 0, 0.42)), "steel_galvanised", sides=6)
    p.lathe([(2.52, 0.2), (2.54, 0.21), (2.54, 0.31), (2.52, 0.32)], (0, 0, 0), "paint_orange", 48)
    # Impeller bay behind six struts: 1.55 to 2.95
    p.cylinder(0.5, 1.5, (0, 0, 2.2), "steel_dark", sides=24)
    p.lathe([(1.9, 2.9), (2.2, 2.95), (2.3, 3.05), (2.3, 3.25), (2.0, 3.4), (1.55, 3.5)], (0, 0, 0), "steel_dark", 48)
    for i in range(6):
        rot = turn(z=i * 60 + 30)
        p.box((0.3, 0.26, 1.6), rot @ Vector((1.95, 0, 2.2)), "paint_white", 0.05, rot=rot)
        p.box((0.02, 0.08, 1.0), rot @ Vector((2.105, 0, 2.2)), "light_cyan", 0, rot=rot)
    # Glass column with the glowing charge: 3.5 to 5.9
    p.cylinder(1.32, 2.4, (0, 0, 4.7), "glass", sides=40, caps=False)
    for i in range(8):
        rot = turn(z=i * 45 + 22.5)
        p.box((0.12, 0.16, 2.5), rot @ Vector((1.42, 0, 4.7)), "steel_dark", 0.02, rot=rot)
    for z in (4.05, 4.7, 5.35):
        ring = [(math.cos(i / 48 * TAU) * 1.42, math.sin(i / 48 * TAU) * 1.42, z) for i in range(48)]
        p.tube(ring, 0.07, "copper", sides=10, closed=True)
    # Motor head: 5.9 to 9
    p.lathe([(1.5, 5.85), (2.05, 6.0), (2.15, 6.1), (2.15, 6.35), (1.8, 6.5)], (0, 0, 0), "steel_dark", 48)
    p.lathe([(1.78, 6.45), (1.78, 7.9), (1.6, 8.15)], (0, 0, 0), "panel_white", 48)
    for i in range(24):
        rot = turn(z=i * 15)
        if i % 6:
            p.box((0.28, 0.05, 1.3), rot @ Vector((1.86, 0, 7.2)), "steel_dark", 0.01, rot=rot)
    for i in range(4):
        rot = turn(z=i * 90)
        p.box((0.2, 0.62, 1.0), rot @ Vector((1.85, 0, 7.2)), "paint_orange", 0.05, rot=rot)
        p.box((0.02, 0.4, 0.5), rot @ Vector((1.96, 0, 7.25)), "screen_cyan", 0, rot=rot)
    p.lathe([(1.62, 8.05), (1.35, 8.4), (0.7, 8.62), (0.7, 9.0), (0.0, 9.0)], (0, 0, 0), "steel_dark", 40)
    ring = [(math.cos(i / 48 * TAU) * 2.2, math.sin(i / 48 * TAU) * 2.2, 6.22) for i in range(48)]
    p.tube(ring, 0.04, "light_amber", sides=8, closed=True)
    # Big lines feeding the head and foot
    for i in range(3):
        rot = turn(z=i * 120 + 60)
        path = [rot @ Vector(v) for v in ((2.32, 0, 0.0), (2.32, 0, 6.9), (1.7, 0, 6.9))]
        p.pipe(path, 0.2, "paint_teal", sides=18, bend=0.5, flanges=(1.7, 3.4, 5.4))
        path = [rot @ turn(z=16) @ Vector(v) for v in ((2.36, 0, 0.0), (2.36, 0, 7.6), (1.75, 0, 7.6))]
        p.pipe(path, 0.075, "copper", sides=12, bend=0.3, flanges=(2.6, 4.6))
        rot2 = rot @ turn(z=-15)
        for z in (3.15, 6.22):
            p.box((0.3, 0.7, 0.16), rot @ Vector((2.25, 0, z)), "steel_dark", 0.02, rot=rot)
        p.pipe([rot2 @ Vector(v) for v in ((2.2, 0, 1.3), (2.45, 0, 1.6), (2.45, 0, 5.8), (2.1, 0, 6.2))], 0.045, "rubber_black", sides=8, bend=0.3)
    p.text("BLACKWATER 1", 0.26, (0, 2.115, 0.87), "steel_dark", FRONT, depth=0.02)
    p.solid_cylinder(2.5, 1.5, (0, 0, 0.75), 16)
    p.solid_cylinder(2.2, 1.6, (0, 0, 2.3), 16)
    p.solid_cylinder(1.6, 3.0, (0, 0, 4.6), 16)
    p.solid_cylinder(2.2, 3.0, (0, 0, 7.5), 16)
    p.finish(shade=0.6, extra={"children": [
        {"name": "Impeller", "mesh": "pump_core_impeller", "at": gd(0, 0, 2.2)},
        {"name": "Glow", "mesh": "pump_core_glow", "at": gd(0, 0, 4.7)},
        {"name": "Light", "light": "omni", "at": gd(0, 0, 4.7), "color": [0.2, 0.8, 1.0], "energy": 3.5, "reach": 13}]})


def tunnel_round_8m():
    """Flooded intake: clear inside 6 m wide, 8 m along z. The origin is on the axis, in the middle."""
    p = Piece("tunnel_round_8m")
    inner = 3.0
    ribs = (-3.85, -1.33, 1.33, 3.85)

    def skin(u, v):
        a = u * TAU
        return (math.cos(a) * (inner + 0.12), -4 + v * 8, math.sin(a) * (inner + 0.12))
    p.grid(40, 8, skin, "steel_worn")
    obj = p.parts[-1]
    for polygon in obj.data.polygons:
        polygon.flip()
    outer = p.grid(24, 1, lambda u, v: (math.cos(u * TAU) * (inner + 0.4), -4 + v * 8, math.sin(u * TAU) * (inner + 0.4)), "steel_dark")
    lying = turn(x=90)
    for y in ribs:
        p.lathe([(inner + 0.2, -0.14), (inner, -0.11), (inner, 0.11), (inner + 0.2, 0.14)], (0, y, 0), "steel_dark", 40, rot=lying)
        for polygon in p.parts[-1].data.polygons:
            if polygon.normal.dot(Vector((polygon.center.x, 0, polygon.center.z))) > 0:
                polygon.flip()
        for i in range(20):
            a = (i + 0.5) / 20 * TAU
            p.cylinder(0.035, 0.05, (math.cos(a) * (inner - 0.01), y, math.sin(a) * (inner - 0.01)), "steel_galvanised", sides=6, rot=Matrix.Rotation(-a + math.pi / 2, 4, "Y"))
    # Flat walkway, side lines, lights
    p.box((1.9, 7.98, 0.05), (0, 0, -2.52), "grating", 0)
    for s in (-1, 1):
        p.box((0.08, 8, 0.16), (s * 0.98, 0, -2.55), "steel_dark", 0.012)
        p.pipe([(s * 2.35, -4, -1.55), (s * 2.35, 4, -1.55)], 0.17, "paint_teal" if s < 0 else "steel_galvanised", sides=16, flanges=(1.4, 4.0, 6.6))
        p.pipe([(s * 2.68, -4, -1.05), (s * 2.68, 4, -1.05)], 0.05, "rubber_black", sides=8)
        for y in ribs:
            p.box((0.5, 0.1, 0.08), (s * 2.55, y, -1.75), "steel_dark", 0.01)
        for y in (-2.6, 2.6):
            p.box((0.14, 0.95, 0.2), (s * 2.62, y, 1.45), "steel_dark", 0.03, rot=turn(y=s * 30))
            p.box((0.05, 0.85, 0.12), (s * 2.55, y, 1.41), "light_amber", 0.01, rot=turn(y=s * 30), segments=1)
    for i in range(12):
        a = (i + 0.5) / 12 * TAU
        rot = Matrix.Rotation(-a, 4, "Y")
        at = rot @ Vector((inner + 0.27, 0, 0))
        p.solid_box((0.36, 8, 1.75), at, rot)
    p.finish(shade=0.7, extra={"children": [
        {"name": "LightA", "light": "omni", "at": gd(2.0, 2.6, 1.1), "color": [1.0, 0.62, 0.28], "energy": 1.6, "reach": 6.5},
        {"name": "LightB", "light": "omni", "at": gd(-2.0, -2.6, 1.1), "color": [1.0, 0.62, 0.28], "energy": 1.6, "reach": 6.5}]})


def energy_canister():
    """0.75 m tall, carried and thrown. The origin is at the base."""
    p = Piece("energy_canister")
    p.lathe([(0.13, 0.0), (0.17, 0.02), (0.17, 0.12), (0.14, 0.15)], (0, 0, 0), "steel_dark", 24)
    p.lathe([(0.14, 0.60), (0.17, 0.63), (0.17, 0.71), (0.12, 0.75), (0.0, 0.75)], (0, 0, 0), "steel_dark", 24)
    p.cylinder(0.12, 0.46, (0, 0, 0.375), "canister_glow", sides=24, caps=False)
    for i in range(4):
        rot = turn(z=i * 90 + 45)
        p.box((0.035, 0.05, 0.5), rot @ Vector((0.142, 0, 0.375)), "paint_orange", 0.01, rot=rot)
    p.cylinder(0.145, 0.04, (0, 0, 0.375), "steel_galvanised", sides=24, bevel=0.006)
    p.box((0.1, 0.03, 0.09), (0, 0.165, 0.67), "hazard_stripes", 0)
    p.pipe([(-0.09, 0, 0.74), (-0.09, 0, 0.83), (0.09, 0, 0.83), (0.09, 0, 0.74)], 0.014, "rubber_black", sides=8, bend=0.03)
    p.finish("hull", shade=0.12, extra={"children": [{"name": "Light", "light": "omni", "at": gd(0, 0, 0.4), "color": [1.0, 0.45, 0.15], "energy": 0.6, "reach": 2.4}]})


def recorder():
    """A log player on a small stand, 0.3 m wide."""
    p = Piece("recorder")
    p.box((0.3, 0.2, 0.05), (0, 0, 0.03), "steel_dark", 0.012)
    tilt = turn(x=-52)
    p.box((0.28, 0.17, 0.035), (0, 0.0, 0.125), "paint_white", 0.012, rot=tilt)
    face = Vector((0, 0.0, 0.125))
    p.box((0.16, 0.10, 0.008), face + tilt @ Vector((-0.045, 0.015, 0.018)), "screen_cyan", 0, rot=tilt)
    p.cylinder(0.022, 0.014, face + tilt @ Vector((0.085, 0.03, 0.02)), "paint_orange", sides=16, rot=tilt, bevel=0.003)
    for i in range(3):
        p.box((0.022, 0.014, 0.01), face + tilt @ Vector((0.06 + i * 0.026, -0.03, 0.02)), "rubber_black", 0.002, rot=tilt, segments=1)
    p.box((0.24, 0.008, 0.008), face + tilt @ Vector((0, -0.065, 0.018)), "light_cyan", 0, rot=tilt)
    p.tube([(0.12, -0.05, 0.15), (0.13, -0.07, 0.32)], 0.004, "rubber_black", sides=6)
    p.solid_box((0.3, 0.2, 0.22), (0, 0, 0.11))
    p.finish(shade=0.08, extra={"children": [{"name": "Light", "light": "omni", "at": gd(0, 0.16, 0.25), "color": [0.25, 0.85, 1.0], "energy": 0.4, "reach": 1.6}]})


def bars_4x4():
    p = Piece("bars_4x4")
    for z in (0.07, 3.93):
        p.box((4, 0.24, 0.14), (0, 0, z), "steel_dark", 0.02)
    for s in (-1, 1):
        p.box((0.16, 0.24, 3.8), (s * 1.92, 0, 2), "steel_dark", 0.02)
    for z in (1.1, 2.6):
        p.box((3.7, 0.12, 0.09), (0, 0, z), "steel_dark", 0.012)
    for i in range(19):
        x = -1.71 + i * 0.19
        p.cylinder(0.024, 3.76, (x, 0, 2), "steel_worn", sides=8, caps=False)
    for side in (-1, 1):
        p.box((0.9, 0.02, 0.5), (0, side * 0.08, 1.85), "paint_white", 0.008)
        p.box((0.9, 0.022, 0.1), (0, side * 0.082, 2.04), "hazard_stripes", 0)
        p.text("NO ACCESS", 0.1, (0, side * 0.093, 1.8), "steel_dark", FRONT if side > 0 else BACK, depth=0.002)
    p.solid_box((4, 0.24, 4), (0, 0, 2))
    p.finish(shade=0.25)


k.reset()
for make in (wall_4x4, wall_4x4_pipes, wall_4x4_window, wall_corner, floor_4x4, floor_4x4_grate, ceiling_4x4, column_4m, doorway_4x4,
        door_leaf, corridor_4x4x4, tank_wall_30, pump_core, tunnel_round_8m, energy_canister, recorder, bars_4x4):
    make()
k.export("industrial", "facility")
