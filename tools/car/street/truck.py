"""The heavy truck of our streets: one cab and one chassis, and what a town puts on it. Nobody's truck in particular.

    blender -b --factory-startup -P tools/car/street/truck.py -- plough [draft] [rough] [look=front,back]

`plough`, `skip_lorry` or `tipper`. Without `draft` it writes game/car/street/<name>/car.gltf, `look` renders into captures/street/.
Made with the kit tools/car/blender/street.py, measures as there: the nose along +Y, right is +X, up is +Z.

What one knows it by: an upright cab with a deep screen under a visor, a dark belt of two slats from side to side, and the two
planks of light of all our cars, one over the other, in the corners of a steel bumper.

Names in the file: those of street.py, and for the plough `blade` (origin where its frame hangs on the truck), `brush` and
`disc` (the one that throws salt), `beam` (what turns in a beacon) with the places `blade_at`, `brush_at`, `disc_at`, `beam_1` and so on.
"""
import json
import math
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "blender"))
import street as st  # noqa: E402
from street import Bag, Flat, Wrap, X, Y, Z, about, arc, block, curve, deeper, face_of, lift, meet, sheet, soft, tube, turned, unit  # noqa: E402

# What only trucks are made of. They have numbers of their own, from 48, so that whoever adds to the kit's table stays out of the way.
FIRST = 48
OWN = {
    "galvanised": ((0.300, 0.310, 0.320), 0, 0.50, 0.55, None),
    "tank": ((0.420, 0.430, 0.400), 0, 0.42, 0, None),  # brine, in milky plastic
    "salt": ((0.300, 0.270, 0.245), 0, 0.95, 0, None),
    "bristle": ((0.020, 0.050, 0.110), 0, 0.90, 0, None),
    "stripe": ((0.620, 0.620, 0.600), 0, 0.35, 0, "number"),  # throws light back
    "stripe_red": ((0.500, 0.022, 0.016), 0, 0.35, 0, "number"),
    "amber": ((0.500, 0.170, 0.010), 0, 0.06, 0, None),  # the dome of a beacon
    "amber_lit": ((0.800, 0.330, 0.030), 0, 0.20, 0, "sign"),
    "work": ((0.780, 0.800, 0.840), 0, 0.20, 0, "head"),
    "tarp": ((0.030, 0.052, 0.040), 0, 0.80, 0, None),
    "skip": ((0.020, 0.090, 0.160), 0, 0.50, 0, None),
    "rust": ((0.110, 0.050, 0.026), 0, 0.90, 0, None),
    "blade": ((0.620, 0.170, 0.012), 0, 0.50, 0, None),  # its own paint, whatever the truck has
}
assert len(st.STUFF) <= FIRST
KIT = dict(st.STUFF)
st.STUFF.update(OWN)
st.NUMBER.update({name: FIRST + i for i, name in enumerate(OWN)})

TOP = Flat(Z, 3.4)
NOSE, BACK, HALF = 3.36, 1.44, 1.245
FRONT, REAR, R = 2.42, -2.58, 0.500  # axles, wheels
TYRE, RIM = 0.290, 0.290
LOW, BELT, ROOF = 0.93, 1.66, 2.93
ARCH = 0.625
END = -4.10  # of the frame
WHITE = (0.55, 0.55, 0.53)


def mix(*those):
    return np.array(those, float)


# --- The cab -----------------------------------------------------------------------------------------------

nose = curve((0.45, 3.300), (1.00, 3.350), (1.55, 3.350), (2.10, 3.255), (2.90, 3.020))  # from the side: how far ahead at each height


class Leaning(Wrap):
    """Paper that leans back with the screen. So the lines drawn upright on it follow the corner of the cab, and further back on the side they stand straight."""

    def place(self, uv):
        at, way = super().place(uv)
        share = np.clip((at[:, 1] - 2.0) / (self.front - 2.0), 0, 1)
        at[:, 1] += (nose(at[:, 2]) - NOSE + 0.005) * share * (at[:, 1] > 2.0)
        return at, way


def cab_surface():
    front = face_of("y", lambda x, z: nose(z) - 0.055 * x ** 2 - 0.05 * x ** 4)
    side = face_of("x", lambda y, z: HALF - 0.060 * st.step((z - 1.60) / 1.5) - 0.022 * st.step((y - 2.6) / 0.8))
    back = face_of("y", lambda x, z: BACK + 0 * z, -1)
    roof = face_of("z", lambda x, y: ROOF - 0.028 * x ** 2 - 0.07 * np.clip((y - 2.35) / 0.75, 0, 1.6) ** 2)
    return meet(meet(meet(front, side, r=0.20), back, r=0.07), roof, r=0.13)


