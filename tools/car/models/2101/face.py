"""The face of our make: the upright lamp on each corner, the air intake in each fin, and the slats in the shape of a roof.

    corner_lamp(metal, paints), intake(metal, paints), roof_slats(paints) -> parts of the right side, and the grille's slats

The owner drew it (docs/decisions/0008). Every measure here is ours. nose.py asks for these if the car has a fin.
"""
import math
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HERE, "..", "..", "blender"), HERE]
import factory as f  # noqa: E402
from shapes import group, lathe, loft, outline, sweep, unit  # noqa: E402
from skeleton import Skeleton  # noqa: E402

MM = 0.001
CAR = Skeleton()

# The lamp goes round the corner of the wing. Along it runs s: metres on the metal from the middle of the corner, to the
# headlamp negative, to the side positive.
LAMP = {"ahead": -0.040, "aside": 0.046, "low": 0.556, "high": 0.768, "split": 0.692, "round": 0.007}


def round_corner(metal, z, many=241):
    """The metal round the corner at one height, as places and how far along each of them lies. 0 is where it looks out at 45 degrees."""
    x = np.linspace(0.640, 0.752, many)
    front = np.stack([x, metal.front(x, np.full(many, z)), np.full(many, z)], 1)
    y = np.linspace(1.700, 1.540, many)
    side = np.stack([metal.side(y, np.full(many, z)), y, np.full(many, z)], 1)
    front, side = front[front[:, 1] - front[:, 0] > 1.70 - 0.765 + 0.003], side[side[:, 1] - side[:, 0] < 1.70 - 0.765 + 0.003]
    side = side[side[:, 0] > 0.60]
    line = np.concatenate([front, side])
    far = np.r_[0, np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))]
    out = metal.out(line)
    return line, far - far[np.abs(out[:, 0] - out[:, 1]).argmin()]


class Wrapped:
    """Flat drawings of (s, z) laid round the corner, `high` metres outside of the metal."""

    def __init__(self, metal):
        self.metal = metal
        self.z = np.linspace(LAMP["low"] - 0.02, LAMP["high"] + 0.02, 9)
        self.s = np.linspace(-0.060, 0.070, 66)
        rows = [round_corner(metal, z) for z in self.z]
        self.places = np.stack([np.stack([np.interp(self.s, far, line[:, k]) for k in range(3)], 1) for line, far in rows])
        self.ways = np.stack([metal.out(row) for row in self.places])

    def look(self, table, sz):
        sz = np.asarray(sz, float)
        a = np.clip((sz[:, 1] - self.z[0]) / (self.z[1] - self.z[0]), 0, len(self.z) - 1.001)
        b = np.clip((sz[:, 0] - self.s[0]) / (self.s[1] - self.s[0]), 0, len(self.s) - 1.001)
        i, j = a.astype(int), b.astype(int)
        a, b = (a - i)[:, None], (b - j)[:, None]
        return (table[i, j] * (1 - b) + table[i, j + 1] * b) * (1 - a) + (table[i + 1, j] * (1 - b) + table[i + 1, j + 1] * b) * a

    def __call__(self, sz, high=0.0):
        way = unit(self.look(self.ways, sz))
        return self.look(self.places, sz) + way * np.broadcast_to(high, len(way))[:, None]


