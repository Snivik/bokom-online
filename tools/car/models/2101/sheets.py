"""The sheets of the 21011, pressed from the surfaces of surfaces.py along the lines of skeleton.py.

    make(paints, metal) -> all sheets, both sides
    blender -b --factory-startup -P tools/car/models/2101/car.py -- <folder> sheets     to look at them alone

Two sheets at a gap take the same line and step back from it, each by half the gap.
"""
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HERE, "..", "..", "blender"), HERE]
import factory as f  # noqa: E402
import surfaces as s  # noqa: E402

MM = 0.001
OUT, UP, AHEAD = np.array([1.0, 0, 0]), np.array([0, 0, 1.0]), np.array([0, 1.0, 0])
GAP = s.GAP
LIP = 1.5 * MM  # how round `press` makes the edge of a sheet
WELD = 0.15 * MM  # the lip where two sheets are welded and smoothed over
OVER_LIP = 2.2 * MM  # the same where the other one has a rounded edge
OVER = 0.8 * MM  # how far one sheet reaches over the other at a weld, or a slit would show between their dots
GROOVE = 12 * MM, 5 * MM, 1.6 * MM  # round the windows: how far from the edge, half its width, how deep
FOOT = 0.390  # height of the lower edge of the tail, behind the bumper
WING, LID, COWL, DOOR = (1, 0.35, 0.35), (0, 0.15, 1), (0, 0.2, 1), (1, 0, 0.05)


def flat(way):
    """How one sees places when looking against `way`."""
    way = f.unit(way)
    right = f.unit(np.cross([0, 0, 1.0], way)) if abs(way[2]) < 0.9 else f.unit(OUT - way * way[0])
    up = np.cross(way, right)
    return lambda places: np.stack([places @ right, places @ up], -1)


def met(a, b, see):
    """Two lines, both cut where they cross. If they do not, they stay as they are."""
    p, q = see(a), see(b)
    d, e = np.diff(p, axis=0), np.diff(q, axis=0)
    turn = lambda u, v: u[..., 0] * v[..., 1] - u[..., 1] * v[..., 0]
    whole = turn(d[:, None], e[None])
    whole = np.where(np.abs(whole) < 1e-16, np.inf, whole)
    apart = q[None, :-1] - p[:-1, None]
    t, u = turn(apart, e[None]) / whole, turn(apart, d[:, None]) / whole
    hit = np.argwhere((t >= 0) & (t <= 1) & (u >= 0) & (u <= 1))
    if not len(hit):
        return a, b
    i, k = hit[-1]
    at = a[i] + (a[i + 1] - a[i]) * t[i, k]
    return np.concatenate([a[:i + 1], [at]]), np.concatenate([[at], b[k + 1:]])


def unlooped(line, see, far=30):
    """An open line without the small loops and hooks that come of moving it aside round a tight corner."""
    k = 0
    while k < len(line) - 3:
        for i in range(min(len(line) - 2, k + far), k + 1, -1):
            a, b = met(line[k: k + 2], line[i: i + 2], see)
            if len(a) == 2 and not np.array_equal(a[-1], line[k + 1]):
                line = np.concatenate([line[: k + 1], a[-1:], line[i + 1:]])
                break
        k += 1
    p = see(line)
    while True:  # and no point from which it turns back
        ways = np.diff(p, axis=0)
        ways /= np.maximum(np.linalg.norm(ways, axis=1), 1e-12)[:, None]
        back = np.flatnonzero((ways[1:] * ways[:-1]).sum(1) < -0.3) + 1
        if not len(back):
            return line
        line, p = np.delete(line, back, 0), np.delete(p, back, 0)


def turned(a, b, r):
    """Two lines that meet in a corner, the corner rounded off from `r` before it to `r` behind it."""
    back = lambda line: np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))])
    at, on = back(a[::-1])[::-1], back(b)
    p, q = (np.array([np.interp(r, *one) for one in zip([way] * 3, line.T)]) for way, line in ((at[::-1], a[::-1]), (on, b)))
    t = np.linspace(0, 1, 6)[:, None]
    return np.concatenate([a[at > r], p * (1 - t)**2 + a[-1:] * 2 * t * (1 - t) + q * t**2]), b[on > r]


def chain(pieces, way, closed=True, soft=0):
    """One outline from lines that follow each other. Where two run past each other, both are cut. `soft` rounds the corner."""
    see, pieces = flat(way), [np.asarray(one, float) for one in pieces]
    for i in range(len(pieces) if closed else len(pieces) - 1):
        k = (i + 1) % len(pieces)
        pieces[i], pieces[k] = met(pieces[i], pieces[k], see)
        if soft:
            pieces[i], pieces[k] = turned(pieces[i], pieces[k], soft)
    return np.concatenate(pieces)


