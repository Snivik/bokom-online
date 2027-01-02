"""The kit for street cars: the ordinary ones, driven by the computer or parked. See .claude/skills/build-car/references/street.md.

A car here is a few calm surfaces (`Body`), cut into sheets along lines in flat charts of it (`Wrap` round the car, `Flat` from
one direction), and ready-made things: `wheel`, `arch`, `lamp`, `seat`, `person`, `mirror`, `loaf` of snow. Everything lands in
a `Bag`, which is one mesh and a second one of glass, whose corners say by number what they are made of (STUFF). So a whole
car costs the game two draws, and a row of parked ones no more.

Metres, as in kit.py: the nose along +Y, right is +X, up is +Z. Build the right half, `Bag.mirror` gives the left.
"""
import json
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import factory as works  # noqa: E402
import kit  # noqa: E402
from factory import facing, inside, onto, outward, unit  # noqa: E402
from mathutils import Vector  # noqa: E402
from mathutils.geometry import delaunay_2d_cdt  # noqa: E402

X, Y, Z = np.eye(3)
TELLS = "TELLS" in os.environ  # says which sheets are made of many triangles

# What things are made of: colour (as light), share of the car's own paint, roughness, metal, and what makes it shine: head, side, tail, brake, turn, reverse,
# number (the lamp over the plate), dash. The game reads the same table from stuff.json. Add new ones at the end.
STUFF = {
    "paint": ((1, 1, 1), 1, 0.28, 0, None),
    "black": ((0.010, 0.010, 0.011), 0, 0.10, 0, None),  # gloss, as round the windows
    "plastic": ((0.022, 0.022, 0.023), 0, 0.62, 0, None),  # grained, as on sills
    "dark": ((0.006, 0.006, 0.006), 0, 0.95, 0, None),  # gaps, wells, whatever lies deep
    "rubber": ((0.018, 0.018, 0.019), 0, 0.85, 0, None),
    "alloy": ((0.46, 0.47, 0.49), 0, 0.34, 0.75, None),
    "alloy_dark": ((0.055, 0.057, 0.062), 0, 0.38, 0.6, None),
    "steel": ((0.30, 0.30, 0.31), 0, 0.45, 0.8, None),
    "chrome": ((0.66, 0.67, 0.69), 0, 0.10, 1, None),
    "glass": ((0.006, 0.007, 0.008), 0, 0.04, 0, None),
    "clear": ((0.20, 0.21, 0.22), 0, 0.04, 0, None),  # of headlamps
    "red": ((0.16, 0.004, 0.004), 0, 0.05, 0, None),  # of tail lamps
    "bowl": ((0.20, 0.205, 0.215), 0, 0.22, 0.7, None),  # what lies behind a lamp glass
    "led_head": ((0.80, 0.82, 0.86), 0, 0.2, 0, "head"),
    "led_side": ((0.72, 0.74, 0.78), 0, 0.2, 0, "side"),
    "led_tail": ((0.42, 0.010, 0.008), 0, 0.2, 0, "tail"),
    "led_brake": ((0.38, 0.010, 0.008), 0, 0.2, 0, "brake"),
    "led_turn": ((0.55, 0.20, 0.02), 0, 0.2, 0, "turn"),
    "led_reverse": ((0.62, 0.63, 0.65), 0, 0.2, 0, "reverse"),
    "cloth": ((0.030, 0.031, 0.034), 0, 0.9, 0, None),
    "trim": ((0.060, 0.058, 0.055), 0, 0.8, 0, None),  # lighter things inside
    "skin": ((0.42, 0.25, 0.18), 0, 0.6, 0, None),
    "coat_a": ((0.030, 0.042, 0.085), 0, 0.85, 0, None),
    "coat_b": ((0.150, 0.028, 0.026), 0, 0.85, 0, None),
    "coat_c": ((0.085, 0.090, 0.072), 0, 0.85, 0, None),
    "wool": ((0.055, 0.050, 0.052), 0, 0.95, 0, None),
    "white": ((0.80, 0.80, 0.78), 0, 0.5, 0, None),
    "sign": ((0.86, 0.62, 0.10), 0, 0.4, 0, "sign"),  # the lamp on the roof of a taxi
    "ink": ((0.012, 0.012, 0.012), 0, 0.5, 0, None),
    "snow": ((0.72, 0.75, 0.80), 0, 0.92, 0, None),
    "plate": ((0.80, 0.80, 0.78), 0, 0.45, 0, "number"),
    "board": ((0.80, 0.80, 0.78), 0, 0.45, 0, None),  # the front plate, that no lamp lights
    "dash": ((0.10, 0.11, 0.12), 0, 0.5, 0, "dash"),
    "swept": ((0.72, 0.75, 0.80), 0, 0.92, 0, None),  # snow on a windscreen: gone if somebody drove today
}
NUMBER = {name: i for i, name in enumerate(STUFF)}
SHINES = [None, "head", "side", "tail", "brake", "turn", "reverse", "number", "sign", "dash"]
SLOTS = 64  # a corner's u is (number + 0.5) / SLOTS, and a whole number more if it belongs to a pick
# Of some things a car has three to choose from, which cost it nothing: all are in the mesh, and the shader drops two. In `with picked("grille", 1):`
# everything that goes into a Bag is the second grille. What is the same with every pick stays outside.
PICKS = ["rim", "grille", "lamp"]
_pick = [0]
EASE = [1.0]  # above 1 while the parked version is built: wider triangles, and plain boxes where nobody looks


PRINTED = ["plate", "board"]  # things with a picture on them, whose corners know their place in it


class picked:
    def __init__(self, what, which):
        self.now = 0 if which is None else 1 + PICKS.index(what) * 3 + which

    def __enter__(self):
        self.was, _pick[0] = _pick[0], self.now

    def __exit__(self, *_):
        _pick[0] = self.was


class eased(picked):
    """The version that stands at the roadside."""

    def __init__(self, by=1.9):
        self.now = by

    def __enter__(self):
        self.was, EASE[0] = EASE[0], self.now

    def __exit__(self, *_):
        EASE[0] = self.was


def stuff_list():
    """The table as the game wants it."""
    return [[name, [*map(float, c)], float(p), float(r), float(m), SHINES.index(s)] for name, (c, p, r, m, s) in STUFF.items()]


# --- Lines and surfaces ---------------------------------------------------------------------------------

def curve(*points):
    """The calmest line through a few points (natural cubic), straight on beyond its ends. Give few: each one more is a chance to ripple."""
    p = np.array(points, float)
    p = p[np.argsort(p[:, 0])]
    x, y, n = p[:, 0], p[:, 1], len(p)
    bend = np.zeros(n)
    h = np.diff(x)
    if n > 2:
        m = np.diag((h[:-1] + h[1:]) * 2) + np.diag(h[1:-1], 1) + np.diag(h[1:-1], -1)
        bend[1:-1] = np.linalg.solve(m, 6 * np.diff(np.diff(y) / h))
    first = (y[1] - y[0]) / h[0] - h[0] * (2 * bend[0] + bend[1]) / 6
    last = (y[-1] - y[-2]) / h[-1] + h[-1] * (bend[-2] + 2 * bend[-1]) / 6

    def at(t):
        t = np.asarray(t, float)
        i = np.clip(np.searchsorted(x, t) - 1, 0, n - 2)
        a, b = (x[i + 1] - t) / h[i], (t - x[i]) / h[i]
        out = a * y[i] + b * y[i + 1] + ((a ** 3 - a) * bend[i] + (b ** 3 - b) * bend[i + 1]) * h[i] ** 2 / 6
        out = np.where(t < x[0], y[0] + first * (t - x[0]), out)
        return np.where(t > x[-1], y[-1] + last * (t - x[-1]), out)
    return at


