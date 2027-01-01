"""Fir branches on the roof of №9, tied down and decorated. See docs/cars/2101/fir.md.

    blender -b --factory-startup -P tools/car/models/2101/fir_twigs.py -- game/car/models/fir     # the picture of the twigs
    blender -b --factory-startup -P tools/car/models/2101/fir_roof.py  -- game/car/models/ore9/car.gltf game/car/models/fir

Everything here is in the game's own axes: X right, Y up, -Z ahead, the ground at 0. The load is laid over the finished car, whose
metal and glass it reads, so it follows the roof and cuts into nothing. Parts that it writes, all in one file:
    fir_needles, fir_trim, fir_snow     what one sees from near
    fir_far                             the same from further away, in one piece
    fir_shade                           nobody sees it: a plain heap that casts the shadow
(or the name of the folder instead of `fir`). Another car of the same width brings its own numbers and puts them in here before main(): see
../2102/fir_roof.py. All places below are those of the saloon, and SHIFT is how far the whole load lies from there.
What the shader (game/shaders/fir_load.gdshader) has to know stands in the corners. UV2: how far this corner swings, and when (0 to 1).
COLOR of needles: red how much light gets there, green which shade of green, blue how readily snow stays. COLOR of the rest: its paint, and in alpha how
it shines (0 cloth, 0.5 berry, 1 glass ball). COLOR of snow: red is the number of its lump, by which it falls off.
"""
import json
import math
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HERE, "..", "..", "blender")]
import kit  # noqa: E402

bpy = kit.bpy
BED = dict(wide=0.690, front=-0.750, back=0.960, high=0.185)  # of the lower tier, over the roof
HEAP = dict(z=0.42, x=0.02, wide=0.50, long=0.47, high=0.215)  # of the upper one, over the lower
OPEN = (0, 1, 3)  # the fields of the picture with a whole twig
ROPES = (-0.43, 0.10, 0.60)  # where they cross the roof
GUTTER = (0.652, 1.362)  # what their hooks hold on to
SHIFT = (0.0, 0.0, 0.0)  # up and back, for a longer car and a rack
CLEAR = 0.012  # metres between the load and the car
AERIAL = (-0.7332, -1.043)  # it swings, and back by 25 cm at most at this height
RED, GOLD, BERRY, RIBBON, ROPE, STEEL, BARK, CUT = (0.60, 0.012, 0.016), (0.85, 0.50, 0.10), (0.55, 0.012, 0.014), (0.48, 0.006, 0.014), (0.38, 0.27, 0.14), (0.30, 0.30, 0.31), (0.070, 0.045, 0.030), (0.42, 0.28, 0.15)


# --- The car under it --------------------------------------------------------------------------

class Car:
    """How high the car is at every place, seen from above, without its aerial."""
    STEP = 0.01

    def __init__(self, file):
        with open(file) as told:
            g = json.load(told)
        with open(os.path.join(os.path.dirname(file), g["buffers"][0]["uri"]), "rb") as raw:
            data = raw.read()

        def read(i):
            a = g["accessors"][i]
            v = g["bufferViews"][a["bufferView"]]
            kind, n = {5126: "<f4", 5123: "<u2", 5125: "<u4"}[a["componentType"]], {"SCALAR": 1, "VEC3": 3}[a["type"]]
            return np.frombuffer(data, kind, a["count"] * n, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, n)
        self.top = np.zeros((170, 340))
        for node in g["nodes"]:
            if node.get("name") not in ("body", "doors", "glass", "stickers", "bonnet"):
                continue
            for p in g["meshes"][node["mesh"]]["primitives"]:
                at, which = read(p["attributes"]["POSITION"]), read(p["indices"]).ravel().reshape(-1, 3)
                three = at[which] - np.array(SHIFT)
                if g["materials"][p["material"]]["name"] == "chrome":
                    three = three[~((three[:, :, 0] < -0.70) & (three[:, :, 1] + SHIFT[1] > 0.93)).any(1)]
                for a, b in ((0.0, 0.0), (1.0, 0.0), (0.0, 1.0), (0.5, 0.5), (0.5, 0.0), (0.0, 0.5), (0.33, 0.33), (0.2, 0.6), (0.6, 0.2), (0.2, 0.2)):
                    self._put(three[:, 0] * (1 - a - b) + three[:, 1] * a + three[:, 2] * b)
        for _ in range(4):  # large triangles have left holes
            gap = self.top == 0
            near = np.max([np.roll(self.top, s, k) for s in (1, -1) for k in (0, 1)], 0)
            self.top[gap] = near[gap]

    def _cell(self, at):
        return np.clip(((at[:, 0] + 0.85) / self.STEP).astype(int), 0, 169), np.clip(((at[:, 2] + 1.7) / self.STEP).astype(int), 0, 339)

    def _put(self, at):
        np.maximum.at(self.top, self._cell(at), at[:, 1])

    def over(self, at):
        """The highest thing within a centimetre of each place."""
        x, z = self._cell(at)
        return np.max([self.top[np.clip(x + i, 0, 169), np.clip(z + k, 0, 339)] for i in (-1, 0, 1) for k in (-1, 0, 1)], 0)


def roof(x, z):
    """The roof as a smooth sheet that goes on beyond its edges."""
    x, z = np.asarray(x, float), np.asarray(z, float)
    return 1.451 - 0.075 * (x / 0.63) ** 2 * np.clip(abs(x) / 0.63, 0, 1.3) - 0.055 * np.clip((abs(z - 0.15) - 0.45) / 0.45, 0, 1.2) ** 2


