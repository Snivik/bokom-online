"""The heavy truck of our streets: one cab and one chassis, and what a town puts on it. Nobody's truck in particular.

    blender -b --factory-startup -P tools/car/street/truck.py -- truck [draft] [rough] [look=front,back]

`truck` (the plough, as the game has always called it), `skip_lorry` or `tipper`. Without `draft` it writes game/car/street/<name>/car.gltf, `look` renders into captures/street/.
Made with the kit tools/car/blender/street.py, measures as there: the nose along +Y, right is +X, up is +Z.

It is to remind everybody of the orange trucks that clear Moscow in packs: a short cab with flat walls whose wheel stands under its
back edge, a plain face with a low grille of slots, a deep bumper with steps in its corners, three wipers under a dark visor, the exhaust
upright behind it, a tent over the salt. What is ours: two planks of light in every lamp, boards in the grille, no maker's sign, and
the service it belongs to, Горсугроб, with snowballs where the real ones have black spots.

Names in the file: those of street.py, and for the plough `blade` (origin where its frame hangs on the truck), `brush` and
`disc` (the one that throws salt) with the places `blade_at` and so on, and `beam`, what turns in a beacon; facts.json says where those are.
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
    "tank": ((0.016, 0.016, 0.017), 0, 0.48, 0, None),  # brine, in black plastic
    "bristle": ((0.300, 0.190, 0.035), 0, 0.90, 0, None),
    "stripe": ((0.620, 0.620, 0.600), 0, 0.35, 0, "number"),  # throws light back
    "letters": ((1.0, 1.0, 1.0), 0, 0.35, 0, "number"),  # the same film, clean and white
    "stripe_red": ((0.500, 0.022, 0.016), 0, 0.35, 0, "number"),
    "amber": ((0.600, 0.270, 0.015), 0, 0.06, 0, None),  # the dome of a beacon
    "amber_lit": ((0.800, 0.330, 0.030), 0, 0.20, 0, "sign"),
    "work": ((0.780, 0.800, 0.840), 0, 0.20, 0, "side"),
    "tarp": ((0.030, 0.052, 0.040), 0, 0.80, 0, None),
    "skip": ((0.020, 0.090, 0.160), 0, 0.50, 0, None),
    "slush": ((0.330, 0.335, 0.345), 0, 0.93, 0, None),  # snow that was on a street
    "stripe_yellow": ((0.620, 0.420, 0.020), 0, 0.35, 0, "number"),
    "sign_yellow": ((0.700, 0.420, 0.030), 0, 0.50, 0, None),
    "seal": ((0.040, 0.100, 0.230), 0, 0.50, 0, None),
    "bristle_blue": ((0.030, 0.090, 0.210), 0, 0.90, 0, None),
}
assert len(st.STUFF) <= FIRST and FIRST + len(OWN) <= st.SLOTS
KIT = dict(st.STUFF)
st.STUFF.update(OWN)
st.NUMBER.update({name: FIRST + i for i, name in enumerate(OWN)})

TOP = Flat(Z, 3.4)
NOSE, BACK, HALF = 3.35, 1.42, 1.185  # the walls of the cab; its wings reach 1.245
FRONT, REAR, R = 1.72, -2.58, 0.500  # axles, wheels
TYRE, RIM = 0.290, 0.290
ROOF = 2.96
ARCH = 0.620
END = -4.10  # of the frame
WHITE = (0.55, 0.55, 0.53)


def mix(*those):
    return np.array(those, float)


# All that is written on them. Change it here, build again, done. Keep the lengths, or look at the pictures.
WORDS = {
    "make": "СУГРОБ",  # on the face, where others have their maker
    "service": "ГОРСУГРОБ",  # on the boards along the hopper, and small on its back
    "motto": "зима опять внезапно",  # under that
    "behind": ("СПЕШИШЬ?", "ЛОПАТА", "СПЕРЕДИ"),  # for whoever waits behind it
    "numbers": {"truck": "0713", "tipper": "0428", "skip_lorry": "0091", "flatbed": "", "mixer": ""},
    "tipper": ("ЗИМУ", "ВЫВОЗИМ"),  # on its gate
    "flatbed": ("НЕ УВЕРЕН?", "И ПРАВИЛЬНО"),  # on the back of the tent
    "flatbed_side": "СУГРОБЫ ОПТОМ",  # along it
    "mixer": "КРУЧУСЬ КАК МОГУ",  # on the board at its back
}


# --- The cab -----------------------------------------------------------------------------------------------

def nose(z):
    """From the side: how far ahead at each height. A flat plain face, and a screen that leans back above it."""
    z = np.asarray(z, float)
    over = 0.035 * np.logaddexp(0, (z - 1.930) / 0.035)
    return 3.345 - 0.045 * np.clip((1.35 - z) / 0.9, 0, 1) ** 2 - 0.008 * ((z - 1.4) / 0.5) ** 2 * (z < 1.9) - 0.008 * (z >= 1.9) - 0.365 * over


class Leaning(Wrap):
    """Paper that leans back with the screen. So the lines drawn upright on it follow the corner of the cab, and further back on the side they stand straight."""

    def place(self, uv):
        at, way = super().place(uv)
        share = np.clip((at[:, 1] - 2.3) / (self.front - 2.3), 0, 1)
        at[:, 1] += (nose(at[:, 2]) - NOSE + 0.005) * share * (at[:, 1] > 2.3)
        return at, way


def cab_surface():
    front = face_of("y", lambda x, z: nose(z) - 0.045 * x ** 2 - 0.035 * x ** 4)
    side = face_of("x", lambda y, z: HALF - 0.055 * st.step((z - 1.75) / 1.3) - 0.030 * st.step((y - 2.6) / 0.8))
    back = face_of("y", lambda x, z: BACK + 0 * z, -1)
    roof = face_of("z", lambda x, y: ROOF - 0.030 * x ** 2 - 0.10 * np.clip((y - 2.25) / 0.75, 0, 1.6) ** 2)
    return meet(meet(meet(front, side, r=0.15), back, r=0.06), roof, r=0.15)


class Cab:
    def __init__(self):
        self.skin = cab_surface()
        self.wrap = Leaning(NOSE, BACK, HALF, 0.19, front=0.21, back=0.09)

    def rim(self, z):
        """The cab at a height, seen from above, as a line of its right half."""
        e = self.wrap.ends
        u = np.unique(np.concatenate([np.linspace(0, e[0], 8), np.linspace(*e[:2], 10), np.linspace(*e[1:3], 8), np.linspace(*e[2:4], 6), np.linspace(*e[3:], 5)]))
        out = lift(self.skin, self.wrap, np.stack([u, np.full(len(u), z)], 1))[:, :2]
        out[[0, -1], 0] = 0
        return out

    def outside(self, bag, fine=True):
        """The right half."""
        with st.eased(max(st.EASE[0], 1.5)):  # large calm sheets, which need no more
            self.sheets(bag, fine)
        rim = self.rim(2.800)
        ways = unit(np.stack([np.gradient(rim[:, 1]), -np.gradient(rim[:, 0])], 1))
        ways[[0, -1]] = ways[[0, -1]] * [0, 1]
        ways *= np.sign(np.sum(ways * (rim - [0, 2.3]), 1, keepdims=True))
        tube(bag, np.column_stack([rim + ways * 0.004, np.full(len(rim), 2.800)]), 0.016 if fine else 0.02, "paint", 6 if fine else 3)  # the gutter of an old cab, over the joint of the roof
        self.mirrors(bag, fine)
        if fine:
            self.trimmings(bag)

    def sheets(self, bag, fine):
        w, skin, f, s, b = self.wrap, self.skin, self.wrap.f, self.wrap.s, self.wrap.b
        add = lambda outline, stuff, holes=(), surface=skin, **how: sheet(bag, surface, w, outline, stuff, holes, fine=fine, **{"cell": 0.16, "turn": 11, **how})
        end = w.ends[4]
        high, lip, gap = 2.800, 1.915, 1.005  # where the roof begins, the foot of the screen, and the joint over the bumper
        back = BACK + 0.09
        # The screen, low and wide, in rubber
        pane = soft([(0, 1.985), f(0.90, 1.985), s(3.285, 2.010), s(3.265, 2.600), f(0.90, 2.655), (0, 2.670)], [0, 0.03, 0.06, 0.08, 0.03, 0])
        frame = [(0, lip), f(0.90, lip), s(3.225, lip), s(3.195, high), f(0.90, high), (0, high)]
        add(frame, "paint", [pane], gap=0.006)
        rubber = st.inset(pane, 0.030)
        add(pane, "plastic", [rubber], surface=deeper(skin, -0.004), gap=0.002, hem=0.012, cell=0.3)
        add(rubber, "glass", surface=deeper(skin, 0.004), glass=fine, gap=0.002, hem=0)
        # The face: a plain sheet, and low in it a grille of three slots that narrows upwards
        hill = lambda x: 1.110 + 0.305 * np.exp(-(np.asarray(x, float) / 0.47) ** 2)  # like a snowdrift: that is what it is called
        xs = np.linspace(0, 0.800, 15)
        mouth = np.array([(0, 1.075), f(0.78, 1.075), *[f(x, float(hill(x))) for x in xs[::-1]]])
        face = [(0, gap), f(0.90, gap), s(3.190, gap), s(3.225, lip), f(0.90, lip), (0, lip)]
        add(face, "paint", [mouth], hem=[0.016, 0.070], back="ink")
        add(mouth, "dark", surface=deeper(skin, 0.065), gap=0, hem=0, cell=0.3)
        line = lift(deeper(skin, -0.006), w, [f(x, float(hill(x))) for x in xs])
        tube(bag, line, 0.014, "white", 6 if fine else 3)
        inner = st.inset(mouth, 0.016)
        for k in range(3):  # bold boards across it, as in all our cars
            one = st.between(inner, 1.096 + 0.100 * k, 1.152 + 0.100 * k, 1)
            if len(one) > 2:
                one[:, 0] = np.where(one[:, 0] < 0.03, 0, one[:, 0])
                add(one, "paint", surface=deeper(skin, 0.000), gap=0, hem=0.045)
        # The side: a door with a window in two panes, and the wall behind it. Both end over the wing.
        y0, y1, low = 3.095, 2.005, 1.245
        front_pane = soft([s(3.000, 1.800), s(3.040, 2.560), s(2.800, 2.610), s(2.800, 1.800)], [0.04, 0.07, 0.03, 0.03])
        rear_pane = soft([s(2.755, 1.800), s(2.755, 2.612), s(2.130, 2.620), s(2.130, 1.800)], [0.03, 0.03, 0.08, 0.06])
        door = soft([s(y0, low), s(y0, 1.80), s(y0 + 0.01, 2.70), s(y1, 2.70), s(y1, 1.80), s(y1, low)], [0.03, 0, 0.08, 0.07, 0, 0.03])
        add(door, "paint", [front_pane, rear_pane], gap=0.008)
        for one in (front_pane, rear_pane):
            inner = st.inset(one, 0.018)
            add(one, "ink", [inner], surface=deeper(skin, -0.002), gap=0.002, hem=0.010, cell=0.3)
            add(inner, "glass", surface=deeper(skin, 0.006), glass=fine, gap=0.002, hem=0)
        outer = [s(3.190, gap), s(3.225, lip), s(3.195, high), s(2.5, high), s(1.9, high), s(back, high), b(1.10, high), b(1.10, 0.95), s(back, 0.95), s(2.2, 0.95), s(3.0, gap)]
        add(outer, "paint", [door], gap=0.006)
        add([b(1.10, 0.80), b(1.10, high), (end, high), (end, 0.80)], "paint", [soft([(end, 2.05), b(0.62, 2.05), b(0.62, 2.50), (end, 2.50)], [0, 0.06, 0.06, 0])] if fine else [])
        if fine:
            add(soft([(end, 2.05), b(0.62, 2.05), b(0.62, 2.50), (end, 2.50)], [0, 0.06, 0.06, 0]), "glass", surface=deeper(skin, 0.004), glass=True, gap=0.002, hem=0)
        sheet(bag, skin, TOP, self.rim(high), "paint", fine=fine, cell=0.17, turn=10, gap=0.0, hem=0)
        self.wing(bag, fine)
        self.bumper(bag, fine, gap)
        # The visor: dark, as wide as the cab, tipped over the screen
        n, tipped = (9, 1.0) if fine else (4, 1.0)
        xs = np.linspace(0, 1.13, n)
        root = lift(deeper(skin, -0.004), w, [f(x, 2.745) if x <= 1.0 else s(3.27, 2.745) for x in xs])
        tip = root + np.stack([0.02 * xs, 0.205 - 0.05 * xs ** 2, -0.045 - 0 * xs], 1)
        for p, q, n_ in ((root, tip, Z), (root - [0, 0, 0.022], tip - [0, 0, 0.020], -Z), (tip, tip - [0, 0, 0.020], Y)):
            k = np.arange(n - 1)
            bag.add(np.concatenate([p, q]), np.tile(n_ + 0.2 * Y, (2 * n, 1)), np.concatenate([np.stack([k, k + 1, k + n + 1], 1), np.stack([k, k + n + 1, k + n], 1)]), "plastic")

    def wing(self, bag, fine):
        """Stands out from the wall, in one line from the bumper over the wheel to behind it, where it falls to a flap."""
        s, skin = self.wrap.s, self.skin
        out = deeper(skin, -0.058)
        o, r = (FRONT, R), ARCH
        ring = arc(o, r, 12, 142, 26)
        shell = [s(3.02, 0.95), s(3.00, 1.085), s(2.80, 1.165), s(2.45, 1.215), s(1.55, 1.215), s(1.475, 1.19), s(1.475, 1.02)]
        line = soft([*shell, *[s(max(p[0], BACK + 0.02), p[1]) for p in ring[::-1]]], [0, 0.05, 0.10, 0.08, 0.05, 0.03, 0, *[0] * len(ring)])
        sheet(bag, out, self.wrap, line, "paint", fine=fine, cell=0.14, turn=10, gap=0, hem=0.075)
        edge = [s(max(p[0], BACK + 0.02), p[1]) for p in arc(o, r + 0.004, 10, 142, 26)] + [s(max(p[0], BACK + 0.02), p[1]) for p in arc(o, r - 0.045, 142, 10, 26)]
        sheet(bag, deeper(out, -0.006), self.wrap, edge, "rubber", fine=fine, cell=0.3, gap=0, hem=0.05)
        # Behind the wheel, past the cab
        turned(bag, [(r, 1.235), (r, 0.72)], "plastic", 8 if fine else 3, at=(0, o[0], o[1]), arc=(-math.pi * 0.60, -math.pi * 0.20))
        turned(bag, [(r - 0.012, 0.72), (r - 0.012, 1.235)], "plastic", 8 if fine else 3, at=(0, o[0], o[1]), arc=(-math.pi * 0.60, -math.pi * 0.20))
        flap(bag, (0.97, o[0] - r * 0.97, 0.46), 0.52, 0.44, fine)

    def bumper(self, bag, fine, gap):
        """A deep box under the face, painted like it, with the lamps in its corners and steps behind them."""
        w, f, s = self.wrap, self.wrap.f, self.wrap.s
        skin = deeper(self.skin, -0.052)
        add = lambda outline, stuff, holes=(), surface=skin, **how: sheet(bag, surface, w, outline, stuff, holes, fine=fine, **{"cell": 0.16, "turn": 11, "gap": 0, **how})
        top, low = gap - 0.014, 0.470
        ring = [s(*p) for p in arc((FRONT, R), ARCH, -3, 44, 12) if p[1] < top]
        bar = [(0, low), f(0.90, low), s(3.230, low), s(2.55, low + 0.01), *ring, s(3.0, top), f(0.90, top), (0, top)]
        bar = [(0, low), f(0.90, low), s(3.230, low), s(FRONT + ARCH + 0.02, low), *ring, *([s(FRONT + ARCH * 0.72, top)]), s(3.19, top), f(0.90, top), (0, top)]
        lamp = soft([f(0.700, 0.665), f(0.98, 0.665), s(3.235, 0.690), s(3.235, 0.910), f(0.98, 0.922), f(0.500, 0.922), f(0.500, 0.815), f(0.700, 0.800)], [0.02, 0.0, 0.022, 0.022, 0, 0.02, 0.02, 0.01])
        slot = soft([(0, 0.560), f(0.52, 0.560), f(0.56, 0.650), (0, 0.650)], [0, 0.02, 0.03, 0])
        steps = [soft([s(3.100, z), s(3.100, z + 0.130), s(FRONT + ARCH * a + 0.07, z + 0.130), s(FRONT + ARCH * a + 0.07, z)], 0.025) for z, a in ((0.545, 1.0), (0.790, 0.87))]
        add(bar, "paint", [lamp, slot, *steps] if fine else [], hem=[0.11, 0.03, 0.05, 0.12, 0.12], back="ink")
        add(slot, "dark", surface=deeper(skin, 0.045 if fine else -0.004), hem=0, cell=0.3)
        for one in steps:
            add(one, "dark", surface=deeper(skin, 0.110 if fine else -0.004), hem=0, cell=0.3)
            if fine:
                low_, high_ = one[:, 1].min(), one[:, 1].max()
                add(st.between(one, low_ - 1, low_ + 0.030, 1), "galvanised", surface=deeper(skin, 0.012), hem=0.10, cell=0.3)
        planks = [([f(0.525, 0.836), f(0.98, 0.836), s(3.250, 0.832), s(3.250, 0.890), f(0.98, 0.902), f(0.525, 0.902)], "led_side", 0.016), ([f(0.725, 0.690), f(0.950, 0.690), f(0.950, 0.785), f(0.725, 0.785)], "led_head", 0.022), ([f(0.980, 0.692), s(3.250, 0.712), s(3.250, 0.790), f(0.980, 0.787)], "led_turn", 0.022)]
        st.lamp(bag, skin, w, lamp, [(soft(line, 0.008), what, deep) for line, what, deep in planks], deep=0.05, fine=fine)

    def mirrors(self, bag, fine):
        """Big ones on a frame of tube, and a small round one over the corner."""
        at = np.array((1.435, 3.130, 2.190))
        turn = about("z", -10)
        block(bag, (0.215, 0.10, 0.440), at, "plastic", 0.045, turn, fine=fine)
        block(bag, (0.20, 0.10, 0.190), at - [0, 0, 0.345], "plastic", 0.045, turn, fine=fine)
        for z, tall in ((at[2], 0.375), (at[2] - 0.345, 0.135)):
            places = np.array([(a * 0.085, -0.0515, c * tall / 2) for a, c in ((-1, -1), (1, -1), (1, 1), (-1, 1))]) @ turn.T + [at[0], at[1], z]
            bag.add(places, np.tile(turn @ -Y, (4, 1)), [(0, 1, 2), (0, 2, 3)], "chrome")
        if fine:
            tube(bag, [(1.17, 3.08, 2.52), (1.34, 3.15, 2.50), (1.435, 3.15, 2.46), (1.435, 3.15, 2.40)], 0.014, "ink", 6)
            tube(bag, [(1.18, 3.09, 1.70), (1.34, 3.15, 1.70), (1.435, 3.15, 1.72), (1.435, 3.15, 1.78)], 0.014, "ink", 6)

    def trimmings(self, bag):
        block(bag, (0.022, 0.170, 0.030), (HALF + 0.006, 2.165, 1.600), "black", 0.010)
        for y in (2.10, 2.23):
            block(bag, (0.018, 0.024, 0.036), (HALF, y, 1.600), "black", 0.006)
        tube(bag, [(HALF - 0.01, 1.930, 1.45), (HALF + 0.045, 1.930, 1.50), (HALF + 0.030, 1.930, 2.42), (HALF - 0.05, 1.930, 2.47)], 0.016, "ink", 6)
        for y in (2.72, 2.20):  # hinges, and the lamp for turning
            block(bag, (0.014, 0.020, 0.080), (HALF + 0.004, 3.108, {2.72: 1.95, 2.20: 1.42}[y]), "ink", 0.005, fine=False)
        block(bag, (0.016, 0.110, 0.042), (HALF + 0.062, 2.30, 1.150), "led_turn", 0.005, fine=False)
        for x in (0.50,):  # a wiper; the third one is in the middle
            path = lift(deeper(self.skin, -0.030), self.wrap, [self.wrap.f(x + d, z) for d, z in ((0.0, 1.945), (0.17, 2.010), (0.34, 2.065), (0.44, 2.090))])
            tube(bag, path, 0.008, "ink", 5)
            block(bag, (0.06, 0.05, 0.05), path[0], "ink", 0.01)
        block(bag, (1.95 / 2, 0.02, 0.020), (1.95 / 4, 3.345, 1.925), "ink", 0.006, fine=False)

    def inside(self, bag):
        path = lift(deeper(self.skin, -0.030), self.wrap, [self.wrap.f(d, z) for d, z in ((0.0, 1.945), (0.17, 2.010), (0.34, 2.065), (0.44, 2.090))]) - [0.10, 0, 0]
        tube(bag, path, 0.008, "ink", 5)
        block(bag, (0.06, 0.05, 0.05), path[0], "ink", 0.01)
        """What one sees through the screen: dark lining, seats, dashboard. The driver comes apart from it."""
        block(bag, (2.24, 0.05, 1.05), (0, BACK + 0.075, 1.50), "trim", 0.01, fine=False)
        for x in (-0.86, 0.86):
            block(bag, (0.50, 0.05, 0.60), (x, BACK + 0.075, 2.28), "trim", 0.01, fine=False)
        block(bag, (2.20, 1.35, 0.03), (0, 2.23, 2.775), "trim", 0.01, fine=False)
        block(bag, (2.26, 1.75, 0.05), (0, 2.34, 1.265), "dark", 0.01, fine=False)
        block(bag, (0.74, 1.40, 0.40), (0, 2.15, 1.46), "trim", 0.05)  # over the engine
        for side in (-1, 1):
            block(bag, (0.05, 1.30, 0.40), (side * 1.12, 2.50, 1.50), "trim", 0.02)
            st.seat(bag, (side * 0.68, 2.17, 1.80), wide=0.52, tall=0.60)
            block(bag, (0.40, 0.42, 0.40), (side * 0.68, 2.12, 1.52), "dark", 0.02, fine=False)
        block(bag, (2.14, 0.36, 0.38), (0, 3.040, 1.720), "trim", 0.06, swell=lambda p: np.stack([p[:, 0], p[:, 1] - 0.30 * np.abs(p[:, 0]) ** 3 * (p[:, 1] > 0), p[:, 2]], 1))
        block(bag, (0.50, 0.08, 0.15), (-0.68, 2.87, 1.900), "ink", 0.03, about("x", 20))
        block(bag, (0.38, 0.012, 0.09), (-0.68, 2.825, 1.895), "dash", 0.004, about("x", 20), fine=False)
        for k, x in enumerate((-0.10, 0.02, 0.13)):  # an icon or two, and what hangs over the road
            block(bag, (0.085, 0.012, 0.095), (x, 3.00, 1.955), ("sign", "white", "sign")[k], 0.004, about("x", -12), fine=False)
        st.steering(bag, WHEEL, 48, 0.225)

    def driver(self):
        bag = Bag()
        st.person(bag, (-0.68, 2.19, 1.84), "coat_a", "wool", WHEEL)
        block(bag, (0.46, 0.275, 0.20), (-0.68, 2.03, 2.10), "sign", 0.07, about("x", 12))  # the waistcoat of the service
        return bag

    def snow(self, bag):
        rim = self.rim(2.86)
        rim[:, 1] = np.clip(rim[:, 1], BACK + 0.03, None)
        st.loaf(bag, self.skin, None, np.concatenate([rim, rim[::-1][1:-1] * [-1, 1]]), 0.20, cell=0.16, chart=TOP)


WHEEL = (-0.68, 2.72, 1.930)


# --- Letters and signs: our own city service --------------------------------------------------------------------

PAINTED = 0.003  # metres that paint lies over what it is on


def text(bag, words, high, at, stuff="white", narrow=0.86, folds=()):
    """Words as flat shapes. `at(u, v)` gives the place and the way out for metres along and up; the letters are those of Noto Sans Black (OFL).
    `folds` are the metres along where the surface behind has an edge or bends: the letters are cut there, and every piece lies on its own part."""
    import bpy
    curve_ = bpy.data.curves.new("words", "FONT")
    curve_.body = words
    curve_.font = bpy.data.fonts.load("/usr/share/fonts/noto/NotoSans-Black.ttf", check_existing=True)
    curve_.size, curve_.resolution_u = 1.0, 2
    made = bpy.data.objects.new("words", curve_)
    bpy.context.collection.objects.link(made)
    mesh = made.to_mesh()
    mesh.calc_loop_triangles()
    p = np.array([v.co[:2] for v in mesh.vertices]) * (high / 0.714)
    faces = [t.vertices[:] for t in mesh.loop_triangles]
    bpy.data.objects.remove(made)
    p[:, 0] *= narrow
    p[:, 0] -= (p[:, 0].max() + p[:, 0].min()) / 2
    if not len(folds):
        places, light = at(p[:, 0], p[:, 1])
        bag.add(places, light, faces, stuff)
        return
    edges = [-9.0, *sorted(folds), 9.0]
    for face in faces:
        corners = [tuple(p[k]) for k in face]
        low, high_ = min(c[0] for c in corners), max(c[0] for c in corners)
        for a, c in zip(edges[:-1], edges[1:]):
            if c <= low or a >= high_:
                continue
            piece = clip(clip(corners, 0, a, 1), 0, c, -1)
            if len(piece) < 3:
                continue
            q = np.array(piece)
            q += (q.mean(0) - q) * 1e-4  # a corner right on an edge belongs to the piece it is part of
            places, light = at(q[:, 0], q[:, 1])
            bag.add(places, light, [(0, k, k + 1) for k in range(1, len(q) - 1)], stuff)


def shape(bag, line, at, stuff):
    """A flat shape round its first point's side: a fan from the middle, so only for round and simple ones."""
    line = np.asarray(line, float)
    p = np.concatenate([[line.mean(0)], line])
    n = len(line)
    places, light = at(p[:, 0], p[:, 1])
    bag.add(places, light, [(0, k + 1, (k + 1) % n + 1) for k in range(n)], stuff)


