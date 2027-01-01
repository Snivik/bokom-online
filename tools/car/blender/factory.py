"""The factory: machines that turn lines and large surfaces into parts of a car, for every car.

Each can only make what the real machine could, and stops with a word of complaint instead of making something else:

    press    a sheet of steel, pressed one way, with its edges folded back
    roll     a strip, moulding, gutter or rubber: one section from end to end
    framed   the same round an opening, mitred in its corners
    pane     glass, flat or bent one way
    cast     a flat thing out of a mould: housing, lamp glass, handle
    bolt     what holds the others

Large surfaces come first. A `Height` is one calm surface with very few numbers, so it cannot ripple. `meet` lets two of
them meet in an edge of one radius. Sheets are then cut from these along lines that neighbours share, and because
neighbours are cut from the same surface, one carries on the other.

Metres, as in kit.py: the nose along +Y, right is +X, up is +Z. Build the right side, `mirrored` gives the left.
"""
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402
from mathutils import Vector  # noqa: E402
from mathutils.geometry import delaunay_2d_cdt  # noqa: E402

bpy, bmesh = kit.bpy, kit.bmesh
MM = 0.001


class Cannot(Exception):
    """No machine makes this. Look at the photo again before going round it."""


def unit(v):
    v = np.asarray(v, float)
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-12)


# --- Large surfaces -------------------------------------------------------------------------------------

def basis(t, many):
    """Cubic B-splines on 0 to 1: how much each of `many` numbers counts at each place, and how that changes."""
    degree = min(3, many - 1)
    knots = np.concatenate([np.zeros(degree), np.linspace(0, 1, many - degree + 1), np.ones(degree)])
    t = np.clip(np.asarray(t, float), 0, 1)
    now = [np.where((t >= knots[i]) & ((t < knots[i + 1]) | ((knots[i + 1] == 1) & (t == 1) & (knots[i] < 1))), 1.0, 0.0) for i in range(len(knots) - 1)]
    lower = now
    for d in range(1, degree + 1):
        lower, now = now, []
        for i in range(len(knots) - 1 - d):
            a, b = knots[i + d] - knots[i], knots[i + d + 1] - knots[i + 1]
            now.append((0 if a == 0 else (t - knots[i]) / a * lower[i]) + (0 if b == 0 else (knots[i + d + 1] - t) / b * lower[i + 1]))
    slope = []
    for i in range(many):
        a, b = knots[i + degree] - knots[i], knots[i + degree + 1] - knots[i + 1]
        slope.append(degree * ((0 if a == 0 else lower[i] / a) - (0 if b == 0 else lower[i + 1] / b)))
    return np.stack(now, -1), np.stack(slope, -1)


class Height:
    """One calm surface, as a height over a plane: `axis` "x" gives x over (y, z), "y" gives y over (x, z), "z" gives z
    over (x, y). `numbers` is a small table of heights, first the first of the two, `spans` how far each reaches. Outside
    it goes straight on. `side` is 1 if the metal lies below the surface along that axis, -1 if above."""

    AXES = {"x": (1, 2, 0), "y": (0, 2, 1), "z": (0, 1, 2)}

    def __init__(self, axis, spans, numbers, side=1):
        self.axis, self.spans, self.numbers, self.side = axis, np.array(spans, float), np.array(numbers, float), side
        if self.numbers.shape[0] > 9 or self.numbers.shape[1] > 9:
            raise Cannot(f"a calm surface needs no {self.numbers.shape} numbers: at most nine each way")

    @classmethod
    def through(cls, axis, places, many=(5, 4), spans=None, side=1, calm=1e-3, even=False):
        """The calmest surface with `many` numbers near given places. Says in `off` how far it misses them (metres).
        `even`: the same on the left and the right of the car, for a surface that has x as its first."""
        a, b, up = cls.AXES[axis]
        places = np.asarray(places, float)
        if even:
            places = np.concatenate([places, places * [-1, 1, 1]])
        if spans is None:
            spans = [(places[:, k].min(), places[:, k].max()) for k in (a, b)]
        s, t = ((places[:, k] - lo) / (hi - lo) for k, (lo, hi) in zip((a, b), spans))
        across, along = basis(s, many[0])[0], basis(t, many[1])[0]
        table = (across[:, :, None] * along[:, None, :]).reshape(len(places), -1)
        bend = []  # second differences: what they cost keeps the surface calm
        grid = np.arange(many[0] * many[1]).reshape(many)
        for block in (grid, grid.T):
            for i in range(block.shape[0] - 2):
                for k in range(block.shape[1]):
                    row = np.zeros(grid.size)
                    row[block[i, k]], row[block[i + 1, k]], row[block[i + 2, k]] = 1, -2, 1
                    bend.append(row)
        bend = np.array(bend) * math.sqrt(calm * len(places)) if bend else np.zeros((0, grid.size))
        numbers = np.linalg.lstsq(np.concatenate([table, bend]), np.concatenate([places[:, up], np.zeros(len(bend))]), rcond=None)[0]
        made = cls(axis, spans, numbers.reshape(many), side)
        made.off = np.abs(table @ numbers - places[:, up])
        return made

    def height(self, first, second):
        """The height at each place, and its slopes both ways."""
        (a0, a1), (b0, b1) = self.spans
        s, t = (np.asarray(first, float) - a0) / (a1 - a0), (np.asarray(second, float) - b0) / (b1 - b0)
        cs, ct = np.clip(s, 0, 1), np.clip(t, 0, 1)
        fs, ds = basis(cs, self.numbers.shape[0])
        ft, dt = basis(ct, self.numbers.shape[1])
        high = np.einsum("...i,ij,...j", fs, self.numbers, ft)
        along, across = np.einsum("...i,ij,...j", ds, self.numbers, ft), np.einsum("...i,ij,...j", fs, self.numbers, dt)
        return high + (s - cs) * along + (t - ct) * across, along / (a1 - a0), across / (b1 - b0)

    def __call__(self, places):
        """How far each place lies outside of the metal, nearly in metres."""
        a, b, up = self.AXES[self.axis]
        high, along, across = self.height(places[..., a], places[..., b])
        return (places[..., up] - high) * self.side / np.sqrt(1 + along ** 2 + across ** 2)

    def at(self, first, second):
        """Places on the surface."""
        a, b, up = self.AXES[self.axis]
        first, second = np.broadcast_arrays(np.asarray(first, float), np.asarray(second, float))
        out = np.empty(first.shape + (3,))
        out[..., a], out[..., b], out[..., up] = first, second, self.height(first, second)[0]
        return out