def wider(loop, by):
    """A closed line seen from the side, wider all round by `by` or narrower. What would run back on itself in a corner is
    left out, which `aside` does not do."""
    yz = f.dense(loop[:, 1:], 0.006, closed=True)
    ahead = f.unit(np.roll(yz, -1, 0) - np.roll(yz, 1, 0))
    out = np.stack([ahead[:, 1], -ahead[:, 0]], -1)
    out *= np.sign(np.sum(out * (yz - yz.mean(0)), 1).mean())
    moved = yz + out * by
    far = np.linalg.norm(moved[:, None] - f.dense(yz, 1 * MM, closed=True)[None], axis=-1).min(1)
    moved = moved[far > abs(by) - 0.08 * MM]
    return np.c_[0 * moved[:, :1] + 0.7, moved]


def rim(surface, line, way, side):
    """An outline for `press` whose rim ends up exactly on `line`. The press rounds the rim 1.5 mm inside the outline as
    it sees it against `way`. Where the metal is seen from aside, as the nose is from the wing's side, that is up to
    10 mm on the metal, and the sheet would end short of its neighbour. `side` is 1 if the sheet lies to the right of
    somebody who walks along the line, -1 if to the left."""
    way = f.unit(way)
    edge = f.aside(surface, line, side * LIP)
    ahead = np.gradient(edge, axis=0)
    out = f.unit(np.cross(ahead - way * (ahead @ way)[:, None], way)) * -side
    return f.onto(surface, edge + out * LIP, way)