def lump(x, z, seed):
    """Soft bumps, -1 to 1."""
    rng = np.random.default_rng(seed)
    out = 0.0
    for often, much in ((4.0, 0.45), (8.0, 0.33), (15.0, 0.22)):
        a, b, c = rng.uniform(0, math.tau, 3)
        out = out + much * np.sin(x * often + np.sin(z * often * 0.7 + a) * 1.3 + b) * np.cos(z * often * 0.9 + np.sin(x * often * 0.8 + c))
    return out


def bed(x, z, ropes=True):
    """How high the load is at a place. It falls to nothing outside."""
    x, z = np.asarray(x, float), np.asarray(z, float)
    middle, half = (BED["front"] + BED["back"]) / 2, (BED["back"] - BED["front"]) / 2
    out = np.maximum(abs(x) / BED["wide"], abs(z - middle) / half)
    rim = np.sqrt(np.clip(1 - np.clip(out, 0, 1) ** 5, 0, 1))
    high = BED["high"] * rim * (1 + 0.22 * lump(x, z, 3))
    far = np.hypot((x - HEAP["x"]) / HEAP["wide"], (z - HEAP["z"]) / HEAP["long"])
    high = high + HEAP["high"] * np.clip(1 - far ** 3.4, 0, 1) ** 0.75 * (1 + 0.25 * lump(x, z, 5))
    if ropes:
        for at in ROPES:
            high = high * (1 - 0.20 * np.exp(-((z - at) / 0.055) ** 2))
    return roof(x, z) + high


def way_up(x, z):
    e = 0.02
    n = np.stack([(bed(x - e, z) - bed(x + e, z)) / (2 * e), np.ones_like(x), (bed(x, z - e) - bed(x, z + e)) / (2 * e)], -1)
    return n / np.linalg.norm(n, axis=-1, keepdims=True)


# --- Pieces ------------------------------------------------------------------------------------

class Heap:
    """Corners and triangles of one part, put together piece by piece."""

    def __init__(self):
        self.at, self.out, self.uv, self.swing, self.paint, self.faces, self.n = [], [], [], [], [], [], 0

    def add(self, at, out, uv, swing, paint, faces):
        n = len(at)
        self.at.append(at)
        self.out.append(out)
        self.uv.append(np.broadcast_to(uv, (n, 2)))
        self.swing.append(np.broadcast_to(swing, (n, 2)))
        self.paint.append(np.array(np.broadcast_to(paint, (n, 4)), float))
        self.faces.append(np.asarray(faces) + self.n)
        self.n += n

    def made(self, name, paint):
        at, out = np.concatenate(self.at), np.concatenate(self.out)
        faces = np.concatenate(self.faces)
        over = np.cross(at[faces[:, 1]] - at[faces[:, 0]], at[faces[:, 2]] - at[faces[:, 0]])
        wrong = (over * out[faces].sum(1)).sum(1) < 0  # seen from inside: the engine would light it from the other side
        faces[wrong] = faces[wrong][:, ::-1]
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(blender(at + np.array(SHIFT)).tolist(), [], faces.tolist())
        corner = faces.ravel()
        for title, list_ in (("picture", self.uv), ("swing", self.swing)):
            layer = mesh.uv_layers.new(name=title)
            uv = np.concatenate(list_)[corner].copy()
            if title == "swing":
                uv[:, 1] = 1 - uv[:, 1]  # the exporter turns every V over
            layer.data.foreach_set("uv", uv.ravel())
        layer = mesh.color_attributes.new("paint", "FLOAT_COLOR", "POINT")
        layer.data.foreach_set("color", np.concatenate(self.paint).ravel())
        mesh.color_attributes.active_color = layer
        mesh.shade_smooth()
        out = out / np.maximum(np.linalg.norm(out, axis=1, keepdims=True), 1e-6)
        mesh.normals_split_custom_set_from_vertices(blender(out).tolist())
        mesh.materials.append(paint)
        made = bpy.data.objects.new(name, mesh)
        bpy.context.collection.objects.link(made)
        return made


def blender(at):
    return np.stack([at[:, 0], -at[:, 2], at[:, 1]], 1)


def grid(across, along):
    """Triangles of a sheet of so many fields, and the two numbers of each corner from 0 to 1."""
    a, b = np.meshgrid(np.linspace(0, 1, across + 1), np.linspace(0, 1, along + 1))
    faces = []
    for k in range(along):
        for i in range(across):
            p = k * (across + 1) + i
            faces += [(p, p + 1, p + across + 2), (p, p + across + 2, p + across + 1)]
    return a.ravel(), b.ravel(), faces


def stay_off(at, car):
    """Lift whatever would be in the car, and keep it from the aerial."""
    at = at.copy()
    at[:, 1] = np.maximum(at[:, 1], car.over(at) + CLEAR)
    whip = (at[:, 0] < AERIAL[0] + 0.10) & (at[:, 2] < -0.745)
    at[whip, 2] = -0.745 + (at[whip, 2] + 0.745) * 0.05
    return at


def trimmed(at, car):
    """It reaches a little over the edges. Past that the tips are bent down."""
    for axis, least, most in ((0, -0.76, 0.76), (2, -0.83, 1.05)):
        over = np.maximum(at[:, axis] - most, 0) - np.maximum(least - at[:, axis], 0)
        at[:, axis] -= over * 0.62
        at[:, 1] -= abs(over) * 0.35
    ahead = at[:, 2] < -0.72  # over the windscreen nothing hangs lower than its upper edge and a hand's breadth
    at[ahead, 1] = np.where(at[ahead, 1] < 1.34, 1.34 + (at[ahead, 1] - 1.34) * 0.25, at[ahead, 1])
    return stay_off(at, car)