def meet(*surfaces, r):
    """Surfaces that meet in an outer edge with one radius all along, such as the flank and the top of a wing."""
    if r < 2.0 * MM:
        raise Cannot(f"a press tears the sheet at a radius of {r / MM:.1f} mm")

    def one(places):
        far = surfaces[0](places)
        for other in surfaces[1:]:
            next_ = other(places)
            both = np.minimum(far, next_) > -r
            far = np.where(both, np.hypot(np.maximum(far + r, 0), np.maximum(next_ + r, 0)) - r, np.maximum(far, next_))
        return far
    return one


def hollow(a, b, r):
    """Two surfaces that meet in an inner edge with one radius, such as a ledge under a window."""
    outer = meet(lambda p: -a(p), lambda p: -b(p), r=r)
    return lambda places: -outer(places)


def crease(surface, line, axis, out, r):
    """A pressed line: beyond it the surface steps out by `out` metres, over a width of `r`. `line` holds places in the
    plane seen along `axis`; the step is on its left hand."""
    a, b, _ = Height.AXES[axis]
    flat = np.asarray(line, float)[:, [a, b]]

    def one(places):
        beside = beside_line(places[..., [a, b]], flat)
        t = np.clip(beside / r * 0.5 + 0.5, 0, 1)
        return surface(places) - out * t * t * (3 - 2 * t)
    return one


def rows_of_edge(a, b, r, line, many=6):
    """Lines that run along the round edge where `a` and `b` meet (see `meet`), from where the bend begins to where it
    ends. For `press`, which lays its points along them. `line` runs roughly there and gives the steps."""
    line = np.asarray(line, float)
    ahead = unit(np.gradient(line, axis=0))
    out = []
    for turn in np.linspace(0, math.pi / 2, many + 1):
        want = np.array([-r + r * math.cos(turn), -r + r * math.sin(turn)])
        places = line.copy()
        for _ in range(12):
            off = np.stack([want[0] - a(places), want[1] - b(places)], -1)
            fa, fb = facing(a, places), facing(b, places)
            fa, fb = (one - ahead * np.sum(one * ahead, 1, keepdims=True) for one in (fa, fb))
            aa, bb, ab = np.sum(fa * fa, 1), np.sum(fb * fb, 1), np.sum(fa * fb, 1)
            whole = np.maximum(aa * bb - ab * ab, 1e-6)
            s, t = (off[:, 0] * bb - off[:, 1] * ab) / whole, (off[:, 1] * aa - off[:, 0] * ab) / whole
            step = s[:, None] * fa + t[:, None] * fb
            far = np.linalg.norm(step, axis=1, keepdims=True)
            places = places + step * np.minimum(1, 0.02 / np.maximum(far, 1e-12))
        if np.abs(np.stack([a(places) - want[0], b(places) - want[1]])).max() > 0.1 * MM:
            raise Cannot("the two surfaces do not meet along this line")
        out.append(places)
    return out


def rows_of_crease(surface, line, axis, r, many=6):
    """The same for a crease (see `crease`): `surface` with the crease in it, and the numbers it was made with."""
    a, b, up = Height.AXES[axis]
    line = np.asarray(line, float)
    ahead = np.gradient(line[:, [a, b]], axis=0)
    left = unit(np.stack([-ahead[:, 1], ahead[:, 0]], -1))
    way = np.eye(3)[up]
    out = []
    for by in np.linspace(-r, r, many + 1):
        places = line.copy()
        places[:, [a, b]] += left * by
        out.append(onto(surface, places, way))
    return out


def beside_line(places, line):
    """How far each flat place lies from a flat line, positive on its left hand."""
    places = np.asarray(places, float)
    steps = np.diff(line[:, 0])
    if len(line) > 12 and (np.all(steps > 0) or np.all(steps < 0)):
        # A line that runs along the car: only the few stretches level with a place can be the nearest one. Far from the
        # line that is a little off, where nobody asks for more than the side.
        order = 1 if steps[0] > 0 else -1
        level = np.searchsorted(line[::order, 0], places[..., 0]) - 1
        level = level if order > 0 else len(line) - 2 - level
        best, sign = np.full(places.shape[:-1], np.inf), np.ones(places.shape[:-1])
        for by in (-2, -1, 0, 1, 2):
            i = np.clip(level + by, 0, len(line) - 2)
            p, d = line[i], line[i + 1] - line[i]
            t = np.sum((places - p) * d, -1) / np.maximum(np.sum(d * d, -1), 1e-18)
            t = np.clip(t, np.where(i == 0, -np.inf, 0), np.where(i == len(line) - 2, np.inf, 1))
            off = places - p - t[..., None] * d
            far = np.hypot(off[..., 0], off[..., 1])
            near = far < best
            best = np.where(near, far, best)
            sign = np.where(near, np.where(d[..., 0] * off[..., 1] - d[..., 1] * off[..., 0] >= 0, 1.0, -1.0), sign)
        return best * sign
    best, sign = np.full(places.shape[:-1], np.inf), np.ones(places.shape[:-1])
    for i, (p, q) in enumerate(zip(line[:-1], line[1:])):
        d = q - p
        t = ((places - p) @ d) / max(d @ d, 1e-18)
        t = np.clip(t, -np.inf if i == 0 else 0, np.inf if i == len(line) - 2 else 1)
        off = places - p - t[..., None] * d
        far = np.hypot(off[..., 0], off[..., 1])
        near = far < best
        best = np.where(near, far, best)
        sign = np.where(near, np.where(d[0] * off[..., 1] - d[1] * off[..., 0] >= 0, 1.0, -1.0), sign)
    return best * sign


def facing(surface, places, h=2e-5):
    """Which way the metal faces."""
    places = np.asarray(places, float)
    out = np.stack([surface(places + e) - surface(places - e) for e in np.eye(3) * h], -1)
    return unit(out)


