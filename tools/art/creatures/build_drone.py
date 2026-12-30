"""Sentinel drone: a 1.2 m armoured guard machine. blender -b --python build_drone.py -- out.glb"""

import math
import os
import sys

import bpy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from shapes import export, material, reset

reset()
PLATE = material("Plate", (0.62, 0.65, 0.68), 0.55, 0.38)
DARK = material("Dark", (0.045, 0.05, 0.06), 0.8, 0.45)
HAZARD = material("Hazard", (0.75, 0.22, 0.05), 0.3, 0.45)
LENS = material("Lens", (0.02, 0.0, 0.0), 0.0, 0.05, (1.0, 0.32, 0.08), 8.0)


def finish(made, skin, bevel=0.0, solid=0.0):
    if solid:
        modifier = made.modifiers.new("Solid", "SOLIDIFY")
        modifier.thickness = solid
    if bevel:
        modifier = made.modifiers.new("Bevel", "BEVEL")
        modifier.width, modifier.segments, modifier.limit_method = bevel, 3, "ANGLE"
    made.data.materials.append(skin)
    return made


def tube(radius, length, location, rotation, skin, top=None, sides=32, bevel=0.012):
    bpy.ops.mesh.primitive_cone_add(vertices=sides, radius1=radius, radius2=radius if top is None else top, depth=length, location=location, rotation=rotation)
    return finish(bpy.context.object, skin, bevel)


def ring(major, minor, location, rotation, skin):
    bpy.ops.mesh.primitive_torus_add(major_radius=major, minor_radius=minor, major_segments=40, minor_segments=12, location=location, rotation=rotation)
    return finish(bpy.context.object, skin)


def box(size, location, rotation, skin, bevel=0.012):
    bpy.ops.mesh.primitive_cube_add(size=1, location=location, rotation=rotation)
    made = bpy.context.object
    made.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return finish(made, skin, bevel)


def shell(lat_from, lat_to, lon_from, lon_to, radius, skin, squash=(1, 1.08, 0.86)):
    """A curved armour plate cut from a sphere. Longitude 0 faces forward."""
    vertices, faces, n, m = [], [], 14, 10
    for i in range(m + 1):
        lat = math.radians(lat_from + (lat_to - lat_from) * i / m)
        for j in range(n + 1):
            lon = math.radians(lon_from + (lon_to - lon_from) * j / n)
            vertices.append((math.cos(lat) * math.sin(lon) * radius * squash[0], math.cos(lat) * math.cos(lon) * radius * squash[1], math.sin(lat) * radius * squash[2]))
    for i in range(m):
        for j in range(n):
            a = i * (n + 1) + j
            faces.append((a, a + n + 1, a + n + 2, a + 1))
    mesh = bpy.data.meshes.new("Shell")
    mesh.from_pydata(vertices, [], faces)
    made = bpy.data.objects.new("Shell", mesh)
    bpy.context.scene.collection.objects.link(made)
    return finish(made, skin, 0.010, 0.045)


def join(name, parts, origin=(0, 0, 0)):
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
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(35))


FORWARD = (-math.pi / 2, 0, 0)
bpy.ops.mesh.primitive_uv_sphere_add(segments=40, ring_count=24, radius=0.40)
core = bpy.context.object
core.scale = (1, 1.08, 0.86)
bpy.ops.object.transform_apply(scale=True)
parts = [finish(core, DARK)]
for lon in (90, 180, 270):
    parts.append(shell(12, 62, lon - 40, lon + 40, 0.455, PLATE))
    parts.append(shell(-62, -12, lon - 40, lon + 40, 0.455, PLATE))
parts += [shell(26, 66, -38, 38, 0.455, PLATE), shell(-66, -30, -38, 38, 0.455, PLATE), shell(68, 88, 0, 350, 0.47, HAZARD)]
# Eye housing.
parts += [tube(0.21, 0.14, (0, 0.39, 0), FORWARD, DARK), ring(0.135, 0.03, (0, 0.47, 0), (math.pi / 2, 0, 0), DARK), ring(0.205, 0.022, (0, 0.485, 0), (math.pi / 2, 0, 0), PLATE)]
for a in range(8):
    angle = math.tau * a / 8
    parts.append(box((0.03, 0.05, 0.05), (math.cos(angle) * 0.245, 0.44, math.sin(angle) * 0.245), (0, -angle, 0), HAZARD, 0.006))
# Antennae and keel gun.
parts += [tube(0.012, 0.42, (0.10, -0.12, 0.52), (0.35, 0.12, 0), DARK, 0.004, 8, 0), tube(0.012, 0.30, (-0.10, -0.12, 0.47), (0.35, -0.12, 0), DARK, 0.004, 8, 0)]
parts += [box((0.13, 0.42, 0.12), (0, 0.12, -0.42), (0, 0, 0), DARK), tube(0.042, 0.42, (0, 0.46, -0.42), FORWARD, PLATE), tube(0.055, 0.08, (0, 0.65, -0.42), FORWARD, DARK)]
join("Hull", parts)
bpy.ops.mesh.primitive_uv_sphere_add(segments=28, ring_count=16, radius=0.105, location=(0, 0.425, 0))
finish(bpy.context.object, LENS)
join("Lens", [bpy.context.object], (0, 0.425, 0))
# Three thruster pods.
for number, angle in enumerate((90, 210, 330), 1):
    a = math.radians(angle)
    x, z = math.cos(a) * 0.66, math.sin(a) * 0.60
    pod = [ring(0.165, 0.045, (x, -0.10, z), (math.pi / 2, 0, 0), PLATE), tube(0.17, 0.20, (x, -0.14, z), FORWARD, DARK, 0.13), tube(0.05, 0.26, (x, -0.10, z), FORWARD, HAZARD, 0.02),
           box((0.30, 0.09, 0.06), (math.cos(a) * 0.48, -0.08, math.sin(a) * 0.44), (0, -a, 0), DARK), tube(0.105, 0.02, (x, -0.245, z), FORWARD, LENS)]
    join("Pod%d" % number, pod, (x, -0.10, z))
export(sys.argv[-1])