def spray(heap, car, root, heading, tilt, roll, size, droop, kind, rng, sheet=(4, 7), depth=1.0, limp=1.0):
    """One twig: a sheet with its picture, bent as its own weight bends it. `root` is its cut end, `heading` where it points, seen from
    above (0 ahead, right positive), `tilt` how steeply it goes up, `droop` how far it has bent down at its tip, both in radians."""
    a, b, faces = grid(*sheet)
    long = 0.40 * size
    pitch = tilt - droop * b ** 1.5
    fine = np.linspace(0, 1, 41)
    run = np.concatenate([[0], np.cumsum(np.cos(tilt - droop * ((fine[:-1] + fine[1:]) / 2) ** 1.5) / 40)])
    rise = np.concatenate([[0], np.cumsum(np.sin(tilt - droop * ((fine[:-1] + fine[1:]) / 2) ** 1.5) / 40)])
    ahead, up = np.interp(b, fine, run) * long, np.interp(b, fine, rise) * long
    wide = (a - 0.5) * long
    fold = -abs(a - 0.5) ** 1.5 * 0.55 * long * limp + np.sin(a * 5.0 + b * 7.0 + rng.uniform(0, 6)) * 0.012 * size  # its sides hang a little
    side_x, side_up = wide * math.cos(roll) - fold * math.sin(roll), wide * math.sin(roll) + fold * math.cos(roll)
    x = side_x
    y = up + side_up * np.cos(pitch)
    z = ahead - side_up * np.sin(pitch)
    s, c = math.sin(heading), math.cos(heading)
    at = np.stack([root[0] + z * s + x * c, root[1] + y, root[2] - z * c + x * s], 1)
    at = trimmed(at, car)
    # Lit like a part of the heap and like the twig that it is, half and half, or the sheets show.
    e = np.stack([-np.sin(pitch) * s - math.sin(roll) * c, np.cos(pitch) * math.cos(roll), np.sin(pitch) * c - math.sin(roll) * s], 1)
    e[e[:, 1] < 0] *= -1
    out = e * 0.8 + way_up(at[:, 0], at[:, 2]) + np.array([0, 0.15, 0])
    deep = np.clip((bed(at[:, 0], at[:, 2], False) - at[:, 1]) / 0.11, 0, 1)
    light = (1 - 0.90 * deep) * depth
    hang = np.clip((roof(at[:, 0], at[:, 2]) + 0.02 - at[:, 1]) / 0.10, 0, 1)
    light *= 1 - 0.35 * hang
    field = np.array([(kind % 2) * 0.5, (kind // 2) * 0.5])
    uv = np.stack([a * 0.5 + field[0], b * 0.5 + field[1]], 1)
    flex = np.clip(b * 1.15 - 0.15, 0, 1) ** 1.6 * 0.020 * size * (1 - 0.8 * deep)
    tone, beat = rng.random(), rng.random()
    heap.add(at, out, uv, np.stack([flex, np.full(len(a), beat)], 1), np.stack([light, np.full(len(a), tone), np.clip(1.2 - deep * 2 - hang, 0, 1), np.ones(len(a))], 1), faces)
    return at


def single(heap, car, root, heading, tilt, size, droop, rng, along=5):
    """One straight twig, needles all round: two sheets across each other, each with the same picture."""
    which, turn = rng.integers(0, 4), rng.uniform(0, math.pi)
    a, b, faces = grid(1, along)
    long = 0.40 * size
    fine = np.linspace(0, 1, 41)
    lean = tilt - droop * ((fine[:-1] + fine[1:]) / 2) ** 1.4
    ahead = np.interp(b, fine, np.concatenate([[0], np.cumsum(np.cos(lean)) / 40])) * long
    up = np.interp(b, fine, np.concatenate([[0], np.cumsum(np.sin(lean)) / 40])) * long
    pitch = tilt - droop * b ** 1.4
    s, c = math.sin(heading), math.cos(heading)
    tone, beat = rng.random(), rng.random()
    for roll in (turn, turn + math.pi / 2):
        wide = (a - 0.5) * 0.10 * size
        x, h = wide * math.cos(roll), wide * math.sin(roll)
        y, z = up + h * np.cos(pitch), ahead - h * np.sin(pitch)
        at = trimmed(np.stack([root[0] + z * s + x * c, root[1] + y, root[2] - z * c + x * s], 1), car)
        out = way_up(at[:, 0], at[:, 2]) + np.array([s, 0.6, -c]) * 0.6
        deep = np.clip((bed(at[:, 0], at[:, 2], False) - at[:, 1]) / 0.11, 0, 1)
        hang = np.clip((roof(at[:, 0], at[:, 2]) + 0.02 - at[:, 1]) / 0.10, 0, 1)
        uv = np.stack([(which + a) * 0.125, 0.5 + b * 0.5], 1)
        flex = np.clip(b * 1.1 - 0.1, 0, 1) ** 1.5 * 0.026 * size * (1 - 0.8 * deep)
        heap.add(at, out, uv, np.stack([flex, np.full(len(a), beat)], 1), np.stack([(1 - 0.86 * deep) * (1 - 0.3 * hang), np.full(len(a), tone), np.clip(1.2 - deep * 2 - hang, 0, 1), np.ones(len(a))], 1), faces)


def tube(heap, line, thick, paint, swing=(0, 0), sides=6, ends=None, shine=0.0):
    line = np.asarray(line, float)
    n = len(line)
    way = np.gradient(line, axis=0)
    way /= np.maximum(np.linalg.norm(way, axis=1, keepdims=True), 1e-9)
    aside = np.cross(way, [0.0, 1.0, 0.013])
    weak = np.linalg.norm(aside, axis=1) < 0.15
    aside[weak] = np.cross(way[weak], [1.0, 0.0, 0.0])
    aside /= np.linalg.norm(aside, axis=1, keepdims=True)
    up = np.cross(aside, way)
    thick = np.broadcast_to(thick, n)
    long = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))])
    at, out, uv = [], [], []
    for k in range(sides + 1):
        t = math.tau * k / sides
        o = aside * math.cos(t) + up * math.sin(t)
        at.append(line + o * thick[:, None])
        out.append(o)
        uv.append(np.stack([np.full(n, k / sides), long], 1))
    faces = []
    for k in range(sides):
        for i in range(n - 1):
            p, q = k * n + i, (k + 1) * n + i
            faces += [(p, q, q + 1), (p, q + 1, p + 1)]
    swing = np.asarray(swing, float)
    heap.add(np.concatenate(at), np.concatenate(out), np.concatenate(uv), np.tile(swing, (sides + 1, 1)) if swing.ndim == 2 else swing, (*paint, shine), faces)
    if ends is not None:  # where it was sawn off
        o = -way[0]
        ring = np.stack([at[k][0] for k in range(sides)])
        heap.add(np.concatenate([[line[0] + o * 0.0005], ring + o * 0.0005]), np.tile(o, (sides + 1, 1)), (0, 0), swing if swing.ndim == 1 else swing[0], (*ends, 0.0), [(0, 1 + (k + 1) % sides, 1 + k) for k in range(sides)])


