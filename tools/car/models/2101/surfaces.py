"""The large surfaces of the 21011, few and calm. The sheets are cut from them, and what is fixed to the car sits on them.

    from surfaces import Metal
    metal = Metal()
    metal.outside(places)   # metres outside of all visible metal, for any (..., 3) places, both sides of the car
    metal.lines             # the lines of the skeleton, unchanged

Each surface is a function of places that says how far they lie outside of it. They are made from the lines of
skeleton.py and carry no measurements of their own, except where a comment says so.

The body is two solids, one standing on the other: `lower`, whose side meets its top in the crisp edge along wings and
doors, and `house`, the cabin. Runs only inside Blender, because the factory does.
"""
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HERE, "..", "..", "blender"), HERE]
import factory as f  # noqa: E402
from skeleton import Skeleton  # noqa: E402

MM = 0.001
AHEAD, UP, RIGHT = np.eye(3)[1], np.eye(3)[2], np.eye(3)[0]

STEP = {  # how far out, half its width
        "crease": (4 * MM, 5 * MM), "ridge": (3.5 * MM, 6 * MM), "arch": (6 * MM, 9 * MM), "dish": (0, 8 * MM),
        "field": (3 * MM, 8 * MM), "panel": (0, 14 * MM)}
GAP = 4 * MM  # beside doors and lids
LIP = 24 * MM  # from the edge of the wheel opening to the middle of the step that lifts its lip


def smooth(t):
    t = np.clip(t, 0, 1)
    return t * t * (3 - 2 * t)


def edge(a, b, r, close=0.0):
    """An outer edge of two surfaces. Like the factory's `meet`, with two things more. The radius may change from place to
    place, as `r(places)` says. And `close` says how nearly the two face the same way, as the cosine between them: `meet`
    is right for 0, a right angle, and digs in deep where two surfaces meet flatly."""
    def one(places):
        by, c = r(places) if callable(r) else r, close(places) if callable(close) else close
        far, next_ = a(places), b(places)
        u, v = far + by, next_ + by
        round_ = np.sqrt(np.maximum(u * u + v * v - 2 * c * u * v, 0) / (1 - c * c)) - by
        return np.where((u > c * v) & (v > c * u), round_, np.maximum(far, next_))
    return one


def faces(surface, places, far, h=1e-5):
    """Which way a surface faces, from what is known of it already and three more looks instead of six."""
    return f.unit(np.stack([surface(places + e) - far for e in np.eye(3) * h], -1))


def true_edge(a, b, r, bare):
    """An outer edge that looks up for itself how the two surfaces face, place by place. Slower, but right also where one
    edge runs through many angles, as along a fin that grows out of a wing. `bare` says which way b faces at a place,
    without its own roundings: where one of those begins, that turns too suddenly for a thin ridge."""
    def one(places):
        places = np.asarray(places, float)
        by = np.broadcast_to(r(places) if callable(r) else r, places.shape[:-1])
        one_, two = a(places), b(places)
        u, v = one_ + by, two + by
        out = np.maximum(u, v) - by
        near = (np.maximum(u, v) > 0) & (np.abs(out) < 0.015) & (np.minimum(u, v) > -np.maximum(u, v) - 1e-9)
        if near.any():
            those = places[near]
            c = np.clip(np.sum(faces(a, those, one_[near]) * bare(those), -1), -0.95, 0.995)
            u, v, by = u[near], v[near], by[near]
            round_ = np.sqrt(np.maximum(u * u + v * v - 2 * c * u * v, 0) / (1 - c * c)) - by
            out[near] = np.where((u > c * v) & (v > c * u), round_, out[near])
        return out
    return one


def nook(a, b, r, close=0.0):
    """An inner edge, made the same way."""
    outer = edge(lambda p: -a(p), lambda p: -b(p), r, close)
    return lambda places: -outer(places)


def measured(a, b, line, axis):
    """The `close` of an edge as it really is along `line`, looked up by the height (2) or the place along the car (1).
    A guess a tenth beside the truth leaves a faint kink where the turn begins, and in it a reflection frays."""
    line = f.dense(np.asarray(line, float), 0.01)
    c = np.sum(f.facing(a, line) * f.facing(b, line), 1)
    order = np.argsort(line[:, axis])
    at, c = line[order, axis], c[order]
    return lambda places: np.interp(places[..., axis], at, c)


def where_meet(a, b, start, fixed):
    """The line where two surfaces cut each other, next to each place of `start`. `fixed` is the axis that stays."""
    places, (i, k) = np.array(start, float), [axis for axis in range(3) if axis != fixed]
    for _ in range(60):
        off = np.stack([a(places), b(places)], 1)
        fa, fb = f.facing(a, places), f.facing(b, places)
        whole = fa[:, i] * fb[:, k] - fa[:, k] * fb[:, i]
        step = np.stack([off[:, 0] * fb[:, k] - off[:, 1] * fa[:, k], off[:, 1] * fa[:, i] - off[:, 0] * fb[:, i]], 1) / whole[:, None]
        places[:, [i, k]] -= np.clip(step, -0.01, 0.01)
    return places