def round_(r, x=0.0, y=0.0, n=28):
    t = np.linspace(0, math.tau, n, endpoint=False)
    return np.stack([x + r * np.cos(t), y + r * np.sin(t)], 1)


def on_side(side, y, z, x, lean=0.0):
    """A flat place on the flank: along is to the right of somebody who looks at it."""
    return lambda u, v: (np.stack([side * (x + lean * v), y + side * u, z + v], 1), np.tile(X * side, (len(u), 1)))


def on_front(x, y, z, lean=0.0):
    return lambda u, v: (np.stack([x - u, y + lean * v + 0 * u, z + v], 1), np.tile(Y, (len(u), 1)))


def on_back(x, y, z):
    return lambda u, v: (np.stack([x + u, y + 0 * u, z + v], 1), np.tile(-Y, (len(u), 1)))


def emblem(bag, at, r, fine=True):
    """The seal of the service: a shovel and a broom crossed over a snowdrift, under three flakes. Each layer a hair before the last."""
    up = lambda k: lambda u, v: (lambda p: (p[0] + p[1] * 0.0016 * k, p[1]))(at(u, v))
    shape(bag, round_(r, n=28 if fine else 8), up(0), "white")
    shape(bag, round_(r * 0.90, n=28 if fine else 8), up(1), "seal")
    if not fine:
        return
    drift = [(x, -0.40 + 0.17 * math.cos(x * 5.2) + 0.04 * math.sin(x * 11)) for x in np.linspace(-0.56, 0.56, 15)]
    foot = [(0.56 * math.cos(a), -0.56 + 0.13 * math.sin(a)) for a in np.linspace(0, -math.pi, 15)]
    shape(bag, np.array(drift + foot) * r, up(3), "white")
    for lean, what in ((1, "spade"), (-1, "broom")):
        turn = np.array([[math.cos(0.72 * lean), -math.sin(0.72 * lean)], [math.sin(0.72 * lean), math.cos(0.72 * lean)]])
        stick = [(-0.035, -0.62), (0.035, -0.62), (0.035, 0.38), (-0.035, 0.38)]
        head = [(-0.17, 0.36), (0.17, 0.36), (0.19, 0.62), (0.10, 0.74), (-0.10, 0.74), (-0.19, 0.62)] if what == "spade" else [(-0.05, 0.34), (0.05, 0.34), (0.20, 0.74), (-0.20, 0.74)]
        shape(bag, np.array(stick) @ turn.T * r, up(2), "sign_yellow")
        shape(bag, np.array(head) @ turn.T * r, up(2), "sign_yellow" if what == "broom" else "galvanised")