def ball(heap, middle, size, paint, swing, shine, rows=10, steps=16, squash=1.0):
    a, b, faces = grid(steps, rows)
    lat, lon = (b - 0.5) * math.pi, a * math.tau
    o = np.stack([np.cos(lat) * np.cos(lon), np.sin(lat), np.cos(lat) * np.sin(lon)], 1)
    heap.add(np.asarray(middle) + o * size * np.array([1, squash, 1]), o, np.stack([a, b], 1), swing, (*paint, shine), faces)


# --- What hangs on it ----------------------------------------------------------------------------

def bauble(heap, hook, size, paint, rng, car, far=False):
    """A glass ball on a thread: all of it swings alike."""
    thread = rng.uniform(0.012, 0.03)
    middle = np.array([hook[0], hook[1] - thread - size, hook[2]])
    low = car.over(middle[None])[0]
    near = np.array([[middle[0] + math.cos(t) * size, 0, middle[2] + math.sin(t) * size] for t in np.arange(0, math.tau, 0.6)])
    low = max(low, car.over(near).max())
    middle[1] = max(middle[1], low + size + CLEAR)
    swing = (0.016, rng.random())
    if far:
        ball(heap, middle, size * 1.05, paint, swing, 1.0, 4, 6)
        return middle
    ball(heap, middle, size, paint, swing, 1.0, 12, 20)
    tube(heap, [middle + [0, size * 0.97, 0], middle + [0, size * 1.16, 0]], size * 0.17, GOLD, swing, 10, shine=0.8)
    tube(heap, [middle + [0, size * 1.16, 0], [hook[0], max(hook[1], middle[1] + size * 1.3), hook[2]]], 0.0009, GOLD, swing, 3)
    return middle


def ribbon(heap, hook, long, facing, rng, car, wide=0.024, far=False):
    """A band of satin that hangs from `hook`, its flat side towards `facing`. Its end is cut like a swallow's tail."""
    a, b, faces = grid(1 if far else 2, 2 if far else 9)
    twist = facing + rng.normal(0, 0.25) + (b - 0.3) * rng.uniform(-1.1, 1.1)
    wave = np.sin(b * 5.0 + rng.uniform(0, 6)) * 0.010 * b
    c, s = np.cos(twist), np.sin(twist)
    wide_at = (a - 0.5) * wide * (1 + 0.1 * np.sin(b * 9))
    down = b * long - np.where(b > 0.99, (1 - abs(a * 2 - 1)) * wide * 0.5, 0)
    out_way = np.array([math.sin(facing), 0, -math.cos(facing)])
    at = np.stack([hook[0] + wide_at * c, hook[1] - down, hook[2] + wide_at * s], 1) + out_way * (wave + 0.012 + b * 0.008)[:, None]
    at = stay_off(at, car)
    out = np.stack([s, np.full_like(s, 0.15), -c], 1)
    heap.add(at, out, np.stack([a, b * long], 1), np.stack([b ** 1.4 * 0.040 * min(1.0, long / 0.14), np.full(len(a), rng.random())], 1), (*RIBBON, 0.25), faces)


def bow(heap, at, facing, rng):
    """Two loops of the same band, with a knot."""
    s, c = math.sin(facing), math.cos(facing)
    swing = (0.006, rng.random())
    for side in (-1, 1):
        a, b, faces = grid(1, 10)
        t = b * math.tau * 0.92 + 0.25
        x = side * (1 - np.cos(t)) * 0.026
        y = np.sin(t) * 0.017 + x * side * 0.25
        d = (a - 0.5) * 0.024 + 0.012
        p = np.stack([at[0] + x * c + d * s, at[1] + y, at[2] + x * s - d * c], 1)
        n = np.stack([np.cos(t) * c * side, np.sin(t), np.cos(t) * s * side], 1)
        heap.add(p, n, np.stack([a, b * 0.1], 1), swing, (*RIBBON, 0.25), faces)
    ball(heap, (at[0] + s * 0.016, at[1], at[2] - c * 0.016), 0.010, RIBBON, swing, 0.25, 5, 8)


