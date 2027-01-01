"""What accidents do to a finished car: metal pushed in, folded and scraped, holes, and things stuck on it.

A blow is described like a part, by numbers: where it fell, which way, how wide and how deep. The finished sheets are then
bent as a whole, whatever lies in the way, so that neighbours stay together. Nothing is painted that is not bent, and where the
metal was bent hardest or scraped, each corner remembers it in `_HURT` (0 whole, 1 bare). Rust and filler are made of that by
the game (car_skin.gdshader).

    those = [Sheet(one) for one in objects]
    bend(those, [Push(...), Crease(...)], [Scrape(...)], fine=0.007)
    for one in those: one.back()

Everything works on loose triangles, because an imported car has no whole skin any more. An edge is cut by a rule that looks at its two
ends only, so both neighbours cut it alike and no gap opens.
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402
from shapes import unit  # noqa: E402

bpy = kit.bpy


def smooth(low, high, x):
    t = np.clip((x - low) / (high - low), 0, 1)
    return t * t * (3 - 2 * t)


def noise(p, size, seed=0):
    """Soft unevenness between -1 and 1 whose lumps are about `size` metres wide."""
    p = np.asarray(p, float) / size + seed * 17.31
    low = np.floor(p).astype(np.int64)
    part = p - low
    ease = part * part * part * (part * (part * 6 - 15) + 10)
    out = np.zeros(len(p))
    for corner in np.ndindex(2, 2, 2):
        at = low + corner
        dice = (at[:, 0] * 73856093 ^ at[:, 1] * 19349663 ^ at[:, 2] * 83492791 ^ seed * 2654435761) & 0xFFFFFFFF
        dice = ((dice ^ (dice >> 13)) * 1274126177) & 0xFFFFFFFF
        way = np.stack([((dice >> shift) & 1023) / 511.5 - 1 for shift in (0, 10, 20)], 1)
        share = np.prod(np.where(np.array(corner), ease, 1 - ease), 1)
        out += share * ((part - corner) * way).sum(1)
    return np.clip(out * 1.35, -1, 1)


class Push:
    """Something hard came from outside. `wide` are its half sizes along x, y and z, `way` where it went, `deep` how far.
    `flat` is the share in the middle that went in as one piece, `folds` how high the wrinkles are that the metal threw round it."""

    def __init__(self, at, wide, way, deep, flat=0.35, folds=0.0, ragged=0.16, seed=1):
        self.at, self.wide, self.way = np.array(at, float), np.array(wide, float), unit(way)
        self.deep, self.flat, self.folds, self.ragged, self.seed = deep, flat, folds, ragged, seed

    def wider(self):
        """The same for what lies behind the sheet, which has to get out of its way."""
        return Push(self.at, self.wide * 1.35, self.way, self.deep * 1.2 + 0.012, min(self.flat + 0.2, 0.7), 0, self.ragged, self.seed)

    def near(self, p):
        return np.linalg.norm((p - self.at) / self.wide, axis=1)

    def __call__(self, p):
        far = self.near(p)
        out = np.zeros_like(p)
        some = far < 1.3
        q, far = p[some], far[some]
        uneven = far + noise(q, 0.11, self.seed) * self.ragged + noise(q, 0.045, self.seed + 1) * self.ragged * 0.35
        into = 1 - smooth(self.flat, 1.0, uneven)
        # Sheet that has to become shorter folds: sharp ridges, most of them where it bends.
        wrinkle = (0.55 - np.abs(noise(q, 0.12, self.seed + 2)) * 2.2) + (0.4 - np.abs(noise(q, 0.05, self.seed + 3)) * 1.6) * 0.45
        edge = np.clip(into * (1 - into) * 4, 0, 1) + 0.45 * into
        out[some] = self.way * (self.deep * into + self.folds * wrinkle * edge)[:, None]
        return out


class Crease:
    """A sharp dent along a line of places, as from the edge of another bumper."""

    def __init__(self, line, wide, way, deep, seed=5):
        self.line, self.wide, self.way, self.deep, self.seed = np.array(line, float), wide, unit(way), deep, seed

    def wider(self):
        return Crease(self.line, self.wide * 1.8, self.way, self.deep * 1.5, self.seed)

    def __call__(self, p):
        out, some = np.zeros_like(p), about(p, self.line, self.wide * 1.4)
        q = p[some]
        far, along = beside(q, self.line)
        ends = smooth(0, 0.25, along) * smooth(1, 0.75, along)
        into = np.clip(1 - far / (self.wide * (1 + 0.35 * noise(q, 0.07, self.seed))), 0, 1)**1.5
        out[some] = self.way * (self.deep * into * (0.35 + 0.65 * ends))[:, None]
        return out


class Scrape:
    """Paint gone along a line: `wide` metres to each side, `much` 0 to 1. With `facing` only on metal that looks that way, and the line need
    not lie on it: it is thrown on to it from there, from up to 6 cm."""

    def __init__(self, line, wide, much=1.0, facing=None, seed=9):
        self.line, self.wide, self.much, self.seed = np.array(line, float), wide, much, seed
        self.facing = None if facing is None else unit(facing)

    def __call__(self, p, out=None, wider=1.0):
        """How bare each place is. `out` is where the metal looks."""
        wide = self.wide * wider
        flat = np.eye(3) if self.facing is None else np.eye(3) - np.outer(self.facing, self.facing)
        worn, some = np.zeros(len(p)), about(p, self.line, wide * 3.6 + (0 if self.facing is None else 0.06 * np.abs(self.facing)))
        q = p[some]
        far, _ = beside(q @ flat, self.line @ flat)
        # No brush made this: it widens, thins out and stops, and starts again beside itself.
        far = far * (1 + 0.6 * noise(q, 0.030, self.seed)) + wide * (0.55 * noise(q, 0.080, self.seed + 1) + 0.45 * noise(q, 0.022, self.seed + 2))
        worn[some] = self.much * (1 - smooth(0.15, 1.35, far / wide))
        if self.facing is not None and out is not None:
            worn[some] *= smooth(0.1, 0.45, out[some] @ self.facing)
        return worn


def about(p, line, wide):
    """The places in the box round a line, so that a car of a million corners is not measured for a scratch."""
    return ((p > line.min(0) - wide) & (p < line.max(0) + wide)).all(1)


def beside(p, line):
    """How far places are from a line of places, and at which share of it they are nearest."""
    line = np.atleast_2d(line)
    if len(line) == 1:
        return np.linalg.norm(p - line[0], axis=1), np.full(len(p), 0.5)
    long = np.linalg.norm(np.diff(line, axis=0), axis=1)
    start, best, share = np.r_[0, np.cumsum(long)], np.full(len(p), 1e9), np.zeros(len(p))
    for a, b, one, before in zip(line, line[1:], long, start):
        t = np.clip((p - a) @ (b - a) / max(one * one, 1e-12), 0, 1)
        far = np.linalg.norm(p - a - t[:, None] * (b - a), axis=1)
        nearer = far < best
        best, share = np.where(nearer, far, best), np.where(nearer, (before + t * one) / start[-1], share)
    return best, share


class Sheet:
    """One object as loose triangles: `p` places, `n` light, `worn` for each corner, `kind` its material."""

    def __init__(self, thing):
        mesh = thing.data
        self.thing, self.name = thing, thing.name.split(".")[0]
        mesh.calc_loop_triangles()
        many = len(mesh.loop_triangles)
        loops, self.kind = np.empty(many * 3, np.int32), np.empty(many, np.int32)
        mesh.loop_triangles.foreach_get("loops", loops)
        mesh.loop_triangles.foreach_get("material_index", self.kind)
        index = np.empty(len(mesh.loops), np.int32)
        mesh.loops.foreach_get("vertex_index", index)
        places, light = np.empty(len(mesh.vertices) * 3, np.float32), np.empty(len(mesh.loops) * 3, np.float32)
        mesh.vertices.foreach_get("co", places)
        mesh.corner_normals.foreach_get("vector", light)
        self.turn = np.array(thing.matrix_world)
        self.p = (places.reshape(-1, 3).astype(float) @ self.turn[:3, :3].T + self.turn[:3, 3])[index[loops]].reshape(-1, 3, 3)
        self.n = unit(light.reshape(-1, 3)[loops].astype(float) @ np.linalg.inv(self.turn[:3, :3])).reshape(-1, 3, 3)
        self.worn = np.zeros((many, 3))
        self.changed = False

    def finer(self, size, where, times=5):
        """Cuts edges until none is longer than `size` where `where` says so. `where` is asked about the middle of an edge."""
        for _ in range(times):
            ends = np.stack([self.p, np.roll(self.p, -1, 1)], 2)  # triangle, edge, end
            long = np.linalg.norm(ends[:, :, 0] - ends[:, :, 1], axis=2) > size
            middle = (ends[:, :, 0] + ends[:, :, 1]) / 2
            split = long.copy()
            split[long] = where(middle[long])
            if not split.any():
                return
            many = split.sum(1)
            new = {"p": [self.p[many == 0]], "n": [self.n[many == 0]], "worn": [self.worn[many == 0]], "kind": [self.kind[many == 0]]}
            for count in (1, 2, 3):
                for first in range(3 if count < 3 else 1):
                    # Turned so that one cut edge comes first, or with two of them so that the whole one comes last.
                    order = [(first + k) % 3 for k in range(3)]
                    some = (many == count) & split[:, order[0]] & (count == 1 or split[:, order[1]])
                    if not some.any():
                        continue
                    for name in ("p", "n", "worn"):
                        a, b, c = (getattr(self, name)[some][:, k] for k in order)
                        ab, bc, ca = (a + b) / 2, (b + c) / 2, (c + a) / 2
                        made = {1: [(a, ab, c), (ab, b, c)], 2: [(ab, b, bc), (a, ab, bc), (a, bc, c)], 3: [(a, ab, ca), (ab, b, bc), (ca, bc, c), (ab, bc, ca)]}[count]
                        new[name].append(np.concatenate([np.stack(one, 1) for one in made]))
                    new["kind"].append(np.tile(self.kind[some], {1: 2, 2: 3, 3: 4}[count]))
            self.p, self.n, self.worn, self.kind = (np.concatenate(new[name]) for name in ("p", "n", "worn", "kind"))
            self.n = unit(self.n)
            self.changed = True

    def clip(self, planes):
        """Takes away what lies inside of all planes, each (place, direction outwards): a hole of any shape without inner corners."""
        inside = np.ones(len(self.p), bool)
        for at, out in planes:
            inside &= (((self.p - at) @ np.asarray(out, float)) < 0).any(1)
        keep = [[self.p[~inside], self.n[~inside], self.worn[~inside], self.kind[~inside]]]
        rest = [self.p[inside], self.n[inside], self.worn[inside], self.kind[inside]]
        for at, out in planes:
            away, rest = parted(rest, np.asarray(at, float), np.asarray(out, float))
            keep.append(away)
        self.p, self.n, self.worn, self.kind = (np.concatenate(one) for one in zip(*keep))
        self.changed = True

    def only(self, those):
        """Keeps the triangles whose number is True."""
        self.p, self.n, self.worn, self.kind, self.changed = self.p[those], self.n[those], self.worn[those], self.kind[those], True

    def back(self):
        """Writes it into the object again."""
        if not self.changed:
            return self.thing
        home = np.linalg.inv(self.turn)
        p, n = self.p.reshape(-1, 3) @ home[:3, :3].T + home[:3, 3], unit(self.n.reshape(-1, 3) @ self.turn[:3, :3])
        worn = self.worn.ravel()
        key = np.concatenate([np.round(p * 1e5), np.round(n * 200), np.round(worn * 100)[:, None], np.repeat(self.kind, 3)[:, None]], 1).astype(np.int64)
        _, first, new = np.unique(key, axis=0, return_index=True, return_inverse=True)
        faces = new.reshape(-1, 3)
        good = (faces[:, 0] != faces[:, 1]) & (faces[:, 1] != faces[:, 2]) & (faces[:, 0] != faces[:, 2])
        mesh = bpy.data.meshes.new(self.name)
        mesh.from_pydata(p[first].tolist(), [], faces[good].tolist())
        for one in self.thing.data.materials:
            mesh.materials.append(one)
        mesh.polygons.foreach_set("material_index", self.kind[good].astype(np.int32))
        mesh.shade_smooth()
        mesh.normals_split_custom_set_from_vertices(n[first].tolist())
        if worn.any():
            mesh.attributes.new("_HURT", "FLOAT", "POINT").data.foreach_set("value", worn[first].astype(np.float32))
        self.thing.data = mesh
        return self.thing


def parted(some, at, out):
    """Loose triangles on the outer side of a plane, and those on the inner. The ones across it are cut."""
    p, n, worn, kind = some
    far = (p - at) @ out
    outer, inner = (far >= 0).all(1), (far <= 0).all(1)
    sides = [[], []]
    for side, whole in ((0, outer), (1, inner & ~outer)):
        sides[side].append([p[whole], n[whole], worn[whole], kind[whole]])
    across = ~outer & ~inner
    data = np.concatenate([p[across], n[across], worn[across][..., None]], 2)  # 7 numbers for each corner
    far, kind = far[across], kind[across]
    for alone in range(3):
        for sign in (1, -1):  # one corner on its own on this side, the other two beyond
            a, b, c = alone, (alone + 1) % 3, (alone + 2) % 3
            f = far * sign
            those = (f[:, a] > 0) & (f[:, b] <= 0) & (f[:, c] <= 0) if sign > 0 else (f[:, a] > 0) & (f[:, b] <= 0) & (f[:, c] <= 0) & ((f[:, b] < 0) | (f[:, c] < 0))
            if not those.any():
                continue
            A, B, C, fa, fb, fc = data[those, a], data[those, b], data[those, c], f[those, a], f[those, b], f[those, c]
            ab, ac = A + (B - A) * (fa / (fa - fb))[:, None], A + (C - A) * (fa / (fa - fc))[:, None]
            own, other = (0, 1) if sign > 0 else (1, 0)
            for side, made in ((own, [(A, ab, ac)]), (other, [(ab, B, C), (ab, C, ac)])):
                corners = np.concatenate([np.stack(one, 1) for one in made])
                sides[side].append([corners[..., :3], corners[..., 3:6], corners[..., 6], np.tile(kind[those], len(made))])
    return [[np.concatenate(one) for one in zip(*side)] for side in sides]


def bend(sheets, blows, scrapes=(), fine=0.007, strain=(0.55, 1.5), paint="paint_red", spare=(), behind=()):
    """Bends every sheet by all blows, and notes where paint cannot have stayed on. By their first letters `spare` names what a blow leaves
    alone, and `behind` what lies inside of the sheets and gives way a little more."""
    def moved(p, behind=False):
        return sum(((blow.wider() if behind else blow)(p) for blow in blows), np.zeros_like(p))

    def there(p):
        hit = np.linalg.norm(moved(p), axis=1) > 0.0008
        for one in scrapes:
            hit |= one(p, wider=1.2) > 0.02
        return hit

    for one in sheets:
        if one.name.startswith(tuple(spare)):
            continue
        inner = one.name.startswith(tuple(behind))
        if inner:  # nobody sees it where the sheet before it was crushed, unless it comes through
            one.only(np.linalg.norm(moved(one.p.reshape(-1, 3)), axis=1).reshape(-1, 3).max(1) < 0.035)
        painted = [i for i, m in enumerate(one.thing.data.materials) if m.name.startswith(paint)]
        if not painted and not (np.linalg.norm(moved(one.p.reshape(-1, 3)), axis=1) > 0.0008).any():
            continue
        one.finer(fine, there)
        p, n = one.p.reshape(-1, 3), one.n.reshape(-1, 3).copy()
        way = moved(p, inner)
        hit = np.linalg.norm(way, axis=1) > 1e-6
        worn = np.zeros(len(p))
        if hit.any():
            h, q = 0.0012, p[hit]
            turn = np.stack([(moved(q + h * axis, inner) - moved(q - h * axis, inner)) / (2 * h) for axis in np.eye(3)], 2)  # what moves by how much, along which axis
            light = np.einsum("nij,nj->ni", np.linalg.inv(turn + np.eye(3)).transpose(0, 2, 1), n[hit])
            n[hit] = unit(light)
            # A push straight along the sheet stretches it, one across tilts it. Both crack paint, and filler comes on top of both.
            worn[hit] = smooth(*strain, np.linalg.norm(turn, axis=(1, 2)) * (1 + 0.5 * noise(q, 0.035, 3)))
            one.changed = True
        for scrape in scrapes:
            worn = np.maximum(worn, scrape(p, n))
        worn *= np.repeat(np.isin(one.kind, painted), 3)
        one.changed |= bool(worn.any())
        # Folded so sharply that a triangle now lies face down: turned over and lit as before the blow, or it is a black spot.
        q, n = (p + way).reshape(-1, 3, 3), n.reshape(-1, 3, 3)
        was, now = (np.cross(k[:, 1] - k[:, 0], k[:, 2] - k[:, 0]) for k in (one.p, q))
        before = one.n.sum(1)
        over = hit.reshape(-1, 3).any(1) & ((now * before).sum(1) * (was * before).sum(1) < 0)
        if over.any():
            print("FOLDED", one.name, int(over.sum()), "triangles round", np.round(q[over].mean((0, 1)), 3).tolist())
        dark = hit.reshape(-1, 3) & ((n * one.n).sum(2) < 0)
        n[dark | over[:, None]] = one.n[dark | over[:, None]]
        worn = worn.reshape(-1, 3)
        q[over], n[over], worn[over] = q[over][:, ::-1], n[over][:, ::-1], worn[over][:, ::-1]
        one.p, one.n, one.worn = q, n, np.maximum(one.worn, worn)


class Skin:
    """The metal as it is now, to put things on it."""

    def __init__(self, sheets):
        from mathutils.bvhtree import BVHTree
        p = np.concatenate([one.p for one in sheets]).reshape(-1, 3)
        self.light = np.concatenate([one.n for one in sheets])
        self.tree = BVHTree.FromPolygons(p.tolist(), np.arange(len(p)).reshape(-1, 3).tolist())

    def hit(self, start, way, reach=1.0):
        """The first place on the way, and where the metal looks there, or None."""
        at, _, number, _ = self.tree.ray_cast(kit.Vector(start), kit.Vector(way), reach)
        if at is None:
            return None
        light = unit(self.light[number].mean(0))
        return np.array(at), light if light @ np.asarray(way, float) < 0 else -light


def stick(name, skin, middle, right, up, size, box, paint, off=0.0007, step=0.012, lift=0.12, turn=0.0, cut=False, bow=0.0):
    """A sticker laid on the metal. It is held flat before `middle`, `right` and `up` say how, and pressed on straight ahead. `box` is its part
    of the picture: left, top, right, low, from 0 to 1. A corner that finds no metal takes its neighbour's distance, or with `cut` somebody ran a knife along the edge there.
    `bow` bends it upwards at both ends, for a strip along the upper edge of a round windscreen: metres for a metre from its middle, squared."""
    right, up = unit(right), unit(up)
    if turn:
        c, s = np.cos(np.radians(turn)), np.sin(np.radians(turn))
        right, up = right * c + up * s, up * c - right * s
    out = np.cross(right, up)
    n, m = (max(2, int(np.ceil(one / step)) + 1) for one in size)
    u, v = np.meshgrid(np.linspace(0, 1, n), np.linspace(0, 1, m))
    flat = np.asarray(middle, float) + ((u - 0.5) * size[0])[..., None] * right + ((v - 0.5) * size[1] + bow * ((u - 0.5) * size[0]) ** 2)[..., None] * up
    far, light = np.full(u.shape, np.nan), np.zeros((*u.shape, 3)) + out
    for i in np.ndindex(u.shape):
        found = skin.hit(flat[i] + out * lift, -out, lift * 2.2)
        if found:
            far[i], light[i] = lift - np.linalg.norm(found[0] - flat[i] - out * lift), found[1]
    if np.isnan(far).all():
        raise RuntimeError(f"{name}: nothing to stick it on")
    found = ~np.isnan(far)
    while np.isnan(far).any():
        wide = np.pad(far, 1, constant_values=np.nan)
        around = np.stack([wide[:-2, 1:-1], wide[2:, 1:-1], wide[1:-1, :-2], wide[1:-1, 2:]])
        count = (~np.isnan(around)).sum(0)
        far = np.where(np.isnan(far) & (count > 0), np.nansum(around, 0) / np.maximum(count, 1), far)
    places = flat + far[..., None] * out + light * off
    faces = [(j * n + i, j * n + i + 1, (j + 1) * n + i + 1, (j + 1) * n + i) for j in range(m - 1) for i in range(n - 1) if not cut or found[j:j + 2, i:i + 2].all()]
    made = kit.thing(name, places.reshape(-1, 3).tolist(), faces, paint, None)
    made.data.normals_split_custom_set_from_vertices(light.reshape(-1, 3).tolist())
    where = made.data.uv_layers.new(name="UVMap")
    index = np.empty(len(made.data.loops), np.int32)
    made.data.loops.foreach_get("vertex_index", index)
    left, top, far_right, low = box
    where.data.foreach_set("uv", np.stack([left + (far_right - left) * u.ravel(), 1 - low + (low - top) * v.ravel()], 1)[index].ravel())
    return made