def livery(bag, name, fine=True):
    """In place of the real names: the service is called Горсугроб (City Snowdrift). Its spots are snowballs."""
    f, cab = fine, Cab()
    out = 0.004 if f else 0.012

    def face(x, z):
        """Along the curved front, from a place on it. To the right of who looks at it is the left of the truck."""
        def at(u, v):
            where = np.stack([x - u, z + v], 1)
            places = lift(deeper(cab.skin, -out), cab.wrap, [cab.wrap.f(abs(a), b) for a, b in where])
            places[:, 0] *= np.where(where[:, 0] < 0, -1, 1)
            light = st.facing(cab.skin, np.abs(places) * [1, 1, 1])
            light[:, 0] *= np.where(where[:, 0] < 0, -1, 1)
            return places, light
        return at
    ball = lambda r, n=26: round_(r, n=n if f else 8)
    if name == "truck":  # they fly up from the blade along the truck
        for x, z, r in ((0.83, 1.37, 0.135), (-0.86, 1.47, 0.105), (-0.68, 1.70, 0.050), (0.62, 1.68, 0.045)):
            shape(bag, ball(r), face(x, z), "white")
    if f:
        text(bag, WORDS["make"], 0.105, face(0, 1.545), "white", 1.30)
    for side in (-1, 1):
        x = HALF + out
        if name == "truck":
            emblem(bag, on_side(side, 2.53, 1.515, x), 0.190, f)
            for y, z, r in ((2.90, 1.66, 0.060), (1.66, 1.42, 0.105), (1.80, 1.66, 0.045)):
                deep = 0.030 * float(st.step(np.array((y - 2.6) / 0.8)))  # the cab gets narrower towards its face
                shape(bag, ball(r, 20), on_side(side, y, z, x - deep + (0.006 if deep else 0)), "white")
            for y, z, r in ((0.62, 2.43, 0.165), (0.02, 2.30, 0.095), (-0.64, 2.47, 0.065), (-3.04, 2.42, 0.140)):
                shape(bag, ball(r), on_side(side, y, z, 1.187 + (0 if f else 0.02)), "white")
            block(bag, (0.008, 1.86, 0.36), (side * 1.233, -1.84, 2.415), "seal", fine=False)  # a board over the ribs
            if f:
                text(bag, WORDS["service"], 0.185, on_side(side, -1.84, 2.395, 1.240), "stripe", 1.16)
                text(bag, WORDS["motto"], 0.085, on_side(side, -1.84, 2.265, 1.240), "white", 1.05)
                text(bag, WORDS["numbers"][name], 0.090, on_side(side, 1.665, 1.85, x), "white", 0.8)
        elif name in ("tipper", "skip_lorry"):  # the others belong to somebody else
            emblem(bag, on_side(side, 2.53, 1.515, x), 0.150, f)
            if f:
                text(bag, WORDS["numbers"][name], 0.090, on_side(side, 1.665, 1.85, x), "white", 0.8)
        if f:
            block(bag, (0.004, 1.06, 0.030), (side * (HALF + 0.003), 2.55, 1.275), "stripe_yellow", fine=False)
    if name == "truck" and f:
        back = lambda z: on_back(0.27, HOP[1] - (PAINTED if f else 0.014), z)
        for line, words in enumerate(WORDS["behind"]):
            text(bag, words, 0.185, back(2.475 - 0.245 * line), "letters", 1.0)
        if f:
            text(bag, WORDS["service"] + " " + WORDS["numbers"][name], 0.085, back(1.840), "stripe", 1.0)


# --- The chassis ----------------------------------------------------------------------------------------------

TWO = ("tipper", "flatbed", "mixer")  # have two axles at the back, close together: what one knows such a truck by from afar


def rears(name):
    return (-1.875, -3.085) if name in TWO else (REAR,)


def chassis(bag, fine=True, end=END, back=(REAR,)):
    """The right half of frame, axles and wings. What differs from side to side is in `boxes`."""
    block(bag, (0.085, 3.05 - end, 0.270), (0.415, (3.05 + end) / 2, 0.905), "ink", 0.01, fine=False)
    block(bag, (0.42, 0.10, 0.20), (0.21, 3.05, 0.86), "ink", fine=False)
    for y in (1.35, -0.20, -1.75, -3.55, end + 0.07) if fine else (end + 0.07,):
        block(bag, (0.40, 0.10, 0.18), (0.20, y, 0.90), "ink", fine=False)
    # Springs and axles
    for y in (FRONT, *back):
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
        for y in back:
            turned(bag, [(0, 0.20), (0.15, 0.17), (0.21, 0.05), (0.21, 0)], "ink", 16, at=(0, y, R))
        tube(bag, [(0.0, 1.2, 0.78), (0.0, -2.4, 0.56)], 0.055, "steel", 8)
    block(bag, (0.45, 1.60, 0.62), (0.225, 2.20, 0.86), "dark", 0.05, fine=False)  # the engine
    # Wing over the double wheels: a bent sheet with a lip and a flap behind it.
    for y in back:
        wing(bag, y, fine, hangs=y == back[-1])
    # Inside of the front arch
    st.well(bag, (FRONT, R), ARCH + 0.02, 0.50, 1.17, fine)


