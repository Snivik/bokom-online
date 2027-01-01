"""What hangs under the floor of the 2101: gearbox, shaft, rear axle with its springs, dampers and arms, the front arms, and
the long way of the exhaust. Coarse, since one sees it only when the car jumps or lies on its roof, but every thing hangs where it
hangs on photo p202. The floor itself, with the tunnel, is in inner.py, the end of the exhaust in tail.py.

    make(paints) -> its parts, both sides
"""
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HERE, "..", "..", "blender"), HERE]
import factory as f  # noqa: E402
from inner import floor_z  # noqa: E402
from shapes import block, curve, group, lathe, loft, sweep, unit  # noqa: E402
from wheels import LOW, MIDDLE as HIGH  # noqa: E402  what goes up and down with the wheels stands LOW higher under this body

REAR, FRONT = -1.212, 1.212
TAIL = -2.060  # so far back run the rails under the boot
LINE = [(0.10, 0.335), (-0.22, 0.316), (-0.98, 0.283 + LOW)]  # the shaft from the gearbox to the axle: y and height


def around(r, many=10):
    t = np.linspace(0, 2 * np.pi, many, endpoint=False)
    return np.stack([np.cos(t), np.sin(t)], -1) * r


def bar(name, a, b, r, paint, many=10):
    """A round bar from one place to another. `r` may change along it: [(share of the way, radius), ...]."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    line = r if isinstance(r, list) else [(0, r), (1, r)]
    long = np.linalg.norm(b - a)
    return lathe(name, [(0, line[0][0] * long), *[(out, at * long) for at, out in line], (0, line[-1][0] * long)], a, paint, way=b - a, steps=many, smooth=35)


def spring(name, at, low, high, r, wire, turns, paint):
    """A coil whose ends lie flat, as they are wound."""
    t = np.linspace(0, turns, int(turns * 14))
    rise = np.interp(t, [0, 0.7, turns - 0.7, turns], [0, 0.10, 0.90, 1.0])
    path = np.stack([at[0] + r * np.cos(t * 2 * np.pi), at[1] + r * np.sin(t * 2 * np.pi), low + wire + rise * (high - low - 2 * wire)], -1)
    return sweep(name, path, around(wire, 7), paint, smooth=60)


def axle(paints):
    """One casting in the photo: the banjo in the middle with its cover to the rear, a tube to each wheel, the nose for the shaft."""
    tube = [(0.036, 0.600), (0.036, 0.500), (0.034, 0.470), (0.034, 0.300), (0.046, 0.200), (0.074, 0.120), (0.082, 0.0)]
    line = [(0, 0.600), *tube, *[(r, -x) for r, x in tube[-2::-1]], (0, -0.600)]
    whole = lathe("tubes", line, (0, REAR, HIGH), paints["under"], way=(1, 0, 0), steps=18, smooth=40)
    line = [(0, -0.128), (0.045, -0.124), (0.082, -0.106), (0.106, -0.074), (0.118, -0.034), (0.122, -0.032), (0.122, -0.022), (0.118, -0.020), (0.116, 0.015), (0.098, 0.065), (0.068, 0.110), (0.054, 0.150), (0.050, 0.200), (0.036, 0.204), (0.036, 0.226), (0, 0.226)]
    banjo = lathe("banjo", line, (0, REAR, HIGH), paints["under"], steps=30, smooth=35)
    plug = lathe("plug", [(0, -0.134), (0.011, -0.134), (0.011, -0.110)], (0.030, REAR, HIGH - 0.020), paints["iron"], steps=6, smooth=20)
    stay = block("stay", (0.022, 0.130, 0.052), (-0.380, REAR - 0.080, 0.292 + LOW), paints["under"], 0.004)
    return [group("axle_rear", [whole, banjo, plug, stay]),
            bar("rod_rear", (-0.392, REAR - 0.133, 0.300 + LOW), (0.392, REAR - 0.133, 0.345), [(0, 0.019), (0.045, 0.019), (0.05, 0.012), (0.95, 0.012), (0.955, 0.019), (1, 0.019)], paints["under"])]


def hung_rear(paints):
    """What carries the axle on the right: spring, damper, two arms, and the brackets under the floor."""
    x, floor_ = 0.435, float(floor_z(REAR - 0.02))
    perch = lathe("perch", [(0, 0), (0.060, 0), (0.060, 0.007), (0.034, 0.010), (0.034, 0.028), (0, 0.028)], (x, REAR + 0.010, 0.310 + LOW), paints["under"], way=(0, 0, 1), steps=18)
    foot = block("foot", (0.070, 0.060, 0.050), (x, REAR + 0.006, 0.290 + LOW), paints["under"], 0.005)
    coil = spring("spring_br", (x, REAR + 0.010), 0.317 + LOW, floor_ + 0.002, 0.048, 0.0062, 3.2, paints["under"])
    low, high = np.array([0.470, REAR - 0.045, 0.240 + LOW]), np.array([0.440, REAR - 0.190, float(floor_z(REAR - 0.19)) + 0.004])
    damper = group("damper_br", [bar("tube", low, high, [(0, 0.015), (0.03, 0.022), (0.52, 0.022), (0.53, 0.026), (0.97, 0.026), (1, 0.012)], paints["iron"], 12),
                                 bar("eye", low - [0.024, 0, 0], low + [0.024, 0, 0], 0.017, paints["rubber"])])
    ear = block("ear", (0.012, 0.070, 0.090), (0.440, REAR - 0.030, 0.258 + LOW), paints["under"], 0.003)
    lower = bar("arm", (0.470, REAR + 0.012, 0.236 + LOW), (0.470, -0.735, 0.262), [(0, 0.021), (0.05, 0.021), (0.06, 0.014), (0.94, 0.014), (0.95, 0.021), (1, 0.021)], paints["under"])
    upper = bar("arm", (0.300, REAR + 0.030, 0.335 + LOW), (0.300, -0.885, 0.330), [(0, 0.019), (0.08, 0.019), (0.09, 0.013), (0.91, 0.013), (0.92, 0.019), (1, 0.019)], paints["under"])
    held = [ear, block("ear", (0.030, 0.060, 0.050), (0.300, REAR + 0.030, 0.318 + LOW), paints["under"], 0.003)]
    stands = []
    for at, y, z in ((0.470, -0.735, 0.262), (0.300, -0.885, 0.330)):
        top = float(floor_z(y)) + 0.001
        for by in (-0.027, 0.027):
            stands.append(block("stand", (0.004, 0.056, top - z + 0.026), (at + by, y, (top + z - 0.026) / 2), paints["under"], 0.001, 1))
        stands.append(bar("bolt", (at - 0.034, y, z), (at + 0.034, y, z), 0.008, paints["iron"], 6))
    return [group("perch_br", [perch, foot, *held]), coil, damper, group("arms_br", [lower, upper]), group("stands_br", stands)]


def hung_front(paints):
    """The lower arm on the right with its spring, and the rod that steers. The upper arm is hidden by the wheel."""
    z = float(floor_z(FRONT)) - 0.026
    flat = f.cornered(np.array([(0.385, FRONT - 0.135), (0.430, FRONT - 0.135), (0.590, FRONT - 0.034), (0.618, FRONT - 0.020), (0.618, FRONT + 0.020), (0.590, FRONT + 0.034), (0.430, FRONT + 0.135), (0.385, FRONT + 0.135), (0.400, FRONT + 0.060), (0.400, FRONT - 0.060)]), 0.008, step=0.05)
    middle = flat.mean(0)
    rises = lambda x: LOW * np.clip((np.asarray(x) - 0.385) / 0.213, 0, 1)  # the arm turns on the beam, and its far end follows the wheel

    def ring(by, high):
        at = middle + (flat - middle) * by
        return np.c_[at, z + high + rises(at[:, 0])]
    plate = loft("plate", [ring(0.94, 0.0), ring(1.0, 0.004), ring(1.0, 0.022), ring(0.94, 0.026)], paints["under"], smooth=40)
    ball = lathe("ball", [(0, -0.030), (0.014, -0.030), (0.022, -0.018), (0.024, 0.004), (0.016, 0.012), (0.010, 0.050), (0, 0.050)], (0.598, FRONT, z + LOW), paints["iron"], way=(0, 0, 1), steps=12)
    coil = spring("spring_fr", (0.505, FRONT), z + 0.024 + float(rises(0.505)), 0.520, 0.047, 0.0066, 5.0, paints["under"])
    damper = bar("damper_fr", (0.505, FRONT, z + 0.018 + float(rises(0.505))), (0.505, FRONT, 0.560), [(0, 0.020), (0.6, 0.020), (0.61, 0.007), (1, 0.007)], paints["iron"])
    y = FRONT - 0.165
    rod = bar("rod_fr", (0.300, y, z + 0.012), (0.600, y + 0.020, z + 0.010 + LOW), [(0, 0.016), (0.08, 0.016), (0.10, 0.009), (0.90, 0.009), (0.92, 0.016), (1, 0.016)], paints["under"])
    lever = block("lever", (0.040, 0.070, 0.030), (0.300, y + 0.020, float(floor_z(y)) - 0.012), paints["under"], 0.004)
    return [group("arm_fr", [plate, ball]), coil, damper, group("rod_fr", [rod, lever])]


def beam(paints):
    """Between the front arms, and the bar that keeps the car from leaning, in two rubber clamps."""
    high = float(floor_z(FRONT))
    box = f.cornered(np.array([(-0.062, high + 0.004), (-0.050, high - 0.030), (0.050, high - 0.030), (0.062, high + 0.004)]), 0.008, step=0.05)
    rows = [np.c_[np.full(len(box), x), FRONT + box[:, 0], box[:, 1]] for x in (-0.415, -0.20, 0.20, 0.415)]
    made = [loft("beam", rows, paints["under"], smooth=40)]
    z = float(floor_z(1.46))
    path = curve([(-0.560, 1.225, high - 0.014 + LOW * 0.8), (-0.545, 1.330, high - 0.020 + LOW * 0.4), (-0.470, 1.440, z - 0.020), (-0.380, 1.460, z - 0.020), (0.380, 1.460, z - 0.020), (0.470, 1.440, z - 0.020), (0.545, 1.330, high - 0.020 + LOW * 0.4), (0.560, 1.225, high - 0.014 + LOW * 0.8)], 0.045)
    lean = [sweep("bar", path, around(0.0085, 8), paints["under"], up=(0, 0, 1), smooth=60)]
    lean += [block("clamp", (0.034, 0.036, 0.034), (x, 1.460, z - 0.015), paints["rubber"], 0.005) for x in (-0.33, 0.33)]
    return [group("beam_front", made), group("bar_front", lean)]


def drive(paints):
    """Gearbox and shaft in the tunnel, each on a cross piece under the floor."""
    line = [(0, 0.860), (0.098, 0.860), (0.098, 0.700), (0.080, 0.660), (0.080, 0.480), (0.062, 0.440), (0.056, 0.230), (0.050, 0.140), (0.036, 0.130), (0.036, 0.100), (0, 0.100)]
    box = lathe("box", [(r, y) for r, y in line[::-1]], (0, 0, 0.335), paints["alloy"], steps=20, smooth=35)
    pan = block("pan", (0.140, 0.170, 0.030), (0, 0.570, 0.252), paints["under"], 0.008)
    at = lambda y: np.array([0, y, np.interp(-y, [-one[0] for one in LINE], [one[1] for one in LINE])])
    shaft = [bar("shaft", at(0.105), at(-0.215), [(0, 0.034), (0.10, 0.034), (0.16, 0.026), (0.95, 0.026), (1, 0.034)], paints["under"], 14),
             bar("shaft", at(-0.215), at(-0.985), [(0, 0.036), (0.05, 0.036), (0.08, 0.028), (0.92, 0.028), (0.95, 0.036), (1, 0.036)], paints["under"], 14),
             bar("bearing", at(-0.185), at(-0.225), 0.050, paints["rubber"], 18)]
    low = float(floor_z(0.20)), float(floor_z(-0.205))
    across = [block("across", (0.380, 0.075, 0.008), (0, 0.200, low[0] - 0.003), paints["under"], 0.002, 1), block("block", (0.090, 0.060, 0.022), (0, 0.200, low[0] + 0.008), paints["rubber"], 0.003),
              block("across", (0.340, 0.050, 0.008), (0, -0.205, low[1] - 0.003), paints["under"], 0.002, 1), block("block", (0.060, 0.034, 0.030), (0, -0.205, low[1] - 0.010), paints["rubber"], 0.003)]
    across += [bar("bolt", (x, y, z - 0.014), (x, y, z), 0.009, paints["iron"], 6) for y, z, wide in ((0.200, low[0], 0.165), (-0.205, low[1], 0.145)) for x in (-wide, wide)]
    return [group("gearbox", [box, pan]), group("shaft", shaft), group("across", across)]


def rails(paints):
    """Channels welded under the floor: two along the car on each side, three across the boot, and the places for the jack."""
    made = []

    def rail(a, b, wide=0.060, deep=0.022, off=0.0):
        """Along the floor from one place to the next, following its height."""
        a, b = np.asarray(a, float), np.asarray(b, float)
        many = max(2, int(abs(b[1] - a[1]) / 0.07) + 1)
        way = unit(b - a)
        side = np.array([way[1], -way[0]])
        rows = []
        for t in np.linspace(0, 1, many):
            p = a + (b - a) * t
            z = float(floor_z(p[1])) - off
            rows.append([[*(p + side * by * wide / 2), z + high] for by, high in ((-1.25, 0.0015), (-1.0, 0.0), (-0.80, -deep), (0.80, -deep), (1.0, 0.0), (1.25, 0.0015))])
        made.append(loft("rail", rows, paints["under"], smooth=25))
    for x in (0.330, 0.620):
        for side in (-1, 1):
            rail((x * side, 0.760), (x * side, -0.690))
    for x in (-0.300, -0.060, 0.090):
        rail((x, -1.470), (x, TAIL), 0.050, 0.008)
    for y in (-1.560, -1.740, -1.920):
        rail((-0.480, y), (0.130, y), 0.045, 0.005, 0.0012)  # over the others where they cross
    return [group("rails", made)]


def pot(name, a, b, wide, high, paint, ribs=2):
    """A silencer: two shells rolled together, with a seam at each end and beads across it."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    t = np.linspace(0, 2 * np.pi, 24, endpoint=False)
    long = np.linalg.norm(b - a)
    line = [(0, 0.35), (0.010, 0.86), (0.014, 0.94), (0.014, 1.05), (0.020, 1.05), (0.022, 0.99)]
    for k in range(ribs):
        s = long * (k + 1) / (ribs + 1)
        line += [(s - 0.010, 1.0), (s - 0.004, 1.035), (s + 0.004, 1.035), (s + 0.010, 1.0)]
    line += [(long - s, r) for s, r in line[5::-1]]
    rows = [np.c_[a[0] + (b[0] - a[0]) * s / long + wide * r * np.cos(t), np.full(24, a[1] + (b[1] - a[1]) * s / long), a[2] + (b[2] - a[2]) * s / long + high * r * np.sin(t)] for s, r in line]
    return loft(name, rows, paint, smooth=30)