def berries(heap, root, heading, tilt, long, rng, car, far=False):
    """A sprig of winterberry: bare wood with red beads."""
    n = 9
    t = np.linspace(0, 1, n)
    lean = tilt - 0.5 * t
    ahead = np.cumsum(np.cos(lean)) * long / n
    up = np.cumsum(np.sin(lean)) * long / n
    beat = rng.random()
    line = np.stack([root[0] + ahead * math.sin(heading), root[1] + up, root[2] - ahead * math.cos(heading)], 1)
    line += np.cumsum(rng.normal(0, 0.004, (n, 3)), 0)
    line = stay_off(line, car)
    flex = t ** 1.5 * 0.022
    swing = np.stack([flex, np.full(n, beat)], 1)
    if not far:
        tube(heap, line, np.linspace(0.0022, 0.0010, n), BARK, swing, 4)
    for k in range(4 if far else 22):
        i = rng.uniform(2.5, n - 1)
        at = line[int(i)] * (1 - i % 1) + line[min(int(i) + 1, n - 1)] * (i % 1)
        o = rng.normal(0, 1, 3)
        at = at + o / np.linalg.norm(o) * rng.uniform(0.006, 0.014)
        size = rng.uniform(0.0042, 0.0060) * (2.4 if far else 1)
        ball(heap, at, size, np.array(BERRY) * rng.uniform(0.7, 1.15), (flex[int(i)], beat), 0.5, 2 if far else 4, 4 if far else 7)


def rope(heap, car, z, rng):
    """From gutter to gutter over everything, as tight as a man can pull it, with a steel hook at each end."""
    x = np.linspace(-0.68, 0.68, 69)
    slant = rng.uniform(-0.05, 0.05)
    zs = z + slant * x
    y = np.maximum(bed(x, zs) + 0.022, roof(x, zs) + 0.02)
    hull = []
    for p in zip(x, y):
        while len(hull) > 1 and (hull[-1][0] - hull[-2][0]) * (p[1] - hull[-2][1]) - (hull[-1][1] - hull[-2][1]) * (p[0] - hull[-2][0]) >= 0:
            hull.pop()
        hull.append(p)
    hull = np.array(hull)
    tight = np.interp(x, hull[:, 0], hull[:, 1])
    y = y * 0.45 + tight * 0.55
    for k in range(3):
        y[1:-1] = (y[:-2] + y[1:-1] * 2 + y[2:]) / 4
    line = np.stack([x, y, zs], 1)
    left = np.array([[-GUTTER[0] - 0.012, GUTTER[1] + 0.045, zs[0]], [-0.685, (GUTTER[1] + 0.05 + y[0]) / 2, zs[0]]])
    right = np.array([[0.685, (GUTTER[1] + 0.05 + y[-1]) / 2, zs[-1]], [GUTTER[0] + 0.012, GUTTER[1] + 0.045, zs[-1]]])
    line = np.concatenate([left, line, right])
    for k in range(2):
        line[1:-1] = (line[:-2] + line[1:-1] * 2 + line[2:]) / 4
    for off in (-0.006, 0.006):  # taken double
        tube(heap, line + [0, 0, off], 0.0045, ROPE, (0.0012, rng.random()), 7)
    for side, end in ((-1, line[0]), (1, line[-1])):
        t = np.linspace(-0.5, math.pi, 9)
        foot = np.array([side * GUTTER[0], GUTTER[1], end[2]])
        hook = np.stack([foot[0] + side * (0.010 + 0.010 * np.cos(t)), foot[1] + 0.004 - 0.010 * np.sin(t), np.full(9, end[2])], 1)[::-1]
        tube(heap, np.concatenate([hook, [[end[0] + side * 0.004, end[1] - 0.01, end[2]], end]]), 0.0026, STEEL, (0, 0), 6, shine=0.7)
    return line


# --- All of it ------------------------------------------------------------------------------------

def scattered(rng, many, apart):
    """Places all over the load, none too close to another."""
    out = []
    for _ in range(many * 40):
        p = (rng.uniform(-BED["wide"], BED["wide"]), rng.uniform(BED["front"], BED["back"]))
        if all((p[0] - q[0]) ** 2 + (p[1] - q[1]) ** 2 > apart ** 2 for q in out):
            out.append(p)
            if len(out) == many:
                break
    return out