class Cab:
    def __init__(self):
        self.skin = cab_surface()
        self.wrap = Leaning(NOSE, BACK, HALF, 0.24, front=0.26, back=0.10)

    def rim(self, z, most=40):
        """The cab at a height, seen from above, as a closed line of its right half."""
        u = np.unique(np.concatenate([np.linspace(0, self.wrap.ends[0], 8), np.linspace(*self.wrap.ends[:2], 10), np.linspace(*self.wrap.ends[1:3], 8), np.linspace(*self.wrap.ends[2:4], 6), np.linspace(*self.wrap.ends[3:], 5)]))
        places = lift(self.skin, self.wrap, np.stack([u, np.full(len(u), z)], 1))
        out = places[:, :2]
        out[[0, -1], 0] = 0
        return out

    def outside(self, bag, fine=True):
        """The right half."""
        w, skin, f, s, b = self.wrap, self.skin, self.wrap.f, self.wrap.s, self.wrap.b
        add = lambda outline, stuff, holes=(), surface=skin, **how: sheet(bag, surface, w, outline, stuff, holes, fine=fine, **{"cell": 0.16, "turn": 11, **how})
        end = w.ends[4]
        high = 2.785  # where the roof begins
        # The screen: glass in a dark frame that goes down to the belt.
        pane = soft([(0, 1.70), f(0.90, 1.70), s(3.245, 1.745), s(3.205, 2.56), f(0.92, 2.625), (0, 2.645)], [0, 0.03, 0.05, 0.07, 0.03, 0])
        frame = [(0, 1.600), f(0.90, 1.600), s(3.170, 1.600), s(3.105, high), f(0.90, high), (0, high)]
        add(frame, "black", [pane], gap=0.006)
        add(pane, "glass", surface=deeper(skin, 0.004), glass=fine, gap=0.002, hem=0)
        # The belt: a dark mouth from side to side, with the two slats.
        mouth = soft([(0, 1.145), f(0.90, 1.145), s(3.235, 1.170), s(3.215, 1.515), f(0.90, 1.540), (0, 1.540)], [0, 0.0, 0.05, 0.05, 0.0, 0])
        if fine:
            add(mouth, "dark", surface=deeper(skin, 0.075), gap=0, hem=0, cell=0.3)
        else:
            add(mouth, "dark", surface=deeper(skin, -0.004))
        for low, far in ((1.205, 0.010), (1.365, 0.016)):
            slat = soft([(0, low), f(0.90, low), s(3.250, low + 0.015), s(3.235, low + 0.110), f(0.90, low + 0.115), (0, low + 0.115)], [0, 0, 0.025, 0.025, 0, 0])
            add(slat, "paint", surface=deeper(skin, far if fine else -0.010), gap=0, hem=0.055)
        front = [(0, LOW), f(0.90, LOW), s(3.135, LOW), s(3.170, 1.600), f(0.90, 1.600), (0, 1.600)]
        add(front, "paint", [mouth] if fine else [], hem=[0.016, 0.075])
        # The side: a corner, the door over the wheel, and a narrow panel behind it.
        y0, y1 = 3.020, 1.760  # the door
        low_door = 1.190
        ring = arc((FRONT, R), ARCH, 20, 160, 30)
        window = soft([s(2.925, 1.560), s(2.935, 1.700), s(2.880, 2.550), s(1.865, 2.565), s(1.850, 1.690), s(2.300, 1.690), s(2.520, 1.560)], [0.03, 0.1, 0.09, 0.07, 0.07, 0.10, 0.10])
        door = soft([s(y0, low_door), s(y0, 1.60), s(2.955, 2.66), s(y1 + 0.02, 2.66), s(y1, 1.60), s(y1, low_door)], [0.05, 0, 0.05, 0.05, 0, 0.05])
        add(door, "paint", [window], gap=0.008)
        add(window, "glass", surface=deeper(skin, 0.006), glass=fine, gap=0.002, hem=0)
        behind = [s(BACK + 0.10, 0.80), b(1.13, 0.80), b(1.13, high), s(BACK + 0.10, high), *[s(y1 - 0.0001, v) for v in (high, high)], s(y1, 2.66)]
        # One piece round the door: corner, strip over it and panel behind, down to the arch.
        outer = [s(3.135, LOW), s(3.170, 1.600), s(3.105, high), s(2.5, high), s(1.9, high), s(BACK + 0.10, high), b(1.10, high), b(1.10, 0.80), s(BACK + 0.10, 0.80), s(FRONT - ARCH * 0.90, 0.80), *[s(*p) for p in ring[::-1] if p[1] > 0.80], s(3.02, 0.80), s(3.135, 0.80)]
        add(outer, "paint", [door], gap=0.006)
        wall = [b(1.10, 0.80), b(1.10, high), (end, high), (end, 0.80)]
        pane_back = soft([(end, 1.95), b(0.62, 1.95), b(0.62, 2.46), (end, 2.46)], [0, 0.06, 0.06, 0])
        add(wall, "paint", [pane_back] if fine else [])
        add(pane_back, "glass", surface=deeper(skin, 0.004 if fine else -0.004), glass=fine, gap=0.002, hem=0)
        sheet(bag, skin, TOP, self.rim(high), "paint", fine=fine, cell=0.17, turn=10, gap=0.0, hem=0)
        # A lip of plastic round the arch.
        lip = [s(*p) for p in arc((FRONT, R), ARCH + 0.055, 24, 158, 30)] + [s(*p) for p in arc((FRONT, R), ARCH - 0.02, 158, 24, 30)]
        add(lip, "plastic", surface=deeper(skin, -0.028), hem=0.06, gap=0)
        # Bumper: a steel bar with the lamps in its corner.
        steel = deeper(skin, -0.055)
        bar = soft([(0, 0.500), f(0.90, 0.500), s(3.110, 0.560), s(3.110, 0.900), f(0.90, 0.915), (0, 0.915)], [0, 0, 0.05, 0.03, 0, 0])
        lamp = soft([f(0.700, 0.600), f(0.95, 0.600), s(3.165, 0.625), s(3.165, 0.835), f(0.95, 0.845), f(0.700, 0.845)], 0.022)
        add(bar, "plastic", [lamp] if fine else [], surface=steel, hem=[0.10, 0.03], gap=0.004)
        planks = [([f(0.725, 0.745), f(0.95, 0.745), s(3.190, 0.750), s(3.190, 0.805), f(0.95, 0.812), f(0.725, 0.812)], "led_side", 0.020), ([f(0.725, 0.635), f(0.93, 0.635), f(0.93, 0.705), f(0.725, 0.705)], "led_head", 0.024), ([f(0.96, 0.637), s(3.190, 0.655), s(3.190, 0.708), f(0.96, 0.705)], "led_turn", 0.024)]
        st.lamp(bag, steel, w, lamp, [(soft(line, 0.008), what, deep) for line, what, deep in planks], deep=0.05, fine=fine)
        # Steps up to the door, before the wheel.
        if fine:
            for z in (0.52, 0.80):
                block(bag, (0.05, 0.17, 0.035), (1.225, 3.085, z), "galvanised", 0.008)
        # Visor over the screen.
        block(bag, (2.10 / 2, 0.20, 0.028), (2.10 / 4, 3.145, 2.735), "black", 0.012, about("x", -16), lambda p: np.stack([p[:, 0], p[:, 1] - 0.45 * np.clip(p[:, 0], 0, 1) ** 2 * 0.8, p[:, 2]], 1), fine=fine)
        self.mirrors(bag, fine)
        if fine:
            self.trimmings(bag)

    def mirrors(self, bag, fine):
        at = (1.475, 3.075, 2.100)
        turn = about("z", -10)
        block(bag, (0.215, 0.105, 0.430), at, "plastic", 0.035, turn, fine=fine)
        block(bag, (0.215, 0.105, 0.190), (at[0], at[1], at[2] - 0.345), "plastic", 0.035, turn, fine=fine)
        for z, high in ((at[2], 0.385), (at[2] - 0.345, 0.15)):
            h = np.array([0.092, 0, high / 2])
            places = np.array([(a * h[0], -0.0540, c * h[2]) for a, c in ((-1, -1), (1, -1), (1, 1), (-1, 1))]) @ turn.T + [at[0], at[1], z]
            bag.add(places, np.tile(turn @ -Y, (4, 1)), [(0, 1, 2), (0, 2, 3)], "chrome")
        if fine:
            for z in (at[2] + 0.245, at[2] - 0.46):
                tube(bag, [(1.19, 3.02, z + (0.03 if z > 2 else -0.0)), (1.36, 3.07, z), (1.475, 3.075, z)], 0.014, "ink", 6)
            tube(bag, [(1.475, 3.075, at[2] + 0.245), (1.475, 3.075, at[2] + 0.2)], 0.014, "ink", 6)

    def trimmings(self, bag):
        # Handle, rail, wiper, washer, a marker on the flank, and the seams of the roof.
        block(bag, (0.022, 0.150, 0.026), (1.244, 1.910, 1.470), "black", 0.008)
        block(bag, (0.016, 0.022, 0.034), (1.236, 1.850, 1.470), "black", 0.006)
        block(bag, (0.016, 0.022, 0.034), (1.236, 1.970, 1.470), "black", 0.006)
        tube(bag, [(1.225, 1.70, 1.25), (1.275, 1.70, 1.30), (1.255, 1.70, 2.30), (1.20, 1.70, 2.36)], 0.015, "galvanised", 6)
        path = lift(deeper(self.skin, -0.030), self.wrap, [self.wrap.f(x, z) for x, z in ((0.16, 1.655), (0.40, 1.700), (0.66, 1.760), (0.86, 1.830))])
        tube(bag, path, 0.008, "ink", 5)
        block(bag, (0.06, 0.05, 0.05), path[0], "ink", 0.01)
        block(bag, (0.014, 0.080, 0.036), (1.250, 1.62, 1.08), "led_turn", 0.005, fine=False)
        for x in (0.62, 0.86):  # clearance lamps in the edge of the roof
            block(bag, (0.10, 0.035, 0.030), (x, 2.99 - 0.1 * x * x + 0.005, 2.845 - 0.04 * x), "led_side", 0.006, fine=False)

    def inside(self, bag):
        """What one sees through the screen: dark lining, seats, dashboard. The driver comes apart from it."""
        block(bag, (2.36, 0.05, 1.05), (0, BACK + 0.075, 1.40), "trim", 0.01, fine=False)
        for x in (-0.89, 0.89):
            block(bag, (0.56, 0.05, 0.60), (x, BACK + 0.075, 2.20), "trim", 0.01, fine=False)
        block(bag, (2.36, 0.05, 0.30), (0, BACK + 0.075, 2.63), "trim", 0.01, fine=False)
        block(bag, (2.20, 1.35, 0.03), (0, 2.28, 2.745), "trim", 0.01, fine=False)
        block(bag, (2.36, 1.75, 0.05), (0, 2.34, 1.215), "dark", 0.01, fine=False)
        block(bag, (0.70, 1.30, 0.34), (0, 2.10, 1.36), "trim", 0.05)  # over the engine
        for side in (-1, 1):
            block(bag, (0.05, 1.30, 0.36), (side * 1.175, 2.40, 1.36), "trim", 0.02)
            st.seat(bag, (side * 0.70, 2.05, 1.66), wide=0.52, tall=0.62)
            block(bag, (0.40, 0.42, 0.32), (side * 0.70, 2.00, 1.42), "dark", 0.02, fine=False)
        block(bag, (2.24, 0.36, 0.34), (0, 3.015, 1.500), "trim", 0.06, swell=lambda p: np.stack([p[:, 0], p[:, 1] - 0.35 * np.abs(p[:, 0]) ** 3 * (p[:, 1] > 0), p[:, 2]], 1))
        block(bag, (0.50, 0.08, 0.17), (-0.70, 2.83, 1.700), "ink", 0.03, about("x", 20))
        block(bag, (0.38, 0.012, 0.10), (-0.70, 2.785, 1.695), "dash", 0.004, about("x", 20), fine=False)
        block(bag, (0.20, 0.03, 0.14), (-0.28, 2.82, 1.720), "ink", 0.01, about("z", 18))
        block(bag, (0.17, 0.006, 0.11), (-0.285, 2.803, 1.720), "dash", 0.002, about("z", 18), fine=False)
        st.steering(bag, (-0.70, 2.63, 1.745), 42, 0.215)

    def driver(self):
        bag = Bag()
        st.person(bag, (-0.70, 2.07, 1.70), "coat_a", "wool", (-0.70, 2.63, 1.745))
        return bag

    def snow(self, bag):
        rim = self.rim(2.86)
        rim[:, 1] = np.clip(rim[:, 1], BACK + 0.03, None)
        st.loaf(bag, self.skin, None, np.concatenate([rim, rim[::-1][1:-1] * [-1, 1]]), 0.20, cell=0.16, chart=TOP)


