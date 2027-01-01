"""The lines of the estate. Up to the rear doors they are those of the 21011, whose programs stand in ../2101: this one only
says what is different, and puts itself in the place of the saloon's `Skeleton`, so that every part of the saloon that is
asked for afterwards hangs on the estate.

    import estate      # before anything else of ../2101
"""
import copy
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
SALOON = os.path.join(HERE, "..", "2101")
sys.path[:0] = [os.path.join(HERE, "..", "..", "blender"), SALOON, HERE]
import skeleton  # noqa: E402
from skeleton import FRONT, MANY, bow, rounded  # noqa: E402

GONE = ("boot_middle", "tail_middle", "wing_end", "strip_c", "back", "pillar_c_front", "pillar_c_rear", "boot_front", "boot_side", "boot_rear",
        "seam_deck", "seam_tail")
LINES = {**{name: what for name, what in skeleton.LINES.items() if name not in GONE},
         "window_side": "Opening of the long window beside the load space.",
         "gate_middle": "Between the two rear doors, from the head down to the sill.",
         "gate_side": "Between a rear door and the pillar that carries the lamp, from above down.",
         "gate_top": "Over the rear doors, from the corner to the middle.",
         "gate_low": "Under the rear doors, from the corner to the middle.",
         "window_gate": "Opening of the window in a rear door.",
         "seam_low": "Joint of the rear quarter and the panel under the doors, behind the bumper."}

NUMBERS = copy.deepcopy(skeleton.NUMBERS)
for name in ("back", "boot", "boot_middle", "tail", "bar_rear"):
    del NUMBERS[name]
NUMBERS.update(copy.deepcopy(FRONT))
NUMBERS.update({
    "window_line": {**NUMBERS["window_line"], "ends": [0.6, -2.08]},
    "wing_edge": {**NUMBERS["wing_edge"], "tail": -2.10},
    "crease": {**NUMBERS["crease"], "ends": [-2.05, 0.9]},
    "cabin": {**NUMBERS["cabin"], "turns_in": 0.0},
    "wing_low_rear": {"points": [[0.69, -1.84, 0.352], [0.672, -2.000, 0.390]], "round": 0.5},
    # The rear pillar of the saloon leans; here the rear door has a frame that stands steeper, as p009 shows, and the gutter
    # runs on to the tail.
    "gutter": {**NUMBERS["gutter"], "top_c": [-1.888, 1.338], "bend": 0.022},
    "window_rear": {"y": [-0.2727, -0.2594, -0.932, -1.0777], "round": [0.005, 0.008, 0.045, 0.004]},
    "bar_rear": [-0.8128, -0.8041],
    "frame_rear": {"top": [-0.985, 1.3520], "round": 0.030},
    # y: front below, front above, rear above, rear below.
    "window_side": {"y": [-1.168, -1.055, -1.800, -1.902], "round": [0.012, 0.030, 0.045, 0.012]},
    # Behind this y the heads of the windows fall no faster, since the roof runs on level.
    "level_from": -0.70,
    # Height above the straight line from the screen to the tail. The crown is the saloon's.
    "roof_middle": {"rise": 0.062, "power": 4.3, "crown": [0.0975, 0.047], "end": [-1.935, 1.392]},
    # The tail is one surface from the bumper to the roof: y at the height of the wings, how much it comes ahead per metre below
    # and above that height, how soft the turn between, and how far it comes ahead to the sides.
    "tail": {"at": [-2.036, 0.930], "slopes": [0.035, 0.265], "soft": 0.060, "sweep": 0.060, "corner": [0.014, 0.030]},
    # Gaps of the rear doors on that surface. side: x below, at the shoulder and above. top: height at the side and in the middle.
    "gate": {"side": [0.604, 0.590, 0.494], "shoulder": 0.935, "low": 0.588, "top": [1.3180, 1.3260], "round": [0.018, 0.020]},
    # Window of a rear door: x of its inner side, distance from the door's outer gap, its foot and its head.
    "window_gate": {"inner": 0.040, "beside": [0.062, 0.050], "z": [0.985, 1.272], "round": 0.022},
    # The saloon's fin and the turn to its lid are gone: these say "never" to the surfaces that ask.
    "rear": {"beside": [0.0, -9.0, -10.0], "level": [-9.0, -10.0]},
})


