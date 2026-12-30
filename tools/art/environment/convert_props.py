"""Blender: simplifies downloaded models and writes them where build_kits.gd finds them.

    blender -b --python convert_props.py -- [id ...]

Each model becomes temp/env_built/<kit>/<name>.glb plus <name>.json, and its textures
are copied into game/assets/textures/props/<id>/. Leaf textures get their cut-out from
pack_foliage.py, which has to run after this.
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


def pieces_of(mesh):
    """Numbers the connected pieces of a mesh. Returns the piece of every vertex and how many there are."""
    parent = np.arange(len(mesh.vertices))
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
    return index, len(labels)


def bend(u, v, order):
    terms = [np.ones_like(u), u, v]
    if order > 1:
        terms += [u * v, v * v]
    if order > 2:
        terms += [u * u, v * v * v]
    return np.stack(terms, 1)


def leaves_to_cards(obj, rows, keep=1.0, grow=1.0, wide=1.0, is_stem=None, seed=1):
    """Replaces every leaf or blade by a strip of [rows] quads with the same place, bend and picture.

    The downloaded leaves have 24 triangles or more each, far more than their outline
    needs, because the picture has the outline. keep is the share of leaves that stays and
    grow enlarges those; wide makes them broader only. Pieces for which is_stem(uvs) holds are only simplified.
    """
    mesh = obj.data
    index, count = pieces_of(mesh)
    places = np.empty(len(mesh.vertices) * 3, np.float32)
    mesh.vertices.foreach_get("co", places)
    places = places.reshape(-1, 3)
    corners = np.empty(len(mesh.loops), np.int32)
    mesh.loops.foreach_get("vertex_index", corners)
    uvs = np.empty(len(mesh.loops) * 2, np.float32)
    mesh.uv_layers[0].data.foreach_get("uv", uvs)
    uvs = uvs.reshape(-1, 2)
    owner = index[corners]
    order = np.argsort(owner, kind="stable")
    ends = np.cumsum(np.bincount(owner, minlength=count))
    rng = np.random.default_rng(seed)
    points, faces, coords, stems, worst = [], [], [], np.zeros(count, bool), []
    for piece in range(count):
        loops = order[ends[piece - 1] if piece else 0:ends[piece]]
        uv, at = uvs[loops], places[corners[loops]]
        if is_stem and is_stem(uv):
            stems[piece] = True
            continue
        if rng.random() > keep:
            continue
        # The picture of the leaf, as a box along its longer side.
        middle = uv.mean(0)
        _, axes = np.linalg.eigh(np.cov((uv - middle).T))
        local = (uv - middle) @ axes
        low, high = local.min(0), local.max(0)
        unit = (local - low) / np.maximum(high - low, 1e-6)
        degree = 1 if rows == 1 else 2 if rows == 2 else 3
        fit = np.linalg.lstsq(bend(unit[:, 0], unit[:, 1], degree), at, rcond=None)[0]
        grid = np.array([(u, v / rows) for v in range(rows + 1) for u in (0.0, 1.0)])
        made = bend(grid[:, 0], grid[:, 1], degree) @ fit
        # The fitted bend must not run away in the corners of the picture, where there is no leaf.
        room = (at.max(0) - at.min(0)) * 0.06 + 0.002
        made = np.clip(made, at.min(0) - room, at.max(0) + room)
        worst.append(np.abs(bend(unit[:, 0], unit[:, 1], degree) @ fit - at).max())
        # Only straight leaves can be made broader: a curled one would be pulled out of shape.
        slim = np.clip((0.16 - (high - low)[0] / max((high - low)[1], 1e-6)) / 0.06, 0.0, 1.0) if rows > 1 and wide > 1.5 else 1.0
        spine = np.repeat((made[::2] + made[1::2]) / 2, 2, 0)
        made = spine + (made - spine) * (1.0 + (wide - 1.0) * slim)
        # Grown from its middle, so that it stays on its twig.
        made = at.mean(0) + (made - at.mean(0)) * grow
        first = len(points)
        points.extend(made.tolist())
        coords.extend((middle + (low + grid * (high - low)) @ axes.T).tolist())
        faces.extend((first + r * 2, first + r * 2 + 1, first + r * 2 + 3, first + r * 2 + 2) for r in range(rows))
    print("CARDS", obj.name, "from", triangles(obj), "to", len(faces) * 2, "stems", int(stems.sum()), "error %.4f" % (np.percentile(worst, 90) if worst else 0))
    fresh = bpy.data.meshes.new(obj.name + "_cards")
    fresh.from_pydata(points, [], faces)
    layer = fresh.uv_layers.new(name=mesh.uv_layers[0].name)
    layer.data.foreach_set("uv", np.array(coords, np.float32)[np.array(faces).ravel()].ravel())
    fresh.materials.append(mesh.materials[0])
    made = bpy.data.objects.new(obj.name + "_cards", fresh)
    made.matrix_world = obj.matrix_world
    bpy.context.collection.objects.link(made)
    if stems.any():
        keep_pieces(obj, index, stems)
        decimate(obj, int(triangles(obj) * 0.14))
        return join([obj, made], obj.name)
    name = obj.name
    bpy.data.objects.remove(obj)
    made.name = name
    return made


def keep_pieces(obj, index, wanted):
    build = bmesh.new()
    build.from_mesh(obj.data)
    build.verts.ensure_lookup_table()
    bmesh.ops.delete(build, geom=[build.verts[i] for i in np.nonzero(~wanted[index])[0]], context="VERTS")
    build.to_mesh(obj.data)
    build.free()
    obj.data.update()


def keep_longest(obj, count):
    """Keeps the longest twigs."""
    index, pieces = pieces_of(obj.data)
    places = np.empty(len(obj.data.vertices) * 3, np.float32)
    obj.data.vertices.foreach_get("co", places)
    places = places.reshape(-1, 3)
    low, high = np.full((pieces, 3), np.inf), np.full((pieces, 3), -np.inf)
    np.minimum.at(low, index, places)
    np.maximum.at(high, index, places)
    lengths = np.linalg.norm(high - low, axis=1)
    keep_pieces(obj, index, lengths >= np.sort(lengths)[-min(count, pieces)])


def split_by_material(obj):
    activate(obj)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.separate(type="MATERIAL")
    bpy.ops.object.mode_set(mode="OBJECT")
    return list(bpy.context.selected_objects)


def drop_skirt(obj):
    """The scanned trunks stand on a disc of their own soil, which shows on any slope."""
    lowest = min(v.co.z for v in obj.data.vertices)
    build = bmesh.new()
    build.from_mesh(obj.data)
    build.normal_update()
    flat = [f for f in build.faces if f.normal.z > 0.55 and f.calc_center_median().z < lowest + 0.3]
    bmesh.ops.delete(build, geom=flat, context="FACES")
    build.to_mesh(obj.data)
    build.free()


def simplify_tree(tree, looks):
    """looks: share of leaves kept, their growth, twigs kept, triangles for twigs and for the trunk."""
    parts, trunk = [], None
    for part in split_by_material(tree):
        label = part.data.materials[part.data.polygons[0].material_index].name
        if "leaves" in label:
            part = leaves_to_cards(part, 1, looks["leaves"], looks["grow"])
        elif "branches" in label:
            keep_longest(part, looks["twigs"])
            decimate(part, looks["twig_triangles"])
        else:
            drop_skirt(part)
            decimate(part, looks["trunk"])
            trunk = part.copy()
            trunk.data = part.data.copy()
            bpy.context.collection.objects.link(trunk)
        print("tree part", label, triangles(part))
        parts.append(part)
    return parts, trunk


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
            far = piece.copy()
            far.data = piece.data.copy()
            bpy.context.collection.objects.link(far)
            parts, trunk = simplify_tree(piece, options["tree"])
            piece = join(parts, name)
            parts, spare = simplify_tree(far, options["far"])
            bpy.data.objects.remove(spare)
            far = join(parts, name + "_far")
        elif options.get("cards"):
            strip = options.get("stems")
            piece = leaves_to_cards(piece, options["cards"], wide=options.get("wide", 1.0), is_stem=(lambda uv: ((uv[:, 0] < strip[0]) | (uv[:, 0] > strip[1])).mean() > 0.9) if strip else None)
            piece.name = name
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
        size = rest_on_ground([piece] + ([extra] if extra else []) + ([far] if options.get("tree") else []), piece)
        if extra:
            extra.name = name + "__col"
        for part in [piece] + ([far] if options.get("tree") else []):
            activate(part)
            bpy.ops.object.shade_smooth()
        if options.get("tree"):
            pieces.append({"name": name + "_far", "collision": "none", "size": [size[0], size[2], size[1]]})
            print("PIECE", name + "_far", triangles(far), "tris")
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