# --- The chassis ----------------------------------------------------------------------------------------------

def chassis(bag, fine=True, sides=True):
    """The right half of frame, axles and wings. What differs from side to side is in `boxes`."""
    block(bag, (0.085, 7.05, 0.270), (0.415, -0.50, 0.905), "ink", 0.01, fine=False)
    block(bag, (0.42, 0.10, 0.20), (0.21, 3.05, 0.86), "ink", fine=False)
    for y in (1.35, -0.20, -1.75, -3.55, END + 0.07) if fine else (END + 0.07,):
        block(bag, (0.40, 0.10, 0.18), (0.20, y, 0.90), "ink", fine=False)
    # Springs and axles
    for y in (FRONT, REAR):
        turned(bag, [(0.085, 0), (0.085, 0.95)], "ink", 10 if fine else 5, at=(0, y, R))
        if fine:
            long = np.linspace(-0.62, 0.62, 9)
            for k, share in enumerate((1.0, 0.82, 0.62, 0.42)):
                t = long * share
                path = np.stack([np.full(9, 0.415), y + t, R + 0.15 - 0.022 * k + 0.16 * (t / 0.62) ** 2], 1)
                for a, c in zip(path[:-1], path[1:]):
                    way = c - a
                    block(bag, (0.085, np.linalg.norm(way) + 0.004, 0.019), (a + c) / 2, "steel", turn=about("x", math.degrees(math.atan2(way[2], way[1]))), fine=False)
            for a in (-0.055, 0.055):
                block(bag, (0.11, 0.022, 0.26), (0.415, y + a, R + 0.09), "ink", fine=False)
    if fine:
        turned(bag, [(0, 0.20), (0.15, 0.17), (0.21, 0.05), (0.21, 0)], "ink", 16, at=(0, REAR, R))
        tube(bag, [(0.0, 1.5, 0.78), (0.0, -2.4, 0.56)], 0.055, "steel", 8)
    block(bag, (0.45, 1.30, 0.62), (0.225, 2.25, 0.84), "dark", 0.05, fine=False)  # the engine
    # Wing over the double wheels: a bent sheet with a lip and a flap behind it.
    wing(bag, REAR, fine)
    # Inside of the front arch
    st.well(bag, (FRONT, R), ARCH + 0.02, 0.50, 1.20, fine)


def wing(bag, y, fine, r=0.600, inner=0.620, outer=1.245):
    steps = 14 if fine else 7
    for thick, light in ((0, 1), (-0.012, -1)) if fine else ((0, 1),):
        turned(bag, [(r + thick, outer), (r + thick, inner)][::1 if light > 0 else -1], "plastic", steps, at=(0, y, R + 0.03), arc=(-math.pi * 0.40, math.pi * 0.40))
    if fine:
        turned(bag, [(r + 0.004, outer - 0.002), (r - 0.050, outer + 0.004)], "plastic", steps, at=(0, y, R + 0.03), arc=(-math.pi * 0.40, math.pi * 0.40))
    flap(bag, (0.935, y - 0.615, 0.60), 0.60, 0.66, fine)


def flap(bag, at, wide, high, fine=True):
    """A mud flap, a little blown back at its foot."""
    x, y, z = at
    block(bag, (wide, 0.014, high), (x, y, z - 0.03), "rubber", turn=about("x", -4), fine=False)
    if fine:
        block(bag, (wide, 0.030, 0.035), (x, y + 0.012, z + high / 2 - 0.03), "galvanised", 0.005, fine=False)