def onto(surface, places, way, limit=1.0):
    """Move places along `way` until they lie on the surface."""
    way, places = unit(way), np.array(places, float)
    walked = np.zeros(places.shape[:-1])
    todo = np.ones(places.shape[:-1], bool)  # most are there after a few steps, and only the rest goes on
    ways = np.broadcast_to(way, places.shape)
    for turn in range(40):
        on = ways[todo]
        at = places[todo] + walked[todo][..., None] * on
        far = surface(at)
        slope = (surface(at + 1e-5 * on) - far) / 1e-5
        step = np.clip(-far / np.where(np.abs(slope) < 0.05, np.copysign(0.05, slope + 1e-12), slope), -0.05, 0.05)
        step *= 1 if turn < 10 else 0.5  # those that jump to and fro across an edge come to rest this way
        walked[todo] += step
        todo[todo] = np.abs(step) >= (1e-7 if turn < 25 else 2e-6)
        if not todo.any():
            break
    off = np.abs(surface(places + walked[..., None] * way))
    lost = (off > 0.2 * MM) | (np.abs(walked) > limit)
    if lost.any() and lost.sum() < 4000:  # beside a sharp edge the steps may jump to and fro. Those few look along their whole way and halve
        from_, on, along = places[lost], ways[lost], np.linspace(-min(limit, 0.60), min(limit, 0.60), 241)
        far = surface(from_[:, None] + along[None, :, None] * on[:, None])
        turns = np.sign(far[:, 1:]) != np.sign(far[:, :-1])
        nearest = np.where(turns, np.abs(along[1:] + along[:-1]), 9).argmin(1)
        low, high, one = along[nearest], along[nearest + 1], far[np.arange(len(far)), nearest]
        for _ in range(30):
            half = (low + high) / 2
            same = np.sign(surface(from_ + half[:, None] * on)) == np.sign(one)
            low, high = np.where(same, half, low), np.where(same, high, half)
        walked[lost] = np.where(turns.any(1), (low + high) / 2, walked[lost])
        off = np.abs(surface(places + walked[..., None] * way))
    if off.max() > 0.2 * MM or np.abs(walked).max() > limit:
        worst = np.unravel_index(off.argmax() if off.max() > 0.2 * MM else np.abs(walked).argmax(), off.shape)
        raise Cannot(f"the press does not reach the surface everywhere, such as from {np.round(places[worst], 3)}: wrong direction, or the outline leaves it")
    return places + walked[..., None] * way


def lay(surface, points, way, step=0.008, closed=False):
    """A line laid on the metal: `points` are its corners as one sees them looking against `way`."""
    return onto(surface, dense(points, step, closed), way)


def aside(surface, line, by, closed=False):
    """A line on the metal, moved sideways on it by `by` metres, to the right hand of somebody who walks along it. Two
    parts that share a gap take the same line, one moved by half the gap, the other by minus half."""
    line = np.asarray(line, float)
    ahead = np.roll(line, -1, 0) - np.roll(line, 1, 0) if closed else np.gradient(line, axis=0)
    out = facing(surface, line)
    way = unit(np.cross(unit(ahead), out))
    return onto(surface, line + way * by, out, limit=0.05)


# --- Lines ----------------------------------------------------------------------------------------------

def dense(line, step=0.008, closed=False, sharp=25):
    """The same line in even steps. Corners of more than `sharp` degrees stay where they are."""
    line = np.asarray(line, float)
    if closed:
        line = np.concatenate([line, line[:1]])
    line = line[np.concatenate([[True], np.linalg.norm(np.diff(line, axis=0), axis=1) > 1e-7])]
    ahead = unit(np.diff(line, axis=0))
    turn = np.degrees(np.arccos(np.clip(np.sum(ahead[1:] * ahead[:-1], 1), -1, 1)))
    stops = [0, *(np.flatnonzero(turn > sharp) + 1), len(line) - 1]
    out = []
    for a, b in zip(stops[:-1], stops[1:]):
        part = line[a:b + 1]
        way = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(part, axis=0), axis=1))])
        at = np.linspace(0, way[-1], max(int(round(way[-1] / step)), 1 if len(stops) > 2 else 3) + 1)
        out.append(np.stack([np.interp(at, way, part[:, k]) for k in range(part.shape[1])], -1)[:-1])
    if not closed:
        out.append(line[-1:])
    return np.concatenate(out)


def crossing(loop):
    """Where a closed flat line runs over itself, or back on itself: the number of the first such point, or None."""
    a, b = loop, np.roll(loop, -1, 0)
    d = b - a
    turn = lambda p, q: p[..., 0] * q[..., 1] - p[..., 1] * q[..., 0]
    whole = turn(d[:, None], d[None])
    whole = np.where(np.abs(whole) < 1e-16, np.inf, whole)
    apart = a[None] - a[:, None]
    s, t = turn(apart, d[None]) / whole, turn(apart, d[:, None]) / whole
    hit = (s > 0) & (s < 1) & (t > 0) & (t < 1)
    many, i = len(loop), np.arange(len(loop))
    hit[i, i] = hit[i, (i + 1) % many] = hit[(i + 1) % many, i] = False
    back = np.sum(unit(d) * unit(np.roll(d, -1, 0)), 1) < -0.9
    where = np.flatnonzero(hit.any(1) | back)
    return int(where[0]) if len(where) else None


def both_halves(loop):
    """A closed line across the middle of the car, its left half made from its right one."""
    loop = np.asarray(loop, float)
    after = np.roll(loop, -1, 0)
    cross = np.flatnonzero((loop[:, 0] <= 0) != (after[:, 0] <= 0))
    if len(cross) != 2:
        raise Cannot("a part that is the same on both sides crosses the middle of the car twice")
    into, out = sorted(cross, key=lambda i: after[i, 0] <= 0)
    middle = lambda i: loop[i] + (after[i] - loop[i]) * (-loop[i, 0] / (after[i, 0] - loop[i, 0]))
    count = (out - into) % len(loop)
    half = np.concatenate([[middle(into)], loop[(into + 1 + np.arange(count)) % len(loop)], [middle(out)]])
    half[[0, -1], 0] = 0
    half = dense(half, 0.006)
    return np.concatenate([half, (half * [-1, 1, 1])[-2:0:-1]])


def cornered(corners, radii, closed=True, step=0.004):
    """A line through corners, each rounded with its own radius: how the outline of a window or a lid is given."""
    corners = np.asarray(corners, float)
    many = len(corners)
    radii = np.broadcast_to(radii, many)
    out = []
    for i in range(many):
        here = corners[i]
        if not closed and i in (0, many - 1):
            out.append(here[None])
            continue
        a, b = unit(corners[i - 1] - here), unit(corners[(i + 1) % many] - here)
        half = math.acos(np.clip(a @ b, -1, 1)) / 2
        if radii[i] <= 0 or half > math.pi / 2 - 1e-3:
            out.append(here[None])
            continue
        cut = radii[i] / math.tan(half)
        room = min(np.linalg.norm(corners[i - 1] - here), np.linalg.norm(corners[(i + 1) % many] - here)) * (0.5 if closed else 0.98)
        if cut > room:
            raise Cannot(f"corner {i} has no room for a radius of {radii[i] / MM:.0f} mm")
        middle = here + unit(a + b) * radii[i] / math.sin(half)
        start, end = here + a * cut - middle, here + b * cut - middle
        turn = math.acos(np.clip(unit(start) @ unit(end), -1, 1))
        t = np.linspace(0, 1, max(int(radii[i] * turn / step), 6) + 1)[:, None]
        out.append(middle + (np.sin((1 - t) * turn) * start + np.sin(t * turn) * end) / math.sin(turn))
    return np.concatenate(out)


