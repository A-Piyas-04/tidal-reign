"""Blender: simplifies downloaded models and writes them where build_kits.gd finds them.

    blender -b --python convert_props.py -- [id ...]

Each model becomes temp/env_built/<kit>/<name>.glb plus <name>.json, and its textures
are copied into game/assets/textures/props/<id>/.
"""
import json
import os
import re
import shutil
import sys
import bpy
import bmesh
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from props_config import PROPS

ROOT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
SOURCE = os.path.join(ROOT, "tools", "downloads", "polyhaven", "models")
BUILT = os.path.join(ROOT, "temp", "env_built")
TEXTURES = os.path.join(ROOT, "game", "assets", "textures", "props")


def triangles(obj):
    return sum(len(p.vertices) - 2 for p in obj.data.polygons)


def activate(obj):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj


def decimate(obj, target):
    count = triangles(obj)
    if target <= 0 or count <= target:
        return
    activate(obj)
    # glTF splits vertices along UV seams, which stops edges from collapsing.
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.remove_doubles(threshold=0.0002)
    bpy.ops.object.mode_set(mode="OBJECT")
    if obj.data.has_custom_normals:
        bpy.ops.mesh.customdata_custom_splitnormals_clear()
    count = triangles(obj)
    modifier = obj.modifiers.new("Decimate", "DECIMATE")
    modifier.ratio = target / count
    modifier.use_collapse_triangulate = True
    bpy.ops.object.modifier_apply(modifier=modifier.name)


def thin(obj, target, seed=1):
    """Keeps a random share of the separate cards and enlarges them to fill the gaps."""
    mesh = obj.data
    if triangles(obj) <= target:
        return
    count = len(mesh.vertices)
    parent = np.arange(count)
    edges = np.empty(len(mesh.edges) * 2, np.int32)
    mesh.edges.foreach_get("vertices", edges)
    edges = edges.reshape(-1, 2)
    # Label connected pieces by spreading the smallest index.
    while True:
        low = np.minimum(parent[edges[:, 0]], parent[edges[:, 1]])
        before = parent.copy()
        np.minimum.at(parent, edges[:, 0], low)
        np.minimum.at(parent, edges[:, 1], low)
        parent = parent[parent]
        if (before == parent).all():
            break
    labels, index = np.unique(parent, return_inverse=True)
    share = target / triangles(obj)
    rng = np.random.default_rng(seed)
    keep = rng.random(len(labels)) < share
    places = np.empty(count * 3, np.float32)
    mesh.vertices.foreach_get("co", places)
    places = places.reshape(-1, 3)
    sizes = np.bincount(index)
    centres = np.stack([np.bincount(index, places[:, i]) / sizes for i in range(3)], 1)
    grow = min(share ** -0.42, 2.6)
    places = centres[index] + (places - centres[index]) * grow
    mesh.vertices.foreach_set("co", places.astype(np.float32).ravel())
    doomed = np.nonzero(~keep[index])[0]
    build = bmesh.new()
    build.from_mesh(mesh)
    build.verts.ensure_lookup_table()
    bmesh.ops.delete(build, geom=[build.verts[i] for i in doomed], context="VERTS")
    build.to_mesh(mesh)
    build.free()
    mesh.update()


def join(objects, name):
    activate(objects[0])
    for obj in objects:
        obj.select_set(True)
    if len(objects) > 1:
        bpy.ops.object.join()
    result = bpy.context.view_layer.objects.active
    result.name = name
    return result


def rest_on_ground(objects, reference):
    points = np.array([reference.matrix_world @ v.co for v in reference.data.vertices])
    low, high = points.min(0), points.max(0)
    shift = np.array([(low[0] + high[0]) / 2, (low[1] + high[1]) / 2, low[2]])
    for obj in objects:
        obj.data.transform(obj.matrix_world)
        obj.matrix_world.identity()
        obj.data.transform(__import__("mathutils").Matrix.Translation(-shift.astype(float)))
    return (high - low).tolist()


