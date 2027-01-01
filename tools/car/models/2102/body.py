"""The metal of the estate: the saloon's up to the rear doors, then a long cabin that one tail cuts off from roof to bumper."""
import estate  # noqa: F401  before the saloon's

import factory as f
import numpy as np
import surfaces
from surfaces import MM, RIGHT, UP, both, edge, measured, nook, rows_between, smooth


class Metal(surfaces.Metal):
    def rear(self, n):
        """Wing and strip run straight on. What ends them is the tail, which cuts cabin and body alike."""
        line, fold = self.lines, n["top"]["edge"][0]
        along = line["wing_edge"]
        self.top_rear = self.strip
        # Under the cabin the strip would rise through its roof, so it ends inside.
        strip = lambda places: np.maximum(self.strip(places), places[..., 2] - 0.992)
        self.wing_rear = self.behind = self.outer = edge(self.flank, strip, fold, measured(self.flank, self.strip, along[(along[:, 1] < -0.2) & (along[:, 1] > -2.0)], 1))

        def tail(places):
            y, slope = self.car.tail_y(places[..., 0], places[..., 2])
            return (y - places[..., 1]) / np.sqrt(1 + slope**2 + (2 * n["tail"]["sweep"] * places[..., 0])**2)
        self.tail = tail

    def cabin_shell(self, n):
        car, line = self.car, self.lines
        y, z = np.meshgrid(np.linspace(-2.12, 0.72, 40), np.linspace(0.93, 1.42, 12), indexing="ij")
        self.cabin = self.through("cabin", "x", np.stack([car.cabin(y, z), y, z], -1).reshape(-1, 3), (8, 4), calm=1e-5)
        middle_ = line["roof_middle"]
        y = np.linspace(middle_[-1, 1], middle_[0, 1], 60)
        middle = np.interp(y, *middle_[::-1][:, 1:].T)
        crown = n["roof_middle"]["crown"]
        above = lambda x: 5 * MM * smooth((y - 0.28) / 0.2) * max(1 - (x / 0.45)**2, 0)
        roof = np.concatenate([np.c_[0 * y + x, y, middle + above(x) - crown[0] * x**2 - crown[1] * x**4] for x in (0, 0.15, 0.3, 0.45, 0.6)])
        self.roof = self.through("roof", "z", roof, (5, 9), even=True, calm=1e-4)
        self.glass = {"screen": self.screen("screen")}
        turn_a, turn_roof, turn_side = (n["house"][k] for k in ("pillar", "brow", "roof"))
        self.tight = lambda places: turn_a + (turn_roof - turn_a) * smooth((places[..., 2] - 1.30) / 0.09)
        away = lambda places: smooth((-self.glass["screen"](places) - 0.02) / 0.14)
        self.wide = lambda places: turn_roof + (turn_side - turn_roof) * away(places)
        side = line["screen"][(line["screen"][:, 2] > 0.97) & (line["screen"][:, 2] < 1.31) & (line["screen"][:, 0] > 0.55)]
        self.walls = edge(self.cabin, self.glass["screen"], self.tight, measured(self.cabin, self.glass["screen"], side, 2))
        shell = edge(self.walls, self.roof, self.wide, lambda places: 0.84 - 0.48 * smooth((places[..., 0] - 0.42) / 0.16) * away(places))
        self.house = lambda places: np.maximum(shell(places), 4 * (0.85 - places[..., 2]))
        self.foot = self.pillar_foot()
        self.fold = lambda places: (4 + 5 * smooth((places[..., 1] - 0.655) / 0.05)) * MM
        close = measured(self.lower, self.house, np.concatenate([line["window_line"], self.foot[self.foot[:, 1] > 0.655]]), 1)
        low, high = n["tail"]["corner"]
        self.corner = lambda places: low + (high - low) * smooth((places[..., 2] - 1.335) / 0.05)

        def cut(front):
            """Body and cabin together, cut off by the tail."""
            whole = nook(front, self.house, self.fold, close)
            ended = edge(whole, self.tail, self.corner, lambda places: 0.10 + 0.15 * smooth((places[..., 2] - 1.335) / 0.05))

            def skin(places):
                places = np.asarray(places, float)
                out, behind = np.empty(places.shape[:-1]), places[..., 1] < -1.7
                out[behind], out[~behind] = ended(places[behind]), whole(places[~behind])
                return out
            return skin
        self.skin = cut(self.lower)
        self.wing_skin = both(self.skin)
        self.wing_front = both(cut(self.whole(self.behind, self.ahead_plain)))

    # --- The rear doors: a frame and a cross pressed out of each, as on a barn ---------------------------

    FIELD = (0.078, 0.520, 0.632, 0.892)  # x and z of the middle of the raised frame
    RIB, SOFT, HIGH = 0.0125, 0.009, 0.0065  # half the width of a rib's flat top, its slope, its height

    def ribs(self):
        x0, x1, z0, z1 = self.FIELD
        a, b, c, d = (np.array(p) for p in ((x0, z0), (x1, z0), (x1, z1), (x0, z1)))
        return [(a, b), (b, c), (c, d), (d, a), (a, c), (b, d)]

    def gate(self, places):
        places = np.asarray(places, float)
        x, z = np.abs(places[..., 0]), places[..., 2]
        near = np.full(x.shape, 9.0)
        for a, b in self.ribs():
            way = b - a
            t = np.clip(((x - a[0]) * way[0] + (z - a[1]) * way[1]) / (way @ way), 0, 1)
            near = np.minimum(near, np.hypot(x - a[0] - t * way[0], z - a[1] - t * way[1]))
        return self.outside(places) - self.HIGH * smooth((self.RIB + self.SOFT - near) / self.SOFT)

    def rows_gate(self):
        out, (x0, x1, z0, z1) = [], self.FIELD
        for a, b in self.ribs():
            way = f.unit(b - a)
            aside = np.array([way[1], -way[0]])
            t = np.linspace(0.02, 0.98, 50)[:, None]
            for by in (-1, 1):
                for far in (self.RIB, self.RIB + self.SOFT / 3, self.RIB + self.SOFT * 2 / 3, self.RIB + self.SOFT):
                    xz = a + (b - a) * t + aside * by * far
                    out.append(f.onto(self.gate, np.c_[xz[:, 0], 0 * t[:, 0] - 2.2, xz[:, 1]], -surfaces.AHEAD))
        return out

    def rows_rear(self, out):
        line = self.lines
        edge_, fold = line["wing_edge"], self.car.n["top"]["edge"][0]
        out["wing_rear"] = rows_between(self.flank, self.strip, fold, edge_[(edge_[:, 1] < -0.20) & (edge_[:, 1] > -1.995)])
        # The corner from side to tail, below and above the shoulder, and the one from roof to tail.
        low, high = np.linspace(0.44, 0.905, 50), np.linspace(0.985, 1.30, 40)
        side = lambda z, guess: np.c_[0 * z + guess, self.car.tail_y(0 * z + guess, z)[0], z]
        out["corner_rear"] = [*rows_between(self.flank, self.tail, self.corner, side(low, 0.71), 5), *rows_between(self.cabin, self.tail, self.corner, side(high, 0.58), 5)]
        x = np.linspace(0, 0.50, 40)
        out["brow_rear"] = rows_between(self.roof, self.tail, self.corner, np.c_[x, 0 * x - 1.92, 0 * x + 1.385], 6)
        z = np.linspace(0.935, 0.975, 8)
        out["corner_rear"] += [f.onto(self.outside, np.c_[np.linspace(0.674, 0.700, 10), 0 * np.linspace(0, 1, 10) + y, np.full(10, 0.95)], UP) for y in (-1.980, -1.989, -1.996)]


surfaces.Metal = Metal
