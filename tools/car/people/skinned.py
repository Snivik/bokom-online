"""Writes a glTF file with a skeleton, straight from arrays. Every bone stands with its own axes along the world's in the pose the
model was built in, so a bone's turn in the game is simply how far it is from that pose. Only numpy."""
import hashlib
import json
import os

import numpy as np


def to_game(points, middle=0.0):
    """From the model (nose +Y, up +Z) to the game (nose -Z, up +Y)."""
    p = np.asarray(points, float)
    return np.stack([p[..., 0], p[..., 2], -(p[..., 1] - middle)], -1)


def turn_to_game(turn):
    m = np.array([[1, 0, 0], [0, 0, 1], [0, -1, 0]], float)
    return m @ np.asarray(turn, float) @ m.T


class File:
    def __init__(self):
        self.data, self.views, self.accessors = bytearray(), [], []
        self.materials, self.meshes, self.nodes, self.skins = [], [], [], []

    def _put(self, array, kind, target=None, bounds=False):
        array = np.ascontiguousarray(array)
        while len(self.data) % 4:
            self.data.append(0)
        view = {"buffer": 0, "byteOffset": len(self.data), "byteLength": array.nbytes}
        if target:
            view["target"] = target
        self.data += array.tobytes()
        self.views.append(view)
        one = {"bufferView": len(self.views) - 1, "componentType": {"f": 5126, "I": 5125, "H": 5123, "B": 5121}[array.dtype.char], "count": len(array), "type": kind}
        if bounds:
            one["min"], one["max"] = array.min(0).tolist(), array.max(0).tolist()
        self.accessors.append(one)
        return len(self.accessors) - 1

    def material(self, name, colour, rough, metal=0.0):
        self.materials.append({"name": name, "pbrMetallicRoughness": {"baseColorFactor": [*colour, 1.0], "roughnessFactor": rough, "metallicFactor": metal}})
        return len(self.materials) - 1

    def surface(self, points, normals, faces, material, flat=None, colours=None, joints=None, weights=None):
        """Triangles of one material, with a value for each point."""
        a = {"POSITION": self._put(np.asarray(points, np.float32), "VEC3", 34962, True), "NORMAL": self._put(np.asarray(normals, np.float32), "VEC3", 34962)}
        if flat is not None:
            a["TEXCOORD_0"] = self._put(np.asarray(flat, np.float32), "VEC2", 34962)
        if colours is not None:
            a["COLOR_0"] = self._put(np.asarray(colours, np.float32), "VEC4", 34962)
        if joints is not None:
            a["JOINTS_0"] = self._put(np.asarray(joints, np.uint8), "VEC4", 34962)
            a["WEIGHTS_0"] = self._put(np.asarray(weights, np.float32), "VEC4", 34962)
        return {"attributes": a, "indices": self._put(np.asarray(faces, np.uint32).ravel(), "SCALAR", 34963), "material": material}

    def node(self, name, at=(0, 0, 0), children=(), mesh=None, skin=None):
        one = {"name": name}
        if np.any(at):
            one["translation"] = [float(x) for x in at]
        if len(children):
            one["children"] = list(children)
        if mesh is not None:
            self.meshes.append({"name": name, "primitives": mesh})
            one["mesh"] = len(self.meshes) - 1
        if skin is not None:
            one["skin"] = skin
        self.nodes.append(one)
        return len(self.nodes) - 1

    def skeleton(self, order, parents, heads):
        """Bones from the root on. Returns the number of the skin and of the root's node."""
        first = len(self.nodes)
        number = {name: first + k for k, name in enumerate(order)}
        for name in order:
            on = parents[name]
            self.node(name, heads[name] - (heads[on] if on else 0), [number[one] for one in order if parents[one] == name])
        back = np.tile(np.eye(4, dtype=np.float32), (len(order), 1, 1))
        for k, name in enumerate(order):
            back[k, 3, :3] = -heads[name]  # columns come first in glTF
        self.skins.append({"joints": [number[one] for one in order], "skeleton": number[order[0]], "inverseBindMatrices": self._put(back.reshape(-1, 16), "MAT4")})
        return len(self.skins) - 1, number[order[0]]

    def write(self, file, roots):
        name = os.path.splitext(os.path.basename(file))[0] + ".bin"
        # What the .bin adds up to stands in here as well: see kit.stamp
        told = {"asset": {"version": "2.0", "generator": "tools/car/people", "extras": {"bin": hashlib.md5(self.data).hexdigest()}}, "scene": 0, "scenes": [{"nodes": list(roots)}], "nodes": self.nodes, "meshes": self.meshes, "skins": self.skins,
                "materials": self.materials, "accessors": self.accessors, "bufferViews": self.views, "buffers": [{"uri": name, "byteLength": len(self.data)}]}
        with open(file, "w") as out:
            json.dump(told, out, separators=(",", ":"))
        with open(os.path.join(os.path.dirname(file), name), "wb") as out:
            out.write(self.data)