def step(t):
    """From 0 to 1 without a kink in the light at either end."""
    t = np.clip(t, 0, 1)
    return t ** 3 * (t * (6 * t - 15) + 10)


def face_of(axis, high, side=1):
    """A surface given as x over (y, z), y over (x, z) or z over (x, y): how far a place lies outside of it. `side` -1 if the metal lies beyond."""
    a, b, up = {"x": (1, 2, 0), "y": (0, 2, 1), "z": (0, 1, 2)}[axis]

    def far(p):
        s, t, e = p[..., a], p[..., b], 1e-4
        h = high(s, t)
        ds, dt = (high(s + e, t) - h) / e, (high(s, t + e) - h) / e
        return (p[..., up] - h) * side / np.sqrt(1 + ds * ds + dt * dt)
    return far


meet, fillet = works.meet, works.hollow


def deeper(surface, by):
    """The same surface, so many metres further in."""
    return lambda p: surface(p) + by


# --- Charts -----------------------------------------------------------------------------------------------

class Wrap:
    """Paper wrapped round the car: u runs from the middle of the nose round the corner, along the side and round to the middle of
    the tail, v is the height. So lamps and bumpers that run round a corner are drawn flat. `f`, `s` and `b` give places as one sees them from
    the front (x, z), the side (y, z) and behind (x, z)."""

    def __init__(self, nose, tail, half, r=0.42, front=None, back=None):
        """`r` is how far in from the side the corners begin, `front` and `back` how far from the ends of the car."""
        self.nose, self.tail, self.half, self.r = nose, tail, half, r
        self.rf, self.rb = front or r, back or r
        self.c = half - r
        self.front, self.back = nose - self.rf, tail + self.rb
        self.ends = np.cumsum([self.c, math.pi / 4 * (r + self.rf), self.front - self.back, math.pi / 4 * (r + self.rb), self.c])

    def f(self, x, z):
        return (x if x <= self.c else self.c + (self.ends[1] - self.c) * math.asin(min((x - self.c) / self.r, 1)) / (math.pi / 2), z)

    def s(self, y, z):
        e = self.ends
        if y > self.front:
            return (e[0] + (e[1] - e[0]) * math.acos(min((y - self.front) / self.rf, 1)) / (math.pi / 2), z)
        if y < self.back:
            return (e[2] + (e[3] - e[2]) * math.asin(min((self.back - y) / self.rb, 1)) / (math.pi / 2), z)
        return (e[1] + self.front - y, z)

    def b(self, x, z):
        e = self.ends
        return (e[4] - x if x <= self.c else e[3] - (e[3] - e[2]) * math.asin(min((x - self.c) / self.r, 1)) / (math.pi / 2), z)

    def place(self, uv):
        """Where to start from, and which way is out there."""
        u, v, e = uv[:, 0], uv[:, 1], self.ends
        at, way = np.zeros((len(uv), 3)), np.zeros((len(uv), 3))
        a, b = math.pi / 2 * (u - e[0]) / (e[1] - e[0]), math.pi / 2 * (u - e[2]) / (e[3] - e[2])
        parts = [u < e[0], u < e[1], u < e[2], u < e[3], u > -1]
        zero = 0 * u
        dx = np.select(parts, [zero, self.r * np.sin(a), zero + 1, self.r * np.cos(b), zero])
        dy = np.select(parts, [zero + 1, self.rf * np.cos(a), zero, -self.rb * np.sin(b), zero - 1])
        at[:, 0] = np.select(parts, [u, self.c + dx, zero + self.half, self.c + dx, e[4] - u])
        at[:, 1] = np.select(parts, [zero + self.nose, self.front + dy, self.front - (u - e[1]), self.back + dy, zero + self.tail])
        at[:, 2] = v
        way[:, 0], way[:, 1] = dx, dy
        way = unit(way)
        return at + way * 0.06, way

    def flat(self, p, seen=None):
        """The place on the paper of places on the car. High up, where a roof draws in, a corner can be reached from two sides: `seen` from the "side" or from "behind"."""
        p = np.asarray(p, float)
        x, y, e = p[:, 0], p[:, 1], self.ends
        a = np.arctan2((x - self.c) / self.r, (y - self.front) / self.rf) / (math.pi / 2)
        b = np.arctan2((self.back - y) / self.rb, (x - self.c) / self.r) / (math.pi / 2)
        beside = np.select([y > self.front, y >= self.back], [e[0] + (e[1] - e[0]) * a, e[1] + self.front - y], e[2] + (e[3] - e[2]) * b)
        side = ((x > self.c) & (seen != "behind")) | (seen == "side")
        u = np.select([side, y > (self.nose + self.tail) / 2], [beside, x], e[4] - x)
        return np.stack([u, p[:, 2]], 1)


class Flat:
    """Seen from one direction. From above (0, 0, 1) its places are (x, y), from the front or behind (x, height), and for a leaning screen
    (x, up along it)."""

    def __init__(self, way, start=1.9):
        self.way = unit(way)
        self.right = X if abs(self.way[0]) < 0.9 else Y
        self.up = unit(np.cross(self.way, self.right)) * (1 if abs(self.way[0]) < 0.9 and self.way[1] <= 1e-9 or self.way[2] > 0.999 else -1)
        if abs(self.way[2]) < 0.999 and self.up[2] < 0:
            self.up = -self.up
        self.start = start

    def place(self, uv):
        at = uv[:, :1] * self.right + uv[:, 1:] * self.up + self.way * self.start
        return at, np.broadcast_to(self.way, at.shape)

    def flat(self, p):
        p = np.asarray(p, float)
        return np.stack([p @ self.right, p @ self.up], 1)


def lift(surface, chart, uv):
    """Places of a chart on the metal. They come from outside and stop at the first metal they meet."""
    at, way = chart.place(np.asarray(uv, float))
    at = np.array(at)
    for _ in range(60):
        far = surface(at)
        if far.max() < 0.002:
            break
        at = at - way * np.clip(far, 0, 0.25)[:, None] * 0.92
    return onto(surface, at, way, limit=0.3)


# --- Meshes -------------------------------------------------------------------------------------------------

class Bag:
    """What has been built: one list of corners for what one cannot see through, and one for glass."""

    def __init__(self):
        self.lists = {"body": [], "glass": []}

    def add(self, places, light, faces, stuff, glass=False, extra=None):
        """`extra` are two numbers for each corner: the picture place of a plate, or how deep snow can lie."""
        places, light, faces = np.asarray(places, float), unit(light), np.asarray(faces, int).reshape(-1, 3)
        if not len(faces):
            return
        across = np.cross(places[faces[:, 1]] - places[faces[:, 0]], places[faces[:, 2]] - places[faces[:, 0]])
        wrong = np.sum(across * light[faces].mean(1), 1) < 0
        faces = np.where(wrong[:, None], faces[:, ::-1], faces)
        kinds = np.full(len(places), NUMBER[stuff]) if isinstance(stuff, str) else np.array([NUMBER[one] for one in stuff])
        kinds = kinds + SLOTS * _pick[0]
        self.lists["glass" if glass else "body"].append((places, light, faces, kinds, np.zeros((len(places), 2)) if extra is None else np.asarray(extra, float)))

    def take(self, other, at=(0, 0, 0), turn=None, glass=None):
        """Another bag, turned and put somewhere."""
        turn = np.eye(3) if turn is None else np.asarray(turn, float)
        for name, those in other.lists.items():
            for places, light, faces, kinds, extra in those:
                faces = faces if np.linalg.det(turn) > 0 else faces[:, ::-1]
                self.lists[name].append((places @ turn.T + np.asarray(at, float), light @ np.linalg.inv(turn), faces, kinds + SLOTS * _pick[0] * (kinds < SLOTS), extra))

    def mirror(self):
        """Everything once more on the left."""
        for those in self.lists.values():
            for places, light, faces, kinds, extra in list(those):
                those.append((places * [-1, 1, 1], light * [-1, 1, 1], faces[:, ::-1], kinds, extra))
        return self

    def whole(self, name="body"):
        """All of it as one: places, light, faces, kinds, extra."""
        those = self.lists[name]
        if not those:
            return None
        first = np.cumsum([0] + [len(one[0]) for one in those])
        return (*(np.concatenate([one[i] for one in those]) for i in (0, 1)), np.concatenate([one[2] + n for one, n in zip(those, first)]), *(np.concatenate([one[i] for one in those]) for i in (3, 4)))

    def count(self):
        return sum(len(one[2]) for those in self.lists.values() for one in those)