def wheels(fine=True):
    """The front wheel, and the double one behind: its outer face lies deep, its inner tyre stands apart from the other."""
    front = st.wheel(R, TYRE, RIM, "lorry", fine, bright="galvanised")
    back = Bag()
    w = TYRE * 0.90
    for x, turn in ((w * 0.54, 1), (-w * 0.54, -1)):
        tyre = Bag()
        if fine:
            dished(tyre, w, turn > 0)
        else:
            turned(tyre, [(R * 0.93, -w / 2), (R, -w * 0.4), (R, w * 0.4), (R * 0.93, w / 2), (RIM + 0.01, w * 0.45)], "rubber", 18, smooth=50)
            turned(tyre, [(RIM + 0.01, w * 0.45), (RIM * 0.9, w * 0.35), (0.16, -0.06), (0.14, 0.07), (0, 0.08)], ["galvanised", "dark", "galvanised", "galvanised"], 18)
        back.take(tyre, (x, 0, 0), np.diag([turn, 1.0, 1.0]) if turn < 0 else None)
    return front, back


def dished(bag, wide, outer):
    """One of the two tyres of a double wheel, with its rim."""
    w, side = wide / 2, R - RIM
    line = [(RIM - 0.004, -w * 0.80), (RIM + side * 0.16, -w * 0.93), (RIM + side * 0.48, -w * 1.02), (RIM + side * 0.78, -w * 0.98), (R * 0.975, -w * 0.86), (R - 0.0015, -w * 0.72)]
    tread = []
    for x in (-0.44, 0.0, 0.44):
        tread += [(R, w * x - 0.008), (R - 0.012, w * x - 0.006), (R - 0.012, w * x + 0.006), (R, w * x + 0.008)]
    turned(bag, [*line, *tread, *[(q, -x) for q, x in line[::-1]]], "rubber", 48, smooth=42)
    for i in range(48):  # bars on the shoulder
        a = math.tau * (i + 0.5) / 48
        for sign in (1, -1):
            rows, half = [(R + 0.0015, w * 0.66), (R * 0.975 + 0.004, w * 0.868), (R * 0.94 + 0.003, w * 0.95)], 0.017 / R
            places = [(sign * x, q * math.sin(a + d), q * math.cos(a + d)) for q, x in rows for d in (-half, half)]
            light = [(sign * n, m * math.sin(a), m * math.cos(a)) for m, n in ((1, 0.15), (0.75, 0.65), (0.35, 0.94)) for _ in (0, 1)]
            bag.add(places, light, [(0, 1, 3), (0, 3, 2), (2, 3, 5), (2, 5, 4)], "rubber")
    turned(bag, [(RIM + 0.012, w * 0.84), (RIM + 0.012, w * 0.93), (RIM - 0.004, w * 0.90), (RIM - 0.014, w * 0.70), (RIM - 0.030, -w * 0.30), (0.20, -w * 0.52), (0.155, -w * 0.52)], "galvanised", 40, smooth=40)
    if not outer:
        return
    for i in range(10):  # the holes, drawn dark, and the nuts
        a = math.tau * (i + 0.5) / 10
        s = np.linspace(0, math.tau, 10, endpoint=False)
        x = -w * 0.43
        places = np.stack([np.full(10, x), 0.222 * math.sin(a) + 0.027 * np.sin(s), 0.222 * math.cos(a) + 0.027 * np.cos(s)], 1)
        bag.add(np.concatenate([[places.mean(0)], places]), np.tile(X, (11, 1)), [(0, k + 1, (k + 1) % 10 + 1) for k in range(10)], "dark")
        b = math.tau * i / 10
        turned(bag, [(0.015, -w * 0.52), (0.015, -w * 0.52 + 0.028), (0, -w * 0.52 + 0.032)], "steel", 6, at=(0, 0.172 * math.sin(b), 0.172 * math.cos(b)))
    turned(bag, [(0.155, -w * 0.52), (0.125, -w * 0.40), (0.120, w * 0.35), (0.100, w * 0.52), (0, w * 0.55)], "ink", 20, smooth=35)


def boxes(bag, fine=True):
    """What hangs on the frame: fuel on the left, batteries and air on the right, a pipe behind the cab. Not the same on both sides."""
    f = fine
    # Fuel: a drum of checkered alloy with straps
    turned(bag, [(0.0, 0.48), (0.24, 0.47), (0.27, 0.44), (0.27, -0.44), (0.24, -0.47), (0.0, -0.48)][::-1], "galvanised", 20 if f else 8, at=(-0.865, 1.18 - 0.05, 0.720), axis="y")
    if f:
        for y in (0.82, 1.42):
            turned(bag, [(0.276, 0.025), (0.276, -0.025)][::-1], "ink", 20, at=(-0.865, y, 0.720), axis="y")
            block(bag, (0.44, 0.05, 0.05), (-0.64, y, 0.980), "ink", fine=False)
        turned(bag, [(0.05, 0), (0.05, 0.03), (0, 0.035)], "ink", 12, at=(-0.865, 1.25, 0.985), axis="z")
    # Batteries under a lid with a grip, and two tanks of air
    block(bag, (0.50, 0.66, 0.46), (0.90, 1.16, 0.74), "plastic", 0.03, fine=f)
    if f:
        block(bag, (0.52, 0.68, 0.06), (0.90, 1.16, 0.955), "plastic", 0.02)
        for z in (0.62, 0.72, 0.82):
            block(bag, (0.012, 0.50, 0.030), (1.152, 1.16, z), "ink", 0.005)
    pipe = [(-0.62, 1.30, 0.95), (-0.95, 1.30, 1.00), (-1.02, 1.30, 1.10), (-1.02, 1.30, 2.60), (-1.02, 1.24, 2.76), (-1.02, 1.12, 2.84)]
    tube(bag, pipe, 0.050, "steel", 10 if f else 5)
    turned(bag, [(0.095, 1.25), (0.095, 2.20)], "galvanised", 14 if f else 6, at=(-1.02, 1.30, 0), axis="z")
    if f:
        turned(bag, [(0.05, 1.22), (0.095, 1.25)], "galvanised", 14, at=(-1.02, 1.30, 0), axis="z")
        turned(bag, [(0.095, 2.20), (0.05, 2.23)], "galvanised", 14, at=(-1.02, 1.30, 0), axis="z")


def stripes(bag, at, wide, high, out, side=1, n=5, turn=None):
    """A board of red and white slanting stripes that throw light back. `out` is 1 ahead, -1 back; the stripes fall to `side`."""
    turn = np.eye(3) if turn is None else turn
    block(bag, (wide + 0.02, 0.014, high + 0.02), at, "ink", turn=turn, fine=False)
    step = wide / n
    lean = high * 0.8 * side
    for i in range(-3, n + 3):
        quad = [(i * step, 0), ((i + 1) * step, 0), ((i + 1) * step + lean, high), (i * step + lean, high)]
        line = clip(clip(quad, 0, 0, 1), 0, wide, -1)
        if len(line) < 3:
            continue
        p = np.array([(x - wide / 2, out * 0.0085, z - high / 2) for x, z in line]) @ np.asarray(turn).T + np.asarray(at, float)
        bag.add(p, np.tile(np.asarray(turn) @ (Y * out), (len(p), 1)), [(0, k, k + 1) for k in range(1, len(p) - 1)], "stripe_red" if i % 2 else "stripe")


def clip(line, axis, edge, sign):
    out = []
    for a, b in zip(line, line[1:] + line[:1]):
        da, db = (a[axis] - edge) * sign, (b[axis] - edge) * sign
        if da >= 0:
            out.append(a)
        if da * db < 0:
            t = da / (da - db)
            out.append(tuple(np.array(a) + (np.array(b) - np.array(a)) * t))
    return out


