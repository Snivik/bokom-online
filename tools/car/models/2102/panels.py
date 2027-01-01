"""The sheets of the estate. Front wings, bonnet, scuttle, front doors and sills are the saloon's; what is here is its own:
the long quarter with its window and the pillar for the lamp, the roof, the panel under the doors and the two doors."""
import body  # noqa: F401  before the saloon's

import factory as f
import numpy as np
import sheets
from sheets import DOOR, FOOT, GAP, MM, OUT, OVER, UP, WELD, chain, flat, met, rim, wider

AHEAD = sheets.AHEAD
TAIL = (0, -1, 0.12)
INNER = 24 * MM  # the inner sheet of a rear door lies so far before the outer one


class Sheets(sheets.Sheets):
    def welds_rear(self):
        line, on = self.metal.lines, self.on
        # The gap of the rear door has its own round corner under the gutter, so the line under the gutter ends where that begins.
        behind = self.gap_rear
        middle = on(np.concatenate([line["gap_door_middle"][::-1], line["gap_door_frames"][1:]]), OUT)
        ahead = self.under[self.under[:, 1] > behind[0, 1] + 4 * MM]
        self.door_rear = chain([behind, middle, ahead[::-1]], OUT)
        # Behind the door's corner the roof's edge is welded to the quarter: there the rail over the doors ends.
        k = int(np.abs(self.gutter[:, 1] + 0.93).argmin())
        k = len(self.gutter) - 1 - int(np.abs(self.gutter[::-1, 1] + 0.93).argmin()) if self.gutter[k, 2] < 1.2 else k
        u = self.under[np.abs(self.under[:, 1] + 0.93).argmin()]
        self.weld_rail = np.stack([self.gutter[k], u])
        self.at_rail = k
        end = self.gutter[-1]
        corner = line["gate_side"][0]
        self.weld_tail = on([end, (end[0] - 0.006, end[1] - 0.045, end[2] - 0.004), corner + [0.016, 0, 0.004], corner], (0.5, -1, 0.3), 0.004)
        self.seam_low = on(line["seam_low"], -AHEAD)
        self.gate_gap = on(np.concatenate([line["gate_top"][:-1], line["gate_side"], line["gate_low"][1:]]), -AHEAD)

    def side(self):
        """The A-pillar and the rail over the doors."""
        hole, foot, head = self.hole, f.aside(self.skin, self.weld_foot, 5 * MM), f.aside(self.skin, self.weld_head, -3 * OVER)
        front = hole[np.argmax(hole[:, 0]):]
        front = front[front[:, 2] <= head[-1, 2]]
        along = self.gutter[np.linalg.norm(self.gutter - head[0], axis=1).argmin(): self.at_rail + 1]
        under = f.aside(self.skin, self.over_doors, -GAP / 2)
        under = under[np.linalg.norm(under - self.weld_rail[1], axis=1).argmin(): np.linalg.norm(under - foot[0], axis=1).argmin()]
        way = (1, 0, 0.1)
        outline = chain([foot, front[1:-1], head[::-1], along[1:], under], way)
        seen = f.press("side_r", self.skin, way, outline, self.paint, lip=WELD, rows=self.rows("pillar", "foot"))
        deep = lambda places: self.skin(places + OUT * 30 * MM)
        frames = []
        for door in (self.door, self.door_rear):
            edge, inner = (f.onto(deep, wider(door, by), OUT) for by in (6 * MM, -26 * MM))
            frames.append(f.press("frame", deep, OUT, edge, self.paint, holes=[inner]))
        return f.kit.join("side_r", [seen, *frames])

    def wing_back(self, flap=False):
        """From the rear door to the tail's door, with the long window and the pillar that carries the lamp."""
        line, on = self.metal.lines, self.on
        way = (1, -0.62, 0.22)
        rail = self.weld_rail
        frame = self.gap_rear
        # Down behind the door: from the rail back under the gutter, round the door's corner, along its frame and its edge.
        start = int((frame[:, 1] < rail[1, 1]).argmax())
        front = self.behind_door(frame[start:], line["arch_rear"][0, 2], GAP / 2)
        low = np.concatenate([line["arch_rear"], line["wing_low_rear"][1:]])
        low = low[low[:, 1] > -1.985]
        gap = f.aside(self.skin, self.gate_gap, -GAP / 2)
        top = self.weld_tail
        seam = self.seam_low
        gap = gap[(gap[:, 0] > 0.3)]
        gap = gap[np.linalg.norm(gap - top[-1], axis=1).argmin() + 1:]
        gap = gap[: np.linalg.norm(gap - seam[0], axis=1).argmin() + 1]
        along = self.gutter[self.at_rail:]
        corner = np.array([[0.69, -2.0, FOOT]])
        tail = on([low[-1], (0.700, -2.005, FOOT), seam[-1]], (1, -1, 0), 0.006)
        outline = chain([front, on([front[-1], line["arch_rear"][0]], OUT), on(low, OUT), tail, seam[::-1], gap[::-1], top[-2::-1], along[::-1][1:]], way)
        holes = [on(line["window_side"], OUT)]
        if flap:
            holes.append(f.onto(self.skin, wider(on(line["flap"], OUT), 1.5 * MM), OUT))
        rows = self.rows("wing_rear", "crease", "arches", "belt", "corner_rear")
        return f.press("wing_br", self.metal.wing_skin, way, outline, self.paint, holes=holes, rows=rows)

    def roof(self):
        """From the windscreen to the head of the rear doors, round which it turns down."""
        weld = self.weld_head
        some = self.hole[self.hole[:, 2] > weld[-1, 2] + 3 * MM]
        some = some[np.argsort(some[:, 0])]
        front = some[some[:, 0] > 1e-4]
        start = np.linalg.norm(self.gutter - weld[0], axis=1).argmin()
        gap = self.gate_gap[: np.linalg.norm(self.gate_gap - self.weld_tail[-1], axis=1).argmin() + 1]
        gap = f.aside(self.skin, gap, -GAP / 2)
        half = np.concatenate([front, weld[::-1], self.gutter[start + 1: -1], self.weld_tail[:-1], gap[::-1]])
        half = half[half[:, 0] > 1e-4]
        return f.press("roof", self.skin, (0, -0.30, 1), np.concatenate([half, half[::-1] * [-1, 1, 1]]), self.paint, even=True, lip=WELD, rows=self.rows("brow", "roof", "brow_rear", even=True))

    def deck(self):
        return None

    boot = deck

    def panel_rear(self):
        """The low panel under the doors, behind the bumper."""
        gap = self.gate_gap[np.linalg.norm(self.gate_gap - self.seam_low[0], axis=1).argmin():]
        side = f.aside(self.skin, self.seam_low, -OVER)
        gap = f.aside(self.skin, gap, -GAP / 2)
        low = self.on([side[-1], (0, -2.1, side[-1, 2])], -AHEAD)
        half = np.concatenate([gap[::-1], side[1:], low[1:]])
        half = half[half[:, 0] > 1e-4]
        return f.press("panel_rear", self.skin, -AHEAD, np.concatenate([half, half[::-1] * [-1, 1, 1]]), self.paint, even=True, lip=WELD)

    def gate(self):
        """The right rear door with its window."""
        skin, line = self.metal.gate, self.metal.lines
        inner = self.on(line["gate_middle"], -AHEAD) + [GAP / 2, 0, 0]
        whole = f.aside(self.skin, self.gate_gap, GAP / 2)
        whole = whole[whole[:, 0] > GAP / 2]
        outline = f.onto(skin, np.concatenate([whole, [[GAP / 2, whole[-1, 1], whole[-1, 2]]], inner[::-1][1:-1], [[GAP / 2, whole[0, 1], whole[0, 2]]]]), AHEAD)
        hole = f.onto(skin, line["window_gate"], AHEAD)
        seen = f.press("gate_r", skin, TAIL, outline, self.paint, holes=[hole], hem=[INNER - 1 * MM, 12 * MM], rows=self.metal.rows_gate())  # folded over onto the inner sheet
        # Its inner sheet, which closes the door towards the load. The card that covers it is in loading.py.
        deep = lambda places: self.metal.tail(places) + INNER
        rim_ = f.onto(deep, f.aside(self.skin, np.concatenate([whole, [[GAP / 2, whole[-1, 1], whole[-1, 2]]], inner[::-1][1:-1], [[GAP / 2, whole[0, 1], whole[0, 2]]]]), 3 * MM), AHEAD)
        back = f.press("inner", deep, TAIL, rim_, self.paint, holes=[f.onto(deep, line["window_gate"], AHEAD)], hem=3 * MM)
        return f.kit.join("gate_r", [seen, back])


def make(paints, metal=None, names=()):
    """As the saloon's, but what it does not have is left out and the doors of the tail come with it."""
    out = saloon(paints, metal, [name for name in names if name not in ("gate_r", "deck", "boot")] or (["none"] if names else []))
    if not names or "gate_r" in names:
        try:
            made = sheets.Sheets(metal or body.Metal(), paints).gate()
            out += [made, f.mirrored(made)]
        except f.Cannot as why:
            print("CANNOT", why)
    return out


saloon, sheets.make, sheets.Sheets = sheets.make, make, Sheets