class Sheets:
    def __init__(self, metal, paints):
        self.metal, self.paint, self.dark = metal, paints["red"], paints["under"]
        self.skin, line = metal.outside, metal.lines
        self.on = on = lambda places, way, step=0.008: f.lay(self.skin, places, way, step)
        yz = lambda *places: np.array([[0.72, *one] for one in places])

        # The gaps of the doors: down behind the wing, along the bottom, up between the doors, along under the gutter.
        ahead, behind = on(line["gap_door_front"], OUT), on(line["gap_door_rear"], OUT)
        middle = on(np.concatenate([line["gap_door_middle"][::-1], line["gap_door_frames"][1:]]), OUT)
        self.gutter = on(line["gutter"], OUT)  # from the front foot to the rear one
        foot = np.minimum(*(np.linalg.norm(self.gutter - self.gutter[k], axis=1) for k in (0, -1)))
        apart = 8 * MM * s.smooth(foot / 0.07)  # at its feet gap, gutter and weld run into one point
        self.under = under = f.aside(self.skin, self.gutter[::-1], apart[::-1, None])
        self.gap_front, self.gap_rear = ahead, behind
        self.beside_wing = np.concatenate([under[(under[:, 1] > 0.55)], ahead[1:]])
        self.door = chain([ahead[1:], middle, under], OUT)
        self.door_rear = chain([behind[1:], middle, under[::-1]], OUT)
        self.over_doors = np.concatenate([under, ahead[1:]])  # from the foot of the rear pillar to that of the front one, and down

        # The welds. Each is laid on the metal once, or the sheets that meet there would leave a slit.
        self.hole = self.screen_hole("screen")
        corner, base = on(line["seam_scuttle"][-1:], UP)[0], self.pillar_base()
        turn = np.unwrap(np.arctan2(*(base - corner)[:, [1, 0]].T))
        base = base[: int(turn.argmax()) + 1]  # from there one sees straight to the bonnet's corner
        self.weld_long = np.concatenate([base, on([base[-1], corner], UP)[1:]])
        base = met(f.aside(self.skin, self.beside_wing, -GAP / 2), base, flat(OUT))[1]  # it begins at the door's gap
        self.weld_wing = np.concatenate([base, on([base[-1], corner], UP)[1:]])
        # Between front wing and front panel: under the turn lamp, then round behind the ring of the headlamp up to the bonnet.
        (x, _, z), turn = metal.car.n["ring"]["middle"], np.radians(np.linspace(18, 140, 16))
        behind_ring = np.c_[x - 0.111 * np.sin(turn), 0 * turn + 1.68, z - 0.111 * np.cos(turn)]
        self.weld_nose = on([line["arch_front"][-1], (0.60, 1.66, 0.50), *behind_ring, (0.512, 1.71, 0.77), (0.511, 1.71, 0.80)], AHEAD)
        self.weld_foot = on([base[0], self.hole[np.argmax(self.hole[:, 0])]], (0.6, 0.6, 0.5))
        self.weld_head = self.pillar_head()
        if "fin" in metal.car.n:
            self.seam_ridge = self.ridge_seam()
        self.welds_rear()
        self.folds = metal.rows()

    def welds_rear(self):
        metal, line, on = self.metal, self.metal.lines, self.on
        self.hole_rear = self.screen_hole("back")
        self.weld_head_rear = self.pillar_head(rear=True)
        # The rear wing is two sheets, since no press gets under the inner side of the fin. They meet on top of it, and
        # behind the lamp.
        self.seam_tail = on(np.concatenate([line["seam_tail"], [line["seam_tail"][-1] * [1, 1, 0] + [0, 0, FOOT]]]), -AHEAD, 0.006)
        up, out = self.seam_tail[np.abs(self.seam_tail[:, 2] - 0.745).argmin()], line["wing_edge"][0, 2]
        self.seam_fin = on([(0.645, -1.70, out), (0.666, -1.71, out), (0.674, -1.73, out), (0.674, -2.14, out), (0.674, -2.14, up[2]), up], (0, -1, 1), 0.005)
        self.seam_deck = on(np.concatenate([self.hole_rear[np.argmax(self.hole_rear[:, 0])][None], line["seam_deck"][1:]]), UP)

    def ridge_seam(self):
        """No press gets under the inner side of the front fin, so the wing is two sheets, as at the rear. They meet across the
        strip where the fin begins, along its ridge, and down the front edge of its inner side to the bonnet."""
        car, skin = self.metal.car, self.skin
        n = car.n["fin"]
        gap = self.metal.lines["bonnet_side"]
        ys = np.linspace(n["from"] + 0.10, n["tip"][0] + 0.06, 120)
        top = car.ridge(ys)
        top = top[self.metal.fin_fore(top) < -5 * MM]  # up to the tip
        top = f.onto(skin, top - [0, 0, 1 * MM], UP)
        z = np.linspace(top[-1, 2] - 9 * MM, 0.783, 44)
        down = np.c_[0 * z + 0.70, 0 * z + 1.65, z]
        for _ in range(8):  # where the front of the fin turns into its inner side, a little on the front's side of it
            down = f.onto(self.metal.fin_fore, down, AHEAD)
            down[:, 0] += self.metal.fin_wall(down) + 4 * MM
        down = f.onto(skin, down, AHEAD)
        start = [np.interp(-(ys[0] - 0.02), -gap[:, 1], gap[:, 0]) - 0.02, ys[0] - 0.02, 1.0]
        first = f.lay(skin, [start, top[0] + [-0.004, -0.004, 0.02]], UP)
        last = f.lay(skin, [down[-1], (0.608, 1.75, 0.790)], AHEAD, 0.004)
        top, down = turned(top, np.concatenate([top[-1:], down]), 5 * MM)
        top = f.onto(skin, top, (0, 0.5, 1))
        down, last = turned(down, last, 9 * MM)
        down = f.onto(skin, down, AHEAD)
        return np.concatenate([first, top, down, last])

    def rows(self, *names, even=False):
        rows = [row for name in names for row in self.folds[name]]
        return rows + [row * [-1, 1, 1] for row in rows] if even else rows

    def screen_hole(self, name):
        """The edge under the rubber, 8 mm inside the line of the screen."""
        line = self.metal.lines[name]
        whole = np.concatenate([line, (line * [-1, 1, 1])[-2:0:-1]])
        slope = self.metal.car.n[name]
        way = f.unit([0, slope["top"][1] - slope["foot"][1], slope["foot"][0] - slope["top"][0]])
        whole = f.dense(whole, 0.008, closed=True)
        ahead = f.unit(np.roll(whole, -1, 0) - np.roll(whole, 1, 0))
        inward = np.cross(way, ahead)
        inward *= np.sign(np.sum(inward * (whole.mean(0) - whole), 1).mean())
        hole = f.onto(self.metal.glass[name], whole + inward * 8 * MM, way)
        return hole[hole[:, 0] > -1e-6]

    # --- The corner ------------------------------------------------------------------------------------

    def wing(self):
        line, on = self.metal.lines, self.on
        way = (1, 0.8, 0.9 if "fin" in self.metal.car.n else 0.35)  # from there one sees the nose as well, and the ridge of the fin
        behind = self.behind_door(self.beside_wing, line["arch_front"][0, 2], -GAP / 2)
        arch = line["arch_front"]
        inner = rim(self.skin, self.weld_nose, way, -1)
        lid = line["bonnet_front"][(line["bonnet_front"][:, 0] > 0.50)]
        beside = on(np.concatenate([lid[::-1], line["bonnet_side"][::-1][1:]]), (0, 0.5, 1))
        # In front the gap lies in the turn from the bonnet to the nose, where the same way over the metal is a shorter one.
        beside = f.aside(self.skin, beside, -GAP / 2 - 1.5 * MM * s.smooth((0.622 - beside[:, :1]) / 0.012))
        inside = None
        if "fin" in self.metal.car.n:
            inside, beside = self.beside_fin(beside, way)
        outline = chain([behind, on([behind[-1], arch[0]], WING), on(arch, WING), inner, beside, rim(self.skin, f.aside(self.skin, self.weld_long, -1.4 * MM), way, 1)[::-1]], way)
        lamp = self.metal.car.n["ring"]
        t = np.linspace(0, 2 * np.pi, 60, endpoint=False)
        hole = np.array(lamp["middle"]) + 0.098 * np.stack([np.cos(t), 0 * t, np.sin(t)], -1)
        hole = f.onto(self.metal.wing_front, hole, AHEAD)
        if inside is None:
            return f.press("wing_fr", self.metal.wing_front, way, outline, self.paint, holes=[hole], rows=self.rows("wing", "bonnet_side", "crease", "arches", "band"))
        n = self.metal.car.n["intake"]
        corners = f.cornered(n["points"], n["round"])
        intake = f.onto(self.metal.wing_front, np.c_[corners[:, 0], 0 * corners[:, 0] + 1.75, corners[:, 1]], AHEAD)
        made = f.press("wing_fr", self.metal.wing_front, way, outline, self.paint, holes=[hole, intake], rows=self.rows("wing", "ridge_fin", "corner", "bonnet_side", "crease", "arches", "band"), thin=True)
        return f.kit.join("wing_fr", [made, inside])

    def beside_fin(self, beside, press):
        """The inner sheet of the front fin, and what is left of the outer one's edge along the bonnet. `beside` runs from the
        nose back to the corner at the scuttle."""
        way = (-0.42, 0.30, 0.86)
        seam = self.seam_ridge
        see = flat((0, 0.5, 1))
        p, q = see(beside), see(seam)
        far = np.linalg.norm(p[:, None] - q[None], axis=-1)
        ahead = np.arange(len(p)) < len(p) // 2
        near = np.where(ahead, far.min(1), 9).argmin(), np.where(~ahead, far.min(1), 9).argmin()
        gap = beside[max(near[0] - 5, 0): near[1] + 6]
        inner = chain([gap, f.aside(self.skin, seam, 0.6 * OVER)], way)  # the ridge is too sharp to reach further over it
        made = f.press("inner", self.skin, way, inner, self.paint, lip=WELD, rows=self.rows("ridge_fin", "bonnet_side", "wall_fin"), thin=True)
        seam = unlooped(f.aside(self.skin, seam, 0.5 * MM), flat(press))  # `rim` would look for the metal beyond the ridge, where there is none
        return made, unlooped(self.joined(beside, near, seam[::-1], see), flat(press))

    @staticmethod
    def joined(line, near, detour, see):
        """`line` with the stretch between two of its places replaced by `detour`, cut where they cross."""
        a, rest = met(line[: near[0] + 8], detour, see)
        rest, b = met(rest, line[near[1] - 7:], see)
        return np.concatenate([a[:-1], rest, b[1:]])

    def panel_front(self):
        """The opening of the grille, whose frame lies on its edge, and under it the band with four slots."""
        line, skin, band = self.metal.lines, self.skin, self.metal.car.n["band"]
        ahead = lambda x, z: self.on(np.c_[x, 0 * x + 1.72, z], AHEAD)
        low = self.on([(0, 1.6, band["low"]), (0.45, 1.6, band["low"] + 2 * MM), line["arch_front"][-1]], AHEAD)
        lip = f.aside(skin, self.on(line["bonnet_front"], (0, 0.5, 1)), GAP / 2 + 1.8 * MM)  # as far from the bonnet as the wing beside it
        half = chain([low, f.aside(skin, self.weld_nose, -OVER_LIP), lip[lip[:, 0] < 0.54]], AHEAD, closed=False)
        half = half[half[:, 0] > 1e-4]
        whole = lambda half: np.concatenate([half, half[::-1] * [-1, 1, 1]])
        grille = whole(line["grille"][line["grille"][:, 0] > 1e-4])
        holes = [ahead(*wider(grille[:, [1, 0, 2]], -3 * MM)[:, 1:].T)]
        z0, z1, *slots = band["slots"]
        for x0, x1 in slots:
            slot = ahead(*f.cornered([(x0, z0), (x1, z0), (x1, z1), (x0, z1)], 7 * MM).T)
            holes += [slot, slot * [-1, 1, 1]]
        return f.press("panel_front", skin, AHEAD, whole(half), self.paint, holes=holes, rows=self.rows("band", "brow_front", even=True), even=True, hem=[12 * MM] + [6 * MM] * 5, lip=WELD)

    def behind_door(self, gap, low, by):
        """The edge of a wing beside its door, from above down to the sill's lower edge at `low`. The door turns off round its
        corner, the wing goes on straight, and from there down it is welded to the sill."""
        down = gap[gap[:, 2] > 0.45]
        foot = down[-1] + (down[-1] - down[-6]) / (down[-6, 2] - down[-1, 2]) * (down[-1, 2] - low)
        return f.aside(self.skin, self.on(np.concatenate([down, [foot]]), OUT), by)

    def bonnet(self):
        line = self.metal.lines
        way = (0, 0.6, 1)  # a little from ahead, where its front edge turns down
        sides = [self.on(one, (0, 0.5, 1)) for one in (line["bonnet_rear"][::-1], line["bonnet_side"], line["bonnet_front"])]
        half = chain([rim(self.skin, f.aside(self.skin, one, -GAP / 2), way, -1) for one in sides], way, closed=False, soft=6 * MM)
        half = half[half[:, 0] > 1e-4]
        outline = np.concatenate([half, half[::-1] * [-1, 1, 1]])
        slots = []
        for x in np.linspace(0.066, 0.262, 15):
            slot = f.cornered([(x - 3 * MM, 0.905), (x + 3 * MM, 0.905), (x + 3 * MM, 0.985), (x - 3 * MM, 0.985)], 2.9 * MM)
            slot = self.on(np.c_[slot, 0 * slot[:, 0] + 0.95], LID)
            slots += [slot, slot * [-1, 1, 1]]
        return f.press("bonnet", self.skin, way, outline, self.paint, holes=slots, even=True, rows=self.rows("bonnet_side", "ridge", even=True))

    def scuttle(self):
        line, hole = self.metal.lines, self.hole
        ahead = f.aside(self.skin, self.on(line["bonnet_rear"], COWL), -GAP / 2)
        low = hole[:np.argmax(hole[:, 0])]
        half = np.concatenate([self.weld_foot[::-1], self.weld_wing[1:], ahead])
        half = np.concatenate([low, half])
        half = half[half[:, 0] > 1e-4]
        weld = f.dense(self.weld_foot, 1.5 * MM)

        def ducks(places):
            """It dips under the foot of the pillar, as sheets do that are welded over each other. Both follow a tight bend
            there with their own dots, and level with each other they would come through in turns."""
            near = np.linalg.norm(np.stack([np.abs(places[..., 0]), places[..., 1], places[..., 2]], -1)[..., None, :] - weld, axis=-1).min(-1)
            return self.skin(places) + 0.7 * MM * (1 - s.smooth(near / (5 * MM)))
        # Pressed from further ahead than it is laid: seen from above, the foot of the pillar stands upright.
        return f.press("scuttle", ducks, (0, 0.9, 1), np.concatenate([half, half[::-1] * [-1, 1, 1]]), self.paint, even=True, lip=WELD, rows=self.rows("foot", even=True))

    def pillar_base(self):
        """Round the foot of the A-pillar, where wing and scuttle begin to turn up into it. It starts beside the door."""
        angle = np.radians(np.arange(-15, 80, 1.5))
        way, near, far = np.stack([np.cos(angle), np.sin(angle)], -1), 0 * angle + 0.02, 0 * angle + 0.30
        for _ in range(16):
            r = (near + far) / 2
            places = f.onto(self.metal.lower, np.c_[[0.60, 0.60] + way * r[:, None], 0 * r + 0.93], UP)
            outside = self.metal.house(places) > 5 * MM
            near, far = np.where(outside, near, r), np.where(outside, r, far)
        return self.on(places, UP)

    def pillar_head(self, rear=False):
        """The weld between a pillar and the roof, across the pillar just below its turn."""
        gutter, hole = (self.gutter[::-1], self.hole_rear) if rear else (self.gutter, self.hole)
        slope = self.metal.car.n["screen"]
        # The rear pillar is so wide that its weld runs level.
        rises = np.array([0, 1.0]) if rear else np.array(slope["top"]) - slope["foot"]
        a = gutter[: len(gutter) // 3]
        a = a[np.abs(a[:, 2] - 1.27).argmin()]
        b = hole[np.argmax(hole[:, 0]):]
        b = b[np.abs((b[:, 1] - a[1]) * rises[0] + (b[:, 2] - a[2]) * rises[1]).argmin()]
        return self.on([a, b], (1, -0.6 if rear else 0.6, 0.4))

    def side(self):
        """The A-pillar and the rail under the gutter are seen. Behind the doors the frame lies 30 mm deeper."""
        hole, foot, head = self.hole, f.aside(self.skin, self.weld_foot, 5 * MM), f.aside(self.skin, self.weld_head, -3 * OVER)
        front = hole[np.argmax(hole[:, 0]):]
        front = front[front[:, 2] <= head[-1, 2]]
        rear, along = self.weld_head_rear, self.gutter
        along = along[np.linalg.norm(along - head[0], axis=1).argmin(): np.linalg.norm(along - rear[0], axis=1).argmin() + 1]
        under = f.aside(self.skin, self.over_doors, -GAP / 2)
        under = under[np.linalg.norm(under - rear[0], axis=1).argmin(): np.linalg.norm(under - foot[0], axis=1).argmin()]
        way = (1, 0, 0.1)
        outline = chain([foot, front[1:-1], head[::-1], along[1:], under], way)
        seen = f.press("side_r", self.skin, way, outline, self.paint, lip=WELD, rows=self.rows("pillar", "foot"))
        deep = lambda places: self.skin(places + OUT * 30 * MM)  # the same metal, moved in towards the middle of the car
        frames = []
        for door in (self.door, self.door_rear):
            rim, inner = (f.onto(deep, wider(door, by), OUT) for by in (6 * MM, -26 * MM))
            frames.append(f.press("frame", deep, OUT, rim, self.paint, holes=[inner]))
        return f.kit.join("side_r", [seen, *frames])

    def door_front(self):
        return self.door_sheet("door_fr", self.door, "window_front", "wing", "crease", "belt", "dish_front")

    def door_back(self):
        return self.door_sheet("door_br", self.door_rear, "window_rear", "wing", "wing_rear", "crease", "belt", "dish_rear", "arches")

    def door_sheet(self, name, gap, window, *rows):
        """Skin and frame in one. A shallow groove runs round the window, except below, where the moulding lies."""
        outline = f.onto(self.skin, wider(gap, -GAP / 2), OUT)
        hole = self.on(self.metal.lines[window], OUT)
        off, rest, low = s.from_line(self.metal.lines[window][:, 1:]), s.from_line(gap[:, 1:]), hole[:, 2].min()

        def grooved(places):
            z, far = places[..., 2], self.skin(places)
            near = np.flatnonzero((places[..., 0] > 0) & (z > low))
            beside = off(places[near][:, 1:])
            near, beside = near[beside < GROOVE[0] + GROOVE[1]], beside[beside < GROOVE[0] + GROOVE[1]]
            wide = beside + rest(places[near][:, 1:])  # the frame. Beside the rear pillar it is too narrow for a groove
            deep = (1 - s.smooth(np.abs(beside - GROOVE[0]) / GROOVE[1])) * s.smooth((wide - 15 * MM) / (4 * MM))
            far[near] += GROOVE[2] * deep * s.smooth((z[near] - low - 0.02) / 0.03)
            return far
        lines = [f.onto(grooved, wider(hole, GROOVE[0] + by), OUT) for by in np.linspace(-1, 1, 9) * GROOVE[1]]
        lines = [np.roll(one, -int(one[:, 2].argmin()), 0) for one in lines]
        lines = [one[one[:, 2] > low + 0.02] for one in lines]
        return f.press(name, grooved, DOOR, outline, self.paint, holes=[hole], rows=self.rows(*rows) + lines)

    def roof(self):
        def head(hole, weld):
            """The edge under the rubber above the weld, from the middle outwards."""
            some = hole[hole[:, 2] > weld[-1, 2] + 3 * MM]
            some = some[np.argsort(some[:, 0])]
            return some[some[:, 0] > 1e-4]
        front, rear = self.weld_head, self.weld_head_rear
        start, end = (np.linalg.norm(self.gutter - one[0], axis=1).argmin() for one in (front, rear))
        half = np.concatenate([head(self.hole, front), front[::-1], self.gutter[start + 1: end], rear, head(self.hole_rear, rear)[::-1]])
        return f.press("roof", self.skin, UP, np.concatenate([half, half[::-1] * [-1, 1, 1]]), self.paint, even=True, lip=WELD, rows=self.rows("brow", "roof", "brow_rear", even=True))

    def flange(self):
        """The rain gutter: along the doors the metal rises in a small hollow curve to the bright strip that is clipped on it."""
        rise = [(12, -0.4), (10, 0.05), (8, 0.35), (6, 0.8), (4, 1.6), (2.4, 2.7), (1.2, 3.4), (-4, 3.4), (-4, -1), (12, -1)]
        line = f.lay(self.metal.house, self.metal.lines["gutter"], OUT, 0.012)
        return f.roll("gutter_r", line, self.metal.house, np.array(rise) * MM, self.paint)

    # --- The rear --------------------------------------------------------------------------------------

    def wing_back(self, flap=False):
        """With the rear pillar and the outer half of the fin. Only the right one has the hole of the flap."""
        line, on = self.metal.lines, self.on
        way = (1, -0.6, 0.5)
        head = f.aside(self.skin, self.weld_head_rear, 3 * OVER)
        pillar = self.under[::-1]
        pillar = pillar[np.linalg.norm(pillar - head[0], axis=1).argmin():]
        front = self.behind_door(np.concatenate([pillar, self.gap_rear[1:]]), line["arch_rear"][0, 2], GAP / 2)
        low = np.concatenate([line["arch_rear"], line["wing_low_rear"][1:]])
        low = low[low[:, 1] > -2.0]
        seam = self.seam_fin
        tail = self.seam_tail[::-1]
        tail = rim(self.skin, tail[tail[:, 2] < seam[-1, 2] - 1e-4], way, 1)
        lid = f.aside(self.skin, on(line["boot_side"], (0, -0.6, 1)), -GAP / 2)
        lid = lid[lid[:, 1] > seam[0, 1] - 0.012]
        hole = self.hole_rear
        side = hole[np.argmax(hole[:, 0]):]
        side = side[side[:, 2] <= head[-1, 2]]
        outline = chain([front, on([front[-1], line["arch_rear"][0]], OUT), on(low, OUT), on([low[-1], line["wing_end"][-1] * [1, 1, 0] + [0, 0, FOOT], tail[0]], (1, -1, 0)), tail, seam[::-1], lid[::-1], self.seam_deck[::-1], side[1:], head[::-1]], way)
        holes = [f.onto(self.skin, wider(on(line["flap"], OUT), 1.5 * MM), OUT)] if flap else []
        rows = self.rows("pillar_rear", "wing_rear", "crease", "arches", "belt", "boot_side", "wing_end", "fin")
        outer = f.press("wing_br", self.metal.wing_skin, way, outline, self.paint, holes=holes, rows=rows)
        beside = f.aside(self.skin, on(line["boot_side"], (0, -0.6, 1)), -GAP / 2)
        beside = beside[beside[:, 1] < seam[0, 1] + 0.012]
        up = self.seam_tail[::-1]
        up = up[up[:, 2] > seam[-1, 2] + 1e-4]
        under = f.aside(self.skin, seam, -OVER_LIP)
        inner = f.press("inner", self.metal.boot_skin, (-0.3, -0.6, 0.75), chain([under, up, beside[::-1]], (-0.3, -0.6, 0.75)), self.paint, lip=WELD, rows=self.rows("boot_side", "fin", "wall"))
        return f.kit.join("wing_br", [outer, inner])

    def deck(self):
        """Between rear screen and lid."""
        low = self.hole_rear[: np.argmax(self.hole_rear[:, 0])]
        behind = f.aside(self.skin, self.on(self.metal.lines["boot_front"], UP), GAP / 2)
        half = np.concatenate([low, f.aside(self.skin, self.seam_deck, -OVER), behind])
        half = half[half[:, 0] > 1e-4]
        return f.press("deck", self.skin, (0, -0.4, 1), np.concatenate([half, half[::-1] * [-1, 1, 1]]), self.paint, even=True, lip=WELD)

    def boot(self):
        line, skin, way = self.metal.lines, self.metal.boot_skin, (0, -0.6, 1)
        sides = [f.lay(skin, line["boot_front"][::-1], UP), *(f.lay(skin, line[one], way) for one in ("boot_side", "boot_rear"))]
        half = chain([rim(skin, f.aside(skin, one, GAP / 2), way, 1) for one in sides], way, closed=False, soft=6 * MM)
        half = half[half[:, 0] > 1e-4]
        return f.press("boot", skin, way, np.concatenate([half, half[::-1] * [-1, 1, 1]]), self.paint, even=True, rows=self.rows("boot_side", "knee", "field", even=True))

    def panel_rear(self):
        skin, way = self.metal.panel_skin, (0, -1, 0)
        top = self.metal.lines["boot_rear"]
        top = np.concatenate([top[:1] + [6 * MM, 0, 0], top])  # a little past the seam, where both are cut
        top = f.aside(skin, f.lay(skin, top, way), -GAP / 2)
        side = f.aside(skin, self.seam_tail, -OVER)
        low = f.lay(skin, [side[-1], (0, -2.1, side[-1, 2])], way)
        half = chain([top[::-1], side, low[1:]], way, closed=False)
        half = half[half[:, 0] > 1e-4]
        return f.press("panel_rear", skin, way, np.concatenate([half, half[::-1] * [-1, 1, 1]]), self.paint, even=True, rows=self.rows("panel", "knee", even=True))

    def flap(self):
        return f.press("flap", self.skin, OUT, f.onto(self.skin, wider(self.on(self.metal.lines["flap"], OUT), -1.5 * MM), OUT), self.paint, hem=8 * MM, rows=self.rows("wing_rear"))

    def sill(self):
        line, way = self.metal.lines, (1, 0, -0.1)
        ahead, rear = self.gap_front, self.gap_rear
        # The doors turn up at their corners, the sill runs straight on under them to the wings.
        ahead, rear = ahead[(ahead[:, 2] < 0.41) & (ahead[:, 1] < 0.61)], rear[(rear[:, 2] < 0.41) & (rear[:, 1] > -0.77)]
        top = np.concatenate([ahead, rear[::-1][1:]])
        on_by = lambda a, b: a + (a - b) / np.linalg.norm(a - b) * 0.08
        top = np.concatenate([[on_by(top[0], top[8])], top, [on_by(top[-1], top[-9])]])
        top = f.aside(self.skin, self.on(top, OUT), -3 * MM)
        front = self.behind_door(self.gap_front, line["arch_front"][0, 2], -GAP / 2)
        back = self.behind_door(self.gap_rear, line["arch_rear"][0, 2], GAP / 2)
        front, back = (one[one[:, 2] < 0.45] for one in (front, back))
        low = self.on(line["sill_low"], OUT)
        low = low[(low[:, 1] < front[-1, 1] - 2 * MM) & (low[:, 1] > back[-1, 1] + 2 * MM)]
        # Its folds are deep: above they reach the frame behind the doors, below the floor.
        return f.press("sill_r", self.skin, way, chain([top, back, low[::-1], front[::-1]], way), self.paint, hem=30 * MM)

    def glass(self, paints):
        line = self.metal.lines["screen"]
        whole = self.hole
        n = self.metal.car.n["screen"]
        up = (0, n["top"][0] - n["foot"][0], n["top"][1] - n["foot"][1])
        whole = np.concatenate([whole, (whole * [-1, 1, 1])[::-1]])
        return f.pane("glass_front", whole, paints["pane"], bend=up, way=(0, 1, 0.4))


def make(paints, metal=None, names=()):
    sheets = Sheets(metal or s.Metal(), paints)
    out = []
    for name, one, both in (("wing_fr", sheets.wing, True), ("bonnet", sheets.bonnet, False), ("scuttle", sheets.scuttle, False),
                            ("side_r", sheets.side, True), ("door_fr", sheets.door_front, True), ("roof", sheets.roof, False),
                            ("door_br", sheets.door_back, True), ("deck", sheets.deck, False), ("boot", sheets.boot, False),
                            ("panel_rear", sheets.panel_rear, False), ("panel_front", sheets.panel_front, False), ("sill_r", sheets.sill, True), ("gutter_r", sheets.flange, True)):
        if names and name not in names:
            continue
        try:
            made = one()
        except f.Cannot as why:
            print("CANNOT", why)
            continue
        if made is None:  # a sister car without that sheet
            continue
        out += [made, f.mirrored(made)] if both else [made]
    if not names or "wing_br" in names:
        plain = sheets.wing_back()
        left = f.mirrored(plain)
        f.kit.bpy.data.objects.remove(plain)
        out += [sheets.wing_back(flap=True), left]
    if not names or "flap" in names:
        out.append(sheets.flap())
    if "glass_front" in names:
        out.append(sheets.glass(paints))
    return out