def tail(bag, z=0.86, fine=True, boards=False):
    """The right half of what is at the back: underrun bar, lamps of two planks."""
    block(bag, (1.15, 0.10, 0.13), (0.575, END - 0.03, 0.56), "galvanised", 0.02, fine=fine)
    block(bag, (0.06, 0.08, 0.34), (0.45, END - 0.02, 0.72), "ink", fine=False)
    for high in (z, 1.235) if boards else (z,):  # what lamps and boards hang on
        block(bag, (1.16, 0.055, 0.06), (0.58, END + 0.035, high), "ink", 0.01, fine=False)
    if boards:
        for x in (0.44, 1.10):
            block(bag, (0.05, 0.05, 0.50), (x, END + 0.045, 1.06), "ink", fine=False)
    x = 0.97
    block(bag, (0.46, 0.07, 0.205), (x, END - 0.035, z), "ink", 0.02, fine=fine)
    for dz, parts in ((0.046, (("led_tail", -0.045, 0.29), ("led_turn", 0.155, 0.10))), (-0.046, (("led_brake", -0.045, 0.29), ("led_reverse", 0.155, 0.10)))):
        for what, dx, wide in parts:
            block(bag, (wide, 0.014, 0.066), (x + dx, END - 0.076, z + dz), what, 0.006, fine=False)


# --- The plough -------------------------------------------------------------------------------------------------

HOP = (1.02, -3.42)  # where the hopper begins and ends
RAKE = 0.27  # radians the blade is turned, so that its right end is further back


def hopper(bag, fine=True):
    """The right half: a wide trough that narrows to a screw at its foot, with ribs, and brine tanks where it leaves room."""
    y0, y1 = HOP
    line = [(0.24, 1.22), (0.30, 1.30), (1.06, 2.02), (1.16, 2.16), (1.18, 2.62), (1.18, 2.70)]
    places = np.array([(x, y, z) for x, z in line for y in (y0, y1)])
    for i in range(len(line) - 1):
        a, c = np.array(line[i]), np.array(line[i + 1])
        n = unit(np.array([(c - a)[1], 0, -(c - a)[0]]))
        bag.add(places[2 * i:2 * i + 4], np.tile(n, (4, 1)), [(0, 1, 2), (1, 2, 3)], "paint")
    for y, way in ((y0, 1), (y1, -1)):  # the ends
        p = np.array([(0, y, 1.22), *[(x, y, z) for x, z in line], (0, y, 2.70)])
        bag.add(p, np.tile(Y * way, (len(p), 1)), [(0, k, k + 1) for k in range(1, len(p) - 1)], "paint")
    # Inside, over the load
    bag.add([(1.15, y0 - 0.02, 2.70), (1.15, y1 + 0.02, 2.70), (1.10, y1 + 0.02, 2.44), (1.10, y0 - 0.02, 2.44)], np.tile(-X, (4, 1)), [(0, 1, 2), (0, 2, 3)], "paint")
    # Rails and ribs
    block(bag, (0.075, y0 - y1 + 0.06, 0.085), (1.185, (y0 + y1) / 2, 2.690), "paint", 0.015, fine=fine)
    for y in (y0, y1):
        block(bag, (1.20, 0.075, 0.085), (0.60, y, 2.690), "paint", 0.015, fine=fine)
    many = 7 if fine else 4
    for y in np.linspace(y0 - 0.03, y1 + 0.03, many):
        block(bag, (0.060, 0.055, 0.62), (1.195, y, 2.36), "paint", fine=False)
        a, c = np.array([1.19, 2.06]), np.array([0.36, 1.25])
        mid, way = (a + c) / 2, c - a
        block(bag, (0.050, 0.055, np.linalg.norm(way) + 0.03), (mid[0] + 0.02, y, mid[1] - 0.02), "paint", turn=about("y", math.degrees(math.atan2(way[0], way[1])) + 180), fine=False)
    if fine:
        for y in np.linspace(y0 - 0.15, y1 + 0.15, 4):
            block(bag, (0.10, 0.12, 0.30), (0.46, y, 1.15), "ink", 0.01, fine=False)
    # Brine: three tanks a side
    for y, long in ((0.36, 1.02), (-0.72, 1.02)) + (((-1.60, 0.62),) if fine else ()):
        block(bag, (0.40, long, 0.52), (1.00, y, 1.465), "tank", 0.09, swell=lambda p: np.stack([p[:, 0] - 0.55 * (p[:, 0] < 0) * (p[:, 2] < 0) - 0.0, p[:, 1], p[:, 2]], 1) if True else p, fine=fine)
        if fine:
            for d in (-0.28, 0.0, 0.28):
                if abs(d) < long / 2 - 0.1:
                    block(bag, (0.43, 0.035, 0.50), (1.00, y + d, 1.465), "tank", 0.06)
            turned(bag, [(0.07, 0), (0.07, 0.035), (0, 0.04)], "ink", 12, at=(1.03, y + long * 0.3, 1.725), axis="z")
    block(bag, (0.46, 2.85 if fine else 2.2, 0.05), (1.00, -0.50, 1.185), "ink", 0.01, fine=False)
    # Grid over the load
    if fine:
        for y in np.linspace(y0 - 0.25, y1 + 0.25, 12):
            block(bag, (1.16, 0.014, 0.030), (0.58, y, 2.665), "galvanised", fine=False)
        for x in (0.25, 0.55, 0.85):
            block(bag, (0.014, y0 - y1 - 0.08, 0.030), (x, (y0 + y1) / 2, 2.675), "galvanised", fine=False)
    block(bag, (0.06, y0 - y1 - 0.04, 0.05), (0.03, (y0 + y1) / 2, 2.700), "paint", fine=False)


def load(bag, y0, y1, half, high, heap, stuff, seed=4, fine=True, cell=0.16):
    """Salt, sand or snow in a trough: lumpy, highest in the middle."""
    dice = np.random.default_rng(seed)
    nx, ny = (13, max(int((y0 - y1) / cell), 4)) if fine else (5, 7)
    xs, ys = np.linspace(-half, half, nx), np.linspace(y1, y0, ny)
    gx, gy = np.meshgrid(xs, ys, indexing="ij")
    t = np.clip(1 - (gx / half) ** 2, 0, 1) * np.clip(np.minimum(gy - y1, y0 - gy) / 0.6, 0, 1)
    waves = sum(np.sin(gx * a + b) * np.sin(gy * c + d) for a, b, c, d in dice.uniform(1, 4.5, (5, 4))) / 5
    gz = high + heap * np.sqrt(t) * (0.8 + 0.35 * waves) + 0.02 * dice.standard_normal(gx.shape) * (t > 0)
    p = np.stack([gx, gy, gz], -1)
    n = np.cross(np.gradient(p, axis=0), np.gradient(p, axis=1))
    i, j = (g.ravel() for g in np.meshgrid(np.arange(nx - 1), np.arange(ny - 1), indexing="ij"))
    a = i * ny + j
    bag.add(p.reshape(-1, 3), n.reshape(-1, 3), np.concatenate([np.stack([a, a + ny, a + ny + 1], 1), np.stack([a, a + ny + 1, a + 1], 1)]), stuff)