def twigs(heap, car, rng, far=False):
    """Three layers, as somebody would pile them: long ones round the rim that reach over it, then all over, then the heap."""
    sheet, bigger = ((2, 3), 1.35) if far else ((4, 7), 1.0)
    rim = []
    x0, z0, z1 = BED["wide"], BED["front"], BED["back"]
    # around the edge: place, and where it points
    for row, (inset, tilt, many) in enumerate(((0.225, 0.02, 112), (0.25, 0.20, 100), (0.27, 0.42, 88))):
        many = many // 2 if far else many
        for k in range(many):
            t = (k + rng.uniform(-0.3, 0.3)) / many * 2 * (x0 * 2 + z1 - z0) % (2 * (x0 * 2 + z1 - z0))
            if t < 2 * x0:
                p, heading = (t - x0, z0), 0.0
            elif t < 2 * x0 + z1 - z0:
                p, heading = (x0, z0 + t - 2 * x0), math.pi / 2
            elif t < 4 * x0 + z1 - z0:
                p, heading = (x0 - (t - 2 * x0 - z1 + z0), z1), math.pi
            else:
                p, heading = (-x0, z1 - (t - 4 * x0 - z1 + z0)), -math.pi / 2
            away = math.atan2(p[0], -(p[1] - 0.1))
            heading += math.remainder(away - heading, math.tau) * 0.45 + rng.normal(0, 0.28)
            size = rng.uniform(0.72, 1.0) * bigger
            back = inset + 0.05 * rng.normal()
            root = (p[0] - math.sin(heading) * back, 0, p[1] + math.cos(heading) * back)
            high = float(roof(root[0], root[2])) + 0.022 + row * 0.058 + rng.uniform(0, 0.012)
            rim.append((root[0], high, root[2]))
            spray(heap, car, (root[0], high, root[2]), heading, tilt + rng.normal(0, 0.06), rng.normal(0, 0.28), size, rng.uniform(0.45, 0.95) + row * 0.12, rng.choice(OPEN), rng, sheet)
    for p in scattered(rng, 120 if far else 430, 0.095 if far else 0.043):
        over = float(bed(*p))
        out = math.atan2(p[0] - HEAP["x"], -(p[1] - HEAP["z"]))
        heading = out + rng.normal(0, 0.75)
        size = rng.uniform(0.55, 0.90) * bigger
        slope = way_up(np.array([p[0]]), np.array([p[1]]))[0]
        down = math.atan2(slope[0] * math.sin(heading) - slope[2] * math.cos(heading), slope[1])  # the heap's own slope that way
        root = (p[0] - math.sin(heading) * 0.13 * size, over - 0.050, p[1] + math.cos(heading) * 0.13 * size)
        under = float(bed(root[0], root[2])) - 0.045
        root = (root[0], max(under, float(roof(root[0], root[2])) + 0.02), root[2])
        spray(heap, car, root, heading, 0.30 - down * 0.85 + rng.normal(0, 0.14), rng.normal(0, 0.45), size, rng.uniform(0.35, 0.95), rng.choice(OPEN), rng, sheet)

    # And single ones that stick out of it all over, most of them round the rim and outwards: they make the outline
    for k in range(70 if far else 520):
        if k % 5 < 3:
            t = rng.uniform(0, math.tau)
            p = np.array([math.sin(t), -math.cos(t)])
            p = p / max(abs(p)) * np.array([x0, (z1 - z0) / 2]) * rng.uniform(0.72, 0.92) + [0, (z0 + z1) / 2]
            lift, droop = rng.uniform(0.0, 0.9), rng.uniform(0.5, 1.5)
        else:
            p = np.array([rng.uniform(-x0, x0), rng.uniform(z0, z1)]) * 0.9
            lift, droop = rng.uniform(0.2, 1.0), rng.uniform(0.4, 1.2)
        base, top = float(roof(*p)) + 0.03, float(bed(*p)) - 0.02
        heading = math.atan2(p[0] - HEAP["x"] * 0.5, -(p[1] - 0.15)) + rng.normal(0, 0.5)
        single(heap, car, (p[0], base + (top - base) * rng.uniform(0.3, 1.0), p[1]), heading, lift, rng.uniform(0.45, 0.85) * (1.5 if far else 1), droop, rng, 2 if far else 5)


def hull(car, inset, across, along, name, paint):
    """The plain heap: dark filling for the gaps, or what casts the shadow."""
    a, b, faces = grid(across, along)
    x = (a * 2 - 1) * (BED["wide"] - inset)
    z = BED["front"] + inset + b * (BED["back"] - BED["front"] - 2 * inset)
    y = np.maximum(bed(x, z) - inset * 0.9, roof(x, z) + 0.008)
    edge = (a < 0.001) | (a > 0.999) | (b < 0.001) | (b > 0.999)
    y[edge] = roof(x[edge], z[edge]) + 0.004
    at = np.stack([x, y, z], 1)
    at[:, 1] = np.maximum(at[:, 1], np.where(edge, 0, car.over(at) + 0.004))
    heap = Heap()
    heap.add(at, way_up(x, z), (0.0, 0.0), (0, 0), (*paint, 0.15), faces)
    return heap


def surface_of(needles):
    """How high the needles themselves are on a grid of 15 mm: what snow falls on."""
    at = np.concatenate(needles.at)
    faces = np.concatenate(needles.faces)
    three = at[faces]
    high = np.zeros((116, 136))
    rng = np.random.default_rng(1)
    for _ in range(40):
        a, b = rng.random((2, len(three), 1))
        over = (a + b) > 1
        a, b = np.where(over, 1 - a, a), np.where(over, 1 - b, b)
        p = three[:, 0] * (1 - a - b) + three[:, 1] * a + three[:, 2] * b
        np.maximum.at(high, (np.clip(((p[:, 0] + 0.87) / 0.015).astype(int), 0, 115), np.clip(((p[:, 2] + 0.95) / 0.015).astype(int), 0, 135)), p[:, 1])
    return high


def soft(field, times):
    for _ in range(times):
        field = (field + np.roll(field, 1, 0) + np.roll(field, -1, 0) + np.roll(field, 1, 1) + np.roll(field, -1, 1)) / 5
    return field