def inside(places, loop):
    """Which flat places lie inside a closed flat line."""
    x, y = places[:, 0], places[:, 1]
    hit = np.zeros(len(places), bool)
    for (x0, y0), (x1, y1) in zip(loop, np.roll(loop, -1, 0)):
        if y0 != y1:
            hit ^= ((y0 > y) != (y1 > y)) & (x < (x1 - x0) * (y - y0) / (y1 - y0) + x0)
    return hit


def outward(loop):
    """For each point of a closed flat line the direction out of it."""
    ahead = unit(np.roll(loop, -1, 0) - np.roll(loop, 1, 0))
    area = np.sum(loop[:, 0] * np.roll(loop[:, 1], -1) - np.roll(loop[:, 0], -1) * loop[:, 1])
    return np.stack([ahead[:, 1], -ahead[:, 0]], -1) * np.sign(area)


# --- The press ------------------------------------------------------------------------------------------

def press(name, surface, way, outline, paint, holes=(), rows=(), even=False, hem=0.012, lip=1.5 * MM, cell=0.028, fine=2.0 * MM, turn=9.0, thin=False):
    """A sheet of steel. `way` points from the metal to where the press comes from. `outline` is a closed line that lies
    on the metal, `holes` more of them. Edges are folded back by `hem` round a lip: one number, or one for the outline and
    one for each hole.
    `rows` are lines along edges and creases, from `rows_of_edge` and `rows_of_crease`: without them the light frays there.
    `even` for a sheet that reaches across the car: its right half decides, the left one follows.

    `thin` if the metal stands up somewhere in a blade that the press looks across: then every place is looked for from outside.

    `cell` is the widest triangle, `fine` the narrowest, `turn` how many degrees the light may turn across one."""
    way = unit(way)
    if even:
        outline = both_halves(outline)
    for loop in (outline, *holes):
        off = np.abs(surface(np.asarray(loop, float))).max()
        if off > 3 * MM:
            raise Cannot(f"{name}: its outline runs up to {off / MM:.0f} mm beside the metal, so its gaps would come out crooked. `lay` the shared line on the metal first, then move it `aside`")
    right = unit(np.cross([0, 0, 1.0], way)) if abs(way[2]) < 0.9 else np.array([1.0, 0, 0]) - way * way[0]
    right = unit(right)
    up = np.cross(way, right)
    flat = lambda places: np.stack([np.asarray(places) @ right, np.asarray(places) @ up], -1)
    middle = np.asarray(outline, float).mean(0) @ way
    def lift(uv):
        places = onto(surface, uv[:, :1] * right + uv[:, 1:] * up + way * middle, way)
        if not thin:
            return places
        behind = facing(surface, places) @ way < 0.02
        for far in np.arange(0.004, 0.26, 0.010):
            rest = np.flatnonzero(~behind)
            behind[rest] = surface(places[rest] + way * far) < 0
        if behind.any():  # those went right through the blade. They come from outside instead, never further than it is
            there = places[behind] + way * 0.32
            for _ in range(300):
                far = surface(there)
                if far.max() < 1e-6:
                    break
                there = there - way * np.maximum(far, 0)[:, None] * 0.95
            places[behind] = onto(surface, there, way)
        return places
    known, kept = {}, [np.zeros((0, 3)), np.zeros((0, 3))]

    def laid_on(uv):
        """Flat places on the metal and which way it faces there. Each is worked out once, however often it is asked for."""
        keys = [one.tobytes() for one in np.round(uv, 9) + 0.0]
        new = [i for i, key in enumerate(keys) if known.setdefault(key, len(known)) >= len(kept[0])]
        if new:
            first = {}
            for i in new:
                first.setdefault(known[keys[i]], i)
            places = lift(uv[list(first.values())])
            light = facing(surface, places)
            kept[0], kept[1] = np.concatenate([kept[0], places]), np.concatenate([kept[1], light])
        rows = [known[key] for key in keys]
        return kept[0][rows], kept[1][rows]

    loops = []
    for k, loop in enumerate([outline, *holes]):
        given, loop = np.asarray(loop, float), dense(flat(loop), 0.006, closed=True)
        wrong = crossing(loop)
        if wrong is not None:
            where = given[np.linalg.norm(flat(given) - loop[wrong], axis=1).argmin()]
            raise Cannot(f"{name}: its outline crosses itself or runs back near {np.round(where, 3)}")
        off = outward(loop) * (1 if k == 0 else -1)  # away from the sheet
        rim = loop - off * lip
        for _ in range(12 if thin else 0):  # where the rim lies on a ridge, a place may miss it by a hair and land far behind. It comes in a little
            missed = np.linalg.norm(lift(rim)[:, None] - given[None], axis=-1).min(1) > 0.010
            if not missed.any():
                break
            missed |= np.roll(missed, 1) | np.roll(missed, -1)
            rim = rim - off * np.where(missed, 0.4 * MM, 0)[:, None]
        loops.append((rim, off))
    low, high = loops[0][0].min(0), loops[0][0].max(0)
    grid = np.stack(np.meshgrid(np.arange(low[0], high[0], cell), np.arange(low[1], high[1], cell * 0.9)), -1)
    grid[1::2, :, 0] += cell / 2
    grid = grid.reshape(-1, 2)

    def within(places, by):
        ok = inside(places, loops[0][0])
        for loop, _ in loops[1:]:
            ok &= ~inside(places, loop)
        for loop, _ in loops:
            for start in range(0, len(places), 4000):
                part = slice(start, start + 4000)
                ok[part] &= (np.linalg.norm(places[part, None] - loop[None], axis=-1).min(1) > by)
        return ok

    rims = [loop for loop, _ in loops]
    laid, tied, first = [], [], sum(len(loop) for loop in rims)
    for row in rows:
        row = flat(dense(row, 0.009))
        stays = within(row, 0.0012)
        tied += [(first + i, first + i + 1) for i in range(len(row) - 1) if stays[i] and stays[i + 1]]
        laid.append(np.where(stays[:, None], row, np.nan))
        first += len(row)
    rows_ = np.concatenate(laid) if laid else np.zeros((0, 2))
    number = np.cumsum(~np.isnan(rows_[:, 0])) - 1 + sum(len(loop) for loop in rims)  # those that stay move up
    start = sum(len(loop) for loop in rims)
    tied = [(int(number[a - start]), int(number[b - start])) for a, b in tied]
    rows_ = rows_[~np.isnan(rows_[:, 0])]
    grid = grid[within(grid, 0.005)]
    if len(rows_):  # nothing else close to them, or it would cut into the bend
        near = np.concatenate([np.linalg.norm(grid[i:i + 2000, None] - rows_[None], axis=-1).min(1) for i in range(0, len(grid), 2000)]) if len(grid) else np.zeros(0)
        grid = grid[near > 0.007]
    spots = np.concatenate([rows_, grid])
    rims = np.concatenate(rims)
    edges, first = [], 0
    for loop, _ in loops:
        edges += [(first + i, first + (i + 1) % len(loop)) for i in range(len(loop))]
        first += len(loop)
    edges += tied
    rim_places = lift(rims) if thin else None

    def missed(uv):
        """Places hard by the rim that nevertheless lie far from it: they have looked past the blade."""
        away = np.linalg.norm(uv[:, None] - rims[None], axis=-1)
        near = away.argmin(1)
        return (away.min(1) < 0.010) & (np.linalg.norm(laid_on(uv)[0] - rim_places[near], axis=1) > 0.028)
    if thin and len(rows_):
        bad = missed(rows_)
        if bad.any():  # the ties between them are counted by number
            old = np.cumsum(~bad) - 1 + len(rims)
            edges = edges[: len(edges) - len(tied)] + [(int(old[a - len(rims)]), int(old[b - len(rims)])) for a, b in tied if not (bad[a - len(rims)] or bad[b - len(rims)])]
            rows_, spots = rows_[~bad], np.concatenate([rows_[~bad], grid])
    if thin and len(grid):
        spots = np.concatenate([rows_, grid[~missed(grid)]])
    for _ in range(9):
        all_ = np.concatenate([rims, spots])
        places, _, faces, *_ = delaunay_2d_cdt([Vector(p) for p in all_.tolist()], edges, [], 0, 1e-7)
        places, faces = np.array([tuple(p) for p in places]), np.array(faces)
        centre = places[faces].mean(1)
        keep = inside(centre, loops[0][0])
        for loop, _ in loops[1:]:
            keep &= ~inside(centre, loop)
        faces = faces[keep]
        metal, light = laid_on(places)
        sides = np.unique(np.sort(np.concatenate([faces[:, [0, 1]], faces[:, [1, 2]], faces[:, [2, 0]]]), 1), axis=0)
        long = np.linalg.norm(metal[sides[:, 0]] - metal[sides[:, 1]], axis=1)
        sides, long = sides[long > 2 * fine], long[long > 2 * fine]
        a, b = sides[:, 0], sides[:, 1]
        bent = np.degrees(np.arccos(np.clip(np.sum(light[a] * light[b], 1), -1, 1)))
        for share in (0.25, 0.5, 0.75):  # a crease may lie between two points that both face the same way
            between, faces_ = laid_on(places[a] * (1 - share) + places[b] * share)
            should = unit(light[a] * (1 - share) + light[b] * share)
            bent = np.maximum(bent, 2 * np.degrees(np.arccos(np.clip(np.sum(faces_ * should, 1), -1, 1))))
            sag = np.linalg.norm(between - metal[a] * (1 - share) - metal[b] * share, axis=1)
            bent = np.where(sag > 0.4 * MM, 99, bent)
        halves = sides[bent > turn]
        if not len(halves):
            break
        more = places[halves].mean(1)
        more = more[within(more, fine * 0.7)]
        if thin and len(more):
            more = more[~missed(more)]
        if not len(more):
            break
        spots = np.concatenate([spots, more])
    seen = light @ way
    if seen.min() < 0.02:
        where = metal[seen.argmin()]
        raise Cannot(f"{name}: undercut near {np.round(where, 3)}, the press cannot get out of there")

    # The folded edge: a quarter turn round the lip, then straight back.
    corners, lights, tris = [metal], [light], [faces]
    turned_ = np.cross(metal[faces[:, 1]] - metal[faces[:, 0]], metal[faces[:, 2]] - metal[faces[:, 0]])
    flip = np.sum(turned_ * light[faces[:, 0]], 1) < 0
    faces[flip] = faces[flip][:, ::-1]
    first = len(metal)
    hems = [hem] * len(loops) if np.isscalar(hem) else list(hem)
    if len(hems) != len(loops):
        raise ValueError(f"{name}: {len(hems)} hems for {len(loops)} edges")
    for (loop, off), hem in zip(loops, hems):
        edge = lift(loop)
        out = facing(surface, edge)
        aside = off[:, :1] * right + off[:, 1:] * up
        aside = unit(aside - out * np.sum(aside * out, 1, keepdims=True))
        rows, shine = [], []
        for angle in (0, 30, 60, 90):
            s, c = math.sin(math.radians(angle)), math.cos(math.radians(angle))
            rows.append(edge + aside * lip * s - out * lip * (1 - c))
            shine.append(unit(aside * s + out * c))
        # Round a tight edge the folded rim would run into itself. There it is cut shorter, as a real one is notched.
        deep = np.full(len(loop), float(hem))
        for _ in range(25):
            end = rows[-1] - out * deep[:, None]
            ahead, along = np.roll(end, -1, 0) - end, np.roll(rows[-1], -1, 0) - rows[-1]
            folds = np.sum(ahead * along, 1) < 0.15 * np.sum(along * along, 1)
            if not folds.any():
                break
            folds |= np.roll(folds, 1)
            deep = np.where(folds, deep * 0.8, deep)
            deep = np.minimum(deep, np.minimum(np.roll(deep, 1), np.roll(deep, -1)) + 2 * MM)
        rows.append(rows[-1] - out * deep[:, None])
        shine.append(aside)
        many = len(loop)
        corners.append(np.concatenate(rows))
        lights.append(np.concatenate(shine))
        strip = []
        for r in range(len(rows) - 1):
            i = np.arange(many)
            k = (i + 1) % many
            a, b, c_, d = first + r * many + i, first + r * many + k, first + (r + 1) * many + k, first + (r + 1) * many + i
            strip += [np.stack([a, b, c_], 1), np.stack([a, c_, d], 1)]
        strip = np.concatenate(strip)
        whole, shines = np.concatenate(corners), np.concatenate(lights)
        turned_ = np.cross(whole[strip[:, 1]] - whole[strip[:, 0]], whole[strip[:, 2]] - whole[strip[:, 0]])
        wrong = np.sum(turned_ * shines[strip].mean(1), 1) < 0
        strip[wrong] = strip[wrong][:, ::-1]
        tris.append(strip)
        first += many * len(rows)
    return lit(name, np.concatenate(corners), np.concatenate(tris), np.concatenate(lights), paint)