def wing(bag, y, fine, r=0.600, inner=0.620, outer=1.245, hangs=True):
    steps = 14 if fine else 7
    for thick, light in ((0, 1), (-0.012, -1)) if fine else ((0, 1),):
        turned(bag, [(r + thick, outer), (r + thick, inner)][::1 if light > 0 else -1], "plastic", steps, at=(0, y, R + 0.03), arc=(-math.pi * 0.40, math.pi * 0.40))
    if fine:
        turned(bag, [(r + 0.004, outer - 0.002), (r - 0.050, outer + 0.004)], "plastic", steps, at=(0, y, R + 0.03), arc=(-math.pi * 0.40, math.pi * 0.40))
    if hangs:
        flap(bag, (0.935, y - 0.615, 0.60), 0.60, 0.66, fine)


def flap(bag, at, wide, high, fine=True):
    """A mud flap, a little blown back at its foot."""
    x, y, z = at
    block(bag, (wide, 0.014, high), (x, y, z - 0.03), "rubber", turn=about("x", -4), fine=False)
    if fine:
        block(bag, (wide, 0.030, 0.035), (x, y + 0.012, z + high / 2 - 0.03), "galvanised", 0.005, fine=False)


def wheels(fine=True):
    """The front wheel, whose rim bulges, and the double one behind, whose outer face lies deep."""
    front, back = Bag(), Bag()
    w = TYRE * 0.90
    if not fine:
        for bag, wide, mid, deep in ((front, TYRE, 0, 0.10), (back, w * 2.05, 0, -0.07)):
            o = wide / 2
            turned(bag, [(R * 0.93, -o), (R, -o + 0.03), (R, o - 0.03), (R * 0.93, o), (RIM, o - 0.01), (0.25, o - 0.01 - (0.04 if deep > 0 else 0.20)), (0.12, o + (0.02 if deep > 0 else -0.06)), (0, o + (0.02 if deep > 0 else -0.06))], ["rubber"] * 4 + ["galvanised"] * 2 + ["ink"], 14, smooth=40)
        return front, back
    tyre(front, TYRE, fine)
    dish(front, TYRE / 2, [(RIM - 0.014, 0.100), (0.262, 0.045), (0.215, 0.085), (0.165, 0.118), (0.130, 0.122)], 0.232, fine)
    hub(front, 0.122, 0.085, fine)
    for x, sign in ((w * 0.54, 1), (-w * 0.54, -1)):
        one = Bag()
        tyre(one, w, fine, sign > 0)
        if sign > 0:
            dish(one, w / 2, [(RIM - 0.014, 0.090), (0.268, -0.030), (0.205, -0.062), (0.155, -0.070)], 0.228, fine)
            hub(one, -0.070, 0.190, fine)
        back.take(one, (x, 0, 0), np.diag([-1.0, 1, 1]) if sign < 0 else None)
    return front, back


def tyre(bag, wide, fine, outer=True):
    easy = not fine or st.EASE[0] > 1
    w, side, steps = wide / 2, R - RIM, 16 if not fine else 26 if easy or not outer else 40
    line = [(RIM - 0.004, -w * 0.80), (RIM + side * 0.16, -w * 0.93), (RIM + side * 0.48, -w * 1.02), (RIM + side * 0.78, -w * 0.98), (R * 0.975, -w * 0.86), (R - 0.0015, -w * 0.72)]
    if easy:
        line = [line[0], line[2], line[4], line[5]]
    tread = []
    for x in () if easy or not outer else (-0.44, 0.0, 0.44):
        tread += [(R, w * x - 0.008), (R - 0.012, w * x - 0.006), (R - 0.012, w * x + 0.006), (R, w * x + 0.008)]
    turned(bag, [*line, *tread, *[(q, -x) for q, x in line[::-1]]], "rubber", steps, smooth=42)
    for i in range(0 if easy or not outer else 40):  # bars on the shoulder
        a = math.tau * (i + 0.5) / 40
        rows, half = [(R + 0.0015, w * 0.62), (R * 0.975 + 0.004, w * 0.868), (R * 0.94 + 0.003, w * 0.95)], 0.020 / R
        places = [(x, q * math.sin(a + d), q * math.cos(a + d)) for q, x in rows for d in (-half, half)]
        light = [(n, m * math.sin(a), m * math.cos(a)) for m, n in ((1, 0.15), (0.75, 0.65), (0.35, 0.94)) for _ in (0, 1)]
        bag.add(places, light, [(0, 1, 3), (0, 3, 2), (2, 3, 5), (2, 5, 4)], "rubber")


def dish(bag, w, line, holes, fine):
    """A pressed steel rim: its edge, and a plate given as (radius, how far out), with ten round holes."""
    steps = 14 if not fine else 22 if st.EASE[0] > 1 else 32
    turned(bag, [(RIM + 0.012, w * 0.84), (RIM + 0.012, w * 0.93), (RIM - 0.004, w * 0.90), *line, (0, line[-1][1])], "galvanised", steps, smooth=40)
    if not fine:
        return
    r, x = np.array(line)[::-1].T
    for i in range(10):
        a = math.tau * (i + 0.5) / 10
        t = np.linspace(0, math.tau, 9, endpoint=False)
        for radius, far, what in ((0.034, 0.003, "steel"), (0.027, 0.005, "dark")):
            y, z = holes * math.sin(a) + radius * np.sin(t), holes * math.cos(a) + radius * np.cos(t)
            places = np.stack([np.interp(np.hypot(y, z), r, x) + far, y, z], 1)
            bag.add(np.concatenate([[places.mean(0)], places]), np.tile(X, (10, 1)), [(0, k + 1, (k + 1) % 9 + 1) for k in range(9)], what)


def hub(bag, x, out, fine):
    """The middle of a wheel: a drum that stands `out` from the plate at `x`, and its nuts."""
    turned(bag, [(0.120, x), (0.112, x + out * 0.55), (0.085, x + out), (0, x + out * 1.05)], "ink", (16 if fine else 7), smooth=35)
    for i in range(10 if fine else 0):
        b = math.tau * i / 10
        turned(bag, [(0.014, x - 0.004), (0.014, x + 0.030), (0, x + 0.034)], "steel", 5, at=(0, 0.146 * math.sin(b), 0.146 * math.cos(b)))


def boxes(bag, fine=True, high=3.12):
    """What hangs on the frame and stands behind the cab. Not the same on both sides."""
    f = fine
    # Fuel: a drum with straps on the left
    turned(bag, [(0.0, 0.48), (0.24, 0.47), (0.27, 0.44), (0.27, -0.44), (0.24, -0.47), (0.0, -0.48)][::-1], "galvanised", 20 if f else 8, at=(-0.865, 0.42, 0.760), axis="y")
    if f:
        for y in (0.12, 0.72):
            turned(bag, [(0.276, 0.025), (0.276, -0.025)][::-1], "ink", 20, at=(-0.865, y, 0.760), axis="y")
            block(bag, (0.44, 0.05, 0.05), (-0.64, y, 1.020), "ink", fine=False)
        turned(bag, [(0.05, 0), (0.05, 0.03), (0, 0.035)], "ink", 12, at=(-0.865, 0.60, 1.025), axis="z")
    # Batteries on the right
    block(bag, (0.50, 0.62, 0.44), (0.90, 0.52, 0.78), "plastic", 0.03, fine=f)
    if f:
        block(bag, (0.52, 0.64, 0.06), (0.90, 0.52, 0.985), "plastic", 0.02)
        for z in (0.66, 0.76, 0.86):
            block(bag, (0.012, 0.46, 0.030), (1.152, 0.52, z), "ink", 0.005)
    # The exhaust: up behind the cab in a shield full of holes, its end cut and bent back. An air filter on the other side
    at = (-0.985, 1.255)
    turned(bag, [(0.0, 1.10), (0.118, 1.10), (0.118, 2.50), (0.0, 2.50)], "galvanised", 18 if f else 7, at=(*at, 0), axis="z")
    if f:
        for k in range(9):
            for i in range(20):
                a = math.tau * (i + 0.5 * (k % 2)) / 20
                n = np.array([math.cos(a), math.sin(a), 0])
                t = np.array([-n[1], n[0], 0])
                c = np.array([*at, 1.22 + 0.14 * k]) + n * 0.1195
                if c[1] > BACK - 0.02 or n[0] > 0.6:
                    continue
                bag.add([c + t * 0.011, c + Z * 0.030, c - t * 0.011, c - Z * 0.030], np.tile(n, (4, 1)), [(0, 1, 2), (0, 2, 3)], "dark")
    tube(bag, [(*at, 0.95), (*at, 2.78), (at[0], at[1] - 0.02, high - 0.20), (at[0], at[1] - 0.09, high - 0.07), (at[0], at[1] - 0.19, high)], 0.058, "steel", 12 if f else 5)
    block(bag, (0.42, 0.24, 0.66), (0.90, 1.245, 1.56), "plastic", 0.03, fine=f)
    turned(bag, [(0.0, 1.9), (0.165, 1.9), (0.165, 2.38), (0.12, 2.44), (0.0, 2.44)], "ink", 16 if f else 6, at=(0.90, 1.235, 0), axis="z")
    if f:
        for z in np.linspace(1.36, 1.76, 5):
            block(bag, (0.012, 0.19, 0.030), (1.113, 1.245, z), "ink", 0.004)
        for x in (-0.35, -0.25, 0.30, 0.42):  # hoses and cables from the cab to the frame
            tube(bag, [(x, 1.43, 1.70), (x, 1.28, 1.60), (x * 1.1, 1.24, 1.30), (x, 1.10, 1.05)], 0.014, "ink", 5)


def rails(bag, fine=True, end=-1.93):
    """Two rails along the side that keep others out from under it. The right half."""
    for z in (0.560, 0.820):
        block(bag, (0.028, 0.81 - end, 0.105), (1.215, (0.81 + end) / 2, z), "galvanised", 0.008, fine=fine)
    for y in (0.62, (0.85 + end) / 2, end + 0.23) if fine else ():
        block(bag, (0.05, 0.05, 0.46), (1.185, y, 0.78), "ink", fine=False)
        block(bag, (0.74, 0.05, 0.05), (0.82, y, 1.02), "ink", fine=False)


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


