"""Blender: outpost pieces of the industrial kit. Containers, decks, sea gate, controls.

    blender -b --python build_outpost.py

Blender +y is the front and becomes -z in Godot. Origins are at the base centre.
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
from industrial_shared import FRONT, BACK, RIGHT, LEFT, gd


# --- Containers ---

def corrugated(piece, length, height, place, mat, pitch=0.28, depth=0.036):
    """A pressed steel wall. place(u metres, v metres, out) gives the point."""
    count = int(length / pitch)
    pitch = length / count
    us = []
    for i in range(count):
        base = i * pitch
        us += [(base, 0), (base + pitch * 0.36, 0), (base + pitch * 0.5, 1), (base + pitch * 0.86, 1)]
    us.append((length, 0))
    bm = k.bmesh.new()
    low = [bm.verts.new(place(u, 0, -o * depth)) for u, o in us]
    high = [bm.verts.new(place(u, height, -o * depth)) for u, o in us]
    for i in range(len(us) - 1):
        bm.faces.new((low[i], low[i + 1], high[i + 1], high[i]))
    k.bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    centre = Vector(place(length / 2, height / 2, -0.5))
    face = bm.faces[0] if hasattr(bm.faces, "ensure_lookup_table") and not bm.faces.ensure_lookup_table() else None
    if face.normal.dot(face.calc_center_median() - centre) < 0:
        k.bmesh.ops.reverse_faces(bm, faces=bm.faces)
    return piece.take(bm, mat)


L, W, H = 6.1, 2.44, 2.6      # length along x, doors at +x


def container(name, paint, code, opened=False):
    p = Piece(name)
    x, y = L / 2, W / 2
    post, rail = 0.15, 0.12
    for sx in (-1, 1):
        for sy in (-1, 1):
            p.box((post, post, H - 0.24), (sx * (x - post / 2), sy * (y - post / 2), H / 2), paint, 0.012)
            for z in (0.06, H - 0.06):
                p.box((0.19, 0.17, 0.12), (sx * (x - 0.09), sy * (y - 0.08), z), "steel_worn", 0.012)
                p.box((0.06, 0.01, 0.06), (sx * (x - 0.09), sy * (y + 0.004), z), "rubber_black", 0)
    for sy in (-1, 1):
        p.box((L - 0.3, rail, 0.13), (0, sy * (y - rail / 2), 0.095), paint, 0.01)
        p.box((L - 0.3, 0.08, 0.09), (0, sy * (y - 0.05), H - 0.055), paint, 0.01)
        corrugated(p, L - 0.3, H - 0.24, lambda u, v, o, s=sy: ((u - (L - 0.3) / 2) * -s, s * (y - 0.03 + o), 0.14 + v), paint)
        if opened:
            # The walls are single sheets, so the inside needs its own, facing in.
            corrugated(p, L - 0.2, H - 0.24, lambda u, v, o, s=sy: ((u - (L - 0.2) / 2) * s, s * (y - 0.115 - o), 0.14 + v), paint)
        for i in range(2):
            p.box((0.3, 0.03, 0.10), ((-0.9, 0.9)[i], sy * (y + 0.001), 0.09), "rubber_black", 0)
    # Roof with shallow ribs, floor, blind end
    p.box((L - 0.2, W - 0.12, 0.03), (0, 0, H - 0.05), paint, 0.005)
    for i in range(11):
        p.box((0.16, W - 0.3, 0.02), (-2.6 + i * 0.52, 0, H - 0.03), paint, 0.006, segments=1)
    p.box((L - 0.2, W - 0.2, 0.05), (0, 0, 0.15), "deck_wood", 0)
    p.box((0.1, W - 0.3, 0.12), (-x + 0.06, 0, H - 0.07), paint, 0.01)
    p.box((0.1, W - 0.3, 0.14), (-x + 0.06, 0, 0.08), paint, 0.01)
    corrugated(p, W - 0.3, H - 0.26, lambda u, v, o: (-(x - 0.03 + o), u - (W - 0.3) / 2, 0.14 + v), paint, 0.25)
    if opened:
        corrugated(p, W - 0.2, H - 0.24, lambda u, v, o: (-(x - 0.11 - o), u - (W - 0.2) / 2, 0.14 + v), paint, 0.25)
    # Door frame and doors
    p.box((0.12, W - 0.3, 0.14), (x - 0.06, 0, H - 0.075), paint, 0.01)
    p.box((0.12, W - 0.3, 0.14), (x - 0.06, 0, 0.08), paint, 0.01)
    leaf = (W - 0.32) / 2
    for side in (-1, 1):
        door = Matrix.Translation((x - 0.03, side * (W / 2 - 0.16), 0)) @ turn(z=(side * 112 if opened else 0))
        mark = len(p.parts)
        p.box((0.05, leaf, H - 0.32), (0, -side * leaf / 2, H / 2), paint, 0.012)
        for z in (0.55, 1.08, 1.62, 2.1):
            p.box((0.02, leaf - 0.12, 0.2), (0.03, -side * leaf / 2, z), paint, 0.008, segments=1)
        for offset in (0.3, 0.78):
            p.cylinder(0.019, H - 0.24, (0.062, -side * offset, H / 2), "steel_galvanised", sides=8)
            for z in (0.32, 0.95, 1.9, H - 0.36):
                p.box((0.03, 0.09, 0.07), (0.055, -side * offset, z), "steel_galvanised", 0.006, segments=1)
            p.bar((0.085, -side * offset, 1.15), (0.09, -side * (offset - 0.26), 1.12), "steel_galvanised", (0.02, 0.035))
        for z in (0.35, 0.95, 1.65, 2.25):
            p.cylinder(0.022, 0.12, (0, -side * 0.012, z), "steel_worn", sides=8)
        p.box((0.012, 0.03, H - 0.34), (0.028, -side * (leaf - 0.02), H / 2), "rubber_black", 0)
        if side == 1:
            p.text(code, 0.12, (0.045, -side * leaf * 0.5, 2.3), "lettering", RIGHT)
        p.box((0.006, 0.34, 0.2), (0.029, -side * leaf * 0.5, 0.75), "lettering", 0)
        for obj in p.parts[mark:]:
            obj.data.transform(door)
    p.text("MERIDIAN", 0.5, (-0.35, y - 0.012, 1.55), "lettering", FRONT)
    p.text("DEEPWORKS", 0.2, (-0.35, y - 0.012, 1.08), "lettering", FRONT, spacing=1.6)
    p.text("MERIDIAN", 0.5, (0.35, -y + 0.012, 1.55), "lettering", BACK)
    p.text("DEEPWORKS", 0.2, (0.35, -y + 0.012, 1.08), "lettering", BACK, spacing=1.6)
    p.text(code, 0.13, (-2.3, y - 0.012, 2.3), "lettering", FRONT)
    if opened:
        # A tread plate over the sill, so that nobody trips over it or gets stuck.
        run, wide = 0.72, W - 0.5
        slope = turn(y=90) @ turn(z=90)
        p.prism([(-wide / 2, 0.0), (wide / 2, 0.0), (wide / 2, 0.012), (-wide / 2, 0.012)], math.hypot(run, 0.168), (x - 0.03, 0, 0.168), "deck_plate",
            rot=Matrix.Rotation(math.atan2(0.168, run), 4, "Y") @ slope)
        for side in (-1, 1):
            edge = side * (wide / 2 - 0.03)
            p.bar((x - 0.02, edge, 0.13), (x + run - 0.12, edge, 0.012), "steel_dark", (0.06, 0.05))
            p.bar((x - 0.02, edge, 0.176), (x + run - 0.05, edge, 0.017), "hazard_stripes", (0.05, 0.014))
        p.solid_hull([(px, py * wide / 2, pz) for py in (-1, 1) for px, pz in ((x - 0.1, 0.17), (x - 0.1, -0.1), (x - 0.03, 0.17), (x + run, 0.0), (x + run, -0.1))])
        t = 0.1
        p.solid_box((L, W, 0.17), (0, 0, 0.085))
        p.solid_box((L, W, t), (0, 0, H - t / 2))
        for s in (-1, 1):
            p.solid_box((L, t, H), (0, s * (y - t / 2), H / 2))
        p.solid_box((t, W, H), (-x + t / 2, 0, H / 2))
        extra = {"children": [{"name": "Light", "light": "omni", "at": gd(-1.2, 0, 2.2), "color": [0.7, 0.9, 1.0], "energy": 1.6, "reach": 5.0, "shine": 0.03}]}
        p.box((0.9, 0.09, 0.05), (-1.2, 0, H - 0.1), "light_white", 0.01)
        p.box((1.0, 0.14, 0.03), (-1.2, 0, H - 0.07), "steel_dark", 0.005)
    else:
        p.solid_box((L, W, H), (0, 0, H / 2))
        extra = {}
    p.finish(shade=0.35, extra=extra)


# --- Decks and stairs ---

def frame_deck(p, x0, x1, y0, y1, top, rot=None):
    """Channel frame, joists and a grating with a kick edge. Local top is z = top."""
    w, d = x1 - x0, y1 - y0
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    mark = len(p.parts)
    p.box((w - 0.10, d - 0.10, 0.03), (cx, cy, top - 0.017), "grating", 0)
    for sy in (-1, 1):
        p.box((w, 0.07, 0.22), (cx, cy + sy * (d / 2 - 0.035), top - 0.105), "steel_dark", 0.012)
        p.box((w - 0.02, 0.05, 0.02), (cx, cy + sy * (d / 2 - 0.05), top - 0.2), "steel_dark", 0.004, segments=1)
    for sx in (-1, 1):
        p.box((0.07, d - 0.14, 0.22), (cx + sx * (w / 2 - 0.035), cy, top - 0.105), "steel_dark", 0.012)
    joists = max(2, round(w / 1.0))
    for i in range(1, joists):
        x = x0 + w * i / joists
        p.beam((x, y0 + 0.07, top - 0.115), (x, y1 - 0.07, top - 0.115), "steel_dark", (0.08, 0.15), 0.012, 0.012)
    for i in range(1, max(2, round(d / 2.0))):
        y = y0 + d * i / max(2, round(d / 2.0))
        p.box((w - 0.14, 0.04, 0.06), (cx, y, top - 0.07), "steel_dark", 0.004, segments=1)
    if rot:
        for obj in p.parts[mark:]:
            obj.data.transform(rot)


def steel_deck_4x4():
    p = Piece("steel_deck_4x4")
    frame_deck(p, -2, 2, -2, 2, 0)
    for sx in (-1, 1):
        for sy in (-1, 1):
            p.box((0.3, 0.3, 0.018), (sx * 1.84, sy * 1.84, 0.0), "steel_worn", 0.004, segments=1)
            p.bolts([(sx * 1.84 + a * 0.09, sy * 1.84 + b * 0.09, 0.014) for a in (-1, 1) for b in (-1, 1)], 0.018, "steel_galvanised")
    p.solid_box((4, 4, 0.2), (0, 0, -0.1))
    p.finish(shade=0.5)


def steel_ramp_4x6():
    """Rises 2.5 m towards the front over 6 m. Origin at the middle of the footprint, at the low level."""
    p = Piece("steel_ramp_4x6")
    slope = math.atan2(2.5, 6)
    length = math.hypot(2.5, 6)
    place = Matrix.Translation((0, 0, 1.25)) @ Matrix.Rotation(slope, 4, "X")
    frame_deck(p, -2, 2, -length / 2, length / 2, 0, place)
    for i in range(13):
        y = -length / 2 + 0.35 + i * 0.48
        p.box((3.7, 0.035, 0.022), place @ Vector((0, y, 0.008)), "steel_worn", 0.004, rot=Matrix.Rotation(slope, 4, "X"), segments=1)
    for sx in (-1, 1):
        p.box((0.05, length, 0.12), place @ Vector((sx * 1.96, 0, 0.05)), "hazard_stripes", 0.006, rot=Matrix.Rotation(slope, 4, "X"), segments=1)
        for y, z in ((2.6, 2.3), (0.4, 1.35)):
            p.box((0.14, 0.14, z - 0.1), (sx * 1.8, y, z / 2 - 0.05), "steel_dark", 0.01)
            p.box((0.3, 0.3, 0.03), (sx * 1.8, y, 0.015), "steel_dark", 0.005, segments=1)
        p.bar((sx * 1.8, 2.55, 0.2), (sx * 1.8, 0.45, 1.1), "steel_dark", (0.05, 0.05))
    p.solid_box((4, length, 0.2), place @ Vector((0, 0, -0.1)), Matrix.Rotation(slope, 4, "X"))
    p.finish(shade=0.5)


def steel_stairs_3m():
    """1.4 m wide, rises 3 m towards the front over 4 m. A hidden ramp carries the feet."""
    p = Piece("steel_stairs_3m")
    steps, rise, run = 15, 3.0, 4.0
    slope = math.atan2(rise, run)
    length = math.hypot(rise, run)
    turned = Matrix.Rotation(slope, 4, "X")
    for i in range(steps):
        z = (i + 1) * rise / steps
        y = -run / 2 + (i + 0.5) * run / steps
        p.box((1.3, run / steps + 0.04, 0.03), (0, y, z - 0.016), "grating", 0)
        p.box((1.3, 0.05, 0.036), (0, y - run / steps / 2, z - 0.017), "steel_worn" if i else "hazard_stripes", 0.006, segments=1)
        p.box((1.3, 0.012, 0.07), (0, y + run / steps / 2, z - 0.03), "steel_dark", 0)
    for sx in (-1, 1):
        x = sx * 0.69
        p.box((0.045, length + 0.12, 0.26), (x, 0.02, rise / 2 - 0.02), "steel_dark", 0.01, rot=turned)
        p.box((0.09, length + 0.10, 0.02), (x, 0.0, rise / 2 - 0.15), "steel_dark", 0.004, rot=turned, segments=1)
        rail = [(x, -run / 2 - 0.1, 0.02), (x, -run / 2 - 0.1, 1.1), (x, run / 2, rise + 1.05), (x, run / 2 + 0.02, rise + 0.02)]
        p.pipe(rail, 0.024, "paint_orange", sides=10, bend=0.18)
        p.tube([(x, -run / 2 - 0.1, 0.58), (x, run / 2, rise + 0.52)], 0.016, "steel_galvanised", sides=8)
        for t in (0.25, 0.5, 0.75):
            y, z = -run / 2 - 0.1 + t * (run + 0.1), t * rise
            p.tube([(x, y, z), (x, y, z + 1.1 - t * 0.05)], 0.019, "steel_galvanised", sides=8)
        for z, w in ((1.6, 0.1),):
            p.box((w, w, z), (x, 0.4, z / 2), "steel_dark", 0.008)
            p.box((0.24, 0.24, 0.02), (x, 0.4, 0.01), "steel_dark", 0)
    p.solid_box((1.4, length + 0.05, 0.16), Vector((0, 0.05, rise / 2 - 0.02)), turned)
    for sx in (-1, 1):
        p.solid_box((0.06, length, 1.15), (sx * 0.7, 0, rise / 2 + 0.5), turned)
    p.finish(shade=0.4)


def steel_post_4m():
    p = Piece("steel_post_4m")
    p.beam((0, 0, 0.03), (0, 0, 3.97), "steel_dark", (0.26, 0.28), 0.018, 0.024)
    for z in (0.015, 3.985):
        p.box((0.46, 0.46, 0.03), (0, 0, z), "steel_dark", 0.006, segments=1)
    p.bolts([(a * 0.18, b * 0.18, 0.045) for a in (-1, 1) for b in (-1, 1)], 0.026, "steel_galvanised", depth=0.04)
    for a, r in ((1, 0), (-1, 180), (1, 90), (-1, 270)):
        p.prism([(0.02, 0), (0.18, 0), (0.02, 0.22)], 0.012, (0, 0, 0.03), "steel_dark", rot=turn(z=r) @ turn(x=90))
    for z in (1.0, 1.28):
        p.box((0.275, 0.295, 0.14), (0, 0, z), "hazard_stripes", 0.004, segments=1)
    p.solid_box((0.3, 0.3, 4), (0, 0, 2))
    p.finish(shade=0.4)


def railing(length, name):
    p = Piece(name)
    half = length / 2
    p.pipe([(-half + 0.03, 0, 0.02), (-half + 0.03, 0, 1.1), (half - 0.03, 0, 1.1), (half - 0.03, 0, 0.02)], 0.025, "paint_orange", sides=10, bend=0.12)
    for z in (0.42, 0.75):
        p.tube([(-half + 0.03, 0, z), (half - 0.03, 0, z)], 0.015, "steel_galvanised", sides=8, caps=False)
    posts = round(length / 1.0)
    for i in range(posts + 1):
        x = -half + 0.03 + (length - 0.06) * i / posts
        if 0 < i < posts:
            p.tube([(x, 0, 0), (x, 0, 1.1)], 0.02, "steel_galvanised", sides=8, caps=False)
        p.box((0.11, 0.11, 0.014), (x, 0, 0.007), "steel_dark", 0)
        p.bolts([(x + a * 0.038, b * 0.038, 0.02) for a, b in ((1, 1), (-1, -1))], 0.011, "steel_galvanised")
    p.box((length - 0.02, 0.012, 0.13), (0, 0.022, 0.085), "steel_dark", 0.003, segments=1)
    p.solid_box((length, 0.08, 1.12), (0, 0, 0.56))
    p.finish(shade=0.25)


def gantry_leg():
    """Stands under a walkway whose floor is 4 m up. 3 m across x."""
    p = Piece("gantry_leg")
    for sx in (-1, 1):
        p.beam((sx * 1.35, 0, 0.03), (sx * 1.35, 0, 3.6), "steel_dark", (0.24, 0.26), 0.018, 0.022)
        p.box((0.5, 0.5, 0.05), (sx * 1.35, 0, 0.025), "concrete", 0.01)
        p.box((0.4, 0.4, 0.03), (sx * 1.35, 0, 0.062), "steel_dark", 0.005, segments=1)
        p.bolts([(sx * 1.35 + a * 0.16, b * 0.16, 0.09) for a in (-1, 1) for b in (-1, 1)], 0.024, "steel_galvanised", depth=0.04)
        p.box((0.25, 0.27, 0.32), (sx * 1.35, 0, 0.95), "hazard_stripes", 0.004, segments=1)
        for sy in (-1, 1):
            p.bar((sx * 1.35, sy * 0.12, 3.0), (sx * 1.35, sy * 0.85, 3.6), "steel_dark", (0.09, 0.09))
        p.beam((sx * 1.35, -1.0, 3.7), (sx * 1.35, 1.0, 3.7), "steel_dark", (0.2, 0.2), 0.014, 0.018)
    p.beam((-1.6, 0, 3.52), (1.6, 0, 3.52), "steel_dark", (0.2, 0.24), 0.016, 0.02)
    p.beam((-1.3, 0, 0.55), (1.3, 0, 0.55), "steel_dark", (0.14, 0.16), 0.012, 0.014)
    for a, b in (((-1.25, 0.03, 0.7), (1.25, 0.03, 3.35)), ((1.25, -0.03, 0.7), (-1.25, -0.03, 3.35))):
        p.tube([a, b], 0.028, "steel_galvanised", sides=8)
    p.cylinder(0.2, 0.03, (0, 0, 2.02), "steel_dark", sides=16, rot=turn(x=90), bevel=0.004)
    p.box((0.3, 0.18, 0.4), (1.35, 0.23, 1.6), "paint_white", 0.012)
    p.pipe([(1.35, 0.2, 1.8), (1.35, 0.2, 3.3), (0.6, 0.2, 3.3), (0.6, 0.2, 3.7)], 0.02, "rubber_black", sides=8)
    for sx in (-1, 1):
        p.solid_box((0.3, 0.3, 3.8), (sx * 1.35, 0, 1.9))
    p.solid_box((3.2, 0.3, 0.35), (0, 0, 3.6))
    p.finish(shade=0.4)


# --- Sea gate ---

def sea_gate_frame():
    """Opening 6 m wide and 7 m high, from z 0. The door runs in the slots at y = 0."""
    p = Piece("sea_gate_frame")
    for sx in (-1, 1):
        x = sx * 3.75
        for sy in (-1, 1):
            p.box((1.5, 0.85, 9.6), (x, sy * 0.78, 4.8), "concrete", 0.05)
        p.box((1.1, 0.8, 9.6), (sx * 3.95, 0, 4.8), "concrete", 0)
        for sy in (-1, 1):
            p.box((0.1, 0.12, 9.4), (sx * 3.04, sy * 0.36, 4.7), "steel_worn", 0.01)
            p.box((0.05, 0.6, 7.0), (sx * 2.99, sy * 0.82, 3.5), "hazard_stripes", 0.006, segments=1)
            # Buttress with a lit strip
            p.prism([(0, 0), (0.7, 0), (0.42, 8.6), (0, 9.0)], 0.7, (sx * 4.1, sy * 1.2 + (0.0), 0), "concrete", 0.04,
                rot=(turn(z=90) if sy > 0 else turn(z=-90)) @ turn(x=90) @ Matrix.Translation((0, 0, -0.35)))
            for z in (1.2, 3.4, 5.6, 7.6):
                p.box((0.8, 0.08, 0.1), (sx * 3.9, sy * 1.225, z), "steel_dark", 0.01, segments=1)
            p.box((0.09, 0.05, 1.5), (sx * 3.25, sy * 1.225, 4.4), "light_amber", 0.01, segments=1)
            p.box((0.2, 0.05, 1.7), (sx * 3.25, sy * 1.212, 4.4), "steel_dark", 0.01, segments=1)
        # Hydraulic lifting ram
        p.cylinder(0.15, 5.2, (sx * 3.35, 1.42, 6.3), "paint_orange", sides=18, bevel=0.01)
        p.cylinder(0.085, 3.0, (sx * 3.35, 1.42, 2.4), "chrome", sides=16)
        for z in (3.75, 8.85):
            p.box((0.46, 0.42, 0.22), (sx * 3.35, 1.4, z), "steel_dark", 0.02)
        p.pipe([(sx * 3.6, 1.36, 8.7), (sx * 3.6, 1.36, 9.75), (sx * 1.6, 1.36, 9.75)], 0.05, "steel_galvanised", sides=10, flanges=(0.5, 1.8))
    # Lintel with the hoist
    for sy in (-1, 1):
        p.box((9.0, 0.85, 2.55), (0, sy * 0.78, 8.33), "concrete", 0.05)
        p.box((8.6, 0.08, 0.5), (0, sy * 1.22, 7.33), "hazard_stripes", 0.01, segments=1)
        p.box((9.2, 1.0, 0.18), (0, sy * 0.78, 9.68), "steel_dark", 0.02)
    p.text("INTAKE 02", 0.72, (0, 1.21, 8.6), "lettering", FRONT, depth=0.02, spacing=1.15)
    p.text("MERIDIAN DEEPWORKS", 0.2, (0, 1.21, 8.08), "lettering", FRONT, depth=0.015, spacing=1.4)
    for sx in (-1, 1):
        p.box((1.5, 1.3, 0.95), (sx * 2.2, 0, 10.2), "paint_white", 0.05)
        p.cylinder(0.42, 1.0, (sx * 1.05, 0, 10.15), "steel_worn", sides=24, rot=turn(y=90), bevel=0.02)
        for i in range(7):
            p.box((0.02, 1.0, 0.5), (sx * (1.62 + i * 0.18), 0.17, 10.2), "steel_dark", 0, segments=1)
        p.cylinder(0.13, 0.18, (sx * 3.9, 0.8, 9.9), "light_amber", sides=14, bevel=0.03)
        p.cylinder(0.17, 0.06, (sx * 3.9, 0.8, 9.79), "steel_dark", sides=14)
        p.solid_box((1.5, 2.6, 9.7), (sx * 3.75, 0, 4.85))
    p.cylinder(0.08, 3.4, (0, 0, 10.15), "chrome", sides=12, rot=turn(y=90))
    p.solid_box((9.0, 2.6, 2.7), (0, 0, 8.4))
    p.finish(shade=0.8, extra={"surface": "rock", "children": [
        {"name": "LightLeft", "light": "omni", "at": gd(-3.2, 1.7, 4.4), "color": [1, 0.55, 0.2], "energy": 1.4, "reach": 7},
        {"name": "LightRight", "light": "omni", "at": gd(3.2, 1.7, 4.4), "color": [1, 0.55, 0.2], "energy": 1.4, "reach": 7}]})


def sea_gate_door():
    """6.2 x 7.1 m, 0.4 m thick. Slides straight up by 6.6 m."""
    p = Piece("sea_gate_door")
    p.box((6.2, 0.2, 7.1), (0, 0, 3.55), "steel_worn", 0.02)
    for sy in (-1, 1):
        for x in (-3.0, -1.5, 0, 1.5, 3.0):
            p.box((0.2, 0.16, 7.06), (x, sy * 0.13, 3.54), "paint_navy", 0.02)
        for z in (0.16, 1.5, 2.85, 4.2, 5.55, 6.94):
            p.box((6.18, 0.12, 0.26), (0, sy * 0.13, z), "paint_navy", 0.02)
            if 1 < z < 6:
                p.bolts([(x, sy * 0.2, z) for x in (-2.7, -2.25, -1.2, -0.75, -0.3, 0.3, 0.75, 1.2, 2.25, 2.7)], 0.035, "steel_galvanised", "Y", 0.04)
        p.box((6.16, 0.05, 0.5), (0, sy * 0.2, 0.36), "hazard_stripes", 0.008, segments=1)
        for x in (-2.25, 2.25):
            p.cylinder(0.3, 0.1, (x, sy * 0.15, 6.25), "steel_galvanised", sides=20, rot=turn(x=90), bevel=0.02)
            p.cylinder(0.12, 0.16, (x, sy * 0.17, 6.25), "steel_dark", sides=14, rot=turn(x=90), bevel=0.02)
        for i, x in enumerate((-2.25, -0.75, 0.75, 2.25)):
            p.tube([(x - 0.6, sy * 0.13, 1.68 if i % 2 else 2.7), (x + 0.6, sy * 0.13, 2.7 if i % 2 else 1.68)], 0.04, "steel_dark", sides=8)
    p.text("02", 1.5, (0, 0.2, 3.52), "lettering", FRONT, depth=0.015)
    p.box((6.1, 0.3, 0.09), (0, 0, 0.0), "rubber_black", 0.02)
    p.solid_box((6.2, 0.4, 7.1), (0, 0, 3.55))
    p.finish(shade=0.5)


# --- Controls and small things ---

def gate_console():
    """1.2 m wide desk. The operator stands in front (-z in Godot), looking at the screens."""
    p = Piece("gate_console")
    side = [(-0.42, 0), (0.34, 0), (0.42, 0.72), (0.30, 0.86), (-0.10, 1.02), (-0.24, 1.42), (-0.42, 1.42)]
    for sx in (-1, 1):
        p.prism(side, 0.06, (sx * 0.6 - 0.03, 0, 0), "paint_white", 0.012, rot=turn(z=90) @ turn(x=90))
    p.box((1.14, 0.62, 0.74), (0, -0.06, 0.39), "steel_dark", 0.015)
    p.box((1.2, 0.72, 0.08), (0, -0.04, 0.04), "steel_dark", 0.01)
    slope = turn(x=-math.degrees(math.atan2(0.16, 0.40)))
    p.box((1.14, 0.44, 0.05), (0, 0.10, 0.925), "panel_dark", 0.01, rot=slope)
    face = turn(x=-math.degrees(math.atan2(0.40, 0.14)))
    p.box((1.14, 0.44, 0.04), (0, -0.175, 1.22), "steel_dark", 0.008, rot=face)
    p.box((0.62, 0.34, 0.03), (-0.22, -0.155, 1.225), "screen_cyan", 0, rot=face)
    p.box((0.32, 0.34, 0.03), (0.34, -0.155, 1.225), "screen_cyan", 0, rot=face)
    p.box((1.14, 0.2, 0.36), (0, -0.33, 1.22), "paint_white", 0.012)
    # Keys, switches, big release button
    def on_desk(x, y, lift=0.0):
        return Vector((x, 0.10, 0.925)) + slope @ Vector((0, y, 0.028 + lift))
    for row in range(4):
        for col in range(9):
            p.box((0.034, 0.034, 0.016), on_desk(-0.44 + col * 0.045, -0.12 + row * 0.05), "rubber_black" if (row + col) % 5 else "light_cyan", 0.004, rot=slope, segments=1)
    for i in range(4):
        p.cylinder(0.014, 0.03, on_desk(0.02 + i * 0.05, 0.10), "chrome", sides=10, rot=slope)
        p.cylinder(0.01, 0.012, on_desk(0.02 + i * 0.05, 0.15), "light_amber" if i % 2 else "light_green", sides=10, rot=slope)
    p.box((0.2, 0.2, 0.02), on_desk(0.4, 0.0), "hazard_stripes", 0.004, rot=slope, segments=1)
    p.cylinder(0.065, 0.05, on_desk(0.4, 0.0, 0.02), "light_red", sides=20, rot=slope, bevel=0.012)
    p.cylinder(0.08, 0.02, on_desk(0.4, 0.0, 0.01), "steel_galvanised", sides=20, rot=slope)
    # Card reader slot
    p.box((0.13, 0.06, 0.05), on_desk(0.17, 0.0, 0.015), "steel_dark", 0.01, rot=slope)
    p.box((0.09, 0.008, 0.052), on_desk(0.17, 0.0, 0.018), "light_cyan", 0, rot=slope)
    for i in range(6):
        p.box((0.5, 0.012, 0.016), (-0.26, 0.262, 0.2 + i * 0.045), "rubber_black", 0)
    p.box((0.44, 0.015, 0.5), (0.3, 0.255, 0.38), "paint_white", 0.008)
    p.box((0.03, 0.03, 0.12), (0.14, 0.27, 0.4), "chrome", 0.008)
    p.box((1.15, 0.02, 0.05), (0, 0.262, 0.71), "paint_orange", 0.004, segments=1)
    p.pipe([(-0.45, -0.38, 0.9), (-0.45, -0.5, 0.9), (-0.45, -0.5, 0.05)], 0.035, "rubber_black", sides=10)
    p.solid_box((1.26, 0.86, 1.0), (0, 0, 0.5))
    p.solid_box((1.26, 0.3, 1.42), (0, -0.28, 0.71))
    p.finish(shade=0.3, extra={"children": [{"name": "Light", "light": "omni", "at": gd(0, 0.35, 1.35), "color": [0.25, 0.85, 1.0], "energy": 0.7, "reach": 3.0}]})


def radio_set():
    """A field radio on its case, 0.62 m wide."""
    p = Piece("radio_set")
    p.box((0.62, 0.34, 0.30), (0, 0, 0.17), "paint_navy", 0.03)
    p.box((0.58, 0.03, 0.25), (0, 0.165, 0.17), "steel_dark", 0.01)
    p.box((0.2, 0.01, 0.075), (-0.14, 0.183, 0.23), "screen_cyan", 0)
    for i in range(9):
        p.box((0.2, 0.012, 0.007), (-0.14, 0.182, 0.075 + i * 0.013), "rubber_black", 0)
    for x, z, r in ((0.07, 0.23, 0.032), (0.17, 0.23, 0.032), (0.07, 0.12, 0.022), (0.13, 0.12, 0.022), (0.19, 0.12, 0.022)):
        p.cylinder(r, 0.03, (x, 0.19, z), "rubber_black", sides=18, rot=turn(x=90), bevel=0.005)
        p.box((0.004, 0.006, r), (x, 0.206, z + r * 0.45), "lettering", 0)
    p.cylinder(0.008, 0.012, (0.25, 0.184, 0.26), "light_red", sides=10, rot=turn(x=90))
    p.cylinder(0.008, 0.012, (0.25, 0.184, 0.23), "light_green", sides=10, rot=turn(x=90))
    for sx in (-1, 1):
        p.pipe([(sx * 0.27, 0.19, 0.06), (sx * 0.27, 0.235, 0.06), (sx * 0.27, 0.235, 0.28), (sx * 0.27, 0.19, 0.28)], 0.009, "steel_galvanised", sides=8, bend=0.02)
    p.pipe([(-0.14, 0, 0.31), (-0.14, 0, 0.37), (0.14, 0, 0.37), (0.14, 0, 0.31)], 0.013, "rubber_black", sides=8, bend=0.03)
    p.cylinder(0.014, 0.05, (0.25, -0.1, 0.345), "steel_galvanised", sides=10)
    p.tube([(0.25, -0.1, 0.36), (0.27, -0.12, 0.85), (0.31, -0.15, 1.45)], lambda t: 0.006 - 0.004 * t, "rubber_black", sides=6)
    # Handset on a coiled lead
    p.box((0.05, 0.05, 0.2), (0.36, 0.06, 0.12), "rubber_black", 0.014, rot=turn(y=12))
    coil = [(0.30 + 0.05 * t + 0.012 * math.cos(t * 60), 0.12 + 0.012 * math.sin(t * 60), 0.1 - 0.075 * math.sin(t * math.pi)) for t in [i / 90 for i in range(91)]]
    p.tube(coil, 0.0035, "rubber_black", sides=5)
    p.solid_box((0.66, 0.4, 0.34), (0, 0, 0.17))
    p.finish(shade=0.12, extra={"children": [{"name": "Light", "light": "omni", "at": gd(-0.1, 0.4, 0.3), "color": [0.25, 0.85, 1.0], "energy": 0.35, "reach": 1.6}]})


def keycard():
    """Lies flat, 0.12 x 0.08 m. Scale it up a little when it is a pickup."""
    p = Piece("keycard")
    p.box((0.12, 0.08, 0.004), (0, 0, 0.004), "paint_white", 0.0015)
    p.box((0.12, 0.022, 0.0045), (0, 0.022, 0.0042), "paint_orange", 0)
    p.box((0.026, 0.02, 0.0052), (-0.036, -0.012, 0.0042), "copper", 0)
    p.box((0.05, 0.004, 0.005), (0.022, -0.006, 0.0042), "light_cyan", 0)
    p.box((0.05, 0.004, 0.005), (0.022, -0.016, 0.0042), "rubber_black", 0)
    p.text("MERIDIAN", 0.009, (0.012, 0.022, 0.0066), "lettering", depth=0.0004)
    p.box((0.016, 0.03, 0.006), (0.066, 0.0, 0.004), "steel_galvanised", 0.002)
    p.finish("none")


def valve_wheel():
    """A floor valve. Wheel turns about its own y axis (Godot), 1.05 m up."""
    p = Piece("valve_wheel_wheel")
    ring = [(math.cos(i / 32 * TAU) * 0.34, math.sin(i / 32 * TAU) * 0.34, 0.03) for i in range(32)]
    p.tube(ring, 0.026, "paint_orange", sides=10, closed=True)
    for i in range(5):
        a = i / 5 * TAU
        p.tube([(0, 0, -0.01), (math.cos(a) * 0.17, math.sin(a) * 0.17, 0.0), (math.cos(a) * 0.335, math.sin(a) * 0.335, 0.03)], 0.017, "paint_orange", sides=8)
    p.cylinder(0.065, 0.07, (0, 0, 0), "steel_worn", sides=18, bevel=0.01)
    p.cylinder(0.03, 0.05, (0, 0, 0.05), "chrome", sides=6)
    p.finish("none", shade=0.15, scene=False)
    p = Piece("valve_wheel")
    p.cylinder(0.32, 0.04, (0, 0, 0.02), "steel_dark", sides=28, bevel=0.008)
    p.bolts([(math.cos(i / 8 * TAU) * 0.27, math.sin(i / 8 * TAU) * 0.27, 0.05) for i in range(8)], 0.022, "steel_galvanised", depth=0.03)
    p.lathe([(0.2, 0.04), (0.17, 0.1), (0.15, 0.2), (0.21, 0.32), (0.22, 0.44), (0.17, 0.56), (0.11, 0.62)], (0, 0, 0), "paint_teal", 28)
    for sx in (-1, 1):
        p.cylinder(0.15, 0.42, (sx * 0.3, 0, 0.38), "paint_teal", sides=22, rot=turn(y=90))
        p.cylinder(0.215, 0.05, (sx * 0.52, 0, 0.38), "steel_dark", sides=24, rot=turn(y=90), bevel=0.008)
        for i in range(8):
            a = i / 8 * TAU
            p.cylinder(0.016, 0.09, (sx * 0.52, math.cos(a) * 0.18, 0.38 + math.sin(a) * 0.18), "steel_galvanised", sides=6, rot=turn(y=90))
    p.cylinder(0.16, 0.04, (0, 0, 0.62), "steel_dark", sides=22, bevel=0.006)
    p.cylinder(0.08, 0.16, (0, 0, 0.72), "steel_dark", sides=16, bevel=0.01)
    p.cylinder(0.028, 0.34, (0, 0, 0.92), "chrome", sides=12)
    for sy in (-1, 1):
        p.bar((0, sy * 0.09, 0.66), (0, sy * 0.05, 0.9), "steel_dark", (0.05, 0.02))
    # Gauge
    p.pipe([(0.14, 0.1, 0.5), (0.24, 0.2, 0.5), (0.24, 0.2, 0.78)], 0.014, "copper", sides=8)
    p.cylinder(0.08, 0.05, (0.24, 0.2, 0.84), "steel_dark", sides=20, rot=turn(x=70), bevel=0.008)
    p.cylinder(0.068, 0.054, (0.24, 0.201, 0.841), "lettering", sides=20, rot=turn(x=70))
    p.bar((0.24, 0.231, 0.85), (0.27, 0.227, 0.88), "paint_orange", (0.006, 0.004), 0)
    p.solid_cylinder(0.3, 0.66, (0, 0, 0.33))
    p.solid_box((1.08, 0.42, 0.6), (0, 0, 0.36))
    p.solid_cylinder(0.36, 0.1, (0, 0, 1.06))
    p.finish(shade=0.25, extra={"children": [{"name": "Wheel", "mesh": "valve_wheel_wheel", "at": gd(0, 0, 1.06)}]})


def wall_lever():
    """Mounts on a wall behind it. Arm pivots about its own x axis; it stands up at rest."""
    p = Piece("wall_lever_arm")
    p.cylinder(0.05, 0.13, (0, 0, 0), "steel_worn", sides=16, rot=turn(y=90), bevel=0.008)
    p.bar((0, 0, 0), (0, 0.06, 0.34), "steel_galvanised", (0.045, 0.024), 0.006)
    p.cylinder(0.026, 0.15, (0, 0.077, 0.42), "paint_orange", sides=14, rot=turn(x=-10), bevel=0.01)
    p.finish("none", shade=0.1, scene=False)
    p = Piece("wall_lever")
    p.box((0.46, 0.05, 0.86), (0, 0.025, 0.43), "paint_white", 0.015)
    p.box((0.32, 0.1, 0.66), (0, 0.09, 0.43), "steel_dark", 0.015)
    for sx in (-1, 1):
        p.box((0.035, 0.12, 0.5), (sx * 0.1, 0.18, 0.40), "hazard_stripes", 0.008)
    p.box((0.16, 0.02, 0.5), (0, 0.145, 0.40), "rubber_black", 0)
    p.cylinder(0.022, 0.03, (-0.1, 0.15, 0.71), "light_red", sides=14, rot=turn(x=90))
    p.cylinder(0.022, 0.03, (0.1, 0.15, 0.71), "light_green", sides=14, rot=turn(x=90))
    p.text("BREAKER", 0.045, (0, 0.142, 0.715), "lettering", FRONT, depth=0.002)
    p.bolts([(a * 0.2, 0.055, 0.43 + b * 0.39) for a in (-1, 1) for b in (-1, 1)], 0.014, "steel_galvanised", "Y")
    p.pipe([(0, 0.06, 0.84), (0, 0.06, 1.25)], 0.025, "steel_galvanised", sides=10)
    p.solid_box((0.46, 0.24, 0.86), (0, 0.12, 0.43))
    p.finish(shade=0.15, extra={"children": [{"name": "Arm", "mesh": "wall_lever_arm", "at": gd(0, 0.18, 0.40)}]})


def light_mast():
    """6 m mast with two floodlights that face the front."""
    p = Piece("light_mast")
    p.cylinder(0.34, 0.25, (0, 0, 0.125), "concrete", sides=16, bevel=0.02)
    p.box((0.4, 0.4, 0.03), (0, 0, 0.26), "steel_dark", 0.005, segments=1)
    p.bolts([(a * 0.15, b * 0.15, 0.3) for a in (-1, 1) for b in (-1, 1)], 0.022, "steel_galvanised", depth=0.05)
    p.cylinder(0.085, 5.4, (0, 0, 2.97), "steel_galvanised", top=0.055, sides=16)
    p.cylinder(0.1, 0.4, (0, 0, 1.6), "hazard_stripes", sides=16)
    p.box((0.22, 0.14, 0.34), (0, 0.12, 1.1), "paint_white", 0.012)
    p.beam((-0.75, 0, 5.62), (0.75, 0, 5.62), "steel_dark", (0.09, 0.1), 0.012, 0.012)
    tilt = turn(x=-32)
    for sx in (-1, 1):
        at = Vector((sx * 0.5, 0.12, 5.78))
        p.box((0.52, 0.16, 0.36), at, "steel_dark", 0.025, rot=tilt)
        p.box((0.45, 0.02, 0.29), at + tilt @ Vector((0, 0.085, 0)), "light_white", 0, rot=tilt)
        for i in range(6):
            p.box((0.46, 0.08, 0.012), at + tilt @ Vector((0, -0.11, -0.13 + i * 0.05)), "steel_galvanised", 0, rot=tilt)
        p.box((0.54, 0.12, 0.02), at + tilt @ Vector((0, 0.13, 0.19)), "steel_dark", 0, rot=tilt)
        for s in (-1, 1):
            p.bar(at + Vector((s * 0.28, 0, 0)), (at.x + s * 0.28, 0, 5.62), "steel_galvanised", (0.02, 0.04))
    p.pipe([(0.1, 0.1, 1.25), (0.1, 0.07, 5.3), (0.3, 0.05, 5.55)], 0.012, "rubber_black", sides=6)
    p.solid_cylinder(0.34, 0.3, (0, 0, 0.15))
    p.solid_box((0.2, 0.2, 5.8), (0, 0, 2.9))
    p.finish(shade=0.2, extra={"children": [{"name": "Light", "light": "spot", "at": gd(0, 0.35, 5.75), "turn": [-38, 0, 0], "angle": 52, "color": [0.82, 0.92, 1.0], "energy": 5.0, "reach": 20}]})


def breaker_box():
    p = Piece("breaker_box")
    p.box((0.7, 0.26, 1.1), (0, 0.13, 0.55), "paint_white", 0.02)
    p.box((0.62, 0.02, 1.0), (0, 0.268, 0.55), "steel_dark", 0.008)
    p.box((0.56, 0.02, 0.62), (0, 0.276, 0.68), "paint_white", 0.01)
    p.box((0.56, 0.02, 0.24), (0, 0.276, 0.2), "hazard_stripes", 0.008, segments=1)
    p.prism([(-0.11, 0), (0.11, 0), (0, 0.19)], 0.01, (0, 0.285, 0.72), "paint_orange", rot=FRONT)
    p.prism([(0.02, 0.0), (-0.04, 0.075), (-0.005, 0.075), (-0.02, 0.14), (0.04, 0.06), (0.005, 0.06)], 0.014, (0, 0.285, 0.735), "rubber_black", rot=FRONT)
    p.text("440 V", 0.06, (0, 0.287, 0.62), "steel_dark", FRONT, depth=0.003)
    for x, m in ((-0.2, "light_red"), (0.0, "light_amber"), (0.2, "light_green")):
        p.cylinder(0.02, 0.03, (x, 0.29, 0.46), m, sides=12, rot=turn(x=90))
    p.box((0.04, 0.05, 0.16), (0.24, 0.3, 0.7), "chrome", 0.01)
    for sx in (-1, 0, 1):
        p.pipe([(sx * 0.2, 0.13, 1.08), (sx * 0.2, 0.13, 1.6)], 0.032, "steel_galvanised", sides=10)
        p.cylinder(0.045, 0.06, (sx * 0.2, 0.13, 1.12), "steel_dark", sides=12, bevel=0.006)
    p.solid_box((0.7, 0.3, 1.1), (0, 0.15, 0.55))
    p.finish(shade=0.2)


def resonance_beacon():
    """Tripod tide beacon, 2.6 m. Spinner turns about y, Glow is everything that shines."""
    p = Piece("resonance_beacon_spinner")
    for radius, z, size in ((0.62, 0.0, 0.05), (0.5, 0.19, 0.032)):
        ring = [(math.cos(i / 48 * TAU) * radius, math.sin(i / 48 * TAU) * radius, z) for i in range(48)]
        p.tube(ring, size, "steel_dark", sides=10, closed=True)
    for i in range(6):
        rot = turn(z=i * 60)
        p.box((0.16, 0.13, 0.17), rot @ Vector((0.62, 0, 0.0)), "paint_orange", 0.02, rot=rot)
        p.box((0.05, 0.05, 0.2), rot @ Vector((0.56, 0, 0.1)), "steel_galvanised", 0.008, rot=rot)
        p.bar(rot @ Vector((0.13, 0, 0.05)), rot @ Vector((0.56, 0, 0.0)), "steel_galvanised", (0.035, 0.05))
    p.cylinder(0.15, 0.12, (0, 0, 0.05), "steel_worn", sides=20, bevel=0.012)
    p.finish("none", shade=0.2, scene=False)

    p = Piece("resonance_beacon_glow")
    p.lathe([(0.0, 0.0), (0.12, 0.03), (0.155, 0.16), (0.155, 0.62), (0.11, 0.76), (0.0, 0.8)], (0, 0, 0), "beacon_glow", 24)
    ring = [(math.cos(i / 48 * TAU) * 0.62, math.sin(i / 48 * TAU) * 0.62, 0.06) for i in range(48)]
    p.tube(ring, 0.022, "beacon_glow", sides=8, closed=True)
    for i in range(3):
        rot = turn(z=30 + i * 120)
        p.box((0.02, 0.06, 0.34), rot @ Vector((0.255, 0, -0.42)), "beacon_glow", 0, rot=rot)
    p.finish("none", unwrap=True, scene=False)

    p = Piece("resonance_beacon")
    p.lathe([(0.22, 0.62), (0.27, 0.68), (0.27, 1.16), (0.21, 1.24)], (0, 0, 0), "paint_white", 32)
    p.cylinder(0.285, 0.05, (0, 0, 0.8), "steel_dark", sides=32, bevel=0.01)
    p.cylinder(0.285, 0.05, (0, 0, 1.13), "steel_dark", sides=32, bevel=0.01)
    p.lathe([(0.10, 0.36), (0.17, 0.42), (0.2, 0.62)], (0, 0, 0), "steel_dark", 24)
    p.cylinder(0.035, 0.42, (0, 0, 0.2), "chrome", sides=12)
    p.cylinder(0.13, 0.05, (0, 0, 0.025), "steel_dark", sides=20, bevel=0.008)
    for i in range(3):
        rot = turn(z=90 + i * 120)
        for side in (-1, 1):
            p.bar(rot @ Vector((0.2, side * 0.055, 1.02)), rot @ Vector((0.98, side * 0.04, 0.1)), "paint_orange", (0.03, 0.09), 0.008)
        p.cylinder(0.03, 0.62, rot @ Vector((0.42, 0, 0.45)), "chrome", sides=10, rot=rot @ turn(y=62))
        p.cylinder(0.045, 0.34, rot @ Vector((0.31, 0, 0.51)), "steel_dark", sides=12, rot=rot @ turn(y=62), bevel=0.006)
        p.box((0.09, 0.2, 0.09), rot @ Vector((0.98, 0, 0.1)), "steel_worn", 0.012, rot=rot)
        p.cylinder(0.19, 0.045, rot @ Vector((1.02, 0, 0.022)), "steel_dark", sides=18, bevel=0.01)
        p.bolts([rot @ Vector((1.02 + math.cos(a) * 0.13, math.sin(a) * 0.13, 0.055)) for a in (0.8, 2.4, 3.9, 5.5)], 0.02, "steel_galvanised", depth=0.03)
        p.box((0.05, 0.12, 0.42), rot @ turn(z=60) @ Vector((0.27, 0, 0.95)), "steel_dark", 0.012, rot=rot @ turn(z=60))
        # Upper cage over the core
        p.bar(rot @ Vector((0.21, 0, 1.24)), rot @ Vector((0.25, 0, 1.96)), "steel_galvanised", (0.03, 0.03))
        p.bar(rot @ Vector((0.25, 0, 1.96)), rot @ Vector((0.08, 0, 2.14)), "steel_galvanised", (0.03, 0.03))
    p.cylinder(0.12, 0.09, (0, 0, 2.15), "paint_orange", sides=20, bevel=0.015)
    p.cylinder(0.02, 0.36, (0, 0, 2.36), "steel_galvanised", sides=8)
    p.cylinder(0.035, 0.07, (0, 0, 2.56), "light_red", sides=12, bevel=0.01)
    p.box((0.2, 0.03, 0.13), (0, 0.272, 0.97), "screen_cyan", 0)
    p.text("TB", 0.09, (-0.0, -0.275, 0.97), "steel_dark", BACK, depth=0.003)
    p.solid_cylinder(0.36, 2.2, (0, 0, 1.1))
    for i in range(3):
        rot = turn(z=90 + i * 120)
        p.solid_box((0.9, 0.16, 0.16), rot @ Vector((0.62, 0, 0.52)), rot @ turn(y=50))
    p.finish(shade=0.3, extra={"children": [
        {"name": "Spinner", "mesh": "resonance_beacon_spinner", "at": gd(0, 0, 1.5)},
        {"name": "Glow", "mesh": "resonance_beacon_glow", "at": gd(0, 0, 1.24)},
        {"name": "Light", "light": "omni", "at": gd(0, 0, 1.75), "color": [1.0, 0.42, 0.14], "energy": 3.0, "reach": 10}]})


k.reset()
container("container_a", "paint_navy", "MDWU 204118")
container("container_b", "paint_teal", "MDWU 118820")
container("container_c", "paint_rust_red", "MDWU 330457")
container("container_open", "paint_navy", "MDWU 207731", opened=True)
steel_deck_4x4()
steel_ramp_4x6()
steel_stairs_3m()
steel_post_4m()
railing(2, "railing_2m")
railing(4, "railing_4m")
gantry_leg()
sea_gate_frame()
sea_gate_door()
gate_console()
radio_set()
keycard()
valve_wheel()
wall_lever()
light_mast()
breaker_box()
resonance_beacon()
k.export("industrial", "outpost")