def along(line, most=0.012):
    """A flat line with a point at least every `most` metres."""
    line = np.asarray(line, float)
    out = []
    for a, b in zip(line, np.roll(line, -1, 0)):
        n = max(math.ceil(np.linalg.norm(b - a) / most), 1)
        out.append(a + (b - a) * (np.arange(n) / n)[:, None])
    return np.concatenate(out)


def along_open(line, most):
    line = np.asarray(line, float)
    out = [np.stack([np.linspace(a[k], b[k], max(math.ceil(np.linalg.norm(b - a) / most), 1), endpoint=False) for k in range(2)], 1) for a, b in zip(line[:-1], line[1:])]
    return np.concatenate([*out, line[-1:]])


def thinned(places, light, flat, longest, turn, sag, keep):
    """Which points of a closed line are needed. One sees the line itself against what is behind it, so it has to be rounder than the sheet: see `sag` in sheet()."""
    many = len(places)
    wanted = np.zeros(many, bool)
    wanted[keep] = True
    if wanted.sum() < 2:
        wanted[[0, many // 2]] = True
    stops = list(np.flatnonzero(wanted))
    queue = [(a, b) for a, b in zip(stops, stops[1:] + [stops[0] + many])]
    while queue:
        a, b = queue.pop()
        if b - a < 2:
            continue
        i = np.arange(a, b + 1) % many
        p, q = places[i[0]], places[i[-1]]
        d = q - p
        t = np.clip((places[i] - p) @ d / max(d @ d, 1e-12), 0, 1)
        off = np.linalg.norm(places[i] - p - t[:, None] * d, axis=1)
        bent = np.degrees(np.arccos(np.clip(light[i[0]] @ light[i[-1]], -1, 1)))
        if off.max() > sag or np.linalg.norm(d) > longest or bent > turn:
            m = a + int(off.argmax()) if off.max() > sag else (a + b) // 2
            m = min(max(m, a + 1), b - 1)
            wanted[m % many] = True
            queue += [(a, m), (m, b)]
    return wanted


def sheet(bag, surface, chart, outline, stuff, holes=(), gap=0.005, hem=0.016, cell=0.12, turn=13.0, sag=0.002, glass=False, fine=True, back=None, seam=True, rows=()):
    """A sheet of the surface inside a closed line of the chart, without what lies in `holes`. Neighbours are given the same line and
    leave half a `gap` each. Its rim is folded back by `hem`, which is what makes a gap dark and deep: a list for the outline and each hole.
    `back` is what the fold is made of. Edges in the middle of the car (x = 0) are left open for the other half. `rows` are lines
    that triangles should follow. `fine` False makes the far model: wide triangles, no gaps, no folds."""
    if not fine:
        cell, turn, sag, hem, gap = cell * 3.2, 34.0, 0.018, 0, 0
    elif EASE[0] > 1:
        cell, turn, sag = cell * EASE[0], turn * EASE[0], sag * EASE[0] ** 2
    loops = []
    hems = [hem] * (1 + len(holes)) if np.isscalar(hem) else list(hem)
    for k, loop in enumerate([outline, *holes]):
        corners = np.asarray(loop, float)
        loop = along(corners)
        places = lift(surface, chart, loop)
        middle = np.abs(places[:, 0]) < 2e-4
        light = facing(surface, places)
        ahead, behind = unit(np.roll(loop, -1, 0) - loop), unit(loop - np.roll(loop, 1, 0))
        sharp = np.sum(ahead * behind, 1) < (0.95 if fine else 0.6)
        keep = np.flatnonzero(sharp | (middle != np.roll(middle, 1)) | (middle != np.roll(middle, -1)))
        wanted = thinned(places, light, loop, cell * 1.6, turn, min(sag, 0.0006 * EASE[0] ** 2) if fine else sag, keep)
        loop, middle = loop[wanted], middle[wanted]
        # Half a gap inwards: along the mitre in corners, and only along itself on the middle line.
        ahead, behind = unit(np.roll(loop, -1, 0) - loop), unit(loop - np.roll(loop, 1, 0))
        area = np.sum(loop[:, 0] * np.roll(loop[:, 1], -1) - np.roll(loop[:, 0], -1) * loop[:, 1])
        sign = np.sign(area) * (1 if k == 0 else -1)
        na, nb = (np.stack([-w[:, 1], w[:, 0]], 1) * sign for w in (ahead, behind))  # into the sheet
        mitre = unit(na + nb)
        by = gap / 2 / np.maximum(np.sum(mitre * na, 1), 0.35)
        rim = loop + mitre * by[:, None]
        on, off = middle & np.roll(middle, -1), middle & np.roll(middle, 1)  # on the middle line it goes along that line only
        rim[middle] = (loop + np.where(on[:, None], ahead, np.where(off[:, None], -behind, 0)) * np.where(on & off, 0, gap / 2)[:, None])[middle]
        loops.append((rim, middle, -mitre, hems[k]))
    rims = np.concatenate([one[0] for one in loops])
    edges, first = [], 0
    for rim, *_ in loops:
        edges += [(first + i, first + (i + 1) % len(rim)) for i in range(len(rim))]
        first += len(rim)
    low, high = loops[0][0].min(0), loops[0][0].max(0)
    grid = np.stack(np.meshgrid(np.arange(low[0] + cell * 0.4, high[0], cell), np.arange(low[1] + cell * 0.4, high[1], cell * 0.87)), -1)
    grid[1::2, :, 0] += cell / 2
    grid = grid.reshape(-1, 2)

    def within(places, by):
        if not len(places):
            return np.zeros(0, bool)
        ok = inside(places, loops[0][0])
        for rim, *_ in loops[1:]:
            ok &= ~inside(places, rim)
        for rim, *_ in loops:  # from the sides, not only the corners
            a, d = rim, np.roll(rim, -1, 0) - rim
            t = np.clip(np.sum((places[:, None] - a) * d, -1) / np.maximum(np.sum(d * d, -1), 1e-12), 0, 1)
            ok &= np.linalg.norm(places[:, None] - a - t[..., None] * d, axis=-1).min(1) > by
        return ok

    spots = grid[within(grid, cell * 0.35)]
    ties = []
    for row in rows if fine else ():  # a line to follow: its points are tied to each other, so that no triangle lies across it
        row = along_open(row, 0.02)
        free = within(row, 0.007)
        if len(spots):
            spots = spots[np.linalg.norm(spots[:, None] - row[None], axis=-1).min(1) > cell * 0.3]
        for run in np.split(np.arange(len(row)), np.flatnonzero(np.diff(free.astype(int))) + 1):
            if free[run[0]] and len(run) > 1:
                some = row[run[np.unique(np.linspace(0, len(run) - 1, max(round(len(run) * 0.02 / (cell * 1.3)), 1) + 1).astype(int))]]
                ties.append(some)
    first = len(rims)
    for some in ties:
        edges += [(first + i, first + i + 1) for i in range(len(some) - 1)]
        first += len(some)
    rims_ = np.concatenate([rims, *ties])
    known = {}

    def laid(uv):
        keys = [one.tobytes() for one in np.round(uv, 8) + 0.0]
        new = {key: i for i, key in enumerate(keys) if key not in known}
        if new:
            some = uv[list(new.values())]
            places = lift(surface, chart, some)
            for key, p, n in zip(new, places, facing(surface, places)):
                known[key] = (p, n)
        return np.array([known[key][0] for key in keys]), np.array([known[key][1] for key in keys])

    for round_ in range(7):
        flat, _, faces, *_ = delaunay_2d_cdt([Vector(p) for p in np.concatenate([rims_, spots]).tolist()], edges, [], 0, 1e-7)
        flat, faces = np.array([tuple(p) for p in flat]), np.array(faces)
        if not len(faces):
            return
        centre = flat[faces].mean(1)
        keep = inside(centre, loops[0][0])
        for rim, *_ in loops[1:]:
            keep &= ~inside(centre, rim)
        faces = faces[keep]
        places, light = laid(flat)
        sides = np.unique(np.sort(np.concatenate([faces[:, [0, 1]], faces[:, [1, 2]], faces[:, [2, 0]]]), 1), axis=0)
        sides = sides[np.linalg.norm(places[sides[:, 0]] - places[sides[:, 1]], axis=1) > (0.022 * EASE[0] ** 2 if fine else 0.12)]
        if not len(sides):
            break
        a, b = sides.T
        half, shine = laid((flat[a] + flat[b]) / 2)
        bent = np.degrees(np.arccos(np.clip(np.sum(light[a] * light[b], 1), -1, 1)))
        bent = np.maximum(bent, 2 * np.degrees(np.arccos(np.clip(np.sum(shine * unit(light[a] + light[b]), 1), -1, 1))))
        wrong = (bent > turn) | (np.linalg.norm(half - (places[a] + places[b]) / 2, axis=1) > sag)
        more = (flat[a] + flat[b])[wrong] / 2
        more = more[within(more, 0.004)]
        if not len(more):
            break
        spots = np.concatenate([spots, more])
    on_middle = np.abs(places[:, 0]) < 2e-4
    places[on_middle, 0] = 0
    light[on_middle, 0] = 0
    bag.add(places, light, faces, stuff, glass)
    if TELLS and len(faces) > 600:
        print("SHEET", stuff, len(faces), "rim", len(rims), "rows", len(rims_) - len(rims), "spots", len(spots), "round", round_)
    for rim, middle, out_flat, deep in loops:
        if not deep:
            continue
        edge, shine = laid(rim)
        beside, _ = laid(rim - out_flat * 0.004)  # a little inside: the way out of the sheet
        aside = edge - beside
        aside = unit(aside - shine * np.sum(aside * shine, 1, keepdims=True))
        many = len(rim)
        i = np.arange(many)
        k = (i + 1) % many
        good = ~(middle & np.roll(middle, -1))
        ring = np.concatenate([edge, edge - shine * deep])
        faces = np.concatenate([np.stack([i, k, k + many], 1)[good], np.stack([i, k + many, i + many], 1)[good]])
        bag.add(ring, np.concatenate([aside * 0.8 + shine * 0.2, aside]), faces, back or stuff)


def turned(bag, line, stuff, steps=32, at=(0, 0, 0), axis="x", smooth=32.0, arc=(0, math.tau)):
    """As from a lathe. `line` is a list of (radius, how far out along the axis); `stuff` one name, or one for each piece of the line."""
    line = np.asarray(line, float)
    names = [stuff] * (len(line) - 1) if isinstance(stuff, str) else stuff
    around = np.linspace(*arc, steps + 1)
    ring = np.stack([np.sin(around), np.cos(around)], 1)
    ways = unit(np.diff(line, axis=0))
    ways = np.stack([ways[:, 1], -ways[:, 0]], 1)  # (radius, out): away from the line, on its left
    for i in range(len(line) - 1):
        ends = []
        for j, other in ((i, i - 1), (i + 1, i + 1)):
            n = ways[i]
            if 0 <= other < len(ways) and ways[other] @ ways[i] > math.cos(math.radians(smooth)):
                n = unit(ways[i] + ways[other])
            ends.append((line[j], n))
        rows, lights = [], []
        for (r, x), (nr, nx) in ends:
            rows.append(np.stack([np.full(steps + 1, x), ring[:, 0] * r, ring[:, 1] * r], 1))
            lights.append(np.stack([np.full(steps + 1, nx), ring[:, 0] * nr, ring[:, 1] * nr], 1))
        k = np.arange(steps)
        n = steps + 1
        faces = np.concatenate([np.stack([k, k + 1, k + 1 + n], 1), np.stack([k, k + 1 + n, k + n], 1)])
        if line[i, 0] < 1e-6:
            faces = faces[steps:][:, [0, 1, 2]]
        elif line[i + 1, 0] < 1e-6:
            faces = faces[:steps]
        places, light = np.concatenate(rows), np.concatenate(lights)
        if axis != "x":
            order = {"y": [1, 0, 2], "z": [2, 1, 0]}[axis]
            places, light = places[:, order], light[:, order]
        bag.add(places + np.asarray(at, float), light, faces, names[i])


def block(bag, size, at, stuff, r=0.02, turn=None, swell=None, glass=False, fine=True):
    """A box with rounded edges. `swell(places from -1 to 1)` may move its corners: how cushions, mirrors and dashboards are made."""
    h = np.asarray(size, float) / 2
    r = min(r, h.min() * 0.98)
    turn = np.eye(3) if turn is None else np.asarray(turn, float)
    fine = fine and (EASE[0] == 1 or stuff in ("paint", "black", "cloth"))
    for axis in range(3):
        b, c = (axis + 1) % 3, (axis + 2) % 3
        for side in (-1, 1):
            one = np.array([-1, -1 + 2e-9, 1 - 2e-9, 1]) if fine else np.array([-1.0, 1])
            s, t = (g.ravel() for g in np.meshgrid(one, one, indexing="ij"))
            p = np.zeros((len(s), 3))
            p[:, axis], p[:, b], p[:, c] = side * h[axis], s * h[b], t * h[c]
            core = np.clip(p, -(h - r), h - r)
            n = np.zeros_like(p)
            n[:, axis] = side
            if fine:
                n[:, b] = np.where(np.abs(s) > 1 - 1e-9, np.sign(s), 0)
                n[:, c] = np.where(np.abs(t) > 1 - 1e-9, np.sign(t), 0)
                n = unit(n)
                p = core + n * r
            if swell is not None:
                p = swell(p / h) * h
            m = len(one)
            i, j = (g.ravel() for g in np.meshgrid(np.arange(m - 1), np.arange(m - 1), indexing="ij"))
            a = i * m + j
            faces = np.concatenate([np.stack([a, a + 1, a + m + 1], 1), np.stack([a, a + m + 1, a + m], 1)])
            bag.add(p @ turn.T + np.asarray(at, float), n @ turn.T, faces, stuff, glass)


def tube(bag, path, r, stuff, sides=6, closed=False):
    path = np.asarray(path, float)
    way = unit(np.roll(path, -1, 0) - np.roll(path, 1, 0)) if closed else unit(np.gradient(path, axis=0))
    ref = X if np.abs(way @ X).max() < 0.9 else Z
    a = unit(np.cross(way, ref))
    b = np.cross(way, a)
    t = np.linspace(0, math.tau, sides, endpoint=False)
    light = a[:, None] * np.cos(t)[None, :, None] + b[:, None] * np.sin(t)[None, :, None]
    places = path[:, None] + light * r
    n, faces = len(path), []
    for i in range(n if closed else n - 1):
        k = (i + 1) % n
        for s in range(sides):
            q = (s + 1) % sides
            faces += [(i * sides + s, i * sides + q, k * sides + q), (i * sides + s, k * sides + q, k * sides + s)]
    bag.add(places.reshape(-1, 3), light.reshape(-1, 3), faces, stuff)


def about(axis, degrees):
    """A turn about an axis, for blocks."""
    a = math.radians(degrees)
    c, s = math.cos(a), math.sin(a)
    return np.array({"x": [[1, 0, 0], [0, c, -s], [0, s, c]], "y": [[c, 0, s], [0, 1, 0], [-s, 0, c]], "z": [[c, -s, 0], [s, c, 0], [0, 0, 1]]}[axis])


# --- Outlines ------------------------------------------------------------------------------------------------

def soft(points, radii):
    """A closed flat line with rounded corners."""
    points = np.asarray(points, float)
    radii = np.broadcast_to(radii, len(points))
    out = []
    for i, r in enumerate(radii):
        here, a, b = points[i], points[i - 1] - points[i], points[(i + 1) % len(points)] - points[i]
        la, lb = np.linalg.norm(a), np.linalg.norm(b)
        half = math.acos(np.clip(a @ b / (la * lb), -1, 1)) / 2
        if r < 1e-4 or half > 1.5:
            out.append(here[None])
            continue
        cut = min(r / math.tan(half), la * 0.48, lb * 0.48)
        t = np.linspace(0, 1, 6)[:, None]
        p, q = here + a / la * cut, here + b / lb * cut
        out.append((1 - t) ** 2 * p + 2 * t * (1 - t) * here + t ** 2 * q)
    return np.concatenate(out)


def arc(centre, r, start, end, many=40):
    """Part of a circle as the side sees it, degrees from the front (0) over the top (90) to the back (180). For Wrap.s."""
    t = np.radians(np.linspace(start, end, many))
    return [(centre[0] + r * math.cos(a), centre[1] + r * math.sin(a)) for a in t]


# --- Wheels ----------------------------------------------------------------------------------------------------

def wheel(r=0.33, wide=0.215, rim=0.222, style="five", fine=True, steps=None, bright="alloy", part=""):
    """A wheel round X, its outside along +X: a tyre with shoulder and side, a rim with depth, a brake behind it. `part` is "tyre" or "rim" for one of them alone.
    Styles: "five" double spokes, "ten" thin ones, "blades" turned like a fan, "cover" a plastic cover with slots, "steel" pressed with holes, "lorry" a deep steel rim with nuts."""
    bag = Bag()
    easy = EASE[0] > 1
    steps = steps or ((30 if easy else 48) if fine else 20)
    w = wide / 2
    lip = rim + 0.010
    if not fine:
        turned(bag, [(r * 0.93, -w), (r, -w * 0.80), (r, w * 0.80), (r * 0.93, w), (lip, w * 0.90)], "rubber", steps, smooth=50)
        turned(bag, [(lip, w * 0.90), (rim * 0.90, w * 0.70), (rim * 0.88, w * 0.45)], [bright, "dark"], steps)
        turned(bag, [(rim * 0.90, w * 0.42), (0.0, w * 0.48)], "alloy_dark" if style in ("five", "ten", "blades") else bright, steps)
        if style in ("five", "ten", "blades"):
            n = {"five": 5, "ten": 8, "blades": 7}[style]
            for i in range(n):  # a star of flat spokes, just in front
                a, b = math.tau * i / n, math.tau * 0.20 / n
                spots = [(0.030, a - b * 2.4), (0.030, a + b * 2.4), (rim * 0.92, a + b), (rim * 0.92, a - b)]
                places = np.array([(w * 0.55 + 0.02, q * math.sin(t), q * math.cos(t)) for q, t in spots])
                bag.add(places, np.tile(X, (4, 1)), [(0, 1, 2), (0, 2, 3)], bright)
        return bag
    side = r - rim
    tyre = [(rim - 0.004, -w * 0.80), (rim + side * 0.16, -w * 0.93), (rim + side * 0.48, -w * 1.02), (rim + side * 0.78, -w * 0.98), (r * 0.975, -w * 0.86), (r - 0.0015, -w * 0.72)]
    groove = []
    for x in () if easy else (-0.44, 0.0, 0.44):  # grooves round the tread
        groove += [(r, w * x - 0.0055), (r - 0.007, w * x - 0.004), (r - 0.007, w * x + 0.004), (r, w * x + 0.0055)]
    outer = [(q, -x) for q, x in tyre[::-1]]
    outer[-1:] = [(rim + side * 0.155, w * 0.925), (rim + 0.011, w * 0.86), (rim + 0.011, w * 0.80)]
    if part != "rim":
        turned(bag, [*tyre, *groove, *outer], "rubber", steps, smooth=42)
    # Ribs on the side and bars on the shoulder give the light something to catch. Two rings of small blocks.
    bars = 0 if easy or part == "rim" else 52
    for i in range(bars):
        a = math.tau * (i + 0.5) / bars
        for sign in (1, -1):
            sway = a + 0.02 * sign
            rows = [(r + 0.0012, w * 0.70), (r * 0.975 + 0.003, w * 0.868), (r * 0.945 + 0.002, w * 0.945)]
            half = 0.0115 / r
            places = [(sign * x, q * math.sin(sway + d), q * math.cos(sway + d)) for q, x in rows for d in (-half, half)]
            light = [(sign * n, m * math.sin(a), m * math.cos(a)) for m, n in ((1, 0.15), (0.75, 0.65), (0.35, 0.94)) for _ in (0, 1)]
            bag.add(places, light, [(0, 1, 3), (0, 3, 2), (2, 3, 5), (2, 5, 4)], "rubber")
    metal = bright
    well = -w * 0.55
    if easy and part != "rim":  # all rims of a parked car share what lies behind them
        turned(bag, [(rim + 0.011, w * 0.86), (rim - 0.008, w * 0.86), (rim - 0.018, w * 0.1), (0.0, w * 0.1)], [metal, "alloy_dark", "dark"], steps)
    if part == "tyre":
        return bag
    if not easy:
        turned(bag, [(rim + 0.011, w * 0.84), (rim + 0.012, w * 0.90), (rim + 0.006, w * 0.94), (rim - 0.004, w * 0.90), (rim - 0.010, w * 0.74)], metal, steps, smooth=70)
        turned(bag, [(rim - 0.010, w * 0.74), (rim - 0.016, w * 0.35), (rim - 0.020, well)], "alloy_dark", steps, smooth=50)
        turned(bag, [(rim - 0.020, well), (0.0, well)], "dark", steps)
    hub = w * 0.60
    bulge = {"five": 0.014, "ten": 0.022, "blades": 0.010, "cover": 0.012, "steel": -0.055, "lorry": -0.10}[style]
    out = rim - 0.007
    if style in ("steel", "lorry"):
        flat = -0.03 if style == "steel" else -0.085
        front = curve((0, hub + flat + 0.02), (out * 0.36, hub + flat + 0.02), (out * 0.62, hub + flat), (out * 0.86, hub + flat - 0.018), (out, hub + flat - 0.005))
    else:
        front = curve((0, hub + bulge), (out * 0.3, hub + bulge), (out * 0.7, hub + bulge * 0.55 + 0.002), (out, w * 0.80))
    face = face_of("x", lambda y, z: front(np.hypot(y, z)))
    chart = Flat(X, 0.4)
    ring = [(out * math.cos(a), out * math.sin(a)) for a in np.linspace(0, math.tau, steps, endpoint=False)]
    polar = lambda q, a: (q * math.sin(a), q * math.cos(a))
    holes = []
    if style in ("five", "ten", "blades"):
        n = {"five": 5, "ten": 9, "blades": 7}[style]
        thick = {"five": 0.036, "ten": 0.021, "blades": 0.030}[style]  # of a spoke
        lean = 0.34 if style == "blades" else 0.0
        inner, outer_ = 0.064, rim - 0.022
        for i in range(n):
            a, b = math.tau * i / n, math.tau * (i + 1) / n
            edge = lambda q, side, k: k * lean * (q - inner) / (outer_ - inner) + (a + thick / 2 / q if side < 0 else b - thick / 2 / q)
            loop = [polar(q, edge(q, -1, 1)) for q in np.linspace(inner + 0.012, outer_, 5)]
            a1, b1 = edge(outer_, -1, 1), edge(outer_, 1, 1)
            loop += [polar(outer_, a1 + (b1 - a1) * t) for t in np.linspace(0, 1, 7)[1:-1]]
            loop += [polar(q, edge(q, 1, 1)) for q in np.linspace(outer_, inner + 0.012, 5)]
            if edge(inner + 0.012, 1, 0) < edge(inner + 0.012, -1, 0):
                raise works.Cannot("no room between the spokes")
            holes.append(soft(loop, [0.006] + [0] * 3 + [0.010] + [0] * 5 + [0.010] + [0] * 3 + [0.006]))
            if style == "five":  # a slot down the middle of each spoke makes it a double one
                mid = lambda q, d: a + d / q
                holes.append(soft([polar(0.085, mid(0.085, -0.004)), polar(0.085, mid(0.085, 0.004)), polar(outer_ - 0.004, mid(outer_, 0.0065)), polar(outer_ - 0.004, mid(outer_, -0.0065))], 0.003))
    elif style == "cover":
        for i in range(10):
            a = math.tau * (i + 0.5) / 10
            holes.append(soft([polar(0.118, a - 0.012), polar(0.118, a + 0.13), polar(rim - 0.030, a + 0.20), polar(rim - 0.030, a + 0.02)], 0.008))
    else:
        for i in range(10 if style == "lorry" else 12):
            a = math.tau * (i + 0.5) / (10 if style == "lorry" else 12)
            q = out * 0.78
            s = 0.016 if style == "steel" else 0.026
            holes.append([(q * math.sin(a) + s * math.sin(t), q * math.cos(a) + s * math.cos(t)) for t in np.linspace(0, math.tau, 12, endpoint=False)])
    sheet(bag, face, chart, ring, metal if style not in ("steel",) else "alloy_dark", holes, gap=0, hem=[0.0 if easy else 0.004] + [0.030 if style in ("five", "ten", "blades") else 0.014] * len(holes), cell=0.15 if easy else 0.075, turn=14, sag=0.0015, back="alloy_dark" if style != "lorry" else metal)
    turned(bag, [(0.031, hub + bulge - 0.004), (0.031, hub + bulge + 0.004), (0.026, hub + bulge + 0.008), (0.0, hub + bulge + 0.009)] if style not in ("steel", "lorry") else [(0.033, hub + flat + 0.012), (0.031, hub + flat + 0.040), (0.0, hub + flat + 0.044)] if style == "steel" else [(0.10, hub + flat + 0.01), (0.095, hub + flat + 0.07), (0.075, hub + flat + 0.085), (0.0, hub + flat + 0.088)], "alloy_dark" if style not in ("steel", "lorry") else "plastic", 16)
    for i in range(0 if easy and style != "lorry" else 5 if style != "lorry" else 10):  # the bolts
        a, far = math.tau * (i + 0.5) / (5 if style != "lorry" else 10), 0.049 if style != "lorry" else 0.145
        x = float(front(far))
        if style != "cover":
            turned(bag, [(0.0078 if style != "lorry" else 0.014, x - 0.003), (0.0078 if style != "lorry" else 0.014, x + 0.005 * (1 if style != "lorry" else 4)), (0.0, x + 0.006 * (1 if style != "lorry" else 4))], "steel", 6, at=(0, far * math.sin(a), far * math.cos(a)))
    if style in ("five", "ten", "blades"):
        if easy:
            return bag
        turned(bag, [(rim * 0.72, hub - 0.055), (rim * 0.72, hub - 0.045), (0.06, hub - 0.045)], "steel", 28)
        block(bag, (0.05, 0.065, 0.15), (hub - 0.045, rim * 0.60, 0.02), "alloy_dark", 0.01, fine=False)
    return bag


# --- What sits in and on the body -------------------------------------------------------------------------------

def well(bag, at, r, wide, out, fine=True):
    """The inside of an arch: a dark half barrel behind the wheel, from `out` inwards. `at` is (y, z) of the middle."""
    turned(bag, [(r, out), (r, out - wide), (0.0, out - wide)], "dark", (36 if EASE[0] == 1 else 20) if fine else 8, at=(0, at[0], at[1]), arc=(-math.pi * 0.62, math.pi * 0.62))
    last = bag.lists["body"][-2:]
    for k in (-2, -1):  # one looks at it from inside
        places, light, faces, kinds, extra = bag.lists["body"][k]
        bag.lists["body"][k] = (places, -light if k == -2 else np.tile(X, (len(places), 1)), faces[:, ::-1], kinds, extra)
    return last


def lamp(bag, surface, chart, outline, planks, glass="clear", deep=0.045, fine=True, bowl="bowl", fade=0.006):
    """A lamp: a glass that carries on the metal, and behind it a housing with `planks`, each (closed line in the chart, what it is made of,
    how deep it sits). Planks are what a car of ours is known by: two level boards of light, one over the other."""
    if not fine:
        sheet(bag, surface, chart, outline, glass if glass == "red" else "bowl", gap=0, hem=0, fine=False, cell=0.10)
        for line, what, *_ in planks:
            sheet(bag, deeper(surface, -0.004), chart, line, what, gap=0, hem=0, fine=False, cell=0.10)
        return
    sheet(bag, deeper(surface, 0.001), chart, outline, glass, gap=0.006, hem=0, cell=0.09, turn=12, glass=True)
    sheet(bag, deeper(surface, deep), chart, outline, bowl, gap=0.002, hem=0, cell=0.12, turn=16)
    sheet(bag, deeper(surface, 0.004), chart, outline, "black", [inset(outline, 0.007)], gap=0.004, hem=[0.0, deep], cell=0.3, turn=14, back=bowl)
    light_up(bag, surface, chart, planks, deep, bowl)


def light_up(bag, surface, chart, planks, deep=0.045, bowl="bowl"):
    """The planks of a lamp that is there already."""
    for line, what, *far in planks:
        far = far[0] if far else 0.018
        sheet(bag, deeper(surface, far), chart, line, what, gap=0, hem=deep - far, cell=0.09, turn=14, back=bowl)


def between(line, low, high, axis=0):
    """The part of a closed flat line that lies between two places along an axis."""
    line = [np.asarray(one, float) for one in line]
    for edge, sign in ((low, 1), (high, -1)):
        out = []
        for a, b in zip(line, line[1:] + line[:1]):
            da, db = (a[axis] - edge) * sign, (b[axis] - edge) * sign
            if da >= 0:
                out.append(a)
            if da * db < 0:
                out.append(a + (b - a) * da / (da - db))
        line = out
    return np.array(line)


def boards(mouth, many, share=0.45, standing=False, rim=0.016):
    """Boards across an opening, lying or standing like a fence: closed lines. `mouth` begins in the middle of the car, at u = 0 or at its largest u."""
    mouth = np.asarray(mouth, float)
    axis = 0 if standing else 1
    low, high = mouth[:, axis].min() + (0 if standing else rim), mouth[:, axis].max() - rim
    step = (high - low) / many
    out = []
    for i in range(many):
        at = low + step * (i + 0.5)
        one = between(mouth, at - step * share / 2, at + step * share / 2, axis)
        if len(one) > 2:
            out.append(one)
    return out


def inset(loop, by):
    """A closed flat line, moved inwards."""
    loop = np.asarray(loop, float)
    ahead, behind = unit(np.roll(loop, -1, 0) - loop), unit(loop - np.roll(loop, 1, 0))
    area = np.sum(loop[:, 0] * np.roll(loop[:, 1], -1) - np.roll(loop[:, 0], -1) * loop[:, 1])
    na, nb = (np.stack([-w[:, 1], w[:, 0]], 1) * np.sign(area) for w in (ahead, behind))
    mitre = unit(na + nb)
    return loop + mitre * (by / np.maximum(np.sum(mitre * na, 1), 0.4))[:, None]


def plank(chart_at, points, r=0.004):
    """A board of light between places: `chart_at` is Wrap.f, .s or .b, or any function that gives a place of the chart."""
    return soft([chart_at(*p) for p in points], r)


def plate(bag, at, out, lean=0.0, lit=True, size=(0.52, 0.112), frame=True):
    """A number plate on its board. The game prints the number: see plates.py. `at` is its middle, `out` which way it looks: 1 ahead, -1 back."""
    turn = about("x", lean * out)
    wide, high = size
    if frame:
        block(bag, (wide + 0.016, 0.012, high + 0.016), at, "ink", 0.004, turn, fine=False)
    spots = np.array([(-0.5, -0.5), (0.5, -0.5), (0.5, 0.5), (-0.5, 0.5)])
    places = np.stack([spots[:, 0] * wide, np.full(4, 0.0075 * out), spots[:, 1] * high], 1) @ turn.T + np.asarray(at, float)
    picture = np.stack([0.5 - spots[:, 0] * out, 0.5 - spots[:, 1]], 1)
    bag.add(places, np.tile(turn @ (Y * out), (4, 1)), [(0, 1, 2), (0, 2, 3)], "plate" if lit else "board", extra=picture)


def mirror(bag, root, fine=True, size=(0.20, 0.11, 0.135), out=0.125, stuff="paint"):
    """An outside mirror. `root` is where its foot stands on the door."""
    x, y, z = root
    at = (x + out, y, z + 0.055)
    block(bag, size, at, stuff, 0.045, about("z", -8), swell=lambda p: np.stack([p[:, 0] * (1 - 0.06 * p[:, 1]), p[:, 1] * (1 - 0.18 * np.abs(p[:, 0]) ** 2), p[:, 2] * (1 - 0.10 * (p[:, 0] > 0)) * (1 - 0.1 * (p[:, 1] > 0))], 1), fine=fine)
    if not fine:
        return
    turn = about("z", -8)
    h = np.array(size) / 2
    places = np.array([(sx * h[0] * 0.82, -h[1] - 0.001, sz * h[2] * 0.76) for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1))]) @ turn.T + np.array(at)
    bag.add(places, np.tile(turn @ -Y, (4, 1)), [(0, 1, 2), (0, 2, 3)], "chrome")
    block(bag, (out * 0.95, 0.065, 0.028), (x + out * 0.30, y + 0.012, z + 0.012), "black", 0.01, about("y", -14))
    block(bag, (size[0] * 0.55, 0.012, 0.012), (at[0] + 0.02, at[1] + h[1] * 0.93, at[2] + 0.005), "led_turn", 0.004, turn, fine=False)