class Estate(skeleton.Skeleton):
    names = LINES

    def __init__(self, numbers=None):
        super().__init__(numbers or NUMBERS)

    def fin_top(self, y):
        """No fins at the rear: the line of the wings runs straight on to the lamp."""
        return np.asarray(y, float) * 0 - 9

    def head(self, y):
        """Upper edge of all side windows."""
        highest, where, fall = self.n["windows"]["top"]
        level, y = self.n["level_from"], np.asarray(y, float)
        behind = np.minimum(y - level, 0)
        near = y - behind
        return highest - fall * (near - where)**2 - 2 * fall * (level - where) * behind

    def window_edge(self, name):
        foot_a, top_a, top_b, foot_b = self.n[name]["y"]
        low = lambda y: self.window_z(y) + self.n["windows"]["lift"]
        y = np.linspace(top_a, top_b, MANY)
        return (bow([foot_a, low(foot_a)], [top_a, self.head(top_a)]), np.c_[y, self.head(y)],
                bow([top_b, self.head(top_b)], [foot_b, low(foot_b)]), bow([foot_b, low(foot_b)], [foot_a, low(foot_a)]))

    def tail_y(self, x, z):
        """Where the tail is, and how much it comes ahead for each metre up."""
        n = self.n["tail"]
        (at, shoulder), (below, above) = n["at"], n["slopes"]
        by = np.asarray(z, float) - shoulder
        long = np.sqrt(by**2 + n["soft"]**2)
        y = at + below * by + (above - below) * (by + long - n["soft"]) / 2 + n["sweep"] * np.asarray(x, float)**2
        return y, below + (above - below) * (1 + by / long) / 2

    def on_tail(self, xz):
        xz = np.asarray(xz, float)
        return np.c_[xz[:, 0], self.tail_y(xz[:, 0], xz[:, 1])[0], xz[:, 1]]

    def gate_x(self, z):
        """How far out the gap beside a rear door runs."""
        g = self.n["gate"]
        (low, mid, high), at = g["side"], g["shoulder"]
        z = np.asarray(z, float)
        under, over = mid + (low - mid) * (at - z) / (at - g["low"]), mid + (high - mid) * (z - at) / (g["top"][0] - at)
        return -skeleton.most(-under, -over, 0.05)

    def pillars(self, n, out):
        below, side, above = self.screen_edge("screen")
        squash = np.array([1, 0.55])
        path = rounded([below * squash, side * squash, above * squash], n["screen"]["round"]) / squash
        out["screen"] = self.on_screen("screen", path)
        out["pillar_a_front"] = self.on_screen("screen", side)
        g = n["gutter"]
        low_a, top_a, top_c = (np.array(g[k]) for k in ("low_a", "top_a", "top_c"))
        a, roof = bow(low_a, top_a), bow(top_a, top_c, [0, g["bend"]], 120)
        yz = self.on_cabin(rounded([a, roof], g["round"]), g["out"])
        out["gutter"] = rounded([bow(n["foot_a"], yz[0], many=6), yz], [0.02])
        out["pillar_a_rear"] = np.r_[[n["foot_a"]], self.on_cabin(a, g["out"])]
        shared = n["windows"]
        for name, bar in (("window_front", "bar_front"), ("window_rear", "bar_rear"), ("window_side", None)):
            front, over, rear, under = self.window_edge(name)
            half = len(under) // 2
            path = rounded([under[half:], front, over, rear, under[:half + 1]], n[name]["round"])
            out[name] = self.on_cabin(path, -shared["in"])
            if bar:
                foot, top = n[bar]
                head = np.interp(-top, -over[:, 0], over[:, 1])
                out[bar] = self.on_cabin(bow([foot, self.window_z(foot) + shared["lift"]], [top, head]), -shared["glass"])
            if name == "window_front":
                out["pillar_b_front"] = self.on_cabin(rear, -shared["in"])
            elif name == "window_rear":
                out["pillar_b_rear"] = self.on_cabin(front, -shared["in"])

    def gaps(self, n, out):
        super().gaps(n, out)
        # The gap behind the rear door goes on up along its frame and turns forward under the gutter.
        frame, foot = n["frame_rear"], np.array(n["foot_c"])
        corner = np.array(frame["top"])
        gutter = out["gutter"][out["gutter"][:, 1] < 0]
        under = lambda y: [y, np.interp(-y, -gutter[:, 1], gutter[:, 2]) - 0.0085]
        corner = np.array(under(corner[0]))
        up = rounded([bow(under(corner[0] + 0.12), corner), bow(corner, foot[1:])], [frame["round"]])
        out["gap_door_rear"] = np.concatenate([self.on_cabin(up)[:-1], out["gap_door_rear"]])

    def lids(self, n, out):
        b = n["bonnet"]
        dx, dz = b["bend"]
        out["bonnet_side"] = rounded([bow(b["corner"], b["knee"], [dx, 0, dz]), bow(b["knee"], b["lip"])], [b["round"]])
        out["bonnet_rear"] = self.across(b["corner"], b["corner_middle"], b["power"])
        out["bonnet_front"] = self.across(b["lip"], b["lip_middle"])
        out["seam_scuttle"] = bow(n["foot_a"], b["corner"])
        g = n["gate"]
        z = np.linspace(g["top"][0], g["low"], 80)
        side = np.c_[self.gate_x(z), z]
        x = np.linspace(side[0, 0], 0, MANY)
        top = np.c_[x, g["top"][1] + (g["top"][0] - g["top"][1]) * (x / x[0])**2]
        low = np.c_[np.linspace(0, side[-1, 0], MANY), np.full(MANY, g["low"])]
        whole = rounded([top[::-1], side, low[::-1]], g["round"])
        ends = np.abs(whole - side[0]).sum(1).argmin(), np.abs(whole - side[-1]).sum(1).argmin()
        out["gate_top"], out["gate_side"], out["gate_low"] = (self.on_tail(one) for one in (whole[:ends[0] + 1], whole[ends[0]: ends[1] + 1], whole[ends[1]:]))
        out["gate_middle"] = self.on_tail(np.c_[np.zeros(60), np.linspace(g["top"][1], g["low"], 60)])
        w = n["window_gate"]
        (low_z, high_z), (low_by, high_by) = w["z"], w["beside"]
        corners = [[w["inner"], low_z], [self.gate_x(low_z) - low_by, low_z], [self.gate_x(high_z) - high_by, high_z], [w["inner"], high_z]]
        sides = [bow(a, b) for a, b in zip(corners, corners[1:] + corners[:1])]
        self.gate_window = sides
        half = (np.array(corners[0]) + corners[1]) / 2
        out["window_gate"] = self.on_tail(rounded([bow(half, corners[1]), *sides[1:], bow(corners[0], half)], [w["round"]] * 4))
        out["seam_low"] = self.on_tail(np.c_[np.full(20, g["side"][0] + 0.012), np.linspace(g["low"] + 0.02, 0.390, 20)])

    def middle(self, n, out):
        flat = lambda yz: np.c_[np.zeros(len(yz)), yz]
        r, b, m = n["roof_middle"], n["bonnet"], n["bonnet_middle"]
        out["roof_middle"] = flat(bow(n["screen"]["top"], r["end"], [0, r["rise"]], 80, r["power"]))
        over = bow(b["corner_middle"], m["knee"], [0, m["bend"]])
        out["bonnet_middle"] = flat(rounded([over, bow(m["knee"], b["lip_middle"])], [m["round"]]))

    def side(self, n, out):
        super().side({**n, "tail": {"upright_to": 0.79, "low": [-2.05, 0.42], "bend": 0}}, out)


skeleton.Skeleton = Estate
skeleton.NUMBERS, skeleton.LINES = NUMBERS, LINES
