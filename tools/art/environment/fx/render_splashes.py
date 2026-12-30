"""Blender: renders water splash flipbooks from merging droplets.

    blender -b --python fx/render_splashes.py -- <crown|burst|blob>

Each frame stores the surface direction in RGB and coverage in alpha, so the
game can light the water. Frames go to temp/env_flip/<name>/.
"""
import math
import os
import random
import sys
import bpy
from mathutils import Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..", ".."))
NAME = sys.argv[sys.argv.index("--") + 1]
FRAMES = 32
SIZE = 256
random.seed({"crown": 3, "burst": 8, "blob": 5}[NAME])


def build_jets():
    """Each jet is (direction, speed, thickness, start delay)."""
    jets = []
    if NAME == "crown":
        count = 26
        for i in range(count):
            angle = i / count * math.tau + random.uniform(-0.1, 0.1)
            lean = random.uniform(0.3, 0.62)
            direction = Vector((math.cos(angle) * lean, math.sin(angle) * lean, 1)).normalized()
            jets.append((direction, random.uniform(1.9, 4.3), random.uniform(0.026, 0.05), random.uniform(0, 0.05)))
        for _ in range(16):
            direction = Vector((random.gauss(0, 0.15), random.gauss(0, 0.15), 1)).normalized()
            jets.append((direction, random.uniform(2.8, 5.2), random.uniform(0.022, 0.05), random.uniform(0.0, 0.14)))
    elif NAME == "burst":
        for _ in range(58):
            direction = Vector((random.gauss(0, 1), random.gauss(0, 0.4), random.gauss(0, 1))).normalized()
            jets.append((direction, random.uniform(0.7, 3.0), random.uniform(0.022, 0.052), random.uniform(0, 0.05)))
    return jets


def droplets(time, jets):
    """Places and radii of every droplet at a time in seconds."""
    result = []
    gravity = 6.5 if NAME == "crown" else 1.2
    # Thin sheets hang between neighbouring jets of the crown and tear as it rises.
    lanes = [(jet, 24, 1.0) for jet in jets]
    if NAME == "crown":
        for i in range(26):
            for blend in (0.2, 0.4, 0.6, 0.8):
                a, b = jets[i], jets[(i + 1) % 26]
                lanes.append(((a[0].lerp(b[0], blend).normalized(), a[1] * (1 - blend) + b[1] * blend, 0.03, 0.02), 16, 0.62))
    for (direction, speed, thickness, delay), count, top in lanes:
        age = time - delay
        if age <= 0:
            continue
        for k in range(count):
            share = (0.12 + 0.88 * k / (count - 1)) * top
            wander = math.sin(k * 0.9 + speed * 31) * 0.035 * age * 3
            jitter = Vector((wander, math.cos(k * 1.3 + speed * 40) * 0.05 * age, wander * 0.4))
            place = direction * speed * share * age * (1 - 0.28 * age) + jitter - Vector((0, 0, gravity * age * age * 0.5))
            beads = 0.5 + 0.5 * math.sin(k * 1.9 + speed * 9)
            # Strands pinch into beads as they stretch.
            pinch = min(1.0, age * 2.2)
            radius = thickness * ((1 - pinch) + pinch * (0.25 + 1.35 * beads ** 2)) * (1.5 if k == count - 1 else 1.0)
            if top < 1.0:
                radius = 0.03 * max(0.0, 1.0 - age / (0.2 + 0.22 * beads))
            radius *= max(0.0, 1.0 - (age / (0.66 + 0.3 * share)) ** 2.4) * min(1.0, age * 14 + 0.5)
            if radius > 0.006 and (NAME != "crown" or place.z > -0.05):
                result.append((place, radius))
    return result


def blob(time):
    """A wobbling lump of water that slowly breaks up."""
    result = []
    for i in range(16):
        rng = random.Random(i)
        home = Vector((rng.gauss(0, 0.2), rng.gauss(0, 0.2), rng.gauss(0, 0.2)))
        swing = Vector((math.sin(time * math.tau * rng.choice((1, 2)) + i), math.cos(time * math.tau + i * 2.1), math.sin(time * math.tau + i * 1.3))) * 0.11
        result.append((home + swing, rng.uniform(0.14, 0.3)))
    return result


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 10
    scene.cycles.use_denoising = False
    scene.render.threads_mode = "FIXED"
    scene.render.threads = 4
    scene.render.film_transparent = True
    scene.render.resolution_x = scene.render.resolution_y = SIZE
    scene.view_settings.view_transform = "Raw"
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"

    material = bpy.data.materials.new("normals")
    material.use_nodes = True
    nodes, links = material.node_tree.nodes, material.node_tree.links
    nodes.clear()
    geometry = nodes.new("ShaderNodeNewGeometry")
    turn = nodes.new("ShaderNodeVectorTransform")
    turn.vector_type, turn.convert_from, turn.convert_to = "NORMAL", "WORLD", "CAMERA"
    half = nodes.new("ShaderNodeVectorMath")
    half.operation = "MULTIPLY_ADD"
    half.inputs[1].default_value = (0.5, 0.5, -0.5)
    half.inputs[2].default_value = (0.5, 0.5, 0.5)
    glow = nodes.new("ShaderNodeEmission")
    out = nodes.new("ShaderNodeOutputMaterial")
    links.new(geometry.outputs["Normal"], turn.inputs[0])
    links.new(turn.outputs[0], half.inputs[0])
    links.new(half.outputs[0], glow.inputs[0])
    links.new(glow.outputs[0], out.inputs[0])

    camera = bpy.data.objects.new("camera", bpy.data.cameras.new("camera"))
    camera.data.type = "ORTHO"
    camera.data.ortho_scale = {"crown": 2.4, "burst": 2.7, "blob": 1.7}[NAME]
    camera.location = (0, -6, 1.02 if NAME == "crown" else 0)
    camera.rotation_euler = (math.pi / 2, 0, 0)
    scene.collection.objects.link(camera)
    scene.camera = camera

    jets = build_jets()
    folder = os.path.join(ROOT, "temp", "env_flip", NAME)
    os.makedirs(folder, exist_ok=True)
    for frame in range(FRAMES):
        data = bpy.data.metaballs.new("water")
        data.resolution = data.render_resolution = 0.028 if NAME == "blob" else 0.017
        data.threshold = 0.25
        data.materials.append(material)
        obj = bpy.data.objects.new("water%d" % frame, data)
        scene.collection.objects.link(obj)
        share = frame / (FRAMES if NAME == "blob" else FRAMES - 1)
        for place, radius in (blob(share) if NAME == "blob" else droplets(0.03 + share * 0.9, jets)):
            ball = data.elements.new()
            ball.co = place
            ball.radius = radius * 1.7
        scene.render.filepath = os.path.join(folder, "%02d.png" % frame)
        bpy.ops.render.render(write_still=True)
        bpy.data.objects.remove(obj)
        bpy.data.metaballs.remove(data)


main()