def exhaust(paints):
    """From the engine along the tunnel, through a small pot, over the axle and into the big one. tail.py goes on from there."""
    path = curve([(0.170, 0.830, 0.262), (0.155, 0.700, 0.236), (0.150, 0.400, 0.236), (0.160, -0.100, 0.240), (0.170, -0.620, 0.246), (0.175, -0.800, 0.262), (0.195, -0.960, 0.340), (0.225, -1.080, 0.388), (0.248, -1.210, 0.396), (0.258, -1.340, 0.382), (0.262, -1.460, 0.350)], 0.045)
    pipe = sweep("pipe", path, around(0.0200, 12), paints["iron"], smooth=60)
    small = pot("pot", (0.163, -0.200, 0.2415), (0.169, -0.560, 0.2455), 0.058, 0.045, paints["iron"], 1)
    big = pot("pot", (0.262, -1.445, 0.350), (0.260, -1.960, 0.346), 0.096, 0.058, paints["iron"], 3)
    hooks = []
    for x, side in ((0.150, -1), (0.372, 1)):
        top = float(floor_z(-1.62))
        strap = curve([(x + side * 0.030, -1.62, top - 0.006), (x + side * 0.018, -1.62, top - 0.030), (x - side * 0.004, -1.62, 0.352)], 0.02)
        hooks += [sweep("strap", strap, np.array([(-0.012, -0.004), (0.012, -0.004), (0.012, 0.004), (-0.012, 0.004)]), paints["rubber"], up=(1, 0, 0.3), smooth=30),
                  block("hook", (0.024, 0.030, 0.012), (x + side * 0.030, -1.62, top - 0.004), paints["under"], 0.002, 1)]
    clip = [block("clip", (0.060, 0.022, 0.026), (0.155, 0.150, float(floor_z(0.150)) - 0.010), paints["rubber"], 0.004)]
    return [group("exhaust_front", [pipe, small, big, *hooks, *clip])]


def cables(paints):
    """The handbrake pulls both rear wheels by one cable that comes out of the tunnel."""
    half = curve([(0.030, -0.420, 0.300), (0.120, -0.600, 0.292), (0.260, -0.780, 0.290), (0.400, -0.980, 0.250 + LOW / 2), (0.520, -1.120, 0.236 + LOW), (0.585, -1.175, 0.250 + LOW)], 0.05)
    right = sweep("cable", half, around(0.0045, 6), paints["rubber"], smooth=60)
    clip = block("clip", (0.026, 0.014, 0.024), (0.160, -0.660, float(floor_z(-0.660)) - 0.011), paints["under"], 0.002, 1)
    return [group("cable_br", [right, clip])]


def make(paints):
    pairs = [*hung_rear(paints), *hung_front(paints), *cables(paints)]
    return [*axle(paints), *pairs, *[f.mirrored(one) for one in pairs], *beam(paints), *drive(paints), *rails(paints), *exhaust(paints)]