def lit(name, corners, faces, light, paint):
    """An object whose light comes from the surface it was made of, not from its triangles."""
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(np.asarray(corners).tolist(), [], np.asarray(faces).tolist())
    mesh.materials.append(paint)
    mesh.shade_smooth()
    mesh.normals_split_custom_set_from_vertices(np.asarray(light).tolist())
    made = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(made)
    return made


# --- The rollers ----------------------------------------------------------------------------------------

def roll(name, line, out, section, paint, closed=False, smooth=35, step=0.012):
    """A strip with one section from end to end. `line` runs along the edge it lies on, `out` says which way is out of
    the metal there: one direction, one for each point, or a surface. `section` is a closed flat line of (aside, out) in
    metres, aside being to the right hand when one looks along the line with `out` as up."""
    line = np.asarray(line, float)
    way = np.linalg.norm(np.diff(line, axis=0), axis=1)
    if way.max() > step * 1.5 or way.min() < 1e-6:
        line = dense(line, step, closed)
    many = len(line)
    if callable(out):
        up = facing(out, line)
    else:
        out = np.asarray(out, float)
        if out.ndim == 2 and len(out) != many:
            raise Cannot(f"{name}: {len(out)} directions for {many} points")
        up = np.broadcast_to(out, (many, 3))
    if closed:
        ahead = unit(np.roll(line, -1, 0) - np.roll(line, 1, 0))
    else:
        ahead = np.gradient(line, axis=0)
        ahead = unit(ahead)
    up = unit(up - ahead * np.sum(up * ahead, 1, keepdims=True))
    right = np.cross(ahead, up)
    section = np.asarray(section, float)
    # In a tight corner the inner side of the strip would fold over itself. A real one crumples there.
    after = np.roll(ahead, -1, 0) if closed else np.concatenate([ahead[1:], ahead[-1:]])
    turn = np.sum((after - ahead) * right, 1) / np.maximum(np.linalg.norm(np.roll(line, -1, 0) - line, axis=1), 1e-9)
    inner = np.where(turn > 0, section[:, 0].max(), -section[:, 0].min())
    if (np.abs(turn[: many if closed else many - 1]) * inner[: many if closed else many - 1]).max() > 0.98:
        raise Cannot(f"{name}: the strip is too wide for the tightest bend of its line")
    corners = (line[:, None] + section[None, :, :1] * right[:, None] + section[None, :, 1:] * up[:, None]).reshape(-1, 3)
    n = len(section)
    area = np.sum(section[:, 0] * np.roll(section[:, 1], -1) - np.roll(section[:, 0], -1) * section[:, 1])
    faces = []
    for i in range(many if closed else many - 1):
        k = (i + 1) % many
        for s in range(n):
            t = (s + 1) % n
            face = (i * n + s, i * n + t, k * n + t, k * n + s)
            faces.append(face if area > 0 else face[::-1])
    if not closed:
        faces += [tuple(range(n))[::-1 if area > 0 else 1], tuple((many - 1) * n + s for s in range(n))[::1 if area > 0 else -1]]
    return kit.thing(name, corners.tolist(), faces, paint, smooth)