def seat(bag, at, wide=0.50, tall=0.64, rest=True, stuff="cloth", fine=True):
    """A seat. `at` is the middle of its cushion's top, looking ahead."""
    x, y, z = at
    bulge = lambda p: np.stack([p[:, 0], p[:, 1], p[:, 2] + 0.25 * (np.abs(p[:, 0]) > 0.6) * (p[:, 2] > 0)], 1)
    lean = about("x", 16)
    block(bag, (wide, 0.50, 0.15), (x, y, z - 0.06), stuff, 0.05, about("x", 6), bulge, fine=fine)
    block(bag, (wide * 0.94, 0.14, tall), (x, y - 0.30, z + tall * 0.46), stuff, 0.05, lean, lambda p: np.stack([p[:, 0] * (1 - 0.12 * (p[:, 2] > 0.5)), p[:, 1] + 0.35 * (np.abs(p[:, 0]) > 0.6) * (p[:, 1] > 0), p[:, 2]], 1), fine=fine)
    if rest:
        block(bag, (wide * 0.50, 0.09, 0.17), (x, y - 0.40, z + tall * 0.97 + 0.07), stuff, 0.035, lean, fine=fine)


def person(bag, at, coat="coat_a", hat="wool", wheel_at=None, fine=True, tall=1.0):
    """Somebody who sits: `at` is the middle of the seat's top. Seen through dark glass from some metres off, so big folds only.
    With `wheel_at`, the middle of a steering wheel, they hold it."""
    x, y, z = at
    s = tall
    block(bag, (0.44 * s, 0.25, 0.52 * s), (x, y - 0.165, z + 0.27 * s), coat, 0.10, about("x", 12), lambda p: np.stack([p[:, 0] * (1 - 0.10 * (p[:, 2] < 0) - 0.14 * (p[:, 2] > 0.8)), p[:, 1], p[:, 2]], 1), fine=fine)
    neck = np.array([x, y - 0.215, z + 0.55 * s])
    block(bag, (0.12, 0.12, 0.12), neck, "skin", 0.05, fine=False)
    head = neck + [0, 0.035, 0.145]
    block(bag, (0.155, 0.19, 0.235), head, "skin", 0.075, swell=lambda p: np.stack([p[:, 0] * (1 - 0.22 * (p[:, 2] < -0.3)), p[:, 1] + 0.10 * (np.abs(p[:, 0]) < 0.3) * (p[:, 1] > 0) * (np.abs(p[:, 2]) < 0.5), p[:, 2]], 1), fine=True)
    block(bag, (0.178, 0.208, 0.125), head + [0, -0.012, 0.085], hat, 0.055, fine=True)
    for side in (-1, 1):
        shoulder = np.array([x + side * 0.195 * s, y - 0.18, z + 0.44 * s])
        hand = np.array([wheel_at[0] + side * 0.165, wheel_at[1] - 0.02, wheel_at[2] + 0.03]) if wheel_at is not None else np.array([x + side * 0.12, y + 0.16, z + 0.10])
        elbow = (shoulder + hand) / 2 + [side * 0.07, 0.02, -0.12]
        tube(bag, [shoulder, (shoulder + elbow) / 2 + [side * 0.01, 0, 0], elbow, (elbow + hand) / 2, hand], 0.048, coat, 5)
        block(bag, (0.075, 0.085, 0.075), hand, "skin", 0.03, fine=False)
        block(bag, (0.15, 0.46, 0.15), (x + side * 0.10, y + 0.20, z + 0.055), "ink", 0.06, about("x", 5), fine=False)