def rows_between(a, b, r, line, many=6):
    """The factory's `rows_of_edge` for such an edge. Points where the two do not meet are left out."""
    line = np.asarray(line, float)
    ahead, out = f.unit(np.gradient(line, axis=0)), []
    for share in np.linspace(0, 1, many + 1):
        whole_, far_, todo = line.copy(), np.full(len(line), 9.0), np.arange(len(line))
        for _ in range(25):  # most are there after four or five steps, and only the rest goes on
            places, on = whole_[todo], ahead[todo]
            by = r(places) if callable(r) else r
            fa, fb = f.facing(a, places), f.facing(b, places)
            whole = np.arccos(np.clip(np.sum(fa * fb, 1), -1, 1))
            off = np.stack([-by + by * np.cos(whole * share) - a(places), -by + by * np.cos(whole * (1 - share)) - b(places)], -1)
            fa, fb = (one - on * np.sum(one * on, 1, keepdims=True) for one in (fa, fb))
            aa, bb, ab = np.sum(fa * fa, 1), np.sum(fb * fb, 1), np.sum(fa * fb, 1)
            whole = np.maximum(aa * bb - ab * ab, 1e-6)
            step = ((off[:, 0] * bb - off[:, 1] * ab) / whole)[:, None] * fa + ((off[:, 1] * aa - off[:, 0] * ab) / whole)[:, None] * fb
            far = np.linalg.norm(step, axis=1)
            whole_[todo] = places + step * np.minimum(1, 0.02 / np.maximum(far, 1e-12))[:, None]
            far_[todo] = far
            todo = todo[far > 1e-8]
            if not len(todo):
                break
        out.append(whole_[far_ < 0.05 * MM])
    return out


def both(surface):
    """The same on the left side of the car as on the right."""
    return lambda places: surface(np.abs(places * [1, 0, 0]) + places * [0, 1, 1])


def round_wheel(line, middle):
    """How far flat places lie from an arch, positive towards the wheel. Seen from the wheel's middle an arch is a radius
    over an angle, which is much quicker than the nearest of a hundred stretches and good to a hair beside the line."""
    off = line - middle
    angle, r = np.unwrap(np.arctan2(off[:, 1], off[:, 0])), np.hypot(*off.T)
    order = np.argsort(angle)
    angle, r = angle[order], r[order]
    lean = np.cos(np.arctan(np.gradient(r, angle) / r))

    def beside(yz):
        y, z = yz[..., 0] - middle[0], yz[..., 1] - middle[1]
        at = np.mod(np.arctan2(z, y) - angle[0] + 0.7, 2 * np.pi) + angle[0] - 0.7
        return (np.interp(at, angle, r) - np.hypot(y, z)) * np.interp(at, angle, lean)
    return beside


def from_line(line):
    """How far flat places lie from a closed line, whichever side they are on. Exact, but slow for a long line."""
    a, along = line, np.roll(line, -1, 0) - line
    long = np.maximum((along**2).sum(1), 1e-12)

    def beside(yz):
        out = np.empty(len(yz))
        for k in range(0, len(yz), 4000):
            off = yz[k: k + 4000, None] - a
            on = np.clip((off * along).sum(2) / long, 0, 1)
            out[k: k + 4000] = np.sqrt(((off - along * on[..., None])**2).sum(2).min(1))
        return out
    return beside


def corner_of(a, b, r):
    """How far a place lies outside of a field that ends at a = 0 and at b = 0, with a round corner between."""
    return np.hypot(np.maximum(a + r, 0), np.maximum(b + r, 0)) + np.minimum(np.maximum(a, b) + r, 0) - r


