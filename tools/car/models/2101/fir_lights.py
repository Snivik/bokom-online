"""A string of small lights on the dashboard of №9 with the fir branches. See docs/cars/2101/fir.md.

    blender -b --factory-startup -P tools/car/models/2101/fir_lights.py -- game/car/models/ore9/inside.gltf game/car/models/things/things.gltf game/car/models/fir

It is laid over the finished dashboard and the strap of the cup holder, so build it again when one of those has changed or when something
on the dashboard has moved (`standing`, `card_at`, `phone_at` in cabin_ore.gd). tests/apart_test.gd says whether it cuts into anything.
Axes are the game's: X right, Y up, -Z ahead. Two parts: `garland`, and `garland_pools`, the light that
each bulb throws on what is around it, as a soft spot that lies on the dashboard. COLOR is its paint, and alpha 1 is a bulb, which glows in that colour.
UV2: how far a bulb jumps on a bump, in metres, and a number of its own (0 to 1) for when.
"""
import math
import os
import sys

import numpy as np

sys.path[:0] = [os.path.dirname(os.path.abspath(__file__))]
import fir_roof as roof  # noqa: E402
from mathutils import Vector  # noqa: E402
from mathutils.bvhtree import BVHTree  # noqa: E402

bpy, kit = roof.bpy, roof.kit
CUP = (0.095, 0.7950, -0.772)  # cup_at in cabin_ore.gd: its strap lies on the dashboard
# Where it lies, seen from above: behind the duck, over the hood of the dials, over the strap, under the arm of the phone, before dog and card.
WAY = ((-0.572, -0.850), (-0.540, -0.838), (-0.505, -0.842), (-0.462, -0.858), (-0.415, -0.872), (-0.350, -0.862), (-0.285, -0.876), (-0.220, -0.864), (-0.165, -0.868), (-0.115, -0.880),
       (-0.065, -0.866), (-0.015, -0.846), (0.040, -0.850), (0.095, -0.858), (0.150, -0.846), (0.210, -0.842), (0.270, -0.847), (0.330, -0.839), (0.390, -0.846), (0.450, -0.839), (0.505, -0.850), (0.540, -0.872), (0.565, -0.890))
WIRE, BULB, LONG = 0.0012, 0.0034, 0.0100  # radius, radius, length of the glass
APART = 0.040  # from bulb to bulb
TAPE = (0.055, 0.31, 0.60, 0.88)  # where a strip of tape holds it, as a share of its length
GREEN, CLEAR = (0.010, 0.030, 0.014), (0.20, 0.19, 0.16)
WARM, RED, LEAF, BLUE, AMBER = (1.0, 0.56, 0.22), (1.0, 0.05, 0.03), (0.08, 0.85, 0.16), (0.07, 0.20, 1.0), (1.0, 0.34, 0.03)
TURNS = (WARM, RED, WARM, LEAF, WARM, BLUE, WARM, AMBER)


class Under:
    """What it lies on."""

    def __init__(self, inside, things):
        at, faces = [], []
        for file, only, by in ((inside, None, (0, 0, 0)), (things, "holder_strap", CUP)):
            kit.fresh()
            bpy.ops.import_scene.gltf(filepath=os.path.abspath(file))
            for one in bpy.context.scene.objects:
                if one.type != "MESH" or (only and one.name != only) or one.name.startswith("glass"):
                    continue
                spot = one.matrix_world if not only else one.matrix_local
                n = len(at)
                for v in one.data.vertices:
                    p = spot @ v.co
                    at.append((p[0] + by[0], p[2] + by[1], -p[1] + by[2]))
                one.data.calc_loop_triangles()
                faces += [tuple(n + i for i in t.vertices) for t in one.data.loop_triangles]
        self.tree = BVHTree.FromPolygons(at, faces)

    def at(self, x, z):
        hit = self.tree.ray_cast(Vector((x, 1.02, z)), Vector((0, -1, 0)), 0.3)
        return hit[0][1] if hit[0] else 0.72

    def over(self, x, z, wide):
        """The highest thing within this far."""
        return max(self.at(x + wide * k * math.cos(t), z + wide * k * math.sin(t)) for k in (0, 0.55, 1.0) for t in np.arange(8) * math.pi / 4)