def snow(needles, rng, step=1, dusted=()):
    """Lumps of it, where twigs carry it: round at the edge, and each with a number, by which it slides off."""
    high = surface_of(needles)
    there = high > 1.36
    base = soft(np.where(there, high, 1.38), 22)
    nx, nz = high.shape
    x, z = np.meshgrid(np.arange(nx) * 0.015 - 0.8625, np.arange(nz) * 0.015 - 0.9425, indexing="ij")
    flat = np.hypot(*np.gradient(soft(base, 2), 0.015))
    much = soft(rng.normal(0, 1, (nx, nz)), 12)
    fine = soft(rng.normal(0, 1, (nx, nz)), 2)
    much = much / much.std() + 0.45 * lump(x, z, 9) / 0.3 + 0.16 * fine / fine.std()
    want = much * 0.6 + 0.12 - np.clip(flat - 0.42, 0, 3) * 3.0 - (soft(there.astype(float), 3) < 0.97) * 3.0
    want += np.clip((high - base) / 0.03, -1, 0.3) * 0.5  # none in the holes between twigs
    for at in ROPES:
        want -= 1.0 * np.exp(-((z - at) / 0.022) ** 2)
    want = soft(want, 4)
    # Needles near the snow are white with it, and those further away hardly.
    for heap in dusted:
        for at, paint in zip(heap.at, range(len(heap.paint))):
            i, k = np.clip(((at[:, 0] + 0.87) / 0.015).astype(int), 0, nx - 1), np.clip(((at[:, 2] + 0.95) / 0.015).astype(int), 0, nz - 1)
            below = np.clip(1 - (base[i, k] - 0.03 - at[:, 1]) / 0.05, 0, 1)
            heap.paint[paint][:, 2] *= (0.12 + 0.88 * np.clip(want[i, k] * 1.1 + 0.86, 0, 1)) * below
    on = want > 0
    # how far each place is from the edge of its lump
    deep, left = np.zeros((nx, nz)), on.copy()
    for k in range(7):
        deep += left
        left = left & np.roll(left, 1, 0) & np.roll(left, -1, 0) & np.roll(left, 1, 1) & np.roll(left, -1, 1)
    deep = soft(deep, 2)
    thick = 0.038 * (1 - np.exp(-np.maximum(deep - 0.6, 0) / 2.6)) * (1 + 0.35 * lump(x * 2, z * 2, 12)) + 0.0025 * fine / fine.std() * np.clip(deep / 3, 0, 1)
    base = base - 0.004  # it has sunk in, and twigs stick out of it
    number, seen = np.zeros((nx, nz)), np.zeros((nx, nz), bool)
    wide = soft(soft(on.astype(float), 1), 1) > 0
    for i, k in zip(*np.nonzero(wide)):
        if seen[i, k]:
            continue
        mine, todo = rng.random(), [(i, k)]
        seen[i, k] = True
        while todo:
            p, q = todo.pop()
            number[p, q] = mine
            for s, t in ((p + 1, q), (p - 1, q), (p, q + 1), (p, q - 1)):
                if 0 <= s < nx and 0 <= t < nz and wide[s, t] and not seen[s, t]:
                    seen[s, t] = True
                    todo.append((s, t))
    y = np.where(on, base + thick, base - 0.006)
    # The corners outside move to where the snow really ends, or its edge is a row of teeth.
    lean = np.stack(np.gradient(want))
    step_in = np.clip(-want / np.maximum((lean ** 2).sum(0), 1e-6), 0, None)[None] * lean
    step_in *= np.minimum(1, 1.0 / np.maximum(np.hypot(*step_in), 1e-6)) * 0.9
    x, z = np.where(on, x, x + step_in[0] * 0.015), np.where(on, z, z + step_in[1] * 0.015)
    # one corner for each place, two triangles for each field of four with any snow in it
    which = -np.ones((nx, nz), int)
    faces = []
    for i in range(0, nx - step, step):
        for k in range(0, nz - step, step):
            four = [(i, k), (i + step, k), (i + step, k + step), (i, k + step)]
            if sum(on[p] for p in four) >= (1 if step == 1 else 2) and all(wide[p] or step > 1 for p in four):
                faces += [(four[0], four[2], four[1]), (four[0], four[3], four[2])]
    used = sorted({p for f in faces for p in f})
    for n, p in enumerate(used):
        which[p] = n
    i, k = np.array(used).T
    slope = np.gradient(soft(y, 1), 0.015)
    out = np.stack([-slope[0][i, k], np.ones(len(i)), -slope[1][i, k]], 1)
    heap = Heap()
    lowest = np.zeros(len(i))
    heap.add(np.stack([x[i, k], y[i, k], z[i, k]], 1), out, np.stack([x[i, k], z[i, k]], 1), np.stack([thick[i, k] * 0 + 0.003, number[i, k]], 1), np.stack([number[i, k], np.clip(deep[i, k] / 3, 0, 1), lowest, lowest + 1], 1),
             [[which[p] for p in f] for f in faces])
    return heap


def decorate(heap, car, rng, far=False):
    """Places chosen by hand, as somebody would: most along the rim, where one sees them. Front, right, back, left, then on top."""
    f, b, w = BED["front"], BED["back"], BED["wide"]
    def rim_y(x, z):
        return max(float(bed(x * 0.90, 0.1 + (z - 0.1) * 0.90)) - 0.045, float(roof(x, z)) + 0.06)
    for x, z, size, paint in ((-0.50, f - 0.045, 0.030, RED), (-0.21, f - 0.055, 0.024, GOLD), (0.10, f - 0.050, 0.034, RED), (0.33, f - 0.055, 0.026, GOLD), (0.60, f - 0.035, 0.032, RED),
                              (w + 0.055, -0.44, 0.030, GOLD), (w + 0.060, -0.05, 0.035, RED), (w + 0.055, 0.27, 0.025, GOLD), (w + 0.055, 0.66, 0.031, RED),
                              (-w - 0.055, -0.36, 0.033, RED), (-w - 0.060, 0.00, 0.026, GOLD), (-w - 0.055, 0.34, 0.032, RED), (-w - 0.055, 0.74, 0.027, GOLD),
                              (-0.46, b + 0.050, 0.032, RED), (-0.12, b + 0.060, 0.028, GOLD), (0.22, b + 0.060, 0.035, RED), (0.52, b + 0.045, 0.026, GOLD)):
        bauble(heap, (x, rim_y(x, z), z), size, paint, rng, car, far)
    for x, z, size, paint in ((-0.36, -0.52, 0.032, GOLD), (0.28, -0.50, 0.035, RED), (-0.05, -0.28, 0.027, GOLD), (0.50, -0.20, 0.028, GOLD), (-0.52, -0.08, 0.030, RED), (0.34, 0.16, 0.033, GOLD), (-0.26, 0.10, 0.035, RED),
                              (0.10, 0.02, 0.028, RED), (-0.34, 0.46, 0.030, GOLD), (0.42, 0.50, 0.034, RED), (0.05, 0.80, 0.031, GOLD), (-0.16, 0.34, 0.027, RED), (0.16, 0.44, 0.030, GOLD)):
        y = float(bed(x, z))
        bauble(heap, (x, y + size * 1.9, z), size, paint, rng, car, far)  # these lie on the twigs
    for x, long, tied in ((-0.57, 0.10, False), (-0.33, 0.135, True), (-0.03, 0.10, False), (0.22, 0.145, True), (0.47, 0.11, False)):
        hook = (x, 1.437 if tied else 1.425, f - 0.060)
        ribbon(heap, hook, long, 0.0, rng, car, far=far)
        if tied and not far:
            ribbon(heap, (x + 0.014, hook[1], hook[2]), long * 0.75, 0.0, rng, car)
            bow(heap, (x, hook[1] + 0.004, hook[2] - 0.016), 0.0, rng)
    for side in (-1, 1):
        for z, long, tied in ((-0.28, 0.15, True), (0.16, 0.12, False), (0.50, 0.17, True), (0.84, 0.13, False)):
            hook = (side * (w + 0.060), 1.43, z + 0.05 * side)
            ribbon(heap, hook, long, side * math.pi / 2, rng, car, far=far)
            if tied and not far:
                ribbon(heap, (hook[0], hook[1], hook[2] + 0.014), long * 0.7, side * math.pi / 2, rng, car)
                bow(heap, (hook[0] + side * 0.016, hook[1] + 0.004, hook[2]), side * math.pi / 2, rng)
    for x, long in ((-0.30, 0.15), (0.06, 0.13), (0.38, 0.16)):
        ribbon(heap, (x, 1.42, b + 0.065), long, math.pi, rng, car, far=far)
    for x, z, heading, tilt, long in ((-0.10, 0.22, -0.3, 1.15, 0.20), (0.20, 0.30, 0.5, 1.05, 0.22), (0.02, 0.46, 2.4, 1.25, 0.21), (-0.24, 0.56, -1.9, 0.95, 0.20), (0.28, 0.62, 1.8, 0.90, 0.19), (-0.42, -0.34, -0.7, 0.75, 0.18),
                                      (0.44, -0.38, 0.6, 0.70, 0.19), (0.10, -0.56, 0.1, 0.60, 0.17), (-0.20, -0.60, -0.3, 0.55, 0.17), (0.56, 0.36, 1.5, 0.60, 0.17), (-0.57, 0.24, -1.6, 0.60, 0.17), (-0.05, 0.88, 3.1, 0.55, 0.18)):
        for k in range(1 if far else 2):
            berries(heap, (x + k * 0.02, float(bed(x, z)) - 0.02, z), heading + rng.normal(0, 0.25), tilt, long * rng.uniform(0.85, 1.1), rng, car, far)