def copy_textures(asset):
    folder = os.path.join(SOURCE, asset)
    data = json.load(open(os.path.join(folder, asset + ".gltf"), encoding="utf-8"))
    out = os.path.join(TEXTURES, asset.lower())
    os.makedirs(out, exist_ok=True)

    def place(slot):
        if not slot:
            return None
        uri = data["images"][data["textures"][slot["index"]]["source"]]["uri"]
        name = re.sub(r"_[124]k(?=\.)", "", os.path.basename(uri)).replace("_nor_gl", "_nor").lower()
        shutil.copyfile(os.path.join(folder, uri), os.path.join(out, name))
        return "res://assets/textures/props/%s/%s" % (asset.lower(), name)

    materials = {}
    for material in data.get("materials", []):
        pbr = material.get("pbrMetallicRoughness", {})
        materials[material["name"]] = {
            "albedo": place(pbr.get("baseColorTexture")), "arm": place(pbr.get("metallicRoughnessTexture")),
            "normal": place(material.get("normalTexture")), "emission": place(material.get("emissiveTexture")),
            "alpha": material.get("alphaMode", "OPAQUE"), "double": material.get("doubleSided", False)}
    return materials


def convert(asset, kit, target, collision, options):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    materials = copy_textures(asset)
    bpy.ops.import_scene.gltf(filepath=os.path.join(SOURCE, asset, asset + ".gltf"))
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    for obj in meshes:
        if obj.data.users > 1:
            obj.data = obj.data.copy()
        world = obj.matrix_world.copy()
        obj.parent = None
        obj.matrix_world = world
    if "only" in options:
        kept = [o for o in meshes if any(any(word in (m.name if m else "") for word in options["only"]) for m in o.data.materials)]
        for obj in meshes:
            if obj not in kept:
                bpy.data.objects.remove(obj)
        meshes = kept
    base = options.get("name", asset)
    pieces = []
    if options.get("split"):
        meshes.sort(key=lambda o: o.name)
        groups = [("%s_%s" % (base, "abcdefghijklmnopqrstuvwxyz"[i]), [o]) for i, o in enumerate(meshes[:26])]
    else:
        groups = [(base, meshes)]
    for name, objects in groups:
        piece = join(objects, name)
        if options.get("tree"):
            activate(piece)
            bpy.ops.object.mode_set(mode="EDIT")
            bpy.ops.mesh.separate(type="MATERIAL")
            bpy.ops.object.mode_set(mode="OBJECT")
            parts = list(bpy.context.selected_objects)
            for part in parts:
                label = part.data.materials[part.data.polygons[0].material_index].name
                print("tree part", label, triangles(part))
                if "leaves" in label:
                    decimate(part, triangles(part) // 3)
                    thin(part, target * 0.72)
                elif "branches" in label:
                    decimate(part, int(target * 0.14))
                else:
                    decimate(part, int(target * 0.14))
                    trunk = part.copy()
                    trunk.data = part.data.copy()
                    bpy.context.collection.objects.link(trunk)
            piece = join(parts, name)
        elif options.get("thin"):
            thin(piece, target)
        else:
            decimate(piece, target)
        extra = None
        if collision == "mesh":
            extra = piece.copy()
            extra.data = piece.data.copy()
            bpy.context.collection.objects.link(extra)
            decimate(extra, max(400, min(int(triangles(piece) * 0.12), 4500)))
        elif collision == "trunk":
            extra = trunk
            decimate(extra, 500)
        size = rest_on_ground([piece] + ([extra] if extra else []), piece)
        if extra:
            extra.name = name + "__col"
        activate(piece)
        bpy.ops.object.shade_smooth()
        pieces.append({"name": name, "collision": "mesh" if extra else collision, "size": [size[0], size[2], size[1]]})
        print("PIECE", name, triangles(piece), "tris", [round(s, 2) for s in size], "col", triangles(extra) if extra else collision, flush=True)
    for material in bpy.data.materials:
        material.use_nodes = False
    folder = os.path.join(BUILT, kit)
    os.makedirs(folder, exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    bpy.ops.export_scene.gltf(filepath=os.path.join(folder, base + ".glb"), export_format="GLB", export_image_format="NONE",
        export_yup=True, export_apply=True, export_animations=False, export_normals=True, export_tangents=False)
    with open(os.path.join(folder, base + ".json"), "w") as handle:
        json.dump({"kit": kit, "pieces": pieces, "materials": materials}, handle, indent=1)


def main():
    wanted = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    for asset, kit, target, collision, options in PROPS:
        if wanted and asset not in wanted:
            continue
        if not os.path.exists(os.path.join(SOURCE, asset, asset + ".gltf")):
            print("MISSING", asset)
            continue
        try:
            convert(asset, kit, target, collision, options)
        except Exception as error:
            print("FAILED", asset, repr(error), flush=True)


main()