def through(points, step):
    """A smooth line through some places, in even steps."""
    p = np.array([2 * np.array(points[0]) - points[1], *points, 2 * np.array(points[-1]) - points[-2]])
    out = []
    for i in range(1, len(p) - 2):
        for t in np.arange(0, 1, 0.02):
            out.append(0.5 * (2 * p[i] + (p[i + 1] - p[i - 1]) * t + (2 * p[i - 1] - 5 * p[i] + 4 * p[i + 1] - p[i + 2]) * t**2 + (3 * p[i] - p[i - 1] - 3 * p[i + 1] + p[i + 2]) * t**3))
    out = np.array(out)
    long = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(out, axis=0), axis=1))])
    want = np.arange(0, long[-1], step)
    return np.stack([np.interp(want, long, out[:, k]) for k in range(2)], 1)


def lies(under, flat, thick):
    """It rests on what is highest and spans what is hollow, as a stiff thin wire does."""
    low = np.array([under.over(x, z, thick + 0.0006) for x, z in flat]) + thick + 0.0003
    high = low.copy()
    for _ in range(60):
        high[1:-1] = np.maximum(low[1:-1], 0.25 * high[:-2] + 0.5 * high[1:-1] + 0.25 * high[2:])
    return np.stack([flat[:, 0], high, flat[:, 1]], 1)


def lying(under, root, heading):
    """Where the two ends of a glass come to rest beside the wire, and how steep it lies there."""
    o = np.array([math.sin(heading), 0.0, -math.cos(heading)])
    marks = np.array([0.0045, 0.0045 + LONG])
    spots = root[None, [0, 2]] + marks[:, None] * o[None, [0, 2]]
    high = np.array([under.at(*s) for s in spots]) + BULB
    for _ in range(2):  # up until all of it lies free
        along = np.linspace(-0.0015, LONG + 0.001, 7) / LONG
        need = max(under.over(*(spots[0] + (spots[1] - spots[0]) * t), BULB) + 0.0005 + BULB * 0.95 - (high[0] + (high[1] - high[0]) * t) for t in along)
        high += max(need, 0.0)
    return spots, high, abs(high[1] - high[0]) + abs(high[0] - root[1])


def pool(heap, under, middle, paint, number, wide=0.026, many=9):
    """UV runs from -1 to 1 across it. What is much higher or lower than the bulb gets nothing."""
    u = np.linspace(-1, 1, many)
    spots = np.array([(a, b) for a in u for b in u])
    at = np.array([(middle[0] + a * wide, under.over(middle[0] + a * wide, middle[2] + b * wide, 0.002) + 0.0009, middle[2] + b * wide) for a, b in spots])
    fades = np.clip(1.5 - np.abs(at[:, 1] - middle[1]) / 0.012, 0, 1)
    faces = [f for i in range(many - 1) for j in range(many - 1) for f in ((i * many + j, i * many + j + 1, i * many + many + j + 1), (i * many + j, i * many + many + j + 1, i * many + many + j))]
    heap.add(at, np.tile([0.0, 1.0, 0.0], (len(at), 1)), spots, (0, number), np.c_[np.tile(paint, (len(at), 1)), fades], faces)