def tail(bag, z=0.86, fine=True, boards=False, end=END):
    """The right half of what is at the back: underrun bar, lamps of two planks."""
    block(bag, (1.15, 0.10, 0.13), (0.575, end - 0.03, 0.56), "galvanised", 0.02, fine=fine)
    block(bag, (0.06, 0.08, 0.34), (0.45, end - 0.02, 0.72), "ink", fine=False)
    for high in (z, 1.235) if boards else (z,):  # what lamps and boards hang on
        block(bag, (1.16, 0.055, 0.06), (0.58, end + 0.035, high), "ink", 0.01, fine=False)
    if boards:
        for x in (0.44, 1.10):
            block(bag, (0.05, 0.05, 0.50), (x, end + 0.045, 1.06), "ink", fine=False)
    x = 0.97
    block(bag, (0.46, 0.07, 0.205), (x, end - 0.035, z), "ink", 0.02, fine=fine)
    for dz, parts in ((0.046, (("led_tail", -0.045, 0.29), ("led_turn", 0.155, 0.10))), (-0.046, (("led_brake", -0.045, 0.29), ("led_reverse", 0.155, 0.10)))):
        for what, dx, wide in parts:
            block(bag, (wide, 0.014, 0.066), (x + dx, end - 0.076, z + dz), what, 0.006, fine=False)


# --- The plough -------------------------------------------------------------------------------------------------

HOP = (0.98, -3.42)  # where the hopper begins and ends
RAKE = 0.27  # radians the blade is turned, so that its right end is further back


def hopper(bag, fine=True):
    """The right half: a wide trough that narrows to a screw at its foot, with ribs and a tent, and brine tanks where it leaves room."""
    rails(bag, fine)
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
    for y, long in ((0.36, 0.80), (-0.50, 0.80), (-1.36, 0.80)):
        block(bag, (0.40, long, 0.52), (1.00, y, 1.465), "tank", 0.09, swell=lambda p: np.stack([p[:, 0] - 0.55 * (p[:, 0] < 0) * (p[:, 2] < 0) - 0.0, p[:, 1], p[:, 2]], 1) if True else p, fine=fine)
        if fine:
            for d in (-0.22, 0.0, 0.22):
                if abs(d) < long / 2 - 0.1:
                    block(bag, (0.43, 0.035, 0.50), (1.00, y + d, 1.465), "tank", 0.06)
            turned(bag, [(0.07, 0), (0.07, 0.035), (0, 0.04)], "ink", 12, at=(1.03, y + long * 0.3, 1.725), axis="z")
    block(bag, (0.46, 2.85 if fine else 2.2, 0.05), (1.00, -0.50, 1.185), "ink", 0.01, fine=False)
    # A tent over the load, on hoops: its ridge in the middle, laced along the rim
    ridge, rim = 2.985, 2.735
    ys = np.linspace(y0 + 0.03, y1 - 0.03, 13 if fine else 2)
    for (xa, za), (xb, zb) in (((0.0, ridge), (0.62, ridge - 0.085)), ((0.62, ridge - 0.085), (1.235, rim)), ((1.235, rim), (1.243, rim - 0.085))):
        sag = lambda k: 0.014 * (k % 2)
        p = np.array([q for k, y in enumerate(ys) for q in ((xa, y, za - sag(k) * (za < ridge)), (xb, y, zb - sag(k) * (zb > rim)))])
        n = unit(np.array([za - zb, 0, xb - xa]))
        bag.add(p, np.tile(n, (len(p), 1)), [q for k in range(len(ys) - 1) for q in ((2 * k, 2 * k + 1, 2 * k + 3), (2 * k, 2 * k + 3, 2 * k + 2))], "tarp")
    for y, way in ((y0 + 0.03, 1), (y1 - 0.03, -1)):
        bag.add([(0, y, ridge), (0.62, y, ridge - 0.085), (1.235, y, rim), (1.235, y, rim - 0.085), (0, y, rim - 0.085)], np.tile(Y * way, (5, 1)), [(0, 1, 4), (1, 2, 4), (2, 3, 4)], "tarp")
    # Warning tape along the foot of the wall
    block(bag, (0.006, y0 - y1 - 0.10, 0.035), (1.186, (y0 + y1) / 2, 2.185), "stripe_yellow", fine=False)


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


BEACONS = [(-0.62, 2.20, 2.995), (0.62, 2.20, 2.995), (-1.07, -3.60, 2.785), (1.07, -3.60, 2.785)]


def plough_back(bag, fine=True):
    """Everything on a plough that is not the same on both sides."""
    f = fine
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
        tube(bag, [(x, END + 0.04, 1.44), (x, -3.60, 2.72), (x, -3.50, 2.98), (x, -3.36, 2.98)], 0.018, "galvanised", 6 if f else 4)
    for t in np.linspace(0.06, 0.97, 5) if f else ():
        p = (1 - t) * np.array([0, END + 0.04, 1.44]) + t * np.array([0, -3.62, 2.60])
        block(bag, (0.36, 0.035, 0.022), (-0.84, p[1], p[2]), "galvanised", fine=False)
    # A bar across the back with two work lamps and the third beacon
    block(bag, (2.10, 0.05, 0.05), (0, -3.60, 2.755), "ink", 0.01, fine=False)
    for x in (-0.38, 0.72):
        work_lamp(bag, (x, -3.67, 2.685), -1, 34, f, 0.22)
    for side in (-1, 1):  # how wide and high it is: a red plank in each corner, and tape on the rim
        block(bag, (0.20, 0.016, 0.040), (side * 1.07, -3.632, 2.755), "led_tail", 0.005, fine=False)
        for k in range(4):
            bag.add([(side * (1.20 - 0.13 * k - d), HOP[1] - 0.040 - 0.0, z) for d, z in ((0, 2.655), (0.13, 2.655), (0.13, 2.715), (0, 2.715))], np.tile(-Y, (4, 1)), [(0, 1, 2), (0, 2, 3)], "stripe" if k % 2 else "stripe_red")
            bag.add([(side * 1.227, y, z) for y, z in ((HOP[1] + 0.9 * k + 0.1, 2.665), (HOP[1] + 0.9 * k + 0.5, 2.665), (HOP[1] + 0.9 * k + 0.5, 2.715), (HOP[1] + 0.9 * k + 0.1, 2.715))], np.tile(X * side, (4, 1)), [(0, 1, 2), (0, 2, 3)], "stripe")
    # The bar of beacons on the cab
    block(bag, (1.50, 0.15, 0.040), (0, 2.20, 2.985), "plastic", 0.012, fine=f)
    block(bag, (0.98, 0.12, 0.085), (0, 2.20, 3.045), "amber_lit" if not f else "amber", 0.03, fine=f)
    for side in (-1, 1):
        block(bag, (0.05, 0.10, 0.06), (side * 0.50, 2.20, 2.95), "ink", fine=False)
        # Raised lamps: the blade hides those in the bumper.
        tube(bag, [(side * 0.98, 3.25, 1.80), (side * 0.98, 3.40, 1.78), (side * 0.98, 3.43, 1.80)], 0.018, "ink", 6 if f else 4)
        work_lamp(bag, (side * 0.98, 3.43, 1.870), 1, 6, f, 0.21)
        block(bag, (0.15, 0.06, 0.05), (side * 0.98, 3.425, 1.775), "led_turn", 0.012, fine=f)
    for at in BEACONS:
        beacon(bag, at, f)
    # Plate to hang the blade on, and its rams
    block(bag, (0.95, 0.07, 0.50), (0, 3.470, 0.66), "ink", 0.015, fine=f)
    st.plate(bag, (0.0, 3.362, 1.745), 1, 0, False, frame=f)
    if f:
        for x in (-0.36, 0.36):
            block(bag, (0.06, 0.16, 0.12), (x, 3.53, 0.50), "ink", 0.01, fine=False)
        for k, x in enumerate((-0.16, -0.09, 0.09, 0.16)):  # hoses
            tube(bag, [(x, 3.44, 0.86), (x * 1.3, 3.58, 0.93), (x * 1.5, 3.66, 0.80 - 0.02 * k), (x * 1.3, 3.70, 0.62)], 0.011, "ink", 5)


def work_lamp(bag, at, out, lean, fine=True, wide=0.19):
    turn = about("x", lean * (-out))
    block(bag, (wide, 0.075, 0.13), at, "ink", 0.018, turn, fine=fine)
    block(bag, (wide - 0.035, 0.008, 0.095), np.asarray(at) + turn @ np.array([0, out * 0.040, 0]), "work", 0.003, turn, fine=False)


def beacon(bag, at, fine):
    """A foot and an amber dome. What turns inside is a part of its own."""
    if not fine:
        block(bag, (0.13, 0.13, 0.16), np.asarray(at) + [0, 0, 0.10], "amber_lit", fine=False)
        return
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
    grow = lambda x: 1.0 + 0.16 * (x / half)  # higher at its right end, where the snow leaves it
    gx, gz = np.meshgrid(xs, zs, indexing="ij")
    for off, sign, what in ((0.0, 1, "paint"), (-0.016, -1, "paint")):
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
    tube(bag, put(rim), 0.022, "paint", 6 if fine else 4)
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
    for x in np.linspace(-1.55, 1.55, 8) if fine else ():
        zs_ = np.linspace(0.15, 0.97, 7)
        for side in (-1, 1):
            p = np.array([(x + side * 0.012, float(profile(z)) - 0.012 - deep * (0.11 if 0.2 < z < 0.9 else 0.03), 0.11 + (z - 0.11) * float(grow(x))) for z in zs_ for deep in (0, 1)])
            bag.add(put(p), np.tile(turn @ (X * side), (len(p), 1)), [q for k in range(len(zs_) - 1) for q in ((2 * k, 2 * k + 1, 2 * k + 3), (2 * k, 2 * k + 3, 2 * k + 2))], "paint")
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
    bag, half = Bag(), 1.10
    dice = np.random.default_rng(3)
    turned(bag, [(0.20, -half), (0.20, half)], "dark", 14)
    # Tufts of bristles in rows that wind round it, each a little out of line. Every fifth row is blue, or one would not see it turn.
    rows, long = 24, 58
    i, k = (g.ravel() for g in np.meshgrid(np.arange(rows), np.arange(long), indexing="ij"))
    t = half * (2 * (k + 0.5) / long - 1) + dice.uniform(-0.016, 0.016, len(i))
    a = math.tau * (i + 0.5 * (k % 2)) / rows + t * 0.9 + dice.uniform(-0.06, 0.06, len(i))
    tips = dice.uniform(0.318, 0.352, len(i))
    at = lambda x, r, b: np.stack([x, r * np.sin(b), r * np.cos(b)], 1)
    corners = np.stack([at(t - 0.021, 0.19 + 0 * t, a - 0.05), at(t + 0.021, 0.19 + 0 * t, a + 0.05), at(t + dice.uniform(-0.03, 0.03, len(i)), tips, a + 0.07)], 1)
    light = at(dice.uniform(-0.4, 0.4, len(i)), 1 + 0 * t, a + dice.uniform(-0.6, 0.6, len(i)))
    for blue in (False, True):
        some = np.flatnonzero((i % 4 == 0) == blue)
        bag.add(corners[some].reshape(-1, 3), np.repeat(light[some], 3, 0), np.arange(len(some) * 3).reshape(-1, 3), "bristle_blue" if blue else "bristle")
    for side in (-1, 1):
        turned(bag, [(0.235, 0), (0.09, 0.012), (0.09, 0.07), (0, 0.07)] if side > 0 else [(0, -0.07), (0.09, -0.07), (0.09, -0.012), (0.235, 0)], "ink", 16, at=(side * half, 0, 0))
    return bag


