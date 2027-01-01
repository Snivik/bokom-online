"""A human body from the free data of MakeHuman (CC0, fetched by fetch.sh): its shape, its joints and how its skin follows them.

Only numpy. Metres, facing +Y, right is +X, up is +Z, the ground at 0. Bones are named as in the "game engine" skeleton, with
"_l" for the left side of the person.
"""
import functools
import gzip
import json
import os

import numpy as np

DATA = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..", "reference", "cars", "people", "mpfb", "data")
FINGERS = ("thumb", "index", "middle", "ring", "pinky")
AVERAGE = {"macrodetails/caucasian-male-young": 1.0, "macrodetails/universal-male-young-averagemuscle-averageweight": 1.0}


def unit(v):
    v = np.asarray(v, float)
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-12)


def ours(v):
    """From their axes (left, up, ahead, in tenths of a metre) to ours."""
    v = np.asarray(v, float)
    return np.stack([-v[..., 0], v[..., 2], v[..., 1]], -1) * 0.1


@functools.lru_cache(None)
def _base():
    if not os.path.exists(os.path.join(DATA, "3dobjs", "base.obj")):
        raise SystemExit("the body is not there yet: run tools/car/people/fetch.sh")
    places, faces, groups, now, flat, flat_faces = [], [], {}, None, [], []
    with open(os.path.join(DATA, "3dobjs", "base.obj")) as lines:
        for line in lines:
            kind, _, rest = line.partition(" ")
            if kind == "v":
                places.append([float(one) for one in rest.split()[:3]])
            elif kind == "vt":
                flat.append([float(one) for one in rest.split()[:2]])
            elif kind == "g":
                now = rest.strip()
            elif kind == "f":
                corners = [one.split("/") for one in rest.split()]
                faces.append([int(one[0]) - 1 for one in corners])
                flat_faces.append([int(one[1]) - 1 for one in corners])
                groups.setdefault(now, []).append(len(faces) - 1)
    return np.array(places), np.array(faces), groups, np.array(flat), np.array(flat_faces)


def _target(name):
    by = np.zeros((len(_base()[0]), 3))
    with gzip.open(os.path.join(DATA, "targets", name + ".target.gz"), "rt") as lines:
        for line in lines:
            if line.strip() and not line.startswith("#"):
                k, *move = line.split()
                by[int(k)] = [float(one) for one in move]
    return by


class Human:
    """`points` of the skin and of helpers, `joints` as {bone: (head, tail)}, `weights` as {bone: share for each point}."""

    def __init__(self, targets=None, tall=None):
        base, self.faces, self.groups, self.flat, self.flat_faces = _base()
        points = base.copy()
        for name, much in {**AVERAGE, **(targets or {})}.items():
            points = points + much * _target(name)
        self.points = ours(points)
        skin = self.skin_points = np.unique(self.faces[self.groups["body"]])
        self.points[:, 2] -= self.points[skin, 2].min()
        if tall:
            self.points *= tall / self.points[skin, 2].max()
        rig = json.load(open(os.path.join(DATA, "rigs", "standard", "rig.game_engine.json")))
        rig = rig.get("bones", rig)
        self.parents = {name: one["parent"] for name, one in rig.items()}
        self.joints = {name: (self._joint(one["head"]), self._joint(one["tail"])) for name, one in rig.items()}
        told = json.load(open(os.path.join(DATA, "rigs", "standard", "weights.game_engine.json")))["weights"]
        self.weights = {}
        for name in rig:
            share = np.zeros(len(self.points))
            if told.get(name):
                index, much = np.array(told[name]).T
                share[index.astype(int)] = much
            self.weights[name] = share
        whole = sum(self.weights.values())
        for share in self.weights.values():
            share /= np.maximum(whole, 1e-9)

    def _joint(self, told):
        if told["strategy"] == "CUBE":
            return self.points[np.unique(self.faces[self.groups[told["cube_name"]]])].mean(0)
        return self.points[told["vertex_indices"]].mean(0)

    def order(self):
        """Bones, each after the one it hangs on."""
        done = []
        while len(done) < len(self.parents):
            done += [one for one, on in self.parents.items() if one not in done and (not on or on in done)]
        return done


def about(axis, angle):
    """A turn by so many radians about an axis."""
    x, y, z = unit(axis)
    c, s = np.cos(angle), np.sin(angle)
    return np.array([[c + x * x * (1 - c), x * y * (1 - c) - z * s, x * z * (1 - c) + y * s],
                     [y * x * (1 - c) + z * s, c + y * y * (1 - c), y * z * (1 - c) - x * s],
                     [z * x * (1 - c) - y * s, z * y * (1 - c) + x * s, c + z * z * (1 - c)]])


def turned_to(a, b):
    """The shortest turn that points a where b points."""
    a, b = unit(a), unit(b)
    axis = np.cross(a, b)
    s = np.linalg.norm(axis)
    return np.eye(3) if s < 1e-9 else about(axis, np.arctan2(s, a @ b))