def bulb(heap, pools, under, root, ways, paint, number):
    """A little glass in a green socket. It lies to that side of the wire where it is flattest, and nowhere if it would have to stand."""
    spots, high, steep = min((lying(under, root, one) for one in ways), key=lambda one: one[2] > 0.008)
    if steep > 0.008:
        return False
    a, b = np.array([spots[0][0], high[0], spots[0][1]]), np.array([spots[1][0], high[1], spots[1][1]])
    way = (b - a) / np.linalg.norm(b - a)
    jumps = (0.0012, number)
    mid = (root + a) / 2 + [0, 0.001, 0]
    roof.tube(heap, [root, mid, a - way * 0.002], WIRE * 0.8, GREEN, (0, number), 5)
    roof.tube(heap, [a - way * 0.003, a + way * 0.0015, a + way * 0.0016], [BULB * 0.72, BULB * 0.86, 0.0006], GREEN, jumps, 8, ends=GREEN)
    t = np.linspace(0, 1, 9)
    shape = BULB * np.minimum(1.0, np.sqrt(np.maximum(1 - ((t - 0.35) / 0.65).clip(0)**2.4, 0.0)) + 0.02)
    roof.tube(heap, a + (b - a) * t[:, None], shape, paint, jumps, 8, shine=1.0)
    pool(pools, under, (a + b) / 2, paint, number)
    return True


def tape(heap, under, line, k):
    way = line[k + 2] - line[k - 2]
    way = np.array([way[0], way[2]]) / np.hypot(way[0], way[2])
    aside = np.array([-way[1], way[0]])
    across, along = np.linspace(-0.016, 0.016, 13), np.linspace(-0.006, 0.006, 4)
    at = []
    for v in along:
        j = min(max(k + int(round(v / 0.004)), 0), len(line) - 1)
        for u in across:
            x, z = line[k][[0, 2]] + aside * u + way * v
            bump = line[j][1] + WIRE + 0.0004 - max(abs(u) - 0.0015, 0) * 0.9
            at.append((x, max(under.over(x, z, 0.0015) + 0.0005, bump), z))
    n = len(across)
    faces = [f for i in range(len(along) - 1) for j in range(n - 1) for f in ((i * n + j, i * n + j + 1, i * n + n + j + 1), (i * n + j, i * n + n + j + 1, i * n + n + j))]
    heap.add(np.array(at), np.tile([0.0, 0.92, 0.4], (len(at), 1)), (0, 0), (0, 0), (*CLEAR, 0.3), faces)


def main():
    inside, things, folder = kit.arguments("game/car/models/ore9/inside.gltf", "game/car/models/things/things.gltf", "game/car/models/fir")
    under = Under(inside, things)
    kit.fresh()
    rng = np.random.default_rng(3)
    heap, pools = roof.Heap(), roof.Heap()
    line = lies(under, through(WAY, 0.004), WIRE)
    roof.tube(heap, line, WIRE, GREEN, (0, 0), 6)
    step = int(round(APART / 0.004))
    held = [int(len(line) * t) for t in TAPE]
    many = 0
    for k in range(4, len(line) - 3, step):
        way = line[k + 1] - line[k - 1]
        if min(abs(k - h) for h in held) < 3:
            k += 3
        side, turn = 1 if many % 2 else -1, rng.uniform(0.6, 1.25)
        ahead = math.atan2(way[0], -way[2])
        ways = [ahead + side * turn, ahead - side * turn, ahead + side * 0.3, ahead - side * 0.3, ahead + side * 1.6, ahead - side * 1.6]
        many += bulb(heap, pools, under, line[k], ways, TURNS[many % len(TURNS)], rng.random())
    for k in held:
        tape(heap, under, line, k)
    made = heap.made("garland", bpy.data.materials.new("garland"))
    print("garland: %d bulbs on %.2f m, %d triangles" % (many, len(line) * 0.004, len(made.data.polygons)))
    light = pools.made("garland_pools", bpy.data.materials.new("pools"))
    bpy.ops.object.select_all(action="DESELECT")
    made.select_set(True)
    light.select_set(True)
    out = os.path.join(folder, "garland.gltf")
    bpy.ops.export_scene.gltf(filepath=os.path.abspath(out), export_format="GLTF_SEPARATE", use_selection=True, export_yup=True, export_attributes=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False)
    kit.stamp(out)


if __name__ == "__main__":
    main()