class Metal:
    def __init__(self):
        self.car = car = Skeleton()
        self.lines = car.lines()
        self.off = {}  # how far each surface misses the lines it was laid through
        n, line = car.n, self.lines

        # The side, without its crease: the metal below the crease lies one step further out.
        y, z = np.meshgrid(np.linspace(-2.13, 1.72, 40), np.linspace(0, 1, 30), indexing="ij")
        z = 0.26 + (car.edge_z(y) + 0.01 - 0.26) * z
        out = car.flank(y, z) - np.where(z < car.crease_z(y), STEP["crease"][0], 0)
        self.side = self.through("side", "x", np.stack([out, y, z], -1).reshape(-1, 3), (9 if "flare" in n else 5, 7), calm=1e-5)
        flat = lambda yz: np.c_[0 * yz[:, :1], yz]
        y = np.linspace(1.8, -2.3, 200)
        creased = f.crease(self.side, flat(np.c_[y, car.crease_z(y)]), "x", *STEP["crease"])
        self.arches = []
        for name in ("arch_front", "arch_rear"):
            arch = line[name][:, 1:]
            arch = arch[::-1] if arch[0, 0] < arch[-1, 0] else arch  # from the front, so that the wheel is on the left
            ahead = np.gradient(arch, axis=0)
            wide = arch + f.unit(np.stack([ahead[:, 1], -ahead[:, 0]], -1)) * LIP
            wide = f.dense(wide, 0.012, sharp=60)
            self.arches.append((flat(wide), round_wheel(wide, np.array([1.212 if name == "arch_front" else -1.212, 0.30]))))

        def flank(places):
            places = np.asarray(places, float)
            far, y = np.array(self.side(places)), places[..., 1]
            # The crease ends where the front arch begins to swell. Before the wheel the wing is plain, and so is its end.
            much = smooth((1.12 - y) / 0.16) * smooth((y + 2.11) / 0.09)
            near = (much > 0) & (places[..., 2] < car.crease_z(y) + 0.03)  # above it changes nothing, and looking for it takes long
            if near.any():
                far[near] -= (far[near] - creased(places[near])) * much[near]
            for arch, beside in self.arches:
                near = (np.abs(y - arch[:, 1].mean()) < 0.6) & (places[..., 2] < arch[:, 2].max() + 0.03)
                if near.any():
                    far[near] -= STEP["arch"][0] * smooth(beside(places[near][:, 1:]) / STEP["arch"][1] * 0.5 + 0.5)
            for name in ("front", "rear"):
                # The top of the hollow lies under the handle and dies out before the edge of the shoulder.
                near = np.hypot(y - dish[name][0], places[..., 2] - dish[name][1]) - dish["radius"]
                fades = smooth((car.edge_z(y) - 6 * MM - places[..., 2]) / 0.03)
                far = far + dish["deep"] * smooth(0.5 - near / STEP["dish"][1] / 2) * fades
            return far
        dish = n["dish"]
        self.flank = flank

        # The top: the sloping strip along wings and doors, and the bonnet, which meet about where the gap runs.
        # Beside the cabin the strip rises just so much that the two meet in the lower edge of the windows' moulding.
        (wing, falls), (door, ends) = n["top"]["slope"], n["top"]["turns"]
        (next_, from_, to), (start, flat_at), foot = n["rear"]["beside"], n["rear"]["level"], line["window_line"][::-1]
        rises = (foot[:, 2] - car.edge_z(foot[:, 1])) / (car.edge_x(foot[:, 1]) - car.cabin(foot[:, 1], foot[:, 2]))
        at_door = lambda y: np.interp(y, foot[:, 1], rises)

        def slope(y):
            ahead = np.maximum(y - ends, 0)
            much = wing + (at_door(y) - wing) * smooth((ends - y) / (ends - door)) - falls * ahead**2 / (ahead + 0.1)
            # Behind the doors it sinks to the lid and ends level, as the top of the fin.
            much = much - (at_door(-1.09) - next_) * smooth((from_ - y) / (from_ - to)) - next_ * smooth((start - y) / (start - flat_at))
            return much
        self.slope = slope

        def strip(places):
            y = places[..., 1]
            much = slope(y)
            return (places[..., 2] - car.edge_z(y) - much * (car.edge_x(y) - places[..., 0])) / np.sqrt(1 + much**2)
        self.strip = strip
        ahead = lambda name: line[name][line[name][:, 1] < 1.52]
        # It passes a finger below the edge of the windscreen, so that the rubber lies on the plane of the screen all round.
        down = np.array([0, n["screen"]["foot"][0] - n["screen"]["top"][0], n["screen"]["foot"][1] - n["screen"]["top"][1]])
        below = line["screen"][(line["screen"][:, 2] < 1.0) & (line["screen"][:, 0] < 0.6)] + f.unit(down) * 11 * MM
        self.lid = self.through("lid", "z", np.concatenate([ahead("bonnet_side"), ahead("bonnet_middle"), line["bonnet_rear"], below]), (4, 4), even=True, calm=1e-4)
        # A low fold runs back over the bonnet on each side. It comes out of the plain metal behind the lip.
        ridge = np.array(n["top"]["ridge"], float)
        self.ridge = f.dense(np.c_[ridge, 0 * ridge[:, :1]], 0.02)
        folds, (fades, over) = f.crease(self.lid, self.ridge, "z", *STEP["ridge"]), n["top"]["ridge_fades"]

        def lid(places):
            far = self.lid(places)
            far = far - (far - folds(places)) * smooth((fades - places[..., 1]) / over)
            # Beside the cabin there is no lid. Without this it would cut off the strip under the windows.
            return far - 0.08 * smooth((0.68 - places[..., 1]) / 0.12)
        self.folded = lid
        gap = line["bonnet_side"]
        self.top = top = edge(strip, lid, 0.25, measured(strip, lid, gap[gap[:, 1] < 1.55], 1))

        # In front the top turns down into a sloping face, steep in the middle and flatter outside. The bonnet's lip cuts
        # it off. Below, on the wings, the plane of the headlamps begins with a tighter turn.
        lip, corner = line["bonnet_front"][-1], line["bonnet_front"][0]
        steep, roll, brow = (n["top"][k] for k in ("steep", "roll", "brow"))
        share = lambda places: np.minimum(places[..., 0] / corner[0], 1.15)**2
        lean = lambda places: np.radians(steep[0] + (steep[1] - steep[0]) * share(places))

        def face(places):
            much, a = share(places), lean(places)
            # Outside the bonnet it falls back, so that the wing runs round to the side in one turn.
            back = n["top"]["falls_back"] * (np.maximum(places[..., 0] - 0.60, 0) / 0.1)**2
            return (places[..., 1] - lip[1] - (corner[1] - lip[1]) * much) * np.sin(a) + (places[..., 2] - lip[2] - (corner[2] - lip[2]) * much) * np.cos(a) + back
        self.face = face
        self.hood = edge(top, face, lambda places: roll[0] + (roll[1] - roll[0]) * share(places), lambda places: np.cos(lean(places) - 0.11))
        lamp, (up, turn) = np.array(n["ring"]["middle"]), np.tan(np.radians(n["ring"]["lean"]))
        behind, ahead_, high, under, low = n["top"]["nose"]

        band = n["band"]
        (ridge, fore, round_), (above, below) = band["ridge"], band["slopes"]
        half, mean = (above - below) / 2, (above + below) / 2
        tip = -half * round_ / np.sqrt(mean**2 - half**2)  # there it stands furthest forward

        def valance(x, z):
            """The band under the grille: a round ridge that falls back quickly to the grille and slowly below."""
            by, low = z - ridge + tip, np.maximum(band["under"][0] - z, 0)
            long = np.sqrt(by**2 + round_**2)
            y = fore + np.sqrt(mean**2 - half**2) * round_ - half * by - mean * long - band["sweep"] * (np.sqrt(x**2 + 0.01) - 0.1) - band["under"][1] * low**2
            return y, half + mean * by / long

        def nose(places, plain=False):
            x, z = places[..., 0], places[..., 2]
            over, below = np.maximum(z - high, 0), np.maximum(low - z, 0)
            y, slope = lamp[1] - behind + up * (z - lamp[2]) - turn * (x - lamp[0]) + ahead_ * over**2 - under * below**2, up + 2 * ahead_ * over + 2 * under * below
            if plain:
                return (places[..., 1] - y) / np.sqrt(1 + slope**2)
            ring, clear, begins, gone, high_, open_ = band["ends"]
            much = smooth((np.hypot(x - lamp[0], z - lamp[2]) - ring) / (clear - ring))
            much = much * smooth((gone - x) / (gone - begins)) * smooth((open_ - z) / (open_ - high_))
            y_, slope_ = valance(x, z)
            return (places[..., 1] - y - (y_ - y) * much) / np.sqrt(1 + (slope + (slope_ - slope) * much)**2)
        self.nose = nose
        x = np.linspace(0, 0.72, 40)
        self.brow_line = where_meet(self.hood, nose, np.c_[x, 0 * x + 1.70, 0 * x + 0.77], 0)
        self.brow_turn = lambda places: brow[0] + (brow[1] - brow[0]) * smooth((places[..., 0] - 0.60) / 0.10)
        square = measured(self.hood, nose, self.brow_line, 0)
        front = lambda nose: edge(self.hood, nose, self.brow_turn, square)
        self.front = front(nose)
        fold, soft, begins, full = n["top"]["edge"]
        beside = lambda places: smooth((places[..., 1] - begins) / (full - begins))
        self.crisp = lambda places: fold + (soft - fold) * beside(places)
        edge_ = line["wing_edge"]
        along = measured(self.flank, self.front, edge_[edge_[:, 1] > -0.35], 1)
        close = lambda places: along(places) + (0.10 - along(places)) * beside(places)  # round the nose the two stand square
        ahead_of, plain = (edge(self.flank, one, self.crisp, close) for one in (self.front, front(lambda places: nose(places, plain=True))))
        if "fin" in n:
            ahead_of, plain = self.with_fin(nose, front)
        self.rear(n)

        def whole(rear, ahead_of=ahead_of):
            def lower(places):
                places = np.asarray(places, float)
                out, fore = np.empty(places.shape[:-1]), places[..., 1] > -0.3
                out[fore], out[~fore] = ahead_of(places[fore]), rear(places[~fore])
                return out
            return lower
        self.lower, self.whole, self.ahead_plain = whole(self.behind), whole, plain

        self.cabin_shell(n)

    def cabin_shell(self, n):
        """Everything above the window line, and the inner edge where it stands on the body."""
        line, whole, car = self.lines, self.whole, self.car
        # The cabin: its side is one sheet for pillars, door frames and the side of the roof.
        y, z = np.meshgrid(np.linspace(-1.45, 0.72, 30), np.linspace(0.93, 1.42, 12), indexing="ij")
        self.cabin = self.through("cabin", "x", np.stack([car.cabin(y, z), y, z], -1).reshape(-1, 3), (7, 4), calm=1e-5)
        y = np.linspace(n["back"]["top"][0], n["screen"]["top"][0], 40)
        middle = np.interp(y, *line["roof_middle"][::-1][:, 1:].T)
        crown = n["roof_middle"]["crown"]
        # In front it lies a little above the edge of the screen, so that the rubber finds the plane of the screen there too.
        above = lambda x: 5 * MM * smooth((y - 0.28) / 0.2) * max(1 - (x / 0.45)**2, 0)
        roof = np.concatenate([np.c_[0 * y + x, y, middle + above(x) - crown[0] * x**2 - crown[1] * x**4] for x in (0, 0.15, 0.3, 0.45, 0.6)])
        self.roof = self.through("roof", "z", roof, (5, 8), even=True, calm=1e-4)
        self.glass = {name: self.screen(name) for name in ("screen", "back")}
        turn_a, turn_roof, turn_side, turn_c = (n["house"][k] for k in ("pillar", "brow", "roof", "rear"))
        # The turn of the A-pillar is the same all the way up and opens only where it runs into the roof.
        tight = lambda places: turn_a + (turn_roof - turn_a) * smooth((places[..., 2] - 1.30) / 0.09)
        softer = lambda places: turn_c + (turn_roof - turn_c) * smooth((places[..., 2] - 1.30) / 0.09)
        # The roof turns down softly to the side and tightly to the screens, whose rubbers need the plane.
        away = lambda places: smooth((-np.maximum(self.glass["screen"](places), self.glass["back"](places)) - 0.02) / 0.14)
        wide = lambda places: turn_roof + (turn_side - turn_roof) * away(places)
        close = {}
        for name in ("screen", "back"):
            side = line[name][(line[name][:, 2] > 0.97) & (line[name][:, 2] < 1.31) & (line[name][:, 0] > 0.55)]
            close[name] = measured(self.cabin, self.glass[name], side, 2)
        walls = edge(edge(self.cabin, self.glass["screen"], tight, close["screen"]), self.glass["back"], softer, close["back"])
        shell = edge(walls, self.roof, wide, lambda places: 0.84 - 0.48 * smooth((places[..., 0] - 0.42) / 0.16) * away(places))
        self.walls, self.tight, self.softer, self.wide = walls, tight, softer, wide
        self.house = lambda places: np.maximum(shell(places), 4 * (0.85 - places[..., 2]))  # it ends inside the lower one, steeply, or places far outside would find its foot
        # Round the foot of the A-pillar the inner edge is filled with tin and softer.
        self.foot = self.pillar_foot()
        self.fold = lambda places: (4 + 5 * smooth((places[..., 1] - 0.655) / 0.05)) * MM
        close = measured(self.lower, self.house, np.concatenate([line["window_line"], line["strip_c"], self.foot[self.foot[:, 1] > 0.655]]), 1)
        self.skin = nook(self.lower, self.house, self.fold, close)
        self.wing_skin = both(nook(whole(self.outer), self.house, self.fold, close))
        # The front wing ends where the band under the grille begins. Without the band the press finds the metal from the side.
        self.wing_front = both(nook(whole(self.behind, self.ahead_plain), self.house, self.fold, close))

    def with_fin(self, nose, front):
        """The front wing with its pointed fin. The side of the car runs on up into the outer side of the fin and leans in to the
        ridge. Inside a wall falls back down to the strip beside the bonnet, and in front the plane of the headlamps goes on
        upwards and leans back. Gives the whole front, and the same without the band under the grille."""
        car, n, lamp = self.car, self.car.n["fin"], self.car.n["ring"]["middle"]
        begins, soft, tan = n["bends"][0], n["bends"][1], n["back"]

        def outer(places):
            """How far outside of the flank, which leans in above the height where the fin begins to grow."""
            y, z = places[..., 1], places[..., 2]
            high, inside = car.fin_rises(y)
            start = car.edge_z(y) - 0.055
            long, side = high + 0.055, car.flank(y, start)
            leans = (car.flank(y, start - 0.002) - side) / 0.002
            t = np.maximum(z - start, 0) / long
            rest = side - car.edge_x(y) + inside - leans * long
            slope = np.where(t > 0, leans + 2 * rest * t / long, 0)
            under = places * [1, 1, 0]
            under[..., 2] = np.minimum(z, start)
            return self.flank(under) + (leans * long * t + rest * t**2) / np.sqrt(1 + slope**2)
        self.fin_outer = outer

        def sloping(places):
            top = car.ridge(places[..., 1])
            return (top[..., 0] - (top[..., 2] - places[..., 2]) * n["wall"] - places[..., 0]) / np.sqrt(1 + n["wall"]**2)
        wall = edge(sloping, lambda places: n["foot"] - places[..., 0], 0.03, 1 / np.sqrt(1 + n["wall"]**2))
        self.fin_wall = wall

        up, turn = np.tan(np.radians(car.n["ring"]["lean"]))
        behind, ahead, high, under, low = car.n["top"]["nose"]
        most_ = 0.035  # so far above `high` the plane of the headlamps comes ahead more and more, then it goes on straight

        def fore(places):
            """The plane of the headlamps, which leans back above the lamps."""
            x, z = places[..., 0], places[..., 2]
            over, below, by = np.maximum(z - high, 0), np.maximum(low - z, 0), z - begins
            long, bent = np.sqrt(by**2 + soft**2), np.minimum(over, most_)
            y = lamp[1] - behind + up * (z - lamp[2]) - turn * (x - lamp[0]) + ahead * bent * (2 * over - bent) - under * below**2 - tan * (by + long) / 2
            slope = up + 2 * ahead * bent + 2 * under * below - tan * (1 + by / long) / 2
            return (places[..., 1] - y) / np.sqrt(1 + slope**2)
        self.fin_fore = fore

        def between(places):
            """How nearly those two face the same way. Both are all but flat, so this needs no measuring."""
            slope = up - tan * smooth((places[..., 2] - begins) / soft / 2 + 0.5)
            return -(turn + n["wall"] * slope) / np.sqrt((1 + n["wall"]**2) * (1 + turn**2 + slope**2))
        block = edge(wall, fore, n["ridge"], between)

        def crisp(places):
            """Sharp along the ridge, rounder down the corner beside the lamp."""
            down = smooth((0.86 - places[..., 2]) / 0.06) * smooth((places[..., 1] - 1.50) / 0.10)
            plain = smooth((1.05 - places[..., 1]) / 0.2)
            return n["ridge"] + (n["corner"] - n["ridge"]) * down + (self.car.n["top"]["edge"][0] - n["ridge"]) * plain

        def whole(front):
            def body(places):
                plain, far = front(places), places[..., 1] < n["from"]
                own = block(places)
                stands = np.maximum(plain - fore(places), 0)
                high, _ = car.fin_rises(places[..., 1])
                self_r = np.clip(np.minimum(0.8 * stands, 0.35 * high), 1e-5, n["nook"])
                u, v = self_r - plain, self_r - own
                out = np.minimum(plain, own)
                near = ~far & (np.maximum(u, v) > 0) & (np.minimum(u, v) > -0.5 * np.maximum(u, v)) & (np.abs(out) < 0.015)
                if near.any():
                    those = places[near]
                    c = np.clip(np.sum(faces(front, those, plain[near]) * faces(wall, those, wall(those)), -1), -0.95, 0.995)
                    a, b, by = u[near], v[near], self_r[near]
                    round_ = by - np.sqrt(np.maximum(a * a + b * b - 2 * c * a * b, 0) / (1 - c * c))
                    out[near] = np.where((a > c * b) & (b > c * a), np.maximum(round_, out[near] - 0.5 * by), out[near])  # no deeper, for below the lamp the two are one plane
                return np.where(far, plain, out)

            def inward(places):
                """Which way the metal inside of the ridge faces: that of the strip where the fin is still low, then that of its wall."""
                steep = lambda some: np.maximum(wall(some), fore(some))
                much = smooth((car.fin_rises(places[..., 1])[0] - 1 * MM) / (13 * MM))[..., None]
                return f.unit(faces(front, places, front(places)) * (1 - much) + faces(steep, places, steep(places)) * much)
            with_fin, plain = true_edge(outer, body, crisp, inward), edge(self.flank, front, self.crisp, measured(self.flank, front, self.lines["wing_edge"][20:110], 1))

            def one(places):
                out, ahead = np.empty(places.shape[:-1]), places[..., 1] > n["from"]
                out[ahead], out[~ahead] = with_fin(places[ahead]), plain(places[~ahead])
                both_ = ahead & (places[..., 1] < n["from"] + 0.10)  # where it begins, the one goes over into the other
                if both_.any():
                    much = smooth((places[both_][:, 1] - n["from"]) / 0.10)
                    out[both_] = out[both_] * much + plain(places[both_]) * (1 - much)
                return out
            return one
        return whole(self.front), whole(front(lambda places: nose(places, plain=True)))

    def rear(self, n):
        """Lid, fin and tail. The strip along the wing's edge ends level and carries the lamp: there it is the fin, and the lid
        falls away beside it. All in one surface, so that the fin grows out of the wing without a seam."""
        car, line, r = self.car, self.lines, n["rear"]
        hinge, latch = n["boot"]["corner"], n["boot"]["knee"]
        side, middle = line["boot_side"], line["boot_middle"]
        down = np.array([0, n["back"]["foot"][0] - n["back"]["top"][0], n["back"]["foot"][1] - n["back"]["top"][1]])
        below = line["back"][(line["back"][:, 2] < 0.997) & (line["back"][:, 0] < 0.6)] + f.unit(down) * 8 * MM
        self.boot = self.through("boot", "z", np.concatenate([side[side[:, 1] > -1.98], middle[middle[:, 1] > -2.06], line["boot_front"], line["seam_deck"], below]), (4, 6), even=True, calm=1e-4)

        # The tail. Above the lid's lip and above the foot of the fin it goes on upright.
        end = line["wing_end"][line["wing_end"][:, 2] < n["tail"]["upright_to"] + 0.02]
        above = np.concatenate([line["boot_rear"], end[:1]])
        above = np.concatenate([above * [1, 1, 0] + [0, 0, z] for z in (0.86, 0.90, 0.94)])
        self.tail = self.through("tail", "y", np.concatenate([line["boot_rear"], line["tail_middle"], line["seam_tail"], end, above]), (3, 6), even=True, calm=1e-5, side=-1)

        # Two shallow fields: raised in the lid, sunk between the lamps.
        x, wider, y, corner, out_from, out_to = r["field"]
        high, soft = STEP["field"]
        self.in_field = lambda places: corner_of((places[..., 0] - x - wider * (y - places[..., 1])), places[..., 1] - y, corner)

        def boot(places):
            return self.boot(places) - high * smooth(0.5 - self.in_field(places) / soft / 2) * smooth((places[..., 1] - out_to) / (out_from - out_to))
        self.raised = boot
        x_, z, corner_, deep = r["panel"]
        self.in_panel = lambda places: corner_of(places[..., 0] - x_, z - places[..., 2], corner_)

        def sunk(places):
            # Behind the lamps its side is softer, or their seal would run in waves.
            soft = STEP["panel"][1] + 12 * MM * smooth((places[..., 2] - 0.66) / 0.04)
            return self.tail(places) + deep * smooth(0.5 - self.in_panel(places) / soft / 2)

        def tail(places):
            """Below the gap the panel, above it the lid. The step between the two lies in the gap."""
            z = np.interp(places[..., 0], *line["boot_rear"][::-1][:, [0, 2]].T)
            much = smooth((z - places[..., 2]) / GAP + 0.5)
            return self.tail(places) * (1 - much) + sunk(places) * much
        fore, aft = r["fold"]
        wall, foot, leans = r["wall"]
        seam = lambda y: hinge[0] + (hinge[0] - latch[0]) / (hinge[1] - latch[1]) * (y - hinge[1])
        inner = lambda places: wall + leans * np.maximum(places[..., 2] - foot, 0) - places[..., 0]

        def turn(y):
            """Middle and half the width of the turn from strip to lid. In the fin it stands close to the wall."""
            late = smooth((-1.75 - y) / 0.35)
            return seam(y) + 0.012 * late - 0.06 * smooth((y + 1.42) / 0.15), fore + (aft - fore) * late
        self.turn = turn

        def top(places):
            """Strip and lid, with one even turn between them wherever their slopes differ, and a step where their heights do."""
            y = places[..., 1]
            at, by = turn(y)
            t = np.clip((places[..., 0] - at) / by, -1, 1)
            u = (t + 1) / 2
            much, round_ = smooth(u), 2 * u**3 - u**4
            down = self.boot.height(at, y)[1] + self.slope(y)
            return boot(places) * (1 - much) + self.strip(places) * much + down * by * (round_ - t * much)
        self.top_rear = top
        middle_, outside, small = r["round"]

        def roll(places):
            """From lid to tail it is a wide turn, from the fin to its end a tight one. Between them stands the wall."""
            wide = middle_ + (outside - middle_) * (places[..., 0] / hinge[0])**2
            return small + (wide - small) * smooth(inner(places) / 0.020) * smooth((places[..., 2] - 0.74) / 0.05)
        self.roll = roll
        fold = n["top"]["edge"][0]
        along = line["wing_edge"]
        self.wing_rear = edge(self.flank, top, fold, measured(self.flank, top, along[(along[:, 1] < -0.2) & (along[:, 1] > -2.11)], 1))
        self.behind = edge(self.wing_rear, tail, roll, 0.05)
        # The wing without the hollow beside the fin, where the press would lose its way.
        self.outer = edge(self.wing_rear, self.tail, small, 0.05)
        # Lid and panel each go on a little below or above the gap, so each is pressed from a surface of its own.
        self.boot_skin, self.panel_skin = (both(edge(top, one, roll, 0.05)) for one in (self.tail, sunk))

    def pillar_foot(self):
        """Where the A-pillar stands on the metal below, from the door's gap round to the front of the windscreen."""
        angle = np.radians(np.arange(-12, 84, 3.0))
        way, near, far = np.stack([np.cos(angle), np.sin(angle)], -1), 0 * angle + 0.02, 0 * angle + 0.30
        for _ in range(24):
            half = (near + far) / 2
            places = f.onto(self.lower, np.c_[[0.60, 0.60] + way * half[:, None], 0 * half + 0.93], UP)
            outside = self.house(places) > 0
            near, far = np.where(outside, near, half), np.where(outside, half, far)
        return places

    def rows(self):
        """Lines along all edges and creases, for the press: without them the light frays there."""
        line, out = self.lines, {}
        edge_ = line["wing_edge"]
        out["wing"] = rows_between(self.flank, self.front, self.crisp, edge_[edge_[:, 1] > -0.25])
        self.rows_rear(out)
        if "fin" in self.car.n:
            self.rows_fin(out)
        out["bonnet_side"] = rows_between(self.strip, self.folded, 0.25, line["bonnet_side"][line["bonnet_side"][:, 1] < 1.55], 3)
        out["crease"] = f.rows_of_crease(self.flank, line["crease"][line["crease"][:, 1] < 1.0], "x", STEP["crease"][1], 10)
        out["arches"] = [row for arch, _ in self.arches for row in f.rows_of_crease(self.flank, arch, "x", STEP["arch"][1])]
        for name in ("front", "rear"):
            (y, z), r, by, t = self.car.n["dish"][name], self.car.n["dish"]["radius"], STEP["dish"][1], np.linspace(0, 2 * np.pi, 48)
            rounds = [np.stack([0 * t + 0.77, y + one * np.cos(t), z + one * np.sin(t)], -1) for one in np.linspace(r - by, r + by, 7)]
            out["dish_" + name] = [f.onto(self.outside, one[one[:, 2] < self.car.edge_z(one[:, 1]) - 4 * MM], RIGHT) for one in rounds]
        ridge = self.ridge[self.ridge[:, 1] < 1.70]
        out["ridge"] = f.rows_of_crease(self.outside, np.c_[ridge[:, :2], 0 * ridge[:, 0] + 0.95], "z", STEP["ridge"][1], 12)
        # The A-pillar, and on over the head of the windscreen
        screen = line["screen"]
        up, over = screen[(screen[:, 2] > 0.95) & (screen[:, 2] < 1.31) & (screen[:, 0] > 0.6)], screen[(screen[:, 2] > 1.34)]
        out["pillar"] = rows_between(self.cabin, self.glass["screen"], self.tight, up)
        out["brow"] = rows_between(self.walls, self.roof, self.wide, over, 5)
        gutter = f.onto(self.house, line["gutter"], RIGHT)
        out["roof"] = rows_between(self.walls, self.roof, self.wide, gutter[gutter[:, 2] > 1.34] + [-0.02, 0, 0.03], 8)
        x = np.linspace(0, 0.50, 30)
        out["band"] = [f.onto(self.outside, np.c_[x, 0 * x + 1.75, 0 * x + self.car.n["band"]["ridge"][0] + by], AHEAD) for by in np.array([-24, -12, -6, 0, 6, 12, 24]) * MM]
        belt = np.concatenate([line[name] for name in ("window_line", "strip_c") if name in line])
        out["belt"] = rows_between(lambda p: -self.lower(p), lambda p: -self.house(p), 4 * MM, belt, 4)
        out["foot"] = rows_between(lambda p: -self.lower(p), lambda p: -self.house(p), self.fold, f.dense(self.foot, 0.006), 5)
        out["brow_front"] = rows_between(self.hood, self.nose, self.brow_turn, self.brow_line[self.brow_line[:, 0] < 0.60], 5)
        return {name: [row for row in rows if len(row) > 2] for name, rows in out.items()}

    def rows_rear(self, out):
        line, edge_ = self.lines, self.lines["wing_edge"]
        out["wing_rear"] = rows_between(self.flank, self.top_rear, self.car.n["top"]["edge"][0], edge_[(edge_[:, 1] < -0.20) & (edge_[:, 1] > -2.12)])
        # The rear pillar, the lid and the tail
        back = line["back"]
        out["pillar_rear"] = rows_between(self.cabin, self.glass["back"], self.softer, back[(back[:, 2] > 0.99) & (back[:, 2] < 1.29) & (back[:, 0] > 0.55)])
        out["brow_rear"] = rows_between(self.walls, self.roof, self.wide, back[back[:, 2] > 1.355], 5)
        y = np.linspace(-1.40, -2.12, 60)
        at, by = self.turn(y)
        out["boot_side"] = [f.onto(self.outside, np.c_[at + by * one, y, 0 * y + 0.95], UP) for one in (-1, -0.5, 0, 0.5, 1)]
        x = np.linspace(0, 0.61, 40)
        out["knee"] = rows_between(self.top_rear, self.tail, self.roll, np.c_[x, 0 * x - 2.14, 0 * x + 0.89], 8)
        end = line["wing_end"]
        out["wing_end"] = rows_between(self.flank, self.tail, self.roll, end[(end[:, 2] < 0.90)], 4)
        # The inner side of the fin. From behind one sees all of it.
        wall, foot, leans = self.car.n["rear"]["wall"]
        z = np.linspace(0.832, 0.914, 28)
        out["wall"] = [f.onto(self.boot_skin, np.c_[wall + leans * (z - foot) - by, 0 * z - 2.14, z], -AHEAD) for by in np.array([-1, 1, 3, 6, 10, 15, 20]) * MM]
        x = np.linspace(0.657, 0.697, 7)
        out["fin"] = rows_between(self.top_rear, self.tail, self.roll, np.c_[x, 0 * x - 2.13, 0 * x + 0.92], 4)
        x, wider, y, corner, _, gone = self.car.n["rear"]["field"]
        out["field"], out["panel"] = [], []
        for by in np.linspace(-1, 1, 5):
            by *= STEP["field"][1]
            row = f.cornered([(x + by + wider * (y - gone), gone), (x + by, y + by), (0, y + by)], [0, corner + by, 0], closed=False)
            row = f.dense(np.c_[row, 0 * row[:, 0] + 0.96], 0.012, sharp=60)
            out["field"].append(f.onto(self.boot_skin, row, UP))
        x, z, corner, _ = self.car.n["rear"]["panel"]
        for by in np.linspace(-1, 1, 7):
            by *= STEP["panel"][1]
            row = f.cornered([(x + by, 0.84), (x + by, z - by), (0, z - by)], [0, corner + by, 0], closed=False)
            row = f.dense(np.c_[row[:, 0], 0 * row[:, 0] - 2.14, row[:, 1]], 0.012, sharp=60)
            out["panel"].append(f.onto(self.panel_skin, row, -AHEAD))

    def rows_fin(self, out):
        """Along the ridge of the front fin and round its front, where the metal turns sharply."""
        n, line = self.car.n["fin"], self.lines["wing_edge"]
        out["wing"] = rows_between(self.flank, self.front, self.crisp, line[(line[:, 1] > -0.25) & (line[:, 1] < n["from"])])
        y = np.linspace(n["from"] + 0.08, n["tip"][0] - 0.015, 90)
        top = self.car.ridge(y)
        out["ridge_fin"] = rows_between(self.fin_outer, self.fin_wall, self.crisp, self.car.ridge(y), 5)
        y = np.linspace(n["from"] - 0.010, n["from"] + 0.085, 20)  # where it begins the edge is neither the wing's nor the fin's
        out["ridge_fin"] += [f.onto(self.outside, self.car.ridge(y) + np.array([aside, 0, -aside]) * MM, (1, 0, 1)) for aside in (-7, -4, -2, 0, 2, 4, 7, 11)]
        # Where its inner side stands on the strip beside the bonnet
        y = np.linspace(n["from"] + 0.22, 1.60, 50)
        foot = self.car.ridge(y) - np.c_[0.045 + 0 * y, 0 * y, 0 * y]
        foot = where_meet(self.front, self.fin_wall, foot - [0, 0, 0.10], 1)
        out["wall_fin"] = rows_between(lambda p: -self.front(p), lambda p: -self.fin_wall(p), lambda p: np.minimum(0.35 * self.car.fin_rises(p[..., 1])[0], n["nook"]), foot, 4)
        z = np.linspace(0.50, 0.95, 70)
        line = np.c_[0 * z + 0.74, 0 * z + 1.66, z]
        line = where_meet(self.fin_outer, self.fin_fore, line, 2)
        out["corner"] = rows_between(self.fin_outer, self.fin_fore, self.crisp, line, 6)

    def through(self, name, axis, places, many, **more):
        made = f.Height.through(axis, places, many, **more)
        self.off[name] = made.off
        return made

    def screen(self, name):
        """A screen as a surface: it bends one way only, round the direction of its slope."""
        n = self.car.n[name]
        foot, slope = np.array(n["foot"]), np.array(n["top"]) - np.array(n["foot"])
        long, bend, side = np.hypot(*slope), n["sweep"], 1 if name == "screen" else -1

        def one(places):
            x, y, z = places[..., 0], places[..., 1], places[..., 2]
            off = ((y + side * bend * x**2 - foot[0]) * slope[1] - (z - foot[1]) * slope[0]) * side / long
            return off / np.sqrt(1 + (2 * bend * x * slope[1] / long)**2)
        return one

    def outside(self, places):
        """How far each place lies outside of all visible metal. The left side is the right one turned round."""
        return both(self.skin)(np.asarray(places, float))