BEACONS = [(-0.66, 2.40, 2.985), (0.66, 2.40, 2.985), (-0.98, -3.62, 2.800)]


def plough_back(bag, fine=True):
    """Everything on a plough that is not the same on both sides."""
    f = fine
    load(bag, HOP[0] - 0.02, HOP[1] + 0.02, 1.10, 2.42, 0.22, "salt", fine=f)
    # Spreader: a chute from the foot of the trough to the disc.
    y = -3.86
    block(bag, (0.62, 0.52, 0.36), (0, -3.62, 1.22), "ink", 0.03, fine=f)
    block(bag, (0.44, 0.34, 0.62), (0, y, 0.86), "galvanised", 0.02, swell=lambda p: np.stack([p[:, 0] * (0.72 + 0.28 * p[:, 2]), p[:, 1] * (0.75 + 0.25 * p[:, 2]) - 0.2 * (p[:, 2] < 0), p[:, 2]], 1), fine=f)
    if f:
        turned(bag, [(0.10, 0), (0.10, 0.20), (0.07, 0.22), (0, 0.22)], "ink", 14, at=(0.10, -3.93, 1.28), axis="z")  # its motor
        for x in (-0.20, 0.20):
            tube(bag, [(x, -3.60, 1.10), (x * 1.5, -3.9, 0.98), (x, -4.0, 0.70), (x * 0.4, -3.98, 0.56)], 0.014, "ink", 5)
    # Boards with stripes, and a plate between them
    for side in (-1, 1):
        stripes(bag, (side * 0.90, END - 0.02, 1.245), 0.62, 0.40, -1, side)
    st.plate(bag, (0.02, END - 0.10, 0.700), -1, frame=f)
    block(bag, (0.50, 0.02, 0.05), (0.02, END - 0.06, 0.700), "ink", fine=False)
    # Ladder on the left, up to a walk at the rim
    for x in (-1.02, -0.66):
        tube(bag, [(x, END + 0.04, 1.44), (x, -3.62, 2.60), (x, -3.50, 2.95), (x, -3.20, 2.99)], 0.018, "galvanised", 6 if f else 4)
    for t in np.linspace(0.06, 0.97, 5 if f else 3):
        p = (1 - t) * np.array([0, END + 0.04, 1.44]) + t * np.array([0, -3.62, 2.60])
        block(bag, (0.36, 0.035, 0.022), (-0.84, p[1], p[2]), "galvanised", fine=False)
    # A bar across the back with two work lamps and the third beacon
    block(bag, (2.10, 0.05, 0.05), (0, -3.60, 2.755), "ink", 0.01, fine=False)
    for x in (-0.42, 0.95):
        work_lamp(bag, (x, -3.66, 2.69), -1, 24, f)
    # The bar of beacons on the cab
    block(bag, (1.62, 0.13, 0.045), (0, 2.40, 2.962), "plastic", 0.015, fine=f)
    for side in (-1, 1):
        block(bag, (0.05, 0.10, 0.06), (side * 0.50, 2.40, 2.92), "ink", fine=False)
        # Raised lamps: the blade hides those in the bumper.
        tube(bag, [(side * 0.72, 3.33, 1.56), (side * 0.74, 3.46, 1.50), (side * 0.72, 3.50, 1.54)], 0.016, "ink", 5)
        work_lamp(bag, (side * 0.72, 3.50, 1.60), 1, 6, f, 0.25)
    for at in BEACONS:
        beacon(bag, at, f)
    tarp(bag, f)
    # Plate to hang the blade on, and its rams
    block(bag, (0.95, 0.07, 0.50), (0, 3.465, 0.66), "ink", 0.015, fine=f)
    st.plate(bag, (0.0, 3.405, 1.040), 1, 0, False, frame=f)
    if f:
        for x in (-0.36, 0.36):
            block(bag, (0.06, 0.16, 0.12), (x, 3.53, 0.50), "ink", 0.01, fine=False)
        for k, x in enumerate((-0.16, -0.09, 0.09, 0.16)):  # hoses
            tube(bag, [(x, 3.44, 0.86), (x * 1.3, 3.58, 0.93), (x * 1.5, 3.66, 0.80 - 0.02 * k), (x * 1.3, 3.70, 0.62)], 0.011, "ink", 5)


def tarp(bag, fine):
    """A rolled sheet along the left rim."""
    turned(bag, [(0.0, 0.02), (0.060, 0.0), (0.066, -2.0), (0.058, -4.28), (0.0, -4.30)][::-1], "tarp", 12 if fine else 5, at=(-1.17, HOP[0] - 0.05, 2.79), axis="y", smooth=50)
    if fine:
        for y in (0.4, -0.9, -2.2, -3.1):
            turned(bag, [(0.070, 0.02), (0.070, -0.02)][::-1], "ink", 12, at=(-1.17, y, 2.79), axis="y")


def work_lamp(bag, at, out, lean, fine=True, wide=0.19):
    turn = about("x", lean * (-out))
    block(bag, (wide, 0.075, 0.13), at, "ink", 0.018, turn, fine=fine)
    block(bag, (wide - 0.035, 0.008, 0.095), np.asarray(at) + turn @ np.array([0, out * 0.040, 0]), "work" if out > 0 else "led_reverse", 0.003, turn, fine=False)


def beacon(bag, at, fine):
    """A foot and an amber dome. What turns inside is a part of its own."""
    turned(bag, [(0.085, 0), (0.085, 0.030), (0.070, 0.040)], "ink", 16 if fine else 6, at=at, axis="z")
    dome = Bag()
    turned(dome, [(0.070, 0.040), (0.068, 0.130), (0.052, 0.175), (0.024, 0.192), (0, 0.194)], "amber", 16 if fine else 6, axis="z", smooth=60)
    for places, light, faces, kinds, extra in dome.lists["body"]:
        bag.lists["glass" if fine else "body"].append((places + np.asarray(at, float), light, faces, kinds, extra))


def beam():
    """What turns in a beacon: a bulb before a mirror, bright on one side."""
    bag = Bag()
    block(bag, (0.072, 0.014, 0.085), (0, -0.008, 0.095), "chrome", 0.004, fine=False)
    block(bag, (0.052, 0.020, 0.060), (0, 0.014, 0.095), "amber_lit", 0.006, fine=False)
    return bag