def ring(sides, radii, by=0.0, turn=7, step=0.02, name="ring"):
    """A closed flat line round an opening, `by` metres inside of it. `sides` are lines of (u, v) from one corner to the
    next, `radii` belong to the corners at their ends. It has the same number of points for every `by`, so rings lie on
    each other like the profiles of a frame. Further in than a corner is round, the corner gets sharp."""
    sides = [dense(np.asarray(side, float), step, sharp=10) for side in sides]
    inward = 1 if sum(np.sum(a[:-1, 0] * a[1:, 1] - a[1:, 0] * a[:-1, 1]) for a in sides) > 0 else -1
    across = lambda way: np.stack([-way[..., 1], way[..., 0]], -1)
    moved = [side + across(unit(np.gradient(side, axis=0))) * by * inward for side in sides]
    joints = []
    for a, b in zip(moved, moved[1:] + moved[:1]):
        into, on, gap = unit(a[-1] - a[-2]), unit(b[1] - b[0]), b[0] - a[-1]
        cross = into[0] * on[1] - into[1] * on[0]
        if abs(cross) < 0.02:
            raise Cannot(f"{name}: two sides run on into each other, so there is no corner to mitre")
        joints.append((a[-1] + into * (gap[0] * on[1] - gap[1] * on[0]) / cross, into, math.acos(np.clip(into @ on, -1, 1)), np.sign(cross)))
    out = []
    for k, side in enumerate(moved):
        (start, _, before, bent), (end, into, angle, sign) = joints[k - 1], joints[k]
        # A corner that turns inwards gets rounder the further in one goes
        r = [max(one - by * way * inward, 0.0002) for one, way in ((radii[k - 1], bent), (radii[k], sign))]
        chord = end - start
        share = (side - start) @ chord / (chord @ chord)
        line = np.concatenate([[start], side[(share > 1e-4) & (share < 1 - 1e-4)], [end]])
        far = np.r_[0, np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))]
        first, last = r[0] * math.tan(before / 2), far[-1] - r[1] * math.tan(angle / 2)
        if last <= first:
            raise Cannot(f"{name}: a side is shorter than the bends at its ends")
        t = np.linspace(first, last, len(side))
        out.append(np.stack([np.interp(t, far, line[:, i]) for i in (0, 1)], 1))
        side_way = across(into) * sign
        heart = end - into * r[1] * math.tan(angle / 2) + side_way * r[1]
        bend = np.linspace(0, angle, max(3, math.ceil(math.degrees(angle) / turn)) + 1)[1:-1, None]
        out.append(heart + r[1] * (np.sin(bend) * into - np.cos(bend) * side_way))
    return np.concatenate(out)