def steering(bag, at, lean=24, r=0.185):
    """A steering wheel; `at` is its middle."""
    turn = about("x", lean)
    ring = np.stack([np.cos(t := np.linspace(0, math.tau, 20, endpoint=False)) * r, 0 * t, np.sin(t) * r], 1) @ turn.T + np.asarray(at, float)
    tube(bag, ring, 0.014, "ink", 5, closed=True)
    block(bag, (r * 1.8, 0.03, 0.045), at, "ink", 0.01, turn, fine=False)
    block(bag, (0.13, 0.05, 0.12), at, "ink", 0.02, turn, fine=False)
    tube(bag, [np.asarray(at, float), np.asarray(at, float) + turn @ np.array([0, 0.30, 0])], 0.035, "ink", 5)


def loaf(bag, surface, low, outline, depth, cell=0.10, chart=None, below=0.006, edge=0.13, stuff="snow"):
    """Snow that lies on the roof, the bonnet or the deck. At rest it hides just under the metal; the game lifts each corner by its depth times
    how much snow there is. `outline` is a closed line seen from above, `depth` a number, or a function of (x, y)."""
    chart = chart or Flat(Z)
    made = Bag()
    grid_rows = [inset(outline, edge * t) for t in (0.10, 0.28, 0.55, 1.0)]
    sheet(made, deeper(surface, below), chart, outline, stuff, gap=0, hem=0, cell=cell, turn=30, sag=0.01, rows=[along(one, 0.07) for one in grid_rows])
    places, light, faces, kinds, _ = made.whole()
    flat = chart.flat(places)
    loop = np.asarray(outline, float)
    a, d = loop, np.roll(loop, -1, 0) - loop
    t = np.clip(np.sum((flat[:, None] - a) * d, -1) / np.maximum(np.sum(d * d, -1), 1e-12), 0, 1)
    off = a + t[..., None] * d
    off = np.where((np.abs(off[..., :1]) < 1e-3) & (np.abs(np.roll(loop, -1, 0)[:, :1]) < 1e-3) & (np.abs(a[:, :1]) < 1e-3), 9, off)  # not from the middle of the car
    near = np.linalg.norm(flat[:, None] - off, axis=-1).min(1)
    round_ = np.sqrt(np.clip(1 - (1 - np.clip(near / edge, 0, 1)) ** 2, 0, 1))
    deep = (depth(flat[:, 0], flat[:, 1]) if callable(depth) else depth) * round_
    # How its light would fall once it lies there.
    tri = places + np.stack([0 * deep, 0 * deep, deep], 1)
    across = np.cross(tri[faces[:, 1]] - tri[faces[:, 0]], tri[faces[:, 2]] - tri[faces[:, 0]])
    across *= np.where(across[:, 2:] < 0, -1, 1)
    sums = np.zeros_like(places)
    for k in range(3):
        np.add.at(sums, faces[:, k], across)
    sums[np.abs(places[:, 0]) < 1e-4, 0] = 0
    bag.lists["body"].append((places, unit(sums), faces, kinds, np.stack([deep, 0 * deep], 1)))