def blade(fine=True):
    """Blade and push frame. Its origin is where the frame hangs on the truck, so turning it about x lifts the blade."""
    hang = np.array([0.0, 3.52, 0.50])
    bag = Bag()
    c, s = math.cos(-RAKE), math.sin(-RAKE)
    turn = np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])
    middle = np.array([0, 3.97, 0.0])
    half = 1.72
    put = lambda p: np.asarray(p, float) @ turn.T + middle - hang
    profile = curve((0.05, 0.085), (0.30, -0.040), (0.55, -0.075), (0.80, -0.030), (1.02, 0.100))  # how far ahead at each height
    zs = np.linspace(0.11, 1.0, 9 if fine else 4)
    xs = np.linspace(-half, half, 15 if fine else 3)
    grow = lambda x: 1.0 - 0.10 * (x / half)  # higher at its right end, where the snow leaves it
    grow = lambda x: 1.0 + 0.16 * (x / half)
    gx, gz = np.meshgrid(xs, zs, indexing="ij")
    for off, sign, what in ((0.0, 1, "blade"), (-0.016, -1, "blade")):
        y = profile(gz) + off
        p = np.stack([gx, y, 0.11 + (gz - 0.11) * grow(gx)], -1)
        n = np.cross(np.gradient(p, axis=0), np.gradient(p, axis=1)) * -1
        n *= np.sign(n[..., 1:2]) * sign
        m = len(zs)
        i, j = (g.ravel() for g in np.meshgrid(np.arange(len(xs) - 1), np.arange(m - 1), indexing="ij"))
        a = i * m + j
        faces = np.concatenate([np.stack([a, a + m, a + m + 1], 1), np.stack([a, a + m + 1, a + 1], 1)])
        bag.add(put(p.reshape(-1, 3)), n.reshape(-1, 3) @ turn.T, faces, what)
    rim = [(x, float(profile(1.0)) - 0.008, 0.11 + 0.89 * grow(x)) for x in np.linspace(-half, half, 7 if fine else 2)]
    tube(bag, put(rim), 0.022, "blade", 6 if fine else 4)
    box = lambda size, at, what, r=0.01, more=None, fine_=False: block(bag, size, put([at])[0], what, r, turn if more is None else turn @ more, fine=fine_ and fine)
    # Cutting edge: four steels with bolts, worn bright, over a strip of rubber
    for i in range(4 if fine else 1):
        wide = 2 * half / (4 if fine else 1)
        x = -half + wide * (i + 0.5)
        box((wide - 0.012, 0.022, 0.15), (x, 0.060, 0.120), "steel", more=about("x", 24))
        for d in (-0.3, 0.3) if fine else ():
            box((0.030, 0.012, 0.030), (x + d, 0.076, 0.150), "ink", more=about("x", 24))
    box((2 * half, 0.030, 0.06), (0, 0.040, 0.050), "rubber")
    # Ribs and two long beams on its back
    for x in np.linspace(-1.55, 1.55, 8 if fine else 3):
        g = float(grow(x))
        for z0, z1 in ((0.16, 0.42), (0.42, 0.70), (0.70, 0.97)) if fine else ((0.16, 0.97),):
            a = np.array([profile((z0)) - 0.065, 0.11 + (z0 - 0.11) * g])
            b = np.array([profile((z1)) - 0.065, 0.11 + (z1 - 0.11) * g])
            w = b - a
            box((0.026, 0.120, np.linalg.norm(w) + 0.01), (x, *((a + b) / 2)), "blade", more=about("x", math.degrees(math.atan2(-w[0], w[1]))))
    for z in (0.36, 0.74):
        box((2 * half - 0.15, 0.085, 0.085), (0, -0.135, z), "ink", 0.012, fine_=True)
    # End plates, and rods with a flag so that the driver sees where it ends
    for side in (-1, 1):
        x = side * (half - 0.03)
        tube(bag, put([(x, 0.02, 0.9), (x, 0.0, 1.30 + 0.1 * side), (x + side * 0.02, -0.02, 1.62 + 0.1 * side)]), 0.010, "ink", 5)
        box((0.012, 0.15, 0.13), (x + side * 0.018, -0.09, 1.54 + 0.1 * side), "stripe_red")
        # A patch of stripes on the face
        panel(bag, put, profile, grow, x - side * 0.44, 0.74, side, turn)
    if fine:  # the push frame: an A from the truck to a ring behind the blade, and three rams
        for side in (-1, 1):
            tube(bag, [np.array([side * 0.36, 0.0, 0.0]), put([(side * 0.10, -0.24, 0.40)])[0]], 0.042, "ink", 8)
            ram(bag, np.array([side * 0.42, 0.06, 0.06]), put([(side * 0.95, -0.17, 0.40)])[0])
        turned(bag, [(0.13, -0.05), (0.13, 0.05), (0.0, 0.05)], "ink", 16, at=put([(0, -0.22, 0.41)])[0], axis="z")
        ram(bag, np.array([0.0, 0.02, 0.36]), put([(0, -0.16, 0.72)])[0])
        for side in (-1, 1):  # small wheels that carry it
            at = put([(side * 1.15, -0.42, 0.17)])[0]
            turned(bag, [(0.10, -0.04), (0.165, -0.04), (0.165, 0.04), (0.10, 0.04)], "rubber", 18, at=at)
            turned(bag, [(0, -0.03), (0.10, -0.03)], "galvanised", 14, at=at)
            turned(bag, [(0.10, 0.03), (0, 0.03)], "galvanised", 14, at=at)
            tube(bag, [at, at + [0, 0, 0.26], put([(side * 1.15, -0.16, 0.40)])[0]], 0.026, "ink", 6)
    return bag, hang


def panel(bag, put, profile, grow, x, z, side, turn, wide=0.74, high=0.26, n=6):
    """Stripes that lie on the curved face of the blade."""
    step, lean = wide / n, high * 0.9 * -side
    for i in range(-3, n + 3):
        quad = [(i * step, 0), ((i + 1) * step, 0), ((i + 1) * step + lean, high), (i * step + lean, high)]
        line = clip(clip(quad, 0, 0, 1), 0, wide, -1)
        if len(line) < 3:
            continue
        def at(u, v):
            zz = z - high / 2 + v
            return (x - wide / 2 + u, float(profile(zz)) + 0.006, 0.11 + (zz - 0.11) * float(grow(x - wide / 2 + u)))
        p = put([at(*q) for q in line])
        bag.add(p, np.tile(turn @ np.array([0, 0.98, -0.2]), (len(p), 1)), [(0, k, k + 1) for k in range(1, len(p) - 1)], "stripe_red" if i % 2 else "stripe")


