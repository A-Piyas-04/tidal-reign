"""Minimal binary glTF writer for skinned meshes and animations.

Everything upstream works in Blender axes (Z up, facing -Y). This module turns
it into Godot axes (Y up, facing -Z) while writing.
"""
import json, struct
import numpy as np

AXES = np.array([[-1.0, 0, 0], [0, 0, 1], [0, 1, 0]])  # blender -> godot


def to_godot(v):
    return np.asarray(v) @ AXES.T


class Glb:
    def __init__(self):
        self.bin = bytearray()
        self.j = dict(asset=dict(version="2.0", generator="character build scripts"), scene=0,
                      scenes=[dict(nodes=[])], nodes=[], meshes=[], accessors=[], bufferViews=[], materials=[])
        self._mats = {}

    def _acc(self, a, ctype, kind, target=None, minmax=False):
        dt = {5126: np.float32, 5123: np.uint16, 5125: np.uint32, 5121: np.uint8}[ctype]
        a = np.ascontiguousarray(a, dt)
        while len(self.bin) % 4:
            self.bin.append(0)
        bv = dict(buffer=0, byteOffset=len(self.bin), byteLength=a.nbytes)
        if target:
            bv["target"] = target
        self.bin += a.tobytes()
        self.j["bufferViews"].append(bv)
        acc = dict(bufferView=len(self.j["bufferViews"]) - 1, componentType=ctype, count=len(a), type=kind)
        if minmax:
            b = a.reshape(len(a), -1)
            acc["min"], acc["max"] = b.min(0).tolist(), b.max(0).tolist()
        if ctype == 5121 and kind == "VEC4":
            acc["normalized"] = True
        self.j["accessors"].append(acc)
        return len(self.j["accessors"]) - 1

    def node(self, parent=None, **kw):
        self.j["nodes"].append(kw)
        i = len(self.j["nodes"]) - 1
        if parent is None:
            self.j["scenes"][0]["nodes"].append(i)
        else:
            self.j["nodes"][parent].setdefault("children", []).append(i)
        return i

    def material(self, name):
        if name not in self._mats:
            self.j["materials"].append(dict(name=name, doubleSided=False,
                                            pbrMetallicRoughness=dict(metallicFactor=0.0, roughnessFactor=0.6)))
            self._mats[name] = len(self.j["materials"]) - 1
        return self._mats[name]

    def skeleton(self, names, parents, rot, pos, root_name="Armature"):
        """rot: Nx3x3 world rest rotations, pos: Nx3 world rest origins (godot axes)."""
        from scipy.spatial.transform import Rotation as R
        arm = self.node(name=root_name)
        self.joints = []
        for i, n in enumerate(names):
            p = parents[i]
            if p < 0:
                lr, lp = rot[i], pos[i]
            else:
                lr, lp = rot[p].T @ rot[i], rot[p].T @ (pos[i] - pos[p])
            q = R.from_matrix(lr).as_quat()
            self.joints.append(self.node(arm if p < 0 else self.joints[p], name=n,
                                         rotation=[float(x) for x in q], translation=[float(x) for x in lp]))
        ibm = np.zeros((len(names), 4, 4))
        for i in range(len(names)):
            m = np.eye(4); m[:3, :3] = rot[i]; m[:3, 3] = pos[i]
            ibm[i] = np.linalg.inv(m).T
        self.j["skins"] = [dict(joints=self.joints, inverseBindMatrices=self._acc(ibm.reshape(-1, 16), 5126, "MAT4"))]
        self.arm = arm
        return arm

    def mesh(self, name, surfaces, shapes=()):
        """surfaces: dicts with v, n, uv, f (tri), material and optional uv2, color, w, tan."""
        prims = []
        for s in surfaces:
            at = dict(POSITION=self._acc(to_godot(s["v"]), 5126, "VEC3", 34962, True),
                      NORMAL=self._acc(to_godot(s["n"]), 5126, "VEC3", 34962),
                      TEXCOORD_0=self._acc(np.asarray(s["uv"]) * [1, -1] + [0, 1], 5126, "VEC2", 34962))
            if s.get("tan") is not None:
                t = np.asarray(s["tan"])
                at["TANGENT"] = self._acc(np.c_[to_godot(t[:, :3]), t[:, 3]], 5126, "VEC4", 34962)
            if s.get("uv2") is not None:
                at["TEXCOORD_1"] = self._acc(s["uv2"], 5126, "VEC2", 34962)
            if s.get("color") is not None:
                at["COLOR_0"] = self._acc(np.clip(np.asarray(s["color"]) * 255 + 0.5, 0, 255), 5121, "VEC4", 34962)
            if s.get("w") is not None:
                w = np.asarray(s["w"]); idx = np.argsort(-w, 1)[:, :4]
                ww = np.take_along_axis(w, idx, 1); ww[ww < 0.004] = 0; ww /= ww.sum(1, keepdims=True)
                at["JOINTS_0"] = self._acc(np.where(ww > 0, idx, 0), 5123, "VEC4", 34962)
                at["WEIGHTS_0"] = self._acc(ww, 5126, "VEC4", 34962)
            targets = {}
            if s.get("morph") is not None:  # verts x shapes x 3; normals follow in s["morph_n"]
                targets = dict(targets=[dict(POSITION=self._acc(to_godot(s["morph"][:, k]), 5126, "VEC3", 34962, True),
                                             NORMAL=self._acc(to_godot(s["morph_n"][:, k]), 5126, "VEC3", 34962)) for k in range(s["morph"].shape[1])])
            prims.append(dict(**targets, attributes=at, material=self.material(s["material"]),
                              indices=self._acc(np.asarray(s["f"]).reshape(-1), 5125, "SCALAR", 34963)))
        self.j["meshes"].append(dict(name=name, primitives=prims, **(dict(weights=[0.0] * len(shapes), extras=dict(targetNames=list(shapes))) if shapes else {})))
        kw = dict(name=name, mesh=len(self.j["meshes"]) - 1)
        if "skins" in self.j and surfaces[0].get("w") is not None:
            kw["skin"] = 0
        return self.node(self.arm if "skins" in self.j else None, **kw)

    def animation(self, name, times, rots, root_index, root_pos):
        """rots: TxNx4 local quaternions (xyzw); root_pos: Tx3 for one joint."""
        ti = self._acc(times, 5126, "SCALAR", None, True)
        sm, ch = [], []
        for b in range(rots.shape[1]):
            sm.append(dict(input=ti, output=self._acc(rots[:, b], 5126, "VEC4"), interpolation="LINEAR"))
            ch.append(dict(sampler=len(sm) - 1, target=dict(node=self.joints[b], path="rotation")))
        sm.append(dict(input=ti, output=self._acc(root_pos, 5126, "VEC3"), interpolation="LINEAR"))
        ch.append(dict(sampler=len(sm) - 1, target=dict(node=self.joints[root_index], path="translation")))
        self.j.setdefault("animations", []).append(dict(name=name, samplers=sm, channels=ch))

    def save(self, path):
        self.j["buffers"] = [dict(byteLength=len(self.bin))]
        js = json.dumps(self.j, separators=(",", ":")).encode()
        js += b" " * (-len(js) % 4)
        b = bytes(self.bin) + b"\0" * (-len(self.bin) % 4)
        with open(path, "wb") as f:
            f.write(struct.pack("<III", 0x46546C67, 2, 28 + len(js) + len(b)))
            f.write(struct.pack("<II", len(js), 0x4E4F534A) + js)
            f.write(struct.pack("<II", len(b), 0x004E4942) + b)