def heap():
    """The snow that rolls before the blade, at its fullest: the game flattens it. Its origin is where the blade meets the road."""
    bag, half = Bag(), 1.66
    dice = np.random.default_rng(11)
    nx, na = 24, 7
    xs, angles = np.linspace(-half, half, nx), np.linspace(0, math.pi, na)
    c, s = math.cos(-RAKE), math.sin(-RAKE)
    turn = np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])
    p = np.zeros((nx, na, 3))
    for i, x in enumerate(xs):
        full = (0.55 + 0.45 * (x / half + 1) / 2) * min(1, 6 * (1 - abs(x) / half) + 0.15)  # more of it where it leaves the blade
        for j, a in enumerate(angles):
            lump = 1 + (dice.uniform(-0.16, 0.16) if 0 < j < na - 1 else 0)
            p[i, j] = (x + dice.uniform(-0.03, 0.03), 0.02 + 0.26 + math.cos(a) * 0.34 * full * lump, max(math.sin(a), 0) * 0.52 * full * lump)
    n = np.cross(np.gradient(p, axis=0), np.gradient(p, axis=1))
    i, j = (g.ravel() for g in np.meshgrid(np.arange(nx - 1), np.arange(na - 1), indexing="ij"))
    a = i * na + j
    bag.add(p.reshape(-1, 3) @ turn.T, n.reshape(-1, 3) @ turn.T, np.concatenate([np.stack([a, a + na, a + na + 1], 1), np.stack([a, a + na + 1, a + 1], 1)]), "slush")
    return bag


HEAP = (0.0, 3.97, 0.0)
BRUSH = ((0.0, -1.02, 0.335), 0.36)  # its middle, and how far it is turned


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


# --- The other two ----------------------------------------------------------------------------------------------------

SHORT = -3.72  # where the frame of those ends


def trough(bag, line, y0, y1, stuff, thick=0.03):
    """A half trough along the truck: `line` are its places (x, z) from the middle outwards and up. Seen from both sides."""
    for off, sign in ((0, 1), (thick, -1)):
        pts = []
        for i, (x, z) in enumerate(line):
            a, c = np.array(line[max(i - 1, 0)]), np.array(line[min(i + 1, len(line) - 1)])
            n = unit(np.array([(c - a)[1], -(c - a)[0]]))
            pts.append((x - n[0] * off, z - n[1] * off))
        for a, c in zip(pts[:-1], pts[1:]):
            n = unit(np.array([c[1] - a[1], 0, -(c[0] - a[0])])) * sign
            bag.add([(a[0], y0, a[1]), (a[0], y1, a[1]), (c[0], y0, c[1]), (c[0], y1, c[1])], np.tile(n, (4, 1)), [(0, 1, 2), (1, 2, 3)], stuff)


def wall(bag, line, at, way, stuff):
    """A flat end, right half: the places (x, z) from the middle round to the middle."""
    p = np.array([(x, at, z) for x, z in line])
    for sign, off in ((1, 0), (-1, 0.03)):
        bag.add(p - [0, way * off, 0], np.tile(Y * way * sign, (len(p), 1)), [(0, k, k + 1) for k in range(1, len(p) - 1)], stuff)


GATE_RIBS = (0.25, 0.70, 1.10)  # on the gate at the back of the tipper, 5 cm wide


def on_gate(z):
    """On the gate and over its ribs, as paint from a brush."""
    def at(u, v):
        rib = np.abs(np.abs(u)[:, None] - GATE_RIBS).min(1) < 0.025
        return np.stack([u, np.where(rib, SHORT - 0.065, SHORT - 0.010) - PAINTED, z + v], 1), np.tile(-Y, (len(u), 1))
    return at


def tipper_body(bag, fine=True):
    """A box for snow and sand, and a roof of it over the cab. The right half."""
    f, y0, y1 = fine, 1.10, -3.72
    trough(bag, [(0, 1.20), (1.06, 1.20), (1.19, 1.34), (1.21, 2.52)], y0, y1, "paint")
    wall(bag, [(0, 1.20), (1.06, 1.20), (1.19, 1.34), (1.21, 2.52), (1.21, 2.93), (0, 2.93)], y0, 1, "paint")
    wall(bag, [(0, 1.24), (1.06, 1.24), (1.17, 1.36), (1.19, 2.44), (0, 2.44)], y1 - 0.01, -1, "paint")
    block(bag, (0.09, y0 - y1 + 0.03, 0.10), (1.20, (y0 + y1) / 2, 2.53), "paint", 0.02, fine=f)
    for y in np.linspace(y0 - 0.06, y1 + 0.06, 7 if f else 3):
        block(bag, (0.055, 0.09, 1.16), (1.222, y, 1.94), "paint", 0.012, about("y", 1), fine=False)
    for y in np.linspace(y0 - 0.3, y1 + 0.3, 6) if f else ():
        block(bag, (1.10, 0.07, 0.10), (0.55, y, 1.145), "ink", fine=False)
    block(bag, (1.16, 0.74, 0.035), (0.58, y0 + 0.33, 3.050), "paint", 0.01, about("x", 2), fine=f)  # over the cab
    block(bag, (1.16, 0.05, 0.19), (0.58, y0 - 0.01, 2.95), "paint", fine=False)
    if f:
        for x in GATE_RIBS:
            block(bag, (0.05, 0.06, 1.10), (x, y1 - 0.035, 1.84), "paint", fine=False)
            block(bag, (0.04, 0.70, 0.05), (x, y0 + 0.33, 3.085), "paint", fine=False)
        block(bag, (1.17, 0.06, 0.07), (0.585, y1 - 0.035, 2.43), "paint", fine=False)
        turned(bag, [(0.055, -0.05), (0.055, 0.07), (0, 0.07)], "ink", 10, at=(1.19, y1 - 0.02, 2.50))  # what the gate hangs on
        block(bag, (0.05, 0.06, 0.16), (1.17, y1 - 0.05, 1.28), "ink", 0.01, fine=False)
    block(bag, (0.10, 4.5, 0.16), (0.415, -1.30, 1.10), "ink", fine=False)


def tipper_rest(bag, fine=True):
    load(bag, 1.06, -3.70, 1.16, 2.30, 0.52, "slush", 9, fine, 0.20)
    load(bag, 0.55, -1.30, 0.62, 2.60, 0.22, "slush", 12, fine, 0.20)
    st.plate(bag, (0.0, SHORT - 0.065, 0.700), -1, frame=fine)
    block(bag, (0.50, 0.02, 0.05), (0, SHORT - 0.02, 0.700), "ink", fine=False)
    st.plate(bag, (0.0, 3.395, 0.705), 1, 0, False, frame=fine)
    if fine:
        for line, words in enumerate(WORDS["tipper"]):
            text(bag, words, 0.20, on_gate(1.97 - 0.27 * line), "letters", 1.0, [side * (x + d) for side in (-1, 1) for x in GATE_RIBS for d in (-0.025, 0.025)])
    if fine:  # the ram that lifts it, and a shovel
        turned(bag, [(0.10, 0.75), (0.10, 2.6)], "ink", 14, at=(0.0, 1.20, 0), axis="z")
        tube(bag, [(-1.285, 0.55, 1.45), (-1.285, -0.55, 1.50)], 0.016, "sign_yellow", 6)
        block(bag, (0.02, 0.34, 0.24), (-1.285, -0.72, 1.51), "steel", 0.01)


def skip_body(bag, fine=True):
    """A skip between two arms. The right half."""
    f = fine
    block(bag, (0.90, 4.72, 0.09), (0.45, -1.33, 1.115), "ink", 0.01, fine=False)
    block(bag, (0.06, 4.72, 0.16), (0.90, -1.33, 1.10), "paint", 0.01, fine=False)
    block(bag, (1.16, 0.10, 0.90), (0.58, 0.98, 1.55), "paint", 0.02, fine=f)  # a wall behind the cab
    # The skip: wider and longer above
    low, high, wide = (0.25, -1.95), (0.72, -2.50), (0.78, 0.95)
    z0, z1 = 1.18, 2.36
    corner = {"a": (wide[0], low[0], z0), "b": (wide[0], low[1], z0), "c": (wide[1], high[0], z1), "d": (wide[1], high[1], z1)}
    for off, sign in ((0, 1), (0.03, -1)):
        q = {k: np.array(v, float) - [off, off if k in "ac" else -off, 0] for k, v in corner.items()}
        for names, n in (("abcd", (1, 0, -0.15)), (("a", "c", "a0", "c0"), (0, 1, -0.35)), (("b", "d", "b0", "d0"), (0, -1, -0.4))):
            p = np.array([q[k[0]] * ([0, 1, 1] if len(k) > 1 else 1) for k in names])
            bag.add(p, np.tile(np.array(n, float) * sign, (4, 1)), [(0, 1, 2), (1, 2, 3)], "skip")
    block(bag, (0.075, high[0] - high[1] + 0.06, 0.075), (wide[1], sum(high) / 2, z1), "skip", 0.015, fine=f)
    for y in high:
        block(bag, (wide[1], 0.075, 0.075), (wide[1] / 2, y, z1), "skip", 0.015, fine=f)
    for t in (0.2, 0.5, 0.8) if f else ():
        a = np.array([wide[0], low[0] + (low[1] - low[0]) * t, z0])
        c = np.array([wide[1], high[0] + (high[1] - high[0]) * t, z1])
        block(bag, (0.05, 0.07, np.linalg.norm(c - a)), (a + c) / 2 + [0.02, 0, 0], "skip", turn=about("y", 8), fine=False)
    # Arms: from a foot at the back up and forward over the skip, a ram under each, chains to the lugs
    x = 1.10
    foot, knee, head = np.array([x, -3.10, 1.18]), np.array([x, -2.98, 2.42]), np.array([x, -1.35, 2.97])
    for a, c, size in ((foot, knee, 0.20), (knee, head, 0.17)):
        way = c - a
        block(bag, (0.12, np.linalg.norm(way) + 0.10, size), (a + c) / 2, "paint", 0.02, about("x", math.degrees(math.atan2(way[2], way[1]))), fine=f)
    if f:
        ram(bag, (x, -1.05, 1.20), knee + [0, 0.35, 0.02])
        for p in (foot, knee, head):
            turned(bag, [(0, -0.09), (0.055, -0.09), (0.055, 0.09), (0, 0.09)], "steel", 12, at=p)
        for y in (-0.10, -1.72):
            lug = np.array([1.00, y, 1.98])
            n = 9
            for k in range(n):
                p = head + [-0.03, 0, -0.06] + (lug - head) * (k + 0.5) / n
                way = lug - head
                block(bag, (0.035 if k % 2 else 0.016, 0.016 if k % 2 else 0.035, np.linalg.norm(way) / n * 1.15), p, "steel", 0.006, about("x", math.degrees(math.atan2(-way[1], way[2]))), fine=False)
            block(bag, (0.07, 0.07, 0.09), lug, "ink", 0.01)
        # Legs it stands on while it lifts
        block(bag, (0.12, 0.12, 0.70), (0.80, -3.50, 0.85), "ink", 0.01)
        turned(bag, [(0.11, 0), (0.11, 0.03), (0.04, 0.05)], "steel", 12, at=(0.80, -3.50, 0.46), axis="z")
    block(bag, (1.10, 0.11, 0.11), (0.55, -3.02, 1.20), "paint", 0.02, fine=f)