def framed(name, sides, radii, chart, section, paint, smooth=35, step=0.02):
    """A strip that goes all the way round an opening, mitred in its corners as a frame is: `ring` says how sides and
    radii are given. `chart(uv, high)` says where a flat place lies on the car. `section` is a closed line of (inwards,
    out) in metres. Unlike a rolled strip this one may be wider than its tightest corner is round."""
    section = np.asarray(section, float)
    rings = [chart(ring(sides, radii, by, step=step, name=name), high) for by, high in section]
    many, n = len(rings[0]), len(section)
    corners = np.stack(rings, 1).reshape(-1, 3)
    faces = [(i * n + s, i * n + (s + 1) % n, ((i + 1) % many) * n + (s + 1) % n, ((i + 1) % many) * n + s) for i in range(many) for s in range(n)]
    a, b, c, d = (corners[[one[k] for one in faces]] for k in range(4))
    hub = np.repeat(corners.reshape(many, n, 3).mean(1), n, 0)
    if np.sum(np.cross(c - a, d - b) * ((a + c) / 2 - hub)) < 0:
        faces = [one[::-1] for one in faces]
    return kit.thing(name, corners.tolist(), faces, paint, smooth)


def dome(wide, high, foot=0.0, many=8):
    """Section of a chromed moulding: a low arch over a flat back. `foot` is how deep it sits."""
    arch = [(wide / 2 * math.cos(a), high * math.sin(a) ** 0.8) for a in np.linspace(0, math.pi, many + 1)]
    return [(wide / 2, -foot), *arch, (-wide / 2, -foot)] if foot else arch


def bar(wide, high, r=1.0 * MM, foot=0.0):
    """Section of a flat strip with rounded upper edges."""
    r = min(r, wide * 0.45, high * 0.9)
    a = np.linspace(0, math.pi / 2, 5)
    right = [(wide / 2 - r + r * math.cos(t), high - r + r * math.sin(t)) for t in a]
    return [(wide / 2, -foot), *right, *[(-x, y) for x, y in right[::-1]], (-wide / 2, -foot)]


# --- The glass works ------------------------------------------------------------------------------------

def pane(name, outline, paint, thick=4.0 * MM, bend=None, way=None, tolerance=1.5 * MM):
    """Glass. Flat, or with `bend` curved round that one direction only. `outline` is a closed line in space. Without
    `bend` its points must lie in a plane, or the outline is wrong and not the glass."""
    outline = np.asarray(outline, float)
    after = np.roll(outline, -1, 0)
    # Its own points stay, so both sides of a screen keep the same corners. Only long stretches are divided
    outline = np.concatenate([a + (b - a) * np.arange(n)[:, None] / n for a, b in zip(outline, after) if (n := math.ceil(np.linalg.norm(b - a) / 0.04)) and np.linalg.norm(b - a) > 1e-5])
    middle = (outline.min(0) + outline.max(0)) / 2
    if bend is None:
        _, _, axes = np.linalg.svd(outline - outline.mean(0))
        out = axes[2]
        middle = middle - ((middle - outline.mean(0)) @ out) * out
        off = np.abs((outline - middle) @ out).max()
        if off > tolerance:
            raise Cannot(f"{name}: flat glass would miss its frame by {off / MM:.1f} mm")
        high = lambda s: np.zeros_like(s)
        round_ = axes[1]
    else:
        round_ = unit(bend)
        spread = outline - outline.mean(0)
        spread = spread - np.outer(spread @ round_, round_)
        _, _, axes = np.linalg.svd(spread)
        out = axes[1]
        s = (outline - middle) @ np.cross(round_, out)
        table = np.stack([np.ones_like(s), s, s ** 2, s ** 4], 1)
        numbers = np.linalg.lstsq(table, (outline - middle) @ out, rcond=None)[0]
        off = np.abs(table @ numbers - (outline - middle) @ out).max()
        if off > tolerance * 2:
            raise Cannot(f"{name}: glass bent one way would miss its frame by {off / MM:.1f} mm")
        high = lambda s: numbers[0] + numbers[1] * s + numbers[2] * s ** 2 + numbers[3] * s ** 4
    if way is not None and out @ np.asarray(way, float) < 0:
        out, old = -out, high
        high = lambda s: -old(-s)
    side = np.cross(round_, out)
    face = lambda uv: middle + uv[:, :1] * side + uv[:, 1:] * round_ + high(uv[:, 0])[:, None] * out
    surface = lambda places: (places - middle) @ out - high((places - middle) @ side)
    flat = np.stack([(outline - middle) @ side, (outline - middle) @ round_], -1)
    rim = flat - outward(flat) * 1.0 * MM
    cell = 0.03
    low, top = rim.min(0), rim.max(0)
    # Counted from the middle outwards, so that both halves of a screen are cut the same way
    each = [np.arange(-math.ceil((b - a) / 2 / cell), math.ceil((b - a) / 2 / cell) + 1) * cell + (a + b) / 2 for a, b in zip(low, top)]
    grid = np.stack(np.meshgrid(*each), -1).reshape(-1, 2)
    grid = grid[inside(grid, rim)]
    grid = grid[np.linalg.norm(grid[:, None] - rim[None], axis=-1).min(1) > 0.008]
    many = len(rim)
    places, _, faces, *_ = delaunay_2d_cdt([Vector(p) for p in np.concatenate([rim, grid]).tolist()], [(i, (i + 1) % many) for i in range(many)], [], 1, 1e-7)
    places, faces = np.array([tuple(p) for p in places]), np.array(faces)
    front = face(places)
    light = facing(surface, front)
    turned_ = np.cross(front[faces[:, 1]] - front[faces[:, 0]], front[faces[:, 2]] - front[faces[:, 0]])
    flip = np.sum(turned_ * light[faces[:, 0]], 1) < 0
    faces[flip] = faces[flip][:, ::-1]
    n = len(front)
    edge_a, edge_b = face(rim), face(rim) - facing(surface, face(rim)) * thick
    out_there = face(flat) - facing(surface, face(flat)) * thick / 2
    aside = unit(out_there - (edge_a + edge_b) / 2)
    corners = np.concatenate([front, front - light * thick, edge_a, out_there, edge_b])
    shine = np.concatenate([light, -light, aside, aside, aside])
    tris = [faces, faces[:, ::-1] + n]
    i = np.arange(many)
    k = (i + 1) % many
    for r in (0, 1):
        a, b, c, d = 2 * n + r * many + i, 2 * n + r * many + k, 2 * n + (r + 1) * many + k, 2 * n + (r + 1) * many + i
        strip = np.concatenate([np.stack([a, b, c], 1), np.stack([a, c, d], 1)])
        turned_ = np.cross(corners[strip[:, 1]] - corners[strip[:, 0]], corners[strip[:, 2]] - corners[strip[:, 0]])
        wrong = np.sum(turned_ * shine[strip[:, 0]], 1) < 0
        strip[wrong] = strip[wrong][:, ::-1]
        tris.append(strip)
    made = lit(name, corners, np.concatenate(tris), shine, paint)
    made["misses"] = float(off)
    return made