def stumps(heap, rng):
    """Cut ends of thicker branches, which point out at the back and the sides."""
    for x, z, heading, thick in ((-0.34, 0.90, 2.9, 0.011), (0.14, 0.92, 3.3, 0.014), (0.46, 0.86, 2.5, 0.010), (0.66, 0.20, 1.7, 0.011), (-0.66, 0.52, -1.5, 0.012), (-0.65, -0.20, -1.3, 0.010)):
        o = np.array([math.sin(heading), 0.03, -math.cos(heading)])
        end = np.array([x, float(roof(x, z)) + 0.055, z]) + o * 0.085
        tube(heap, [end, end - o * 0.15, end - o * 0.35 + [0, 0.02, 0]], thick, BARK, (0.002, rng.random()), 9, ends=CUT)


def main():
    file, folder = kit.arguments("game/car/models/ore9/car.gltf", "game/car/models/fir")
    kit.fresh()
    car = Car(file)
    paints = {}
    for name in ("needles", "trim", "snow", "shade"):
        paints[name] = bpy.data.materials.new(name)
    near, trim = Heap(), Heap()
    twigs(near, car, np.random.default_rng(7))
    decorate(trim, car, np.random.default_rng(8))
    stumps(trim, np.random.default_rng(9))
    for z in ROPES:
        rope(trim, car, z, np.random.default_rng(int(z * 100) + 90))
    dark = hull(car, 0.055, 18, 22, "dark", (0.0015, 0.004, 0.002))
    trim.add(*[np.concatenate(one) for one in (dark.at, dark.out, dark.uv, dark.swing, dark.paint)], dark.faces[0])
    lying = snow(near, np.random.default_rng(11), dusted=(near,))
    far, far_trim = Heap(), Heap()
    twigs(far, car, np.random.default_rng(7), True)
    decorate(far_trim, car, np.random.default_rng(8), True)
    far_trim.add(*[np.concatenate(one) for one in (dark.at, dark.out, dark.uv, dark.swing, dark.paint)], dark.faces[0])
    far_snow = snow(near, np.random.default_rng(11), 3, (far,))
    its = os.path.basename(os.path.normpath(folder))
    parts = [near.made(its + "_needles", paints["needles"]), trim.made(its + "_trim", paints["trim"]), lying.made(its + "_snow", paints["snow"])]
    parts += [far.made(its + "_far_needles", paints["needles"]), far_trim.made(its + "_far_trim", paints["trim"]), far_snow.made(its + "_far_snow", paints["snow"])]
    parts.append(hull(car, 0.030, 9, 12, "shade", (0, 0, 0)).made(its + "_shade", paints["shade"]))
    for one in parts:
        at = np.array([v.co[:] for v in one.data.vertices])
        print("%-16s %6d triangles, x %.2f to %.2f, height %.2f to %.2f, along %.2f to %.2f" % (one.name, len(one.data.polygons), at[:, 0].min(), at[:, 0].max(), at[:, 2].min(), at[:, 2].max(), -at[:, 1].max(), -at[:, 1].min()))
    out = os.path.join(folder, "load.gltf")
    bpy.ops.object.select_all(action="DESELECT")
    for one in parts:
        one.select_set(True)
    os.makedirs(folder, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=os.path.abspath(out), export_format="GLTF_SEPARATE", use_selection=True, export_yup=True, export_attributes=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False)
    kit.stamp(out)


if __name__ == "__main__":
    main()