# --- Out of here ---------------------------------------------------------------------------------------------------

def to_mesh(name, data, paints):
    places, light, faces, kinds, _ = data
    which = kinds // SLOTS  # of everything there is to pick from, the pictures show PICK (0 to 2)
    faces = faces[((which == 0) | ((which - 1) % 3 == int(os.environ.get("PICK", 0))))[faces[:, 0]]]
    kinds = kinds % SLOTS
    mesh = kit.bpy.data.meshes.new(name)
    mesh.from_pydata(places.tolist(), [], faces.tolist())
    used = sorted(set(kinds.tolist()))
    for one in used:
        mesh.materials.append(paints[one])
    mesh.polygons.foreach_set("material_index", np.array([used.index(k) for k in kinds[faces[:, 0]]], np.int32))
    mesh.shade_smooth()
    mesh.normals_split_custom_set_from_vertices(light.tolist())
    made = kit.bpy.data.objects.new(name, mesh)
    kit.bpy.context.collection.objects.link(made)
    return made


def paints_for(colour=(0.05, 0.10, 0.20), clay=False):
    out = {}
    for name, (tone, own, rough, metal, shines) in STUFF.items():
        tone = np.array(tone) * (np.array(colour) if own else 1)
        made = kit.paint(name, (0.35, 0.35, 0.35) if clay and name != "glass" else tone, 0.45 if clay else rough, 0 if clay else metal, 1.0 if own and not clay else 0.0, both=True)
        if name in ("glass", "clear", "red", "smoked") and not clay:
            main = made.node_tree.nodes["Principled BSDF"]
            main.inputs["Alpha"].default_value = {"glass": 0.72, "clear": 0.16, "red": 0.45, "smoked": 0.95}[name]
        if shines and not clay:
            main = made.node_tree.nodes["Principled BSDF"]
            main.inputs["Emission Color"].default_value = (*{"head": (1, 1, 1), "side": (1, 1, 1), "tail": (1, 0.02, 0.01), "brake": (1, 0.02, 0.01), "turn": (1, 0.4, 0.05)}.get(shines, (0, 0, 0)), 1)
            main.inputs["Emission Strength"].default_value = 0.4 if shines in ("side", "tail") else 0.0
        out[NUMBER[name]] = made
    return out