def skip_rest(bag, fine=True):
    load(bag, 0.66, -2.44, 0.90, 2.20, 0.34, "slush", 5, fine, 0.20)
    dice = np.random.default_rng(8)
    for k in range(7 if fine else 0):  # what people throw away
        at = np.array([dice.uniform(-0.6, 0.6), dice.uniform(-2.0, 0.3), 2.44])
        block(bag, dice.uniform((0.25, 0.3, 0.05), (0.5, 0.7, 0.3)), at, ["sign_yellow", "ink", "tarp", "galvanised"][k % 4], 0.03, about("z", dice.uniform(0, 180)) @ about("x", dice.uniform(-35, 35)))
    st.plate(bag, (0.0, SHORT - 0.065, 0.700), -1, frame=fine)
    block(bag, (0.50, 0.02, 0.05), (0, SHORT - 0.02, 0.700), "ink", fine=False)
    st.plate(bag, (0.0, 3.395, 0.705), 1, 0, False, frame=fine)
    beacon(bag, (0, 1.95, 2.955), fine)


def hanging(line, y0, y1, bow, fine):
    """Places, ways out and the metres along of the cloth that `cloth` makes."""
    n = max(int(round((y0 - y1) / bow)) * (6 if fine else 1), 2) + 1
    ys = np.linspace(y0, y1, n)
    line = np.array(line, float)
    way = np.gradient(line, axis=0)
    out = np.stack([-way[:, 1], way[:, 0]], 1)
    out = np.where((out @ [1, 1])[:, None] < 0, -out, out) / np.linalg.norm(out, axis=1)[:, None]
    sag = 0.030 * np.sin(math.pi * (ys - y0) / bow) ** 2 if fine else 0 * ys
    inner = np.sin(np.linspace(0, math.pi, len(line))) * 0.7 + 0.3
    p = np.stack([line[:, :1] - out[:, :1] * sag * inner[:, None], np.tile(ys, (len(line), 1)), line[:, 1:] - out[:, 1:] * sag * inner[:, None]], -1)
    nrm = np.cross(np.gradient(p, axis=0), np.gradient(p, axis=1))
    nrm *= np.sign((nrm * np.stack([out[:, :1] + 0 * ys, 0 * p[..., 1], out[:, 1:] + 0 * ys], -1)).sum(-1, keepdims=True))
    return p, nrm, ys


def cloth(bag, line, y0, y1, bow, fine, stuff="tarp"):
    """A tent over bows, right half: `line` are its places (x, z) from the wall up to the middle. Between two bows it hangs in."""
    p, nrm, ys = hanging(line, y0, y1, bow, fine)
    n = len(ys)
    i, j = (g.ravel() for g in np.meshgrid(np.arange(len(line) - 1), np.arange(n - 1), indexing="ij"))
    a = i * n + j
    bag.add(p.reshape(-1, 3), nrm.reshape(-1, 3), np.concatenate([np.stack([a, a + n, a + n + 1], 1), np.stack([a, a + n + 1, a + 1], 1)]), stuff)


def on_cloth(side, y, z, *tent):
    """On the side of the tent, in all its folds, and where those are. Only between its second and its third row, where it stands upright."""
    p, nrm, ys = hanging(*tent, True)
    def at(u, v):
        where, up = y + side * u, z + v
        k = np.clip(np.searchsorted(-ys, -where) - 1, 0, len(ys) - 2)  # they run to the back
        t = ((where - ys[k]) / (ys[k + 1] - ys[k]))[:, None]
        low, top = (p[row, k] * (1 - t) + p[row, k + 1] * t for row in (1, 2))
        s = ((up - low[:, 2]) / (top[:, 2] - low[:, 2]))[:, None]
        way = unit((nrm[1, k] * (1 - t) + nrm[1, k + 1] * t) * (1 - s) + (nrm[2, k] * (1 - t) + nrm[2, k + 1] * t) * s)
        there = low * (1 - s) + top * s + way * PAINTED
        return there * [side, 1, 1], way * [side, 1, 1]
    return at, side * (ys - y)


TENT = [(1.215, 1.52), (1.215, 2.02), (1.212, 2.50), (1.18, 2.92), (1.08, 3.13), (0.85, 3.24), (0.42, 3.31), (0.0, 3.33)]


def tent_of():
    return TENT, 1.02 + 0.02, SHORT - 0.02, (1.02 - SHORT) / 5


def flatbed_body(bag, fine=True):
    """A platform with boards that fold down, and a tent over it. The right half."""
    f, y0, y1 = fine, 1.02, SHORT
    middle, long = (y0 + y1) / 2, y0 - y1
    block(bag, (1.22, long, 0.10), (0.61, middle, 1.14), "ink", 0.01, fine=False)
    block(bag, (0.035, long, 0.50), (1.222, middle, 1.42), "paint", 0.01, fine=f)
    for at in (y0, y1):
        block(bag, (1.22, 0.035, 0.50), (0.61, at, 1.42), "paint", 0.01, fine=f)
    if f:
        for z in (1.30, 1.42, 1.54):  # pressed ribs
            block(bag, (0.014, long - 0.12, 0.045), (1.242, middle, z), "paint", 0.006, fine=False)
            block(bag, (1.16, 0.014, 0.045), (0.58, y1 - 0.020, z), "paint", 0.006, fine=False)
        for y in np.linspace(y0 - 0.05, y1 + 0.05, 4):  # posts with their latches
            block(bag, (0.035, 0.075, 0.54), (1.250, y, 1.42), "ink", 0.006, fine=False)
            block(bag, (0.030, 0.13, 0.035), (1.268, y, 1.60), "steel", 0.006, fine=False)
        for y in np.linspace(y0 - 0.3, y1 + 0.3, 6):
            block(bag, (1.16, 0.07, 0.10), (0.58, y, 1.06), "ink", fine=False)
    cloth(bag, *tent_of(), f)
    for at, way in ((y0 + 0.02, 1), (y1 - 0.02, -1)):
        p = np.array([(0, at, 1.52)] + [(x, at, z) for x, z in TENT])
        bag.add(p, np.tile(Y * way, (len(p), 1)), [(0, k, k + 1) for k in range(1, len(p) - 1)], "tarp")
    if f:  # a rope along its foot, and straps
        tube(bag, [(1.232, y, 1.60 - 0.05 * (k % 2)) for k, y in enumerate(np.linspace(y0, y1, 21))], 0.008, "galvanised", 4)
        for x, high in ((0.30, 0.72), (0.92, 1.35)):  # none goes through the words
            block(bag, (0.035, 0.010, high), (x, y1 - 0.025, 1.525 + high / 2), "ink", fine=False)


def flatbed_rest(bag, fine=True):
    plates(bag, fine)
    if fine:
        for line, words in enumerate(WORDS["flatbed"]):
            text(bag, words, 0.19, on_back(0, SHORT - 0.020 - PAINTED, 2.72 - 0.26 * line), "letters", 1.0)
        for side in (-1, 1):
            at, folds = on_cloth(side, -1.35, 2.13, *tent_of())
            text(bag, WORDS["flatbed_side"], 0.30, at, "white", 1.1, folds)


def plates(bag, fine):
    st.plate(bag, (0.0, SHORT - 0.065, 0.700), -1, frame=fine)
    block(bag, (0.50, 0.02, 0.05), (0, SHORT - 0.02, 0.700), "ink", fine=False)
    st.plate(bag, (0.0, 3.395, 0.705), 1, 0, False, frame=fine)


DRUM = ((0.0, 0.84, 1.90), 0.215)  # where it is held behind the cab, and how far it rises to the back, in radians
DRUM_LINE = [(0.0, 0.0), (0.46, 0.0), (0.56, -0.06), (0.97, -0.72), (1.10, -1.35), (1.125, -1.95), (1.10, -2.35), (0.78, -3.30), (0.50, -4.05), (0.44, -4.10), (0.36, -4.05), (0.30, -3.70), (0.0, -3.70)]


def drum(fine=True):
    """The drum of a concrete mixer, lying along the truck with its axis level: whoever places it raises it. Two bands wind round it."""
    bag = Bag()
    turned(bag, DRUM_LINE[:-3][::-1], "white", 30 if fine else 10, axis="y")
    turned(bag, DRUM_LINE[-4:][::-1], "ink", 30 if fine else 10, axis="y")
    along = np.array([a for _, a in DRUM_LINE[1:9]])[::-1]
    thick = np.array([r for r, _ in DRUM_LINE[1:9]])[::-1]
    n = 44 if fine else 12
    for start in (0, math.pi):
        t = np.linspace(0, 1, n + 1)
        rows = []
        for off in (-0.13, -0.045, 0.045, 0.13):
            a = -0.35 - 3.3 * t + off
            r = np.interp(a, along, thick) + (0.014 if fine else 0.03)
            w = start + math.tau * 1.25 * t
            rows.append(np.stack([r * np.cos(w), a, r * np.sin(w)], 1))
        p = np.concatenate(rows)
        light = p * [1, 0, 1]
        light /= np.linalg.norm(light, axis=1)[:, None]
        k = np.arange(n)
        for row in range(3):
            one = k + row * (n + 1)
            bag.add(p, light, np.concatenate([np.stack([one, one + 1, one + n + 2], 1), np.stack([one, one + n + 2, one + n + 1], 1)]), "stripe_red")
    return bag


def mixer_body(bag, fine=True):
    """What carries the drum, and the funnel and the gutter at its mouth. The right half."""
    f = fine
    block(bag, (0.10, 4.70, 0.14), (0.44, -1.36, 1.10), "paint", 0.01, fine=False)
    block(bag, (0.62, 0.34, 0.16), (0.31, 0.98, 1.24), "paint", 0.02, fine=f)
    block(bag, (0.10, 0.16, 0.80), (0.48, 1.00, 1.62), "paint", 0.02, about("y", -10), fine=f)
    block(bag, (0.40, 0.22, 0.36), (0.20, 0.98, 1.90), "ink", 0.03, fine=f)  # the gear that turns it
    # The stand under its mouth, with the rollers
    for y in (-2.55, -3.25):
        a, c = np.array([0.92, y, 1.15]), np.array([0.66, -2.92, 2.06])
        way = c - a
        block(bag, (0.08, 0.09, np.linalg.norm(way)), (a + c) / 2, "paint", 0.01, about("y", -16) @ about("x", math.degrees(math.atan2(-way[1], way[2]))), fine=False)
    block(bag, (0.92, 0.80, 0.08), (0.46, -2.90, 1.17), "paint", 0.01, fine=False)
    block(bag, (0.70, 0.12, 0.12), (0.35, -2.92, 2.02), "paint", 0.01, fine=False)
    if f:
        turned(bag, [(0, -0.07), (0.11, -0.07), (0.11, 0.07), (0, 0.07)], "steel", 14, at=(0.46, -2.98, 2.14), axis="y")
    # Funnel: open above, narrow at the mouth
    top, low = (0.50, -3.18, -3.86, 3.50), (0.20, -3.18, -3.50, 3.02)
    for off, sign in ((0, 1), (0.02, -1)):
        q = lambda x, y, z: (x - off, y, z)
        bag.add([q(top[0], top[1], top[3]), q(top[0], top[2], top[3]), q(low[0], low[1], low[3]), q(low[0], low[2], low[3])], np.tile(unit(np.array([0.8, 0, -0.5])) * sign, (4, 1)), [(0, 1, 2), (1, 2, 3)], "paint")
        bag.add([(0, top[2] + off, top[3]), (top[0], top[2] + off, top[3]), (0, low[2] + off, low[3]), (low[0], low[2] + off, low[3])], np.tile(unit(np.array([0, -0.8, -0.6])) * sign, (4, 1)), [(0, 1, 2), (1, 2, 3)], "paint")
    block(bag, (0.06, 0.06, 1.05), (0.44, -3.36, 2.62), "paint", 0.01, fine=False)
    # Gutter: a half pipe down from the mouth
    trough_ = np.linspace(-0.5 * math.pi, 0, 6)
    a, c = np.array([0, -3.36, 2.42]), np.array([0, -3.90, 1.50])
    for off, sign in ((0.0, 1), (0.02, -1)):
        pts, n = [], []
        for w in trough_:
            side = np.array([math.cos(w) * (0.24 - off), 0, math.sin(w) * (0.20 - off)])
            pts += [a + side, c + side * 0.85]
            n += [unit(np.array([math.cos(w), -0.3, math.sin(w)])) * sign] * 2
        bag.add(np.array(pts), np.array(n), [t for k in range(5) for t in ((2 * k, 2 * k + 1, 2 * k + 2), (2 * k + 1, 2 * k + 2, 2 * k + 3))], "galvanised")
    block(bag, (0.52, 0.03, 0.26), (0.84, SHORT - 0.02, 1.26), "ink", 0.01, fine=False)
    block(bag, (1.10, 0.06, 0.07), (0.55, SHORT + 0.03, 1.14), "paint", 0.01, fine=False)