def box(s0, s1, z0, z1, r, by=0.0):
    """A closed line with points along its sides too, since it is bent round the corner. As many for every `by`."""
    line = outline(s0 - by, s1 + by, z0 - by, z1 + by, max(r + by, 0.0005), 4)
    out, n = [], len(line)
    for k in range(n):
        a, b = line[k], line[(k + 1) % n]
        out.append(a[None])
        if (k + 1) % 5 == 0:
            many = 14 if (k // 5) % 2 == 0 else 8
            out.append(a + (b - a) * np.linspace(0, 1, many + 2)[1:-1, None])
    return np.concatenate(out)


def corner_lamp(metal, paints):
    """Side light above in white, turn signal below in amber: two covers in one chromed frame, on a rubber, round the corner."""
    on, n = Wrapped(metal), LAMP
    whole = (n["ahead"], n["aside"], n["low"], n["high"], n["round"])
    row = lambda by, high: on(box(*whole, by=by), high)
    middle = on([(0.0, 0.66)])[0] - [0.3, 0.3, 0]
    look = (-1, *middle)
    away = lambda rows, paint, name, **more: loft(name, rows, paint, look=None if more.get("solid") else look, caps=bool(more.get("solid")), smooth=more.get("smooth", 35))
    seal = away([row(4.6 * MM, -2 * MM), row(4.6 * MM, 1.4 * MM), row(3.4 * MM, 2.2 * MM), row(1.0 * MM, 2.2 * MM)], paints["rubber"], "seal")
    edge = away([row(2.6 * MM, 0.5 * MM), row(2.6 * MM, 4.6 * MM), row(1.8 * MM, 6.4 * MM), row(0.2 * MM, 7.0 * MM), row(-1.2 * MM, 6.6 * MM), row(-2.0 * MM, 5.2 * MM), row(-2.0 * MM, -3 * MM)], paints["chrome"], "edge")
    back = away([row(-1.6 * MM, 0.4 * MM), row(-12 * MM, -1.5 * MM), row(-16 * MM, -1.5 * MM)], paints["mirror"], "back")
    floor = [on([(s, n["low"] + 8 * MM), (s, n["high"] - 8 * MM)], -1.2 * MM) for s in np.linspace(n["ahead"] + 8 * MM, n["aside"] - 8 * MM, 20)]
    floor = loft("floor", floor, paints["mirror"], around=False, caps=False, look=look)
    lenses = []
    for name, paint, z0, z1 in (("park", "park", n["split"] + 0.9 * MM, n["high"] - 2.4 * MM), ("turn", "turn", n["low"] + 2.4 * MM, n["split"] - 0.9 * MM)):
        part = (n["ahead"] + 2.4 * MM, n["aside"] - 2.4 * MM, z0, z1, 4 * MM)
        rows = [on(box(*part, by=by), high) for by, high in ((0, 2 * MM), (0, 6.6 * MM), (-0.8 * MM, 8.6 * MM), (-2.4 * MM, 9.6 * MM), (-4.5 * MM, 10.0 * MM))]
        side = loft("side", rows, paints[paint], caps=False, look=look, smooth=28)
        # Across the cover run fine level ribs, as in the lamps at the tail.
        low, high = z0 + 4.5 * MM, z1 - 4.5 * MM
        many = 2 * round((high - low) / 4.2 / MM) + 1
        s = np.linspace(part[0] + 4.5 * MM, part[1] - 4.5 * MM, 22)
        field = [on(np.c_[s, 0 * s + z], (10.0 + (0.9 if k % 2 else 0.0)) * MM) for k, z in enumerate(np.linspace(low, high, many))]
        field = loft("field", field, paints[paint], around=False, caps=False, look=look, smooth=None)
        lenses.append(group(f"lamp_{name}_r", [side, field]))
    web = on(np.c_[np.linspace(n["ahead"] + 1 * MM, n["aside"] - 1 * MM, 24), np.full(24, n["split"])], 9.4 * MM)
    web = sweep("web", web, outline(-1.0 * MM, 1.0 * MM, -7 * MM, 0.8 * MM, 0.4 * MM, 1), paints["chrome"], up=on.look(on.ways, np.c_[np.linspace(n["ahead"] + 1 * MM, n["aside"] - 1 * MM, 24), np.full(24, n["split"])]))
    bulbs = []
    for z in ((n["split"] + n["high"]) / 2, (n["split"] + n["low"]) / 2):
        at, way = on([(0.0, z)], -1 * MM)[0], unit(on.look(on.ways, [(0.0, z)]))[0]
        bulbs.append(lathe("bulb", f.kit.rounded([(0.0055, 0.0), (0.0066, 0.004), (0.0050, 0.0070), (0.0, 0.0078)], 0.002, 2), at, paints["bulb"], way, 14))
    return [group("housing_corner_r", [seal, edge, back, floor, web]), *lenses, group("bulb_corner_r", bulbs)]


def intake(metal, paints):
    """The air intake in the fin: a bright frame on the edge of the hole, a dark funnel going in, and a mesh of wire across it."""
    n = CAR.n["intake"]
    corners = np.array(n["points"])

    def row(by, high):
        line = f.cornered(moved(corners, by), max(n["round"] + by * 0.5, 0.0012), step=0.006)
        return line, high
    skin = lambda line: np.c_[line[:, 0], metal.front(line[:, 0], line[:, 1]), line[:, 1]]
    out = metal.out(skin(corners.mean(0)[None]))[0]
    count = 60

    def ring(by, high):
        line = f.cornered(moved(corners, by), max(n["round"] + by * 0.5, 0.0012), step=0.003)
        far = np.r_[0, np.cumsum(np.linalg.norm(np.diff(np.r_[line, line[:1]], axis=0), axis=1))]
        start = int(line[:, 1].argmax())
        line = np.roll(line, -start, 0)
        far = np.r_[0, np.cumsum(np.linalg.norm(np.diff(np.r_[line, line[:1]], axis=0), axis=1))]
        t = np.linspace(0, far[-1], count, endpoint=False)
        line = np.stack([np.interp(t, far, np.r_[line[:, k], line[:1, k]]) for k in (0, 1)], 1)
        return skin(line) + out * high
    frame = loft("frame", [ring(3.2 * MM, -0.5 * MM), ring(3.2 * MM, 1.6 * MM), ring(2.2 * MM, 2.8 * MM), ring(0.4 * MM, 3.0 * MM), ring(-1.2 * MM, 2.0 * MM), ring(-1.6 * MM, 0.0), ring(-1.6 * MM, -5 * MM)], paints["chrome"], look=tuple(out), caps=False)
    deep = np.array([0, -1.0, -0.12])
    mouth = ring(-1.2 * MM, -3 * MM)
    centre = mouth.mean(0)
    rows = [mouth, mouth + deep * 0.02, centre + (mouth - centre) * 0.80 + deep * 0.045, centre + (mouth - centre) * 0.45 + deep * 0.062]
    funnel = loft("funnel", rows, paints["under"], look=tuple(out), caps=False)
    end = loft("end", [rows[-1], np.broadcast_to(rows[-1].mean(0), rows[-1].shape)], paints["under"], look=tuple(out), caps=False)
    # The mesh: wires crossing at a slant, 7 mm apart, a finger behind the frame.
    line = moved(corners, -1.0 * MM)
    wires, pitch = [], 7.5 * MM
    for slant in (1, -1):
        way = np.array([math.cos(math.radians(45)), slant * math.sin(math.radians(45))])
        across = np.array([-way[1], way[0]])
        reach = line @ across
        for at in np.arange(reach.min() + pitch / 2, reach.max(), pitch):
            hits = []
            for a, b in zip(line, np.roll(line, -1, 0)):
                u, v = a @ across - at, b @ across - at
                if u * v < 0:
                    hits.append(a + (b - a) * u / (u - v))
            if len(hits) == 2 and np.linalg.norm(hits[1] - hits[0]) > 4 * MM:
                wires.append(sweep("wire", skin(np.array(hits)) - out * (5.0 + slant * 0.5) * MM, outline(-0.55 * MM, 0.55 * MM, -0.55 * MM, 0.55 * MM, 0.2 * MM, 1), paints["iron"], up=tuple(out), caps=False, smooth=None))
    return [group("intake_r", [frame, funnel, end, *wires])]


def moved(corners, by):
    """A flat shape with straight sides, every side `by` further out."""
    corners = np.asarray(corners, float)
    ahead = unit(np.roll(corners, -1, 0) - corners)
    out = np.stack([ahead[:, 1], -ahead[:, 0]], 1)
    out *= np.sign(((corners - corners.mean(0)) * out).sum())
    lines = [(out[k - 1], out[k], corners[k]) for k in range(len(corners))]
    return np.array([np.linalg.solve([a, b], [a @ p + by, b @ p + by]) for a, b, p in lines])


SLOPE = math.tan(math.radians(14))  # as steep as a roof that still holds its snow


def roof_slats(chart, within, paints, low, high):
    """Slats that rise from both sides to one ridge in the middle of the grille, as the boards of a gable do."""
    section = np.array([(-0.0150, 0.0026), (-0.0060, 0.0044), (-0.0012, 0.0052), (-0.0002, 0.0046), (0.0004, 0.0010), (0.0, -0.0044), (-0.0010, -0.0050), (-0.0060, -0.0040), (-0.0150, -0.0024)])
    pitch, half, out = 0.0285, 0.57, []
    for k in range(-8, 9):
        top = (low + high) / 2 + k * pitch + 0.010
        x = np.linspace(0, half, 2281)
        z = top - x * SLOPE
        ok = within(np.c_[x, z]) < -6.5 * MM
        # one stretch of it at most lies in the opening
        runs = np.flatnonzero(np.diff(np.r_[0, ok.astype(int), 0]))
        for a, b in zip(runs[::2], runs[1::2]):
            if x[b - 1] - x[a] < 0.02:
                continue
            xs = np.linspace(x[a], x[b - 1], 9)
            if a == 0:  # from side to side over the ridge, mitred there
                xs = np.r_[-xs[:0:-1], xs]
                out.append(sweep("slat", chart(np.c_[xs, top - np.abs(xs) * SLOPE]), section, paints["chrome"], up=(0, 0.2287, 1), smooth=40))
            else:
                for s in (1, -1):
                    out.append(sweep("slat", chart(np.c_[s * xs, top - xs * SLOPE]), section * [1, 1] if s > 0 else section, paints["chrome"], up=(0, 0.2287, 1), smooth=40))
    return out