def write(file, things, said=None):
    """A .gltf and its .bin. `things` are name -> Bag, or a place for a hub. Every Bag becomes a mesh with one surface, and another, name_glass, for glass.
    UV.x says what a corner is made of, UV.y how deep snow can lie there, UV2 is its place in the picture of a plate."""
    nodes, meshes, views, reads, data = [], [], [], [], b""

    def put(array, target, kind, code):
        nonlocal data
        data += b"\0" * (-len(data) % 4)
        views.append({"buffer": 0, "byteOffset": len(data), "byteLength": array.nbytes, "target": target})
        one = {"bufferView": len(views) - 1, "componentType": code, "count": len(array) if array.ndim > 1 else array.size, "type": kind}
        if kind == "VEC3":
            one |= {"min": array.min(0).tolist(), "max": array.max(0).tolist()}
        reads.append(one)
        data += array.tobytes()
        return len(reads) - 1

    for name, one in things.items():
        if not isinstance(one, Bag):
            nodes.append({"name": name, "translation": [float(one[0]), float(one[2]), float(-one[1])]})
            continue
        for part in ("body", "glass"):
            all_ = one.whole(part)
            if all_ is None:
                continue
            places, light, faces, kinds, extra = all_
            snow = np.where(np.isin(kinds, [NUMBER["snow"], NUMBER["swept"]]), extra[:, 0], 0)
            picture = np.where(np.isin(kinds, [NUMBER[one] for one in PRINTED])[:, None], extra, 0)
            rows = np.concatenate([np.round(places, 5), np.round(light, 3), kinds[:, None], np.round(snow, 4)[:, None], np.round(picture, 4)], 1)
            rows, back = np.unique(rows, axis=0, return_inverse=True)
            faces = back.reshape(-1)[faces]
            good = (faces[:, 0] != faces[:, 1]) & (faces[:, 1] != faces[:, 2]) & (faces[:, 0] != faces[:, 2])
            faces = faces[good]
            p, n = rows[:, :3], unit(rows[:, 3:6])
            turn = lambda a: np.stack([a[:, 0], a[:, 2], -a[:, 1]], 1).astype(np.float32)
            long = len(rows) > 65535
            meshes.append({"name": name + ("_glass" if part == "glass" else ""), "primitives": [{"attributes": {
                "POSITION": put(turn(p), 34962, "VEC3", 5126), "NORMAL": put(turn(n), 34962, "VEC3", 5126),
                "TEXCOORD_0": put(np.stack([(rows[:, 6] + 0.5) / SLOTS, rows[:, 7]], 1).astype(np.float32), 34962, "VEC2", 5126),
                "TEXCOORD_1": put(rows[:, 8:10].astype(np.float32), 34962, "VEC2", 5126)},
                "indices": put(faces.reshape(-1).astype(np.uint32 if long else np.uint16), 34963, "SCALAR", 5125 if long else 5123)}]})
            nodes.append({"name": meshes[-1]["name"], "mesh": len(meshes) - 1})
            print("PART", meshes[-1]["name"], len(faces), "triangles", len(rows), "corners")
    os.makedirs(os.path.dirname(os.path.abspath(file)), exist_ok=True)
    binary = os.path.splitext(file)[0] + ".bin"
    with open(binary, "wb") as out:
        out.write(data)
    model = {"asset": {"version": "2.0", "generator": "tools/car/blender/street.py"}, "scene": 0, "scenes": [{"nodes": list(range(len(nodes)))}], "nodes": nodes, "meshes": meshes, "accessors": reads, "bufferViews": views, "buffers": [{"uri": os.path.basename(binary), "byteLength": len(data)}]}
    if said:
        model["asset"]["extras"] = said
    with open(file, "w") as out:
        json.dump(model, out)
    kit.stamp(file)