def mixer_rest(bag, fine=True):
    plates(bag, fine)
    turned(bag, [(0, -0.42), (0.20, -0.42), (0.24, -0.38), (0.24, 0.38), (0.20, 0.42), (0, 0.42)], "galvanised", 18 if fine else 7, at=(0.94, -0.62, 1.42), axis="y")  # water
    if fine:
        ladder = -0.93
        for x in (ladder - 0.19, ladder + 0.19):
            tube(bag, [(x, -3.62, 1.20), (x, -3.50, 3.10)], 0.018, "galvanised", 6)
        for z in np.arange(1.35, 3.05, 0.27):
            tube(bag, [(ladder - 0.19, -3.62 + 0.063 * (z - 1.2), z), (ladder + 0.19, -3.62 + 0.063 * (z - 1.2), z)], 0.014, "galvanised", 5)
        first, last = WORDS["mixer"].split(" ", 1)
        for words, x in ((first, -0.84), (last, 0.84)):
            text(bag, words, 0.085, on_back(x, SHORT - 0.035 - PAINTED, 1.26), "letters", 0.9)


BODIES = {"tipper": (tipper_body, tipper_rest), "skip_lorry": (skip_body, skip_rest), "flatbed": (flatbed_body, flatbed_rest), "mixer": (mixer_body, mixer_rest)}


# --- Put together --------------------------------------------------------------------------------------------------

def truck(name, fine=True):
    """Everything of one that does not move."""
    cab, bag = Cab(), Bag()
    cab.outside(bag, fine)
    if name == "truck":
        chassis(bag, fine)
        hopper(bag, fine)
        tail(bag, 0.86, fine, True)
    else:
        chassis(bag, fine, SHORT, rears(name))
        BODIES[name][0](bag, fine)
        tail(bag, 0.86, fine, False, SHORT)
    if name != "truck":
        rails(bag, fine, -1.93 if len(rears(name)) == 1 else -1.22)
    bag.mirror()
    livery(bag, name, fine)
    if fine:
        cab.inside(bag)
    else:
        block(bag, (2.2, 1.4, 1.1), (0, 2.3, 1.5), "dark", fine=False)
    boxes(bag, fine)
    if name == "truck":
        plough_back(bag, fine)
        brush_frame(bag, fine)
    else:
        BODIES[name][1](bag, fine)
    return bag


def moving(name, fine=True):
    """What moves on a plough: name -> [bag, place, turn]."""
    if name == "mixer":
        return {"drum": [drum(fine), DRUM[0], about("x", -math.degrees(DRUM[1]))]}
    if name != "truck":
        return {}
    made, hang = blade(fine)
    return {"blade": [made, hang, None], "brush": [brush() if fine else far_brush(), BRUSH[0], about("z", -math.degrees(BRUSH[1]))], "disc": [disc() if fine else Bag(), DISC, None]}


def far_brush():
    bag = Bag()
    turned(bag, [(0, -1.1), (0.33, -1.1), (0.33, 1.1), (0, 1.1)], "bristle", 8)
    return bag


def whole(name, fine, snow=False):
    """One piece of everything, with its wheels: from afar, or at the roadside."""
    bag = truck(name, fine)
    for one, at, turn in moving(name, fine).values():
        bag.take(one, at, turn)
    front, back = wheels(fine)
    for hub, (x, y, z) in wheel_places(name).items():
        for side in (1, -1):
            bag.take(front if hub == "wheel_f" else back, (x * side, y, z), None if side > 0 else about("z", 180))
    if snow:
        Cab().snow(bag)
        sides = {"truck": (1.14, HOP[0] - 0.05, HOP[1] + 0.05, 2.735), "tipper": (1.14, 1.0, -3.65, 2.62), "skip_lorry": (0.88, 0.62, -2.42, 2.42), "flatbed": (0.80, 0.95, -3.65, 3.25), "mixer": None}[name]
        if not sides:
            return bag
        half, y0, y1, z = sides
        ring = soft([(-half, y1), (half, y1), (half, y0), (-half, y0)], 0.15)
        st.loaf(bag, face_of("z", lambda x, y: z + 0 * x), None, ring, 0.30, cell=0.24, edge=0.3, chart=TOP)
    return bag


def build(name, folder):
    """All parts, written for the game."""
    near = truck(name)
    with st.eased():
        stand = whole(name, True, True)
    far = whole(name, False)
    front, back = wheels()
    things = {"body": near, "stand": stand, "far": far, "driver": Cab().driver(), "wheel": front, "wheel_back": back}
    for hub, (x, y, z) in wheel_places(name).items():
        things[hub + "r"], things[hub + "l"] = (x, y, z), (-x, y, z)
    for part, (bag, at, turn) in moving(name).items():
        things[part], things[part + "_at"] = bag, tuple(at)
    place = lambda p: [round(float(p[0]), 3), round(float(p[2]), 3), round(float(-p[1]), 3)]
    size = {"ours": True, "length": 8.70 if name == "truck" else 7.60, "width": 2.50, "height": {"truck": 3.18, "flatbed": 3.33, "mixer": 3.55}.get(name, 3.05), "wheelbase": round(FRONT - sum(rears(name)) / len(rears(name)), 3), "wheel": R, "tyre": 0.30, "front_axle": -FRONT,
        "head": place((0.98, 3.47, 1.870) if name == "truck" else (0.93, 3.38, 0.78)), "tail": place((0.97, (END if name == "truck" else SHORT) - 0.08, 0.86)), "eye": [-0.68, 2.52, -2.02]}
    if name == "truck":
        things["beam"], things["heap"], things["heap_at"] = beam(), heap(), HEAP
        size |= {"flash": [place((x, y, z + 0.10)) for x, y, z in BEACONS], "work": place((0.17, -3.72, 2.66)), "brush_turned": BRUSH[1], "grit": place((DISC[0], DISC[1], DISC[2]))}
    if name == "mixer":
        size["drum_raised"] = DRUM[1]
    for part in ("body", "stand", "far"):
        data = things[part].whole()
        many = np.bincount(data[3][data[2][:, 0]] % st.SLOTS, minlength=st.SLOTS)
        print("MADE OF", part, len(data[2]), {k: int(many[i]) for k, i in st.NUMBER.items() if many[i]})
    st.write(os.path.join(folder, "car.gltf"), things, {"size": size})
    with open(os.path.join(folder, "facts.json"), "w") as out:
        json.dump(size, out)
    with open(os.path.join(folder, "..", "trucks.json"), "w") as out:  # what only trucks are made of, from number FIRST on
        json.dump({"first": FIRST, "stuff": [[k, [*map(float, c)], float(p), float(r), float(m), st.SHINES.index(s)] for k, (c, p, r, m, s) in OWN.items()]}, out, indent=0)


def wheel_places(name):
    x = HALF - 0.005 - TYRE / 2
    return {"wheel_f": (x + 0.035, FRONT, R)} | {hub: (0.940, y, R) for hub, y in zip(("wheel_b", "wheel_m"), rears(name)[::-1])}


def show(name, parts, clay, views, colour=(0.80, 0.24, 0.012), samples=40):
    """`parts` are [bag, place, turn]."""
    kit = st.kit
    kit.fresh()
    kit.stage((42, 215 if views[0] in ("back", "stern", "tail", "rear_low") else 20))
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
        "top": ((5.5, 7.5, 7.0), (0, 0, 1.2), 50), "cab": ((4.2, 6.6, 2.1), (0.2, 2.5, 1.75), 52), "blade": ((3.6, 6.4, 1.1), (0.2, 3.7, 0.6), 50), "hang": ((3.2, 3.2, 0.9), (0.3, 3.65, 0.62), 55), "brush": ((3.6, 0.9, 0.75), (0.5, -0.1, 0.75), 42), "stern": ((-2.4, -7.2, 1.9), (0, -3.7, 1.45), 50), "wheel": ((2.9, -1.4, 0.9), (0.95, -2.6, 0.6), 50), "driver": ((-1.6, 5.4, 2.1), (-0.4, 2.6, 2.0), 75), "below": ((-3.6, -0.2, 0.8), (-0.5, 0.5, 0.8), 42)}
    for one in views:
        eye, at, lens = sights[one]
        kit.shoot(os.path.join(folder, f"{name}_{one}.png"), eye, at, (1600, 1000), lens, samples=samples)


COLOURS = {"truck": (0.80, 0.24, 0.012), "skip_lorry": (0.80, 0.24, 0.012), "tipper": (0.80, 0.24, 0.012), "flatbed": (0.075, 0.16, 0.27), "mixer": (0.80, 0.24, 0.012)}


def main():
    given = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["truck"]
    name, *how = given
    views = [v for one in how if one.startswith("look=") for v in one[5:].split(",")]
    if "draft" not in how:
        build(name, os.path.join("game/car/street", name))
    if not views:
        return
    parts = [(Cab().driver(), (0, 0, 0), None)]
    if "far" in how or "stand" in how:
        with st.eased(1.0 if "far" in how else 1.9):
            parts = [(whole(name, "stand" in how, False), (0, 0, 0), None)]
    else:
        parts.append((truck(name), (0, 0, 0), None))
        front, back = wheels()
        for hub, (x, y, z) in wheel_places(name).items():
            for side in (1, -1):
                parts.append((front if hub == "wheel_f" else back, (x * side, y, z), None if side > 0 else about("z", 180)))
        parts += moving(name).values()
        parts += [(beam(), at, None) for at in BEACONS] if name == "truck" else []
    print("TRIANGLES", [one[0].count() for one in parts])
    show(name, parts, "rough" in how, views, COLOURS[name], 16 if "draft" in how else 40)


if __name__ == "__main__":
    main()
