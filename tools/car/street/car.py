"""What the street cars have in common: a list of lines (see saloon.py) becomes a car.

    blender -b --factory-startup -P tools/car/street/<name>.py -- <folder> [look] [rough]

writes <folder>/car.gltf for the game, or with `draft` nothing, which is faster. `look` also renders it from a few sides into captures/street/, `rough` leaves it in clay.

Names in the file: `body` and `body_glass` as others see it, `wheel` with the hubs wheel_fl _fr _bl _br, `snow` for one that stands,
`far` for all of it from afar, `driver` and `riders` for who sits inside.
"""
import json
import math
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "blender"))
import street as st  # noqa: E402
from street import Bag, Flat, Wrap, about, arc, block, curve, deeper, face_of, facing, fillet, inset, lift, meet, onto, plank, sheet, unit  # noqa: E402

TOP = Flat((0, 0, 1))


class Car:
    """`p` are the lines: see saloon.py for what each means."""

    def __init__(self, name, p):
        self.name, self.p = name, p
        self.wrap = Wrap(p["nose"], p["tail"], p["half"], p.get("corner", 0.42), p.get("corner_front"), p.get("corner_back"))
        self._surfaces()
        self._lines()

    # --- Surfaces: each calm, and given by a few places

    def _surfaces(self):
        p = self.p
        half, plan, side = p["half"], curve(*p["plan"]), curve(*p["section"])
        swell, arch = p.get("swell", 0.012), p["arch"]
        line = curve(*p["crease"]) if "crease" in p else None

        def flank(y, z):
            out = half + plan(y) + side(z)
            for at in p["axles"]:  # the metal stands out a little round each wheel
                out = out + swell * (1 - st.step((np.hypot(y - at, z - p["r"]) - arch) / 0.26)) * (z > p["r"] - 0.3)
            if line is not None:  # one pressed line from lamp to lamp: below it the metal steps in
                off = line(y) - z
                out = out - p.get("step", 0.008) * st.step(off / 0.09) * (1 - st.step(off / 0.42))
            return out
        nose, tail = curve(*p["nose_line"]), curve(*p["tail_line"])
        nb, tb = p.get("nose_bow", (0.10, 0.24)), p.get("tail_bow", (0.07, 0.16))
        top, crown = curve(*p["bonnet"]), p.get("crown", 0.055)
        self.flank = face_of("x", flank)
        front = face_of("y", lambda x, z: nose(z) - nb[0] * x ** 2 - nb[1] * x ** 4)
        back = face_of("y", lambda x, z: tail(z) + tb[0] * x ** 2 + tb[1] * x ** 4, -1)
        over = face_of("z", lambda x, y: top(y) - crown * x ** 2 - 0.03 * x ** 4)
        under = lambda q: p.get("under", 0.16) - q[..., 2]
        belly = meet(meet(front, self.flank, r=p.get("nose_r", 0.16)), back, r=p.get("tail_r", 0.11))
        belly = meet(meet(belly, over, r=p.get("shoulder", 0.055)), under, r=0.03)
        base, lean, bow = curve(*p["cabin"]), p["lean"], p.get("bow", 0.10)
        foot = p["foot"]
        self.pane = face_of("x", lambda y, z: base(y) - lean * (z - foot) - bow * np.clip(z - foot, 0, 9) ** 2 - p.get("tucks", 7.0) * np.clip(foot - z, 0, 9) ** 2)  # below its foot it draws in, so that it ends inside the belly
        roof, rc = curve(*p["roof"]), p.get("roof_crown", 0.05)
        self.roof = face_of("z", lambda x, y: roof(y) - rc * x ** 2 - 0.05 * x ** 4)
        ws, rs = curve(*p["screen"]), curve(*p["rear_screen"])
        sb, rb = p.get("screen_bow", 0.15), p.get("rear_bow", 0.10)
        self.screen = face_of("y", lambda x, z: ws(z) - sb * x ** 2)
        self.rear = face_of("y", lambda x, z: rs(z) + rb * x ** 2, -1)
        cabin = meet(meet(self.pane, self.screen, r=0.045), self.rear, r=p.get("rear_r", 0.06))
        cabin = meet(cabin, self.roof, r=p.get("roof_r", 0.085))
        above = cabin
        cabin = lambda q: np.maximum(above(q), foot - 0.10 - 0.30 * st.step((np.abs(q[..., 0]) - 0.60) / 0.12) - q[..., 2])  # its floor: deep inside at the doors, as a cut within reach of the fillet is a ragged line there
        self.skin = fillet(belly, cabin, r=p.get("join", 0.022))
        self.belly, self.cabin = belly, cabin

    # --- Lines that sheets share

    def ridge(self, us, low, high, want=45.0):
        """Where the metal turns from the side to the top, for places u round the car: between the heights `low` and `high`."""
        us = np.atleast_1d(np.asarray(us, float))
        at, way = self.wrap.place(np.stack([us, 0 * us + (low + high) / 2], 1))
        a = math.radians(want)
        aim = way * math.cos(a) + st.Z * math.sin(a)
        over = st.Z * math.cos(a) - way * math.sin(a)
        best, wide = np.zeros(len(us)), 0.7
        for _ in range(4):
            shift = np.linspace(-wide, wide, 61)
            start = at[:, None] - way[:, None] * 0.25 + over[:, None] * (best[:, None] + shift)[..., None] + aim[:, None] * 0.9
            flat = start.reshape(-1, 3)
            aims = np.repeat(aim, len(shift), 0)
            places = flat.copy()
            for _ in range(40):
                far = self.skin(places)
                places = places - aims * np.clip(far, -0.05, 0.25)[:, None] * 0.9
            good = np.abs(self.skin(places)) < 1e-3
            good &= (places[:, 2] > low) & (places[:, 2] < high)
            score = np.where(good, np.sum(places * aims, 1), -9).reshape(len(us), -1)
            score = score - np.sum(at * aim, 1)[:, None] - np.abs(shift) * 1e-7
            pick = score.argmax(1)
            best = best + shift[pick]
            found = places.reshape(len(us), -1, 3)[np.arange(len(us)), pick]
            wide /= 9
        return found

    def crossing(self, a, b, zs, guess):
        """Where two large surfaces would meet, laid back on the metal: the line of a pillar."""
        q = np.array([[*guess, z] for z in zs], float)
        for _ in range(60):
            fa, fb = a(q), b(q)
            na, nb = facing(a, q), facing(b, q)
            q = q - 0.7 * (fa[:, None] * na + fb[:, None] * nb) * [1, 1, 0]
        aim = unit(facing(a, q) + facing(b, q))
        return onto(self.skin, q, aim, limit=0.2)

    def _lines(self):
        p, w = self.p, self.wrap
        s = lambda y: w.s(y, 0)[0]
        fy = p["fender_back"]  # where the shoulder of the wing runs into the pillar
        front = np.concatenate([np.linspace(0, w.ends[0], 8), np.linspace(w.ends[0], w.ends[1], 14)[1:], np.linspace(w.ends[1], s(fy), 12)[1:]])
        self.front_edge = self.ridge(front, p["foot"] - 0.42, p["foot"] + 0.03)
        self.front_edge[0, 0] = 0
        zs = np.linspace(*p["pillar"], 8)
        self.pillar = self.crossing(self.pane, self.screen, zs, (0.65, 0.7))
        ry = np.linspace(self.pillar[-1, 1] - 0.10, p["roof_back"], 16)
        self.roof_edge = self.ridge([s(y) for y in ry], p["foot"] + 0.28, 3.0)
        zs = np.linspace(*p["rear_pillar"], 8)
        self.rear_pillar = self.crossing(self.pane, self.rear, zs, (0.6, p["roof_back"] - 0.3))[::-1]
        if p["deck"]:
            us = np.concatenate([np.linspace(s(p["deck_front"]), w.ends[2], 6)[:-1], np.linspace(w.ends[2], w.ends[3], 14), np.linspace(w.ends[3], w.ends[4], 7)[1:]])
            self.deck_edge = self.ridge(us, p["foot"] - 0.2, p["foot"] + 0.12)
            self.deck_edge[-1, 0] = 0
        # All of it from the middle of the nose to the tail, as the side sees it.
        self.upper = [self.front_edge, self.pillar, self.roof_edge, self.rear_pillar] + ([self.deck_edge] if p["deck"] else [])

        # Lines that run from one surface over to another, so that every chart sees the same one.
        self.front_edge = np.concatenate([self.front_edge, self.bridge(self.front_edge[-1], self.pillar[0])])
        if p["deck"]:
            self.deck_edge = np.concatenate([self.bridge(self.rear_pillar[-1], self.deck_edge[0]), self.deck_edge])
        if "crease" in p:
            line = curve(*p["crease"])
            self.rows = [[w.s(y, float(line(y)) - by) for y in np.linspace(p["axles"][0] + 0.45, p["axles"][1] - 0.5, 20)] for by in (-0.030, 0.0, 0.022, 0.045, 0.068, 0.092)]
        else:
            self.rows = []
        self.rows += self.waist([s(y) for y in np.linspace(p["fender_back"] - 0.12, self.rear_pillar[-1, 1] + 0.16 if p["deck"] else w.back + 0.02, 24)])
        self.gate_rows = [] if p["deck"] else self.waist(np.linspace(w.b(p["gate"][-1][0], 0)[0], w.ends[4], 12))

    def waist(self, us):
        """Rows along the fold where the cabin stands on the belly."""
        us = np.asarray(us, float)
        low, high = np.full(len(us), self.p["foot"] - 0.12), np.full(len(us), self.p["foot"] + 0.16)
        for _ in range(14):
            z = (low + high) / 2
            at = lift(self.skin, self.wrap, np.stack([us, z], 1))
            below = self.belly(at) < self.cabin(at)
            low, high = np.where(below, z, low), np.where(below, high, z)
        return [np.stack([us, z + by], 1) for by in (-0.045, -0.015, 0.015, 0.045)]

    def soft(self, points, r):
        """Rounded corners, but not in the middle of the car, where the other half goes on."""
        points = np.asarray(points, float)
        return st.soft(points, np.where((np.abs(points[:, 0]) < 1e-6) | (np.abs(points[:, 0] - self.wrap.ends[4]) < 1e-6), 0, r))

    def bridge(self, a, b):
        t = np.linspace(0, 1, 7)[1:-1, None]
        return onto(self.skin, a + (b - a) * t, unit([1, 0, 1]), limit=0.2)

    def up(self, line, seen=None):
        return self.wrap.flat(line, seen)

    # --- The sheets

    def shell(self, fine=True):
        """Everything painted, and the glass, on the right half."""
        bag, p, w, f = Bag(), self.p, self.wrap, self.skin
        S = lambda *pts: [w.s(*q) for q in pts]
        F = lambda *pts: [w.f(*q) for q in pts]
        B = lambda *pts: [w.b(*q) for q in pts]
        turn = p.get("turn", 13.0)  # a square car has tighter folds, and would be made of twice as many triangles
        cut = lambda outline, stuff, holes=(), chart=w, **how: sheet(bag, f, chart, outline, stuff, holes, fine=fine, turn=turn, **how)
        (fa, ra), r, R = p["axles"], p["r"], p["arch"]
        sill, skirt = p["sill"], p["under"] + 0.012
        low = lambda z: math.degrees(math.asin(np.clip((r - z) / R, -1, 1)))  # where the arch meets a height, below its middle
        n = 46 if fine else 9
        foot = low(sill)
        seam_f, seam_r = p["seam_front"], p["seam_rear"]  # degrees on the arches where the bumpers begin
        belt = curve(*p["belt"])

        # Where the sides open: doors, and the black band with the windows above them.
        d1, d2, d3 = p["door_front"], p["door_mid"], p["door_rear"]  # lines from the belt down: places (y, z)
        band = p["band"]  # the corners of the window band from its lower front one over the roof to the lower rear one
        belt_back = [(y, float(belt(y))) for y in np.linspace(band[-1][0], band[0][0], 9)]
        between = lambda a, b: [(y, float(belt(y))) for y in np.linspace(a, b, 6)[1:-1]]
        top_f, top_m, top_r = ((line[0][0], float(belt(line[0][0]))) for line in (d1, d2, d3))
        open_ = self.soft(S(*band), p.get("band_r", 0.02))
        rear_part = [q for q in belt_back if q[0] < top_r[0] - 0.01]
        opening = [*open_, *S(*rear_part[1:], top_r, *d3[1:], (d3[-1][0], p["door_low"]), (d1[-1][0], p["door_low"]), *d1[:0:-1], top_f)]
        # The side: wings, pillars, edge of the roof and sill in one.
        rear_end = self._rear_end(B, S)
        seam = [q[1] for q in rear_end]
        fx, rx = (fa, r), (ra, r)
        front_join = self.front_edge[np.argmin(np.abs(self.front_edge[:, 1] - p["bumper_top_y"])):]
        side = [*S(*arc(fx, R, seam_f, 180 + foot, n)), *S(*arc(rx, R, -foot, 180 - seam_r, n)), *rear_end,
            *self.up(self.rear_pillar if p["deck"] else np.zeros((0, 3)))[::-1], *self.up(self.roof_edge)[::-1], *self.up(self.pillar)[::-1], *self.up(front_join)[::-1]]
        cut(side, "paint", [opening, self.soft(p["tail_lamp"](w), p.get("tail_lamp_r", 0.012))], rows=self.rows)
        # Doors
        bottom = p["door_low"]
        cut([*S(top_f, *between(top_f[0], top_m[0]), top_m, *d2[1:], (d2[-1][0], bottom), (d1[-1][0], bottom), *d1[:0:-1])], "paint", rows=self.rows)
        for a, b in zip([d2, *p.get("more_doors", ())], [*p.get("more_doors", ()), d3]):  # a long car has more than two sheets on its side
            top_a, top_b = ((line[0][0], float(belt(line[0][0]))) for line in (a, b))
            cut([*S(top_a, *between(top_a[0], top_b[0]), top_b, *b[1:], (b[-1][0], bottom), (a[-1][0], bottom), *a[:0:-1])], "paint", rows=self.rows)
        # The band and its glass
        bandline = [*open_, *S(*[q for q in belt_back[1:-1]])]
        panes = [self.soft(S(*one), p.get("pane_r", 0.022)) for one in p["panes"]]
        blind = p.get("blind", ())
        cut(bandline, p.get("band_stuff", "black"), [one for i, one in enumerate(panes) if i not in blind], hem=[0.012] + [0.010] * (len(panes) - len(blind)), cell=0.2, back="black")
        for i, one in enumerate(panes):
            if i not in blind:
                sheet(bag, deeper(f, 0.0035), w, one, p.get("pane_stuff", "glass"), gap=0, hem=0, cell=0.16, glass=fine, fine=fine)
            elif fine:  # metal where others have a window
                sheet(bag, deeper(f, -0.005), w, one, "paint", gap=0, hem=0.008, cell=0.16)
        # Front: bumper with lamp and openings
        front_top = self.front_edge[: len(self.front_edge) - len(front_join) + 1]
        lamp = self.soft(self.tuck(p["lamp"](w)), p.get("lamp_r", 0.012))
        self.planks = [(self.tuck(one), *rest) for one, *rest in p["lamp_planks"](w)]
        bumper = [(0, sill), *self.up(front_top), *S(*arc(fx, R, seam_f, -foot, n // 2))]
        mouths = [self.soft(one(w), 0.014) for one in p["mouths"]]
        cut(bumper, p.get("bumper", "paint"), [lamp, *mouths], hem=[0.016, 0.02] + [0.06] * len(mouths), back="black")
        planks = [(plank(lambda *q: q, one, 0.004 if fine else 0), what, *far) for one, what, *far in self.planks]
        if fine:
            always = p.get("one_face")  # a make of its own, with the same lamps and grille on every car
            st.lamp(bag, f, w, lamp, planks if always else [one for one in planks if one[1] not in ("led_side", "led_head")])
            for i in range(0 if always else 3):
                with st.picked("lamp", i):
                    st.light_up(bag, f, w, self.lamp_pick(i))
        else:
            st.lamp(bag, f, w, lamp, [one for one in planks if one[1].startswith("led_")][:4], fine=False)
        for one in mouths:
            sheet(bag, deeper(f, 0.055 if fine else 0.0), w, one, "dark", gap=0, hem=0, cell=0.2, fine=fine)
        if fine:
            raw = [one(w) for one in p["mouths"]]
            tall = max(range(len(raw)), key=lambda k: np.ptp(np.asarray(raw[k], float)[:, 1]))
            fence = [(one, "alloy_dark", 0.012) for k, mouth in enumerate(raw) for one in (st.boards(mouth, 9, 0.5, True) if k == tall else st.boards(mouth, 1, 0.35))]
            wide = [(one, "alloy", 0.008) for mouth in raw for one in st.boards(mouth, 1, 0.30)]
            for i, those in enumerate((p["slats"](w),) if always else (p["slats"](w), fence, wide)):
                with st.picked("grille", None if always else i):
                    for one, what, far in those:
                        sheet(bag, deeper(f, far), w, one, what, gap=0, hem=0.03, cell=0.12, turn=14)
        # Bonnet, what lies under the windscreen, and the roof
        edge = self.front_edge
        back = p["bonnet_back"]
        k = np.argmin(np.abs(edge[:, 1] - back(edge[:, 0])) + 9 * (edge[:, 1] < p["fender_back"] - 1e-6))
        behind = self.behind_bonnet(edge[k])
        cut([*TOP.flat(edge[: k + 1]), *behind[1:]], "paint", chart=TOP)
        base = self.pillar[0]
        foot_line = self._foot_of_screen(base[0])
        cut([*behind[::-1], *TOP.flat(edge[k + 1:]), *TOP.flat(foot_line)], "plastic", chart=TOP, cell=0.2)
        slant = Flat(unit(np.array([0, *p.get("screen_way", (0.55, 0.84))])), start=p.get("slant_start", 2.5))
        head = self._head_of_screen(self.pillar[-1], self.roof_edge[0])
        glass = [*slant.flat(foot_line[::-1]), *slant.flat(self.pillar[1:]), *slant.flat(head[1:])]
        self._screen(bag, slant, glass, fine, p.get("frit", 0.035), low=0.05)
        roof_back = self._back_of_roof()
        panel = [*TOP.flat(head[::-1]), *TOP.flat(self.roof_edge[1:]), *TOP.flat(roof_back[1:])]
        cut(panel, p.get("roof_stuff", "paint"), chart=TOP, hem=0.010, gap=0.006)
        self._tail(bag, cut, fine, B, S, roof_back)
        # The black strip along the ground
        strip = lambda *line: cut(line, "plastic", hem=0.012, cell=0.2)
        strip((0, skirt), (0, sill), *S(*arc(fx, R, -foot, -low(skirt), 4)))
        strip(*S(*arc(fx, R, 180 + foot, 180 + low(skirt), 4)), *S(*arc(rx, R, -low(skirt), -foot, 4)))
        strip(*S(*arc(rx, R, 180 + foot, 180 + low(skirt), 4)), (w.ends[4], skirt), (w.ends[4], sill))
        if p.get("cladding"):
            self._cladding(bag, fine)
        return bag

    def tuck(self, points):
        """Places of the headlamp, moved down where its glass would reach over the edge of the bonnet."""
        points = np.asarray(points, float)
        glass = np.asarray(self.p["lamp"](self.wrap), float)
        edge = self.wrap.flat(self.front_edge)
        edge = edge[np.argsort(edge[:, 0])]
        u = np.linspace(glass[:, 0].min(), glass[:, 0].max(), 60)
        top = np.array([st.between(glass, a - 1e-4, a + 1e-4)[:, 1].max() if 0 < i < 59 else -9 for i, a in enumerate(u)])
        over = np.maximum(top - np.interp(u, edge[:, 0], edge[:, 1]) + 0.016, 0)
        over[0], over[-1] = over[1], over[-2]
        return points - np.stack([0 * points[:, 0], np.interp(points[:, 0], u, over)], 1)

    def lamp_pick(self, which):
        """What shines ahead: one long plank over three blocks, a plank in three pieces over one wide block, or a short plank over two blocks."""
        all_ = self.planks
        side, heads = [one for one in all_ if one[1] == "led_side"][0], [one for one in all_ if one[1] == "led_head"]
        board = np.asarray(side[0], float)
        a, b = board[:, 0].min(), board[:, 0].max()
        h = [np.asarray(one[0], float) for one in heads]
        far = heads[0][2:]
        if which == 0:
            lines = [(board, *side[1:]), *[(one, "led_head", *far) for one in h]]
        elif which == 1:
            lines = [(st.between(board, a + (b - a) * t, a + (b - a) * (t + 0.28)), *side[1:]) for t in (0.0, 0.36, 0.72)] + [(np.array([h[0][0], h[-1][1], h[-1][2], h[0][3]]), "led_head", *far)]
        else:
            mid = (h[len(h) // 2][[0, 3]] + h[len(h) // 2][[1, 2]]) / 2
            gap = np.array([0.008, 0])
            lines = [(st.between(board, a + (b - a) * 0.42, b), *side[1:]), (np.array([h[0][0], mid[0] - gap, mid[1] - gap, h[0][3]]), "led_head", *far), (np.array([mid[0] + gap, h[-1][1], h[-1][2], mid[1] + gap]), "led_head", *far)]
        return [(plank(lambda *q: q, one, 0.003), *rest) for one, *rest in lines]

    def behind_bonnet(self, corner):
        """Its rear edge from above, from the corner to the middle."""
        back, x = self.p["bonnet_back"], np.linspace(corner[0], 0, 10)
        return [(a, float(back(a) + (corner[1] - back(corner[0])) * (a / corner[0]) ** 5)) for a in x]

    def _foot_of_screen(self, wide):
        """The lower edge of the windscreen, from the pillar to the middle."""
        z = self.p["pillar"][0]
        x = np.linspace(wide, 0, 8)
        start = np.stack([x, 0 * x + 1.6, 0 * x + z], 1)
        line = lift_from(self.skin, start, (0, -1, 0))
        line[0], line[-1, 0] = self.pillar[0], 0
        return line

    def _head_of_screen(self, corner, next_):
        x = np.linspace(1, 0, 9) ** 0.8
        x = x * corner[0]
        # Where the roof and the screen would meet: the joint lies there.
        q = np.stack([x, 0 * x + corner[1], 0 * x + corner[2]], 1)
        for _ in range(60):
            fa, fb = self.screen(q), self.roof(q)
            q = q - 0.7 * (fa[:, None] * facing(self.screen, q) + fb[:, None] * facing(self.roof, q)) * [0, 1, 1]
        line = onto(self.skin, q, unit(facing(self.screen, q) + facing(self.roof, q)), limit=0.25)
        join = np.linspace(1, 0, 9)[:, None] ** 3
        line = onto(self.skin, line * (1 - join) + corner * join, unit(facing(self.skin, line)), limit=0.1)
        line[0], line[-1, 0] = corner, 0
        return np.concatenate([next_[None], line]) if np.linalg.norm(next_ - corner) > 0.02 else line

    def _back_of_roof(self):
        """The rear edge of the roof, from its side to the middle."""
        corner = self.roof_edge[-1]
        x = corner[0] * (1 - np.linspace(0, 1, 14) ** 1.7)
        q = np.stack([x, 0 * x + corner[1], 0 * x + corner[2]], 1)
        for _ in range(60):
            fa, fb = self.rear(q), self.roof(q)
            q = q - 0.7 * (fa[:, None] * facing(self.rear, q) + fb[:, None] * facing(self.roof, q)) * [0, 1, 1]
        line = onto(self.skin, q, unit(facing(self.rear, q) + facing(self.roof, q)), limit=0.25)
        join = np.linspace(1, 0, 14)[:, None] ** 4
        line = onto(self.skin, line * (1 - join) + corner * join, unit(facing(self.skin, line)), limit=0.1)
        line[0], line[-1, 0] = corner, 0
        return line

    def _screen(self, bag, chart, outline, fine, frit, low=0.0, stuff="glass"):
        """A screen: glass with a black printed rim."""
        outline = np.asarray(outline)
        if not fine:
            sheet(bag, self.skin, chart, outline, stuff, fine=False, cell=0.14)
            return
        clean = clear_rim(outline, frit, low)
        sheet(bag, deeper(self.skin, 0.003), chart, outline, "black", [clean], gap=0.006, hem=[0.012, 0.0], cell=0.2, turn=12)
        sheet(bag, deeper(self.skin, 0.0035), chart, clean, stuff, gap=0, hem=0, cell=0.14, turn=10, glass=True)

    def _rear_end(self, B, S):
        p = self.p
        gate = p["gate"]  # the side edge of the boot lid or tailgate, from below upwards: places (x, z)
        seam = B(*gate)
        if p["deck"]:
            k = np.argmin(np.abs(self.deck_edge[:, 0] - gate[-1][0]) + 9 * (self.deck_edge[:, 1] > p["tail"] + 0.25))
            return [*seam[:-1], *self.up(self.deck_edge[: k + 1])[::-1]]
        return [*seam, *self.up(self.rear_pillar[:0])]

    def _tail(self, bag, cut, fine, B, S, roof_back):
        p, w, f = self.p, self.wrap, self.skin
        gate = p["gate"]
        middle = w.ends[4]
        lamp = self.soft(p["tail_lamp"](w), p.get("tail_lamp_r", 0.012))
        planks = [(plank(lambda *q: q, one, 0.004 if fine else 0), what, *far) for one, what, *far in p["tail_planks"](w)]
        dips = [self.soft(one(w), 0.012) for one in p.get("gate_dips", ())]
        if p["deck"]:
            k = np.argmin(np.abs(self.deck_edge[:, 0] - gate[-1][0]) + 9 * (self.deck_edge[:, 1] > p["tail"] + 0.25))
            # The lid, above and behind
            slant = Flat(unit(np.array([0, *p.get("rear_way", (-0.5, 0.87))])), start=p.get("slant_start", 2.5))
            rp = self.rear_pillar  # from above downwards
            foot = self._foot_of_rear(rp[-1])
            glass = [*slant.flat(roof_back[::-1]), *slant.flat(rp), *slant.flat(foot[1:])]
            self._screen(bag, slant, glass, fine, p.get("frit", 0.035), stuff=p.get("rear_stuff", "glass"))
            lid = [*TOP.flat(foot[::-1]), *TOP.flat(self.deck_edge)]
            cut(lid, "paint", chart=TOP)
            cut([*B(*gate[:-1]), *self.up(self.deck_edge[k:]), (middle, gate[0][1])], "paint", dips)
        else:
            glass = self.soft(p["gate_glass"](w), 0.03)
            outline = [*B(*gate), *self.up(roof_back), (middle, gate[0][1])]
            cut(outline, "paint", [*([] if p.get("gate_blind") else [glass]), *dips], rows=self.gate_rows)
            if not p.get("gate_blind"):
                self._screen(bag, w, glass, fine, p.get("frit", 0.03), stuff=p.get("rear_stuff", "glass"))
            elif fine:
                sheet(bag, deeper(f, -0.006), w, glass, "paint", gap=0, hem=0.01, cell=0.16)
        for one in dips:
            sheet(bag, deeper(f, 0.022 if fine else 0.0), w, one, "black", gap=0, hem=0, cell=0.2, fine=fine)
        st.lamp(bag, f, w, lamp, planks, glass="red", fine=fine)
        # The rear bumper
        ra, r, R = p["axles"][1], p["r"], p["arch"]
        foot = math.degrees(math.asin(np.clip((r - p["sill"]) / R, -1, 1)))
        seam = arc((ra, r), R, 180 - p["seam_rear"], 180 + foot, 15 if fine else 5)
        cut([*S(*seam), (middle, p["sill"]), (middle, gate[0][1]), *B(gate[0])], p.get("bumper_back", "paint"), [self.soft(one(w), 0.014) for one in p.get("tail_mouths", ())], back="black")
        for one in p.get("tail_mouths", ()):
            sheet(bag, deeper(f, 0.03 if fine else 0), w, self.soft(one(w), 0.014), "plastic", gap=0, hem=0, cell=0.2, fine=fine)

    def _foot_of_rear(self, corner):
        """Where the rear screen stands on the deck."""
        x = np.linspace(corner[0], 0, 8)
        start = np.stack([x, 0 * x + self.p["tail"] - 0.3, 0 * x + corner[2]], 1)
        line = lift_from(self.skin, start, (0, 1, 0))
        line[0], line[-1, 0] = corner, 0
        return line

    def _cladding(self, bag, fine):
        """A black rim round each arch, as on cars that want to look like going off the road."""
        p, w = self.p, self.wrap
        r, R, wide = p["r"], p["arch"], p["cladding"]
        a = math.degrees(math.asin(np.clip((r - p["sill"]) / R, -1, 1)))
        b = math.degrees(math.asin(np.clip((r - p["sill"]) / (R + wide), -1, 1)))
        for at in p["axles"]:
            outline = [w.s(*q) for q in [*arc((at, r), R - 0.006, -a, 180 + a, 46 if fine else 9), *arc((at, r), R + wide, 180 + b, -b, 46 if fine else 9)]]
            sheet(bag, deeper(self.skin, -0.012 if fine else -0.004), w, outline, "plastic", gap=0, hem=0.022, cell=0.2, turn=12, fine=fine)

    # --- Under, in and on it

    def rest(self, bag, fine=True):
        """What is not skin. On the right half; `middle` below holds what is not the same on both sides."""
        p, w = self.p, self.wrap
        r, R = p["r"], p["arch"]
        for at in p["axles"]:
            st.well(bag, (at, r), R - 0.004, 0.42, p["half"] - 0.055, fine)
        if not fine:
            return
        # A dark skin behind all gaps
        S = lambda *pts: [w.s(*q) for q in pts]
        belt = float(curve(*p["belt"])(0)) - 0.02
        sheet(bag, deeper(self.skin, 0.022), w, [*S(*arc((p["axles"][0], r), R + 0.01, 90, 180, 8)), (w.s(p["axles"][0] - R - 0.01, 0)[0], p["under"] + 0.03), (w.s(p["axles"][1] + R + 0.01, 0)[0], p["under"] + 0.03),
            *S(*arc((p["axles"][1], r), R + 0.01, 0, 90, 8)), w.s(p["axles"][1], belt - 0.03), w.s(p["door_front"][0][0], belt - 0.03), w.s(p["axles"][0], self.front_edge[:, 2].max() - 0.16)], "dark", gap=0, hem=0, cell=0.25, turn=p.get("turn", 13.0) * 1.9, sag=0.006)
        # The lining of the roof, or one would look at the sky through the rim of each window
        roof = trimmed([*TOP.flat(self._head_of_screen(self.pillar[-1], self.roof_edge[0])[::-1]), *TOP.flat(self.roof_edge[1:]), *TOP.flat(self._back_of_roof()[1:])], 0.02)
        sheet(bag, deeper(self.skin, 0.035), TOP, roof, "cloth", gap=0, hem=0.05, cell=0.3, turn=25, sag=0.006)
        for a, b in (((0, 0), w.s(p["axles"][0] + R + 0.02, 0)), (w.s(p["axles"][1] - R - 0.02, 0), (w.ends[4], 0))):
            lowz, high = p["under"] + 0.115, self.front_edge[0, 2] - 0.14 if a[0] == 0 else p["gate"][0][1] + 0.06
            line = [(a[0], lowz), (b[0], lowz), (b[0], high), (a[0], high)]
            sheet(bag, deeper(self.skin, 0.085), w, line, "dark", gap=0, hem=0, cell=0.3, turn=p.get("turn", 13.0) * 2.3, sag=0.01)
        root = p["mirror"]
        z = float(curve(*p["belt"])(root)) + 0.012
        x = lift(self.skin, w, [w.s(root, z + 0.03)])[0][0]
        st.mirror(bag, (x - 0.01, root, z), fine, out=p.get("mirror_out", 0.13))
        for y, z in p["handles"]:  # flat pulls on the doors
            outline = self.soft(S((y + 0.085, z - 0.012), (y - 0.085, z - 0.008), (y - 0.085, z + 0.014), (y + 0.085, z + 0.010)), 0.008)
            sheet(bag, deeper(self.skin, -0.013), w, outline, "paint", gap=0, hem=0.016, cell=0.1, turn=14)
        if p.get("rails"):
            a, b = p["rails"]
            edge = self.roof_edge[(self.roof_edge[:, 1] < a) & (self.roof_edge[:, 1] > b)]
            line = lift(self.skin, TOP, TOP.flat(edge) - [0.055, 0]) + [0, 0, 0.032]
            ends = [line[0] + [0, 0.05, -0.036], *line, line[-1] + [0, -0.05, -0.036]]
            st.tube(bag, ends, 0.013, "alloy_dark", 6)

    def middle(self, bag, fine=True):
        """What stands once: floor, plates, seats, dashboard, wipers."""
        p, w, f = self.p, self.wrap, self.skin
        fa, ra = p["axles"]
        long, wide = p["nose"] - p["tail"], p["half"] * 2
        block(bag, (wide - 0.60, long - 0.5, 0.05), (0, (p["nose"] + p["tail"]) / 2, p["under"] + 0.03), "dark", fine=False)
        y, z = p["plate_front"]
        st.plate(bag, (0, y_on(f, 0, z, 1) + 0.006, z), 1, p.get("plate_lean", 4), lit=False, frame=fine)
        y, z = p["plate_back"]
        st.plate(bag, (0, y_on(f, 0, z, -1) - y, z), -1, p.get("plate_lean_back", 6), frame=fine)
        if not fine:  # something dark to see through the windows is the glass itself
            return
        i = p["inside"]
        seat_y, seat_z, back_y = i["seat"], i["high"], i["bench"]
        dash_y, dash_z = i["dash"]
        belt = float(curve(*p["belt"])(0.3))
        inner = p["half"] - 0.14
        floor = p["under"] + 0.10
        block(bag, (inner * 2, fa - 0.35 - (ra + 0.1), 0.05), (0, (fa - 0.35 + ra + 0.1) / 2, floor), "trim", fine=False)
        block(bag, (0.20, 1.5, 0.22), (0, seat_y + 0.15, floor + 0.11), "ink", 0.04)
        for side in (-1, 1):  # the inside of the doors, and an arm rest
            block(bag, (0.05, dash_y - back_y + 0.75, belt - floor - 0.05), (side * (inner + 0.005), (dash_y + back_y) / 2 - 0.2, (belt + floor) / 2), "cloth", 0.02, about("y", side * -3))
            block(bag, (0.10, 0.75, 0.05), (side * (inner - 0.05), seat_y + 0.1, belt - 0.24), "trim", 0.02)
        # The dashboard: a calm board from side to side, a hood before the driver, and two screens that glow
        block(bag, (inner * 2, 0.34, 0.17), (0, dash_y + 0.12, dash_z - 0.10), "cloth", 0.05, about("x", -4))
        block(bag, (inner * 2, 0.16, 0.24), (0, dash_y + 0.05, dash_z - 0.26), "trim", 0.05, about("x", -16))
        block(bag, (0.36, 0.20, 0.07), (-0.36, dash_y + 0.06, dash_z + 0.01), "ink", 0.03)
        for x, wide_, high, zz in ((-0.36, 0.28, 0.085, dash_z - 0.055), (0.02, 0.24, 0.14, dash_z - 0.03)):
            yy = dash_y - 0.055
            places = np.array([(x + sx * wide_ / 2, yy, zz + sz * high / 2) for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1))])
            bag.add(places, np.tile(-st.Y, (4, 1)), [(0, 1, 2), (0, 2, 3)], "dash")
            block(bag, (wide_ + 0.02, 0.02, high + 0.02), (x, yy + 0.014, zz), "ink", fine=False)
        self.wheel_at = np.array([-0.36, dash_y - 0.17, dash_z - 0.05])
        st.steering(bag, self.wheel_at)
        for x in (-0.36, 0.36):
            st.seat(bag, (x, seat_y, seat_z))
        for row in i.get("rows", [back_y]):  # none in a van for parcels
            for x in (-0.33, 0.33):
                st.seat(bag, (x, row, seat_z + i.get("step", 0.02)), 0.60, 0.56)
        block(bag, (0.22, 0.03, 0.055), (0, self.pillar[-1, 1] + 0.14, self.pillar[-1, 2] - 0.085), "ink", 0.012)  # the mirror inside
        # Wipers, resting
        for x0, x1 in ((-0.62, -0.02), (0.02, 0.60)):
            x = np.linspace(x0, x1, 7)
            zz = self.p["pillar"][0] + 0.022 + 0.018 * np.linspace(0, 1, 7)
            line = lift_from(f, np.stack([np.abs(x), 0 * x + 1.6, zz], 1), (0, -1, 0))
            line[:, 0] = x
            out = facing(f, np.abs(line) * [1, 0, 1] + line * [0, 1, 0]) * [1, 1, 1]
            out[:, 0] *= np.sign(x)
            st.tube(bag, line + out * 0.012, 0.007, "ink", 4)
        if p.get("fin", True):
            y = p["roof_back"] + 0.16
            top = lift(f, TOP, [(0.0, y)])[0]
            block(bag, (0.035, 0.15, 0.055), top + [0, 0, 0.018], "black", 0.014, swell=lambda q: np.stack([q[:, 0] * (1 - 0.5 * (q[:, 2] > 0)), q[:, 1] * (1 - 0.3 * (q[:, 2] > 0)) - 0.25 * (q[:, 2] > 0), q[:, 2]], 1))

    def snow(self):
        """What lies on one that has stood for days."""
        bag, p = Bag(), self.p
        edge = self.front_edge
        back = p["bonnet_back"]
        n = np.argmin(np.abs(edge[:, 1] - back(edge[:, 0])) + 9 * (edge[:, 1] < p["fender_back"] - 1e-6))
        line = TOP.flat(edge[: n + 1])
        st.loaf(bag, self.skin, None, trimmed([*line, *self.behind_bonnet(edge[n])[1:]]), 0.15)
        head, rear = self._head_of_screen(self.pillar[-1], self.roof_edge[0]), self._back_of_roof()
        st.loaf(bag, self.skin, None, trimmed([*TOP.flat(head[::-1]), *TOP.flat(self.roof_edge[1:]), *TOP.flat(rear[1:])]), 0.19)
        foot = self._foot_of_screen(self.pillar[0][0])
        st.loaf(bag, self.skin, None, trimmed([*TOP.flat(foot[::-1]), *TOP.flat(self.pillar[1:]), *TOP.flat(head[1:])], 0.03), 0.10, edge=0.10, stuff="swept")
        if p["deck"]:
            under = self._foot_of_rear(self.rear_pillar[-1])
            st.loaf(bag, self.skin, None, trimmed([*TOP.flat(under[::-1]), *TOP.flat(self.deck_edge)]), 0.16)
            st.loaf(bag, self.skin, None, trimmed([*TOP.flat(rear[::-1]), *TOP.flat(self.rear_pillar[1:]), *TOP.flat(under[1:])], 0.03), 0.10, edge=0.10, stuff="swept")
        return bag.mirror()


def y_on(f, x, z, ahead):
    """Where the nose (1) or the tail (-1) is at a height."""
    return float(lift_from(f, np.array([[x, 3.2 * ahead, z]]), (0, -ahead, 0))[0, 1])


def lift_from(surface, start, way):
    """Walk from outside until the metal is met."""
    places, way = np.array(start, float), np.asarray(way, float)
    for _ in range(300):
        far = surface(places)
        if np.abs(far).max() < 2e-6:
            break
        places = places + way * np.clip(far, -0.03, 0.2)[:, None] * 0.85
    return places


def clear_rim(outline, by, low=0.0):
    """The inside of a printed rim round half a screen: moved in by `by`, but not from the middle of the car. `low` more along its lower edge."""
    outline = np.asarray(outline, float)
    flip = outline[:, 0].max()
    mid = np.abs(outline[:, 0]) < 1e-4
    other = outline[~mid][::-1] * [-1, 1]
    if mid.sum() < 2:  # a wrapped chart: its middle is at the end
        mid = np.abs(outline[:, 0] - flip) < 1e-4
        other = outline[~mid][::-1]
        other = np.stack([2 * flip - other[:, 0], other[:, 1]], 1)
        centre = flip
    else:
        centre = 0.0
    # Turn the list so that the half begins and ends in the middle
    k = next(i for i in range(len(outline)) if mid[i - 1] and not mid[i])
    turned = np.roll(outline, -k, 0)
    half = turned[~np.roll(mid, -k)]
    ends = turned[np.roll(mid, -k)]
    other = np.stack([2 * centre - half[::-1, 0], half[::-1, 1]], 1)
    whole = np.concatenate([ends[-1:], half, ends[:1], other])
    whole = st.inset(simplify(whole), by)
    if low:
        floor = whole[:, 1].min()
        whole[:, 1] = np.maximum(whole[:, 1], floor + low * 0.4)
    sign = 1 if half[:, 0].mean() > centre else -1
    keep = []
    for a, b in zip(whole, np.roll(whole, -1, 0)):  # cut at the middle
        if (a[0] - centre) * sign >= -1e-9:
            keep.append(a)
        if (a[0] - centre) * (b[0] - centre) < 0:
            t = (centre - a[0]) / (b[0] - a[0])
            keep.append(np.array([centre, a[1] + t * (b[1] - a[1])]))
    return np.array(keep)


def simplify(line, least=0.02):
    out = [line[0]]
    for one in line[1:]:
        if np.linalg.norm(one - out[-1]) > least or abs(one[0]) < 1e-5:
            out.append(one)
    return np.array(out)


def trimmed(outline, by=0.02):
    """A little inside the rim, the middle of the car excepted."""
    return clear_rim(np.asarray(outline, float), by)


def name_of(car):
    return car.name


def build(car, folder, *how):
    """All parts, written for the game."""
    p = car.p
    print("ROOF", name_of(car), np.round(car._back_of_roof()[::3], 3).tolist())
    styles = p["styles"]  # three to pick from
    wheels = [(one, "alloy_dark" if one in p.get("dark", ()) else "alloy") for one in styles]
    wheel_of = lambda i, **how: st.wheel(p["r"], p["tyre"], p["rim"], wheels[i][0], bright=wheels[i][1], **how)
    x = p["half"] + p.get("track_in", -0.020) - p["tyre"] / 2
    hubs = {"wheel_f": (x, p["axles"][0], p["r"]), "wheel_b": (x, p["axles"][1], p["r"])}

    def whole(loaded=False):
        half = car.shell()
        car.rest(half)
        if loaded:  # with its wheels and its snow: parked ones are one piece
            tyre, rims = wheel_of(0, part="tyre"), [wheel_of(i, part="rim") for i in range(3)]
            for at in hubs.values():
                half.take(tyre, at)
                for i, rim in enumerate(rims):
                    with st.picked("rim", i):
                        half.take(rim, at)
        half.mirror()
        car.middle(half)
        for one in p.get("extras", ()):
            one(car, half, True)
        if loaded:
            half.take(car.snow())
        return half
    half = whole()
    if "draft" in how:
        driver = Bag()
        st.person(driver, (-0.36, p["inside"]["seat"] + 0.02, p["inside"]["high"] + 0.02), "coat_a", "wool", car.wheel_at)
        return {"body": half, "wheel": wheel_of(int(os.environ.get("PICK", 0))), "driver": driver}, hubs
    with st.eased():
        stand = whole(True)
    far = car.shell(fine=False)
    car.rest(far, fine=False)
    plain = wheel_of(0, fine=False, steps=18)
    for at in hubs.values():
        far.take(plain, at)
    y, z = p["nose"] - 0.1, float(curve(*p["belt"])(p["mirror"]))
    st.mirror(far, (p["half"] - 0.11, p["mirror"], z), False, out=p.get("mirror_out", 0.13))
    far.mirror()
    car.middle(far, fine=False)
    for one in p.get("extras", ()):
        one(car, far, False)
    driver, riders = Bag(), Bag()
    i = p["inside"]
    st.person(driver, (-0.36, i["seat"] + 0.02, i["high"] + 0.02), "coat_a", "wool", car.wheel_at)
    st.person(riders, (0.36, i["seat"] + 0.02, i["high"] + 0.02), "coat_b", "trim")
    st.person(riders, (0.33, i["bench"] + 0.04, i["high"] + 0.03), "coat_c", "coat_b", tall=0.86)
    things = {"body": half, "stand": stand, "far": far, "wheel": wheel_of(0), "wheel_b": wheel_of(1), "wheel_c": wheel_of(2), "driver": driver, "riders": riders}
    for name, (hx, hy, hz) in hubs.items():
        things[name + "r"], things[name + "l"] = (hx, hy, hz), (-hx, hy, hz)
    size = {"length": round(p["nose"] - p["tail"], 3), "width": round(p["half"] * 2, 3), "height": round(float(lift(car.skin, TOP, [(0.0, 0.0)])[0, 2]), 3), "wheelbase": round(p["axles"][0] - p["axles"][1], 3),
        "wheel": p["r"], "tyre": p["tyre"], "front_axle": -p["axles"][0]}
    for name, line in (("head", p["lamp"](car.wrap)), ("tail", p["tail_lamp"](car.wrap))):
        at = lift(car.skin, car.wrap, [np.mean(np.asarray(line), 0)])[0]
        size[name] = [round(float(v), 3) for v in (at[0], at[2], -at[1])]
    size["eye"] = [-0.36, round(float(i["high"] + 0.72), 3), round(float(-(i["seat"] - 0.16)), 3)]
    if "facts" in p:  # what the game has to know about this one alone
        size |= p["facts"](car)
    for name in ("body", "stand", "far"):
        kinds, faces = things[name].whole()[3], things[name].whole()[2]
        many = np.bincount(kinds[faces[:, 0]] % st.SLOTS, minlength=st.SLOTS)
        print("MADE OF", name, {k: int(many[i]) for k, i in st.NUMBER.items() if many[i]})
    st.write(os.path.join(folder, "car.gltf"), things, {"size": size})
    print("SIZE", car.name, json.dumps(size))
    with open(os.path.join(folder, "facts.json"), "w") as out:
        json.dump(size, out)
    with open(os.path.join(folder, "..", "stuff.json"), "w") as out:
        json.dump(st.stuff_list(), out, indent=0)
    return things, hubs


def show(name, things, hubs, clay=False, colour=(0.05, 0.10, 0.20), samples=40, views=("front", "side", "back", "wheel", "top"), far=1.0):
    """Renders into captures/street/."""
    kit = st.kit
    kit.fresh()
    kit.stage()
    paints = st.paints_for(colour, clay)
    for part in ("body", "driver"):
        for kind in ("body", "glass"):
            data = things[part].whole(kind)
            if data is not None:
                st.to_mesh(part + kind, data, paints)
    for hub, (x, y, z) in hubs.items():
        for side in (1, -1):
            made = st.to_mesh(hub, things["wheel"].whole(), paints)
            made.location = (x * side, y, z)
            if side < 0:
                made.rotation_euler = (0, 0, math.pi)
    folder = os.path.abspath(os.path.join(HERE, "..", "..", "..", "captures", "street"))
    os.makedirs(folder, exist_ok=True)
    sights = {"front": ((4.6, 6.2, 1.55), (0, 0.1, 0.66), 62), "parked": ((3.2, -3.2, 1.5), (0.5, 0.3, 0.6), 50), "back": ((4.4, -6.3, 1.7), (0, -0.1, 0.70), 62), "side": ((9.5, 0, 0.95), (0, 0, 0.74), 62),
        "wheel": ((2.5, 2.5, 0.75), (0.8, 1.35, 0.45), 60), "top": ((3.6, 3.9, 4.0), (0, 0, 0.6), 50), "nose": ((0, 8.5, 1.1), (0, 0, 0.72), 90), "tail": ((0, -8.5, 1.2), (0, 0, 0.75), 90), "lamp": ((1.7, 3.6, 0.95), (0.66, 2.1, 0.62), 70), "tail_lamp": ((1.7, -3.8, 1.15), (0.66, -2.1, 0.85), 70), "cowl": ((1.9, 2.3, 1.7), (0.7, 1.05, 0.98), 75), "door": ((2.6, 0.6, 1.3), (0.9, -0.3, 0.95), 60), "corner": ((2.2, -3.4, 2.2), (0.6, -1.9, 1.35), 70), "inside": ((2.2, 1.2, 1.35), (0, 0.1, 0.95), 50)}
    for one in views:
        eye, at, lens = sights[one]
        eye = tuple(v * far for v in eye[:2]) + eye[2:]
        kit.shoot(os.path.join(folder, f"{name}_{one}.png"), eye, at, (1280, 800), lens, samples=samples)


def main(name, p):
    folder, *how = kit_arguments(os.path.join("game/car/street", name))
    car = Car(name, p)
    things, hubs = build(car, folder, *how)
    views = [one[5:].split(",") for one in how if one.startswith("look=")]
    if "look" in how or views:
        show(name, things, hubs, "rough" in how, p.get("shown", (0.05, 0.10, 0.20)), 16 if "draft" in how else 40, *views, far=p.get("sight", 1.0))


def kit_arguments(folder):
    given = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    return given or [folder]