# --- The foundry ---------------------------------------------------------------------------------------

def cast(name, outline, deep, paint, at=(0, 0, 0), out=(0, 1, 0), up=(0, 0, 1), lean=4.0, r=1.5 * MM, swell=0.0, smooth=40):
    """A flat thing out of a mould: `outline` is a closed flat line of (aside, up) in metres, `deep` how thick it is.
    Its sides lean by `lean` degrees so that it comes out of the mould, its front edge has the radius `r`, and `swell`
    lifts the middle of its face a little. It stands on `at` and faces `out`."""
    if lean < 0.5:
        raise Cannot(f"{name}: with upright sides it would stick in the mould")
    if swell > 0.08 * np.ptp(np.asarray(outline, float), axis=0).min():
        raise Cannot(f"{name}: that is a bowl and not a flat cover")
    out = unit(out)
    up = unit(np.asarray(up, float) - out * (np.asarray(up, float) @ out))
    aside = np.cross(up, out)
    loop = dense(np.asarray(outline, float), 0.004, closed=True)
    off = outward(loop)
    r = min(r, deep * 0.8)
    rows = [(0.0, 0.0), (math.tan(math.radians(lean)) * (deep - r), deep - r)]
    rows += [(rows[1][0] + r * (1 - math.cos(a)), deep - r + r * math.sin(a)) for a in np.linspace(0, math.pi / 2, 5)[1:]]
    corners = [np.concatenate([loop - off * by, np.full((len(loop), 1), high)], 1) for by, high in rows]
    middle, last = loop.mean(0), corners[-1]
    for share in (0.75, 0.4):
        ring = last.copy()
        ring[:, :2] = middle + (last[:, :2] - middle) * share
        ring[:, 2] += swell * (1 - share ** 2)
        corners.append(ring)
    many, rings = len(loop), len(corners)
    flat = np.concatenate([*corners, [[*middle, deep + swell]]])
    places = np.asarray(at, float) + flat[:, :1] * aside + flat[:, 1:2] * up + flat[:, 2:] * out
    faces = [(q * many + i, q * many + (i + 1) % many, (q + 1) * many + (i + 1) % many, (q + 1) * many + i) for q in range(rings - 1) for i in range(many)]
    faces += [((rings - 1) * many + i, (rings - 1) * many + (i + 1) % many, rings * many) for i in range(many)]
    faces.append(tuple(range(many))[::-1])
    area = np.sum(loop[:, 0] * np.roll(loop[:, 1], -1) - np.roll(loop[:, 0], -1) * loop[:, 1])
    handed = area * (np.cross(aside, up) @ out)
    return kit.thing(name, places.tolist(), faces if handed > 0 else [one[::-1] for one in faces], paint, smooth)


def bolt(name, at, out, paint, across=0.010, high=0.0045, kind="hex"):
    """What holds the others: "hex" for a bolt, "slot" or "cross" for a screw with a round head."""
    out = unit(out)
    side = unit(np.cross(out, [0, 0, 1.0]) if abs(out[2]) < 0.9 else np.cross(out, [0, 1.0, 0]))
    up = np.cross(out, side)
    r = across / 2
    if kind == "hex":
        rows, many = [(r, -0.001), (r, high * 0.8), (r * 0.88, high)], 6
    else:
        rows, many = [(r, -0.001), (r, high * 0.15), (r * 0.82, high * 0.6), (r * 0.5, high * 0.85)], 16
    corners, faces = [], []
    for far, tall in rows:
        for i in range(many):
            a = math.tau * i / many
            corners.append(np.asarray(at, float) + (side * math.cos(a) + up * math.sin(a)) * far + out * tall)
    corners.append(np.asarray(at, float) + out * (rows[-1][1] + (0 if kind == "hex" else high * 0.05)))
    for q in range(len(rows) - 1):
        faces += [(q * many + i, q * many + (i + 1) % many, (q + 1) * many + (i + 1) % many, (q + 1) * many + i) for i in range(many)]
    faces += [((len(rows) - 1) * many + i, (len(rows) - 1) * many + (i + 1) % many, len(corners) - 1) for i in range(many)]
    if np.cross(side, up) @ out < 0:
        faces = [one[::-1] for one in faces]
    return kit.thing(name, [tuple(one) for one in corners], faces, paint, 30)


# --- The other side ------------------------------------------------------------------------------------

OTHER = {"_r": "_l", "_fr": "_fl", "_br": "_bl"}


def mirrored(made):
    """The same part for the left side, light and all."""
    name = next((made.name[: -len(end)] + other for end, other in OTHER.items() if made.name.endswith(end)), made.name + "_left")
    mesh = made.data.copy()
    mesh.name = name
    places, light = np.empty(len(mesh.vertices) * 3), np.empty(len(mesh.loops) * 3)
    mesh.vertices.foreach_get("co", places)
    made.data.corner_normals.foreach_get("vector", light)
    order = np.empty(len(mesh.loops), int)
    mesh.loops.foreach_get("vertex_index", order)
    light = light.reshape(-1, 3) * [-1, 1, 1]
    faces, shine = [], []
    for face in mesh.polygons:
        those = list(face.loop_indices)[::-1]
        faces.append([int(order[i]) for i in those])
        shine += [light[i] for i in those]
    other = bpy.data.meshes.new(name)
    other.from_pydata((places.reshape(-1, 3) * [-1, 1, 1]).tolist(), [], faces)
    for paint in mesh.materials:
        other.materials.append(paint)
    kinds = np.empty(len(mesh.polygons), int)
    mesh.polygons.foreach_get("material_index", kinds)
    other.polygons.foreach_set("material_index", kinds)
    other.shade_smooth()
    other.normals_split_custom_set([tuple(one) for one in shine])
    bpy.data.meshes.remove(mesh)
    twin = bpy.data.objects.new(name, other)
    twin.location = made.location * Vector((-1, 1, 1))
    bpy.context.collection.objects.link(twin)
    return twin