def ram(bag, a, b):
    """A hydraulic cylinder from a to b: a painted barrel and a bright rod."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    mid = a + (b - a) * 0.58
    tube(bag, [a, mid], 0.036, "ink", 9)
    tube(bag, [mid, b], 0.018, "chrome", 8)
    for p in (a, b):
        block(bag, (0.07, 0.07, 0.07), p, "ink", 0.02)


def brush():
    """A roller of bristles round X, as long as the truck is wide. Its rows wind round it, so that one sees it turn."""
    bag = Bag()
    half, rings, around = 1.10, 21, 36
    t = np.linspace(-half, half, rings)
    a = np.linspace(0, math.tau, around, endpoint=False)
    gt, ga = np.meshgrid(t, a, indexing="ij")
    wave = np.sin(6 * ga + gt * 4.2)
    r = 0.315 + 0.030 * np.sign(wave) * np.abs(wave) ** 0.5
    p = np.stack([gt, r * np.sin(ga), r * np.cos(ga)], -1)
    n = np.stack([0 * gt, np.sin(ga) - 0.6 * np.cos(6 * ga + gt * 4.2) * np.cos(ga), np.cos(ga) + 0.6 * np.cos(6 * ga + gt * 4.2) * np.sin(ga)], -1)
    i, j = (g.ravel() for g in np.meshgrid(np.arange(rings - 1), np.arange(around), indexing="ij"))
    k = (j + 1) % around
    q = lambda i, j: i * around + j
    kinds = np.where(wave > 0.0, "bristle", "dark").ravel()
    bag.add(p.reshape(-1, 3), n.reshape(-1, 3), np.concatenate([np.stack([q(i, j), q(i, k), q(i + 1, k)], 1), np.stack([q(i, j), q(i + 1, k), q(i + 1, j)], 1)]), "bristle")
    for side in (-1, 1):
        turned(bag, [(0.335, 0), (0.09, 0.012), (0.09, 0.07), (0, 0.07)] if side > 0 else [(0, -0.07), (0.09, -0.07), (0.09, -0.012), (0.335, 0)], ["bristle", "ink", "ink"] if side > 0 else ["ink", "ink", "bristle"], 24, at=(side * half, 0, 0))
    return bag


BRUSH = ((0.0, 0.08, 0.335), 0.36)  # its middle, and how far it is turned


def brush_frame(bag, fine):
    at, turn = np.array(BRUSH[0]), about("z", -math.degrees(BRUSH[1]))
    put = lambda p: np.asarray(p, float) @ turn.T + at
    hood = np.radians(np.linspace(-62, 62, 9 if fine else 4))
    for sign in (1, -1) if fine else (1,):
        places = np.array([(x, 0.385 * math.sin(a), 0.385 * math.cos(a)) for a in hood for x in (-1.14, 1.14)])
        light = np.array([(0, math.sin(a), math.cos(a)) for a in hood for _ in (0, 1)]) * sign
        bag.add(put(places), light @ turn.T, [q for k in range(len(hood) - 1) for q in ((2 * k, 2 * k + 1, 2 * k + 3), (2 * k, 2 * k + 3, 2 * k + 2))], "paint")
    for side in (-1, 1):
        block(bag, (0.030, 0.46, 0.26), put([(side * 1.155, 0, 0.19)])[0], "paint", 0.01, turn, fine=fine)
        if fine:
            ram(bag, (side * 0.415, 0.30, 0.90), put([(side * 0.60, 0.12, 0.40)])[0])
    if fine:
        block(bag, (2.0, 0.08, 0.07), put([(0, 0, 0.42)])[0], "ink", 0.01, turn)
        turned(bag, [(0.0, -0.01), (0.09, 0.0), (0.09, 0.14), (0.0, 0.15)][::1], "ink", 12, at=put([(1.17, 0, 0.0)])[0])


def disc():
    """The disc under the spreader, with six vanes."""
    bag = Bag()
    turned(bag, [(0.30, 0.0), (0.30, 0.012), (0.05, 0.022), (0, 0.022)], "galvanised", 24, axis="z")
    turned(bag, [(0.0, -0.001), (0.30, 0.0)], "galvanised", 24, axis="z")
    for i in range(6):
        block(bag, (0.20, 0.012, 0.05), np.array([0.19 * math.cos(math.tau * i / 6), 0.19 * math.sin(math.tau * i / 6), 0.045]), "steel", turn=about("z", 60 * i + 12), fine=False)
    return bag


DISC = (0.0, -3.97, 0.430)


# --- Put together --------------------------------------------------------------------------------------------------

def plough(fine=True, loaded=False):
    """Everything of the plough that does not move."""
    cab = Cab()
    bag = Bag()
    cab.outside(bag, fine)
    chassis(bag, fine)
    hopper(bag, fine)
    tail(bag, 0.86, fine, True)
    bag.mirror()
    if fine:
        cab.inside(bag)
    else:
        block(bag, (2.2, 1.4, 1.2), (0, 2.3, 1.5), "dark", fine=False)
    boxes(bag, fine)
    plough_back(bag, fine)
    brush_frame(bag, fine)
    return bag


MOVING = {"blade": None, "brush": BRUSH, "disc": (DISC, 0.0)}


def wheel_places():
    x = HALF - 0.005 - TYRE / 2
    return {"wheel_f": (x - 0.02, FRONT, R), "wheel_b": (0.940, REAR, R)}


def show(name, parts, clay, views, colour=(0.62, 0.15, 0.008), samples=40):
    """`parts` are [bag, place, turn]."""
    kit = st.kit
    kit.fresh()
    kit.stage()
    paints = st.paints_for(colour, clay)
    for n, (bag, at, turn) in enumerate(parts):
        for kind in ("body", "glass"):
            one = Bag()
            one.take(bag, at, turn)
            data = one.whole(kind)
            if data is not None:
                st.to_mesh(f"{n}{kind}", data, paints)
    folder = os.path.abspath(os.path.join(HERE, "..", "..", "..", "captures", "street"))
    os.makedirs(folder, exist_ok=True)
    sights = {"front": ((6.8, 10.5, 2.2), (0, 0.5, 1.35), 50), "back": ((-6.4, -10.5, 2.5), (0, -0.4, 1.40), 50), "side": ((17, 0, 1.6), (0, 0, 1.40), 62), "left": ((-17, 0, 1.6), (0, 0, 1.40), 62), "nose": ((0, 15, 1.6), (0, 0, 1.45), 90), "tail": ((0, -15, 1.6), (0, 0, 1.45), 90),
        "top": ((5.5, 7.5, 7.0), (0, 0, 1.2), 50), "cab": ((3.9, 6.2, 2.0), (0.2, 2.6, 1.65), 55), "blade": ((3.6, 6.4, 1.1), (0.2, 3.7, 0.6), 50), "hang": ((3.2, 3.2, 0.9), (0.3, 3.65, 0.62), 55), "brush": ((3.6, 0.9, 0.75), (0.5, -0.1, 0.75), 42), "stern": ((-2.4, -7.2, 1.9), (0, -3.7, 1.45), 50), "wheel": ((2.9, -1.4, 0.9), (0.95, -2.6, 0.6), 50), "driver": ((-1.6, 5.4, 2.1), (-0.4, 2.6, 2.0), 75), "below": ((-3.6, -0.2, 0.8), (-0.5, 0.5, 0.8), 42)}
    for one in views:
        eye, at, lens = sights[one]
        kit.shoot(os.path.join(folder, f"{name}_{one}.png"), eye, at, (1600, 1000), lens, samples=samples)


def main():
    given = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["plough"]
    name, *how = given
    views = [v for one in how if one.startswith("look=") for v in one[5:].split(",")] or ["front", "back", "side"]
    cab = Cab()
    front, back = wheels()
    body = {"plough": plough}[name](fine="far" not in how)
    parts = [(body, (0, 0, 0), None), (cab.driver(), (0, 0, 0), None)]
    for hub, (x, y, z) in wheel_places().items():
        for side in (1, -1):
            parts.append((front if hub == "wheel_f" else back, (x * side, y, z), None if side > 0 else about("z", 180)))
    if name == "plough":
        made, hang = blade()
        parts.append((made, hang, None))
        parts.append((brush(), BRUSH[0], about("z", -math.degrees(BRUSH[1]))))
        parts.append((disc(), DISC, None))
        parts += [(beam(), at, None) for at in BEACONS]
    print("TRIANGLES", [one[0].count() for one in parts])
    show(name, parts, "rough" in how, views, samples=16 if "draft" in how else 40)


if __name__ == "__main__":
    main()
