"""The city bus: twelve metres, low floor, three double doors on the right. Ours, see docs/cars/bus/design.md.

    blender -b --factory-startup -P tools/car/street/bus.py -- game/car/street/bus                     # build
    blender -b --factory-startup -P tools/car/street/bus.py -- x draft look=front,back,side [rough]    # only pictures, in captures/street/

Made with the kit (street.py) and not with car.py, because its two sides differ. The nose is along +Y, doors are on +X."""
import json
import math
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "blender"))
import factory as works  # noqa: E402
import street as st  # noqa: E402
from street import Bag, Flat, Wrap, X, Y, Z, along, block, curve, face_of, inset, lift, sheet, soft  # noqa: E402

# Things that only a bus has. They stand behind the kit's own, and the bus has a table of its own (stuff.json beside the model).
st.STUFF.update({
    "cream": ((0.62, 0.58, 0.47), 0, 0.30, 0, None),  # the upper half
    "stripe": ((0.72, 0.20, 0.02), 0, 0.30, 0, None),  # two planks along the side
    "window": ((0.006, 0.007, 0.008), 0, 0.04, 0, None),  # clearer than the glass of a car: one is to see who waves
    "wall": ((0.42, 0.42, 0.38), 0, 0.7, 0, None),
    "floor": ((0.075, 0.080, 0.085), 0, 0.8, 0, None),
    "pole": ((0.80, 0.42, 0.02), 0, 0.35, 0, None),
    "bench": ((0.020, 0.115, 0.105), 0, 0.9, 0, None),
    "shell": ((0.16, 0.17, 0.17), 0, 0.6, 0, None),  # the backs of the seats
    "ceiling": ((0.80, 0.78, 0.70), 0, 0.5, 0, None),
    "strip": ((1.0, 0.95, 0.84), 0, 0.5, 0, None),  # the lamps along it
    "route": ((0.01, 0.01, 0.01), 0, 0.4, 0, None),  # boards with the route, drawn by the game
    "route_side": ((0.01, 0.01, 0.01), 0, 0.4, 0, None),
    "aglow": ((0.60, 0.52, 0.38), 0, 0.5, 0, None),  # windows of the far model
})
st.NUMBER.update({name: i for i, name in enumerate(st.STUFF)})
INDOORS = ["wall", "floor", "pole", "bench", "shell", "ceiling", "strip", "aglow", "trim", "cloth"]
WEATHER = ["paint", "cream", "stripe", "black", "plastic", "rubber", "steel", "alloy", "red", "plate", "board", "route", "route_side"]

NOSE, TAIL, HALF, TOP_Z = 5.90, -5.90, 1.26, 2.98
AXLES, R, TYRE, RIM, ARCH = (3.15, -2.85), 0.475, 0.29, 0.290, 0.575
SILL, BELT, HEAD = 0.27, 1.02, 2.60  # lower edge, lower and upper edge of the window band
DOORS = [(4.03, 5.27), (-0.12, 1.12), (-4.78, -3.54)]  # back and front edge
DOOR_LOW, DOOR_HIGH = 0.33, 2.46
FLOOR = 0.36
RIGHT = [(2.63, 3.93), (1.24, 2.55), (-1.80, -0.24), (-3.42, -1.88), (-5.42, -4.90)]
LEFT = [(4.33, 5.27), (2.95, 4.25), (1.57, 2.87), (0.19, 1.49), (-1.19, 0.11), (-2.57, -1.27), (-3.95, -2.65), (-5.42, -4.03)]
FRONT_SEAM, BACK_SEAM = 5.36, -5.52
TOP = Flat(Z, 4.0)
SIDE = Flat(X, 2.2)
WRAP = Wrap(NOSE, TAIL, HALF, 0.36, front=0.50)

section = curve((0.25, -0.030), (0.55, -0.004), (1.1, 0.0), (2.0, -0.022), (2.6, -0.062), (3.0, -0.105))
nose = curve((0.25, NOSE - 0.050), (0.60, NOSE), (1.0, NOSE - 0.015), (1.7, NOSE - 0.065), (2.5, NOSE - 0.160), (3.0, NOSE - 0.240))
tail = curve((0.25, TAIL + 0.060), (0.7, TAIL), (1.4, TAIL + 0.010), (2.3, TAIL + 0.060), (3.0, TAIL + 0.130))
side_ = face_of("x", lambda y, z: HALF + section(z))
front_ = face_of("y", lambda x, z: nose(z) - 0.125 * x * x)
back_ = face_of("y", lambda x, z: tail(z) + 0.035 * x * x, -1)
roof_ = face_of("z", lambda x, y: TOP_Z + 0.06 - 0.055 * x * x)
SKIN = works.meet(works.meet(works.meet(side_, front_, r=0.30), back_, r=0.20), roof_, r=0.13)


def rect(y0, y1, z0, z1, r=0.05):
    return soft([(y0, z0), (y1, z0), (y1, z1), (y0, z1)], r)


def wrapped(line):
    """A line of the side chart (y, z), on the paper that goes round the car."""
    return np.array([WRAP.s(*p) for p in line])


def arch(y, r=ARCH):
    return [(y + r * math.cos(a), R + r * math.sin(a)) for a in np.linspace(math.pi, 0, 26) if R + r * math.sin(a) > SILL]


def side(bag, windows, doors, fine=True, driver=False):
    """One flank, drawn as the right one."""
    w = WRAP
    g = dict(fine=fine)
    # Lower panel: along the sill, round the arches, up at the doors.
    cuts = [(y - ARCH, y + ARCH, arch(y)) for y in AXLES] + [(a, b, None) for a, b in doors]
    cuts.sort()
    pieces, at = [], BACK_SEAM
    low = []
    for a, b, bow in cuts:
        if bow is None:  # a door ends this panel
            pieces.append((at, a, low))
            at, low = b, []
        else:
            low = low + [(a, SILL), *bow, (b, SILL)]
    pieces.append((at, FRONT_SEAM, low))
    for a, b, under in pieces:
        if b - a < 0.02:
            continue
        outline = [(a, SILL), *under, (b, SILL), (b, BELT), (a, BELT)]
        planks = []
        sheet(bag, SKIN, SIDE, outline, "paint", planks, cell=0.5, gap=0.006, **g)
        for z in (0.845, 0.905):  # two planks of colour, which every car of ours has somewhere
            if b - a > 0.5:
                free = [a + 0.01]  # not across the arches
                for y in AXLES:
                    if a < y < b:
                        reach = math.sqrt((ARCH + 0.035) ** 2 - (z - R) ** 2)
                        free += [y - reach, y + reach]
                free = sorted([*free, b - 0.01])
                for y0, y1 in zip(free[::2], free[1::2]):
                    if y1 - y0 > 0.03:
                        sheet(bag, st.deeper(SKIN, -0.0015), SIDE, [(y0, z), (y1, z), (y1, z + 0.034), (y0, z + 0.034)], "stripe", gap=0, hem=0, cell=0.6, **g)
    # The band of windows, and the cream above it
    panes = [rect(a, b, BELT + (0.055 if not (driver and i == 0) else 0.03), HEAD - 0.075, 0.07) for i, (a, b) in enumerate(windows)]
    edges = [BACK_SEAM, *[e for d in doors for e in reversed(d)][::-1], FRONT_SEAM] if doors else [BACK_SEAM, FRONT_SEAM]
    spans = list(zip(edges[::2], edges[1::2]))
    for a, b in spans:
        mine = [p for p in panes if a < p[:, 0].mean() < b]
        outline = [(a, BELT), (b, BELT), (b, HEAD), (a, HEAD)]
        if fine:
            sheet(bag, st.deeper(SKIN, 0.003), SIDE, outline, "black", mine, cell=0.5, gap=0.005, hem=[0.016] + [0.03] * len(mine))
        else:
            sheet(bag, SKIN, SIDE, outline, "black", cell=0.5, fine=False)
    for p in panes:
        if fine:
            sheet(bag, st.deeper(SKIN, 0.012), SIDE, p, "window", cell=0.5, gap=0.0, hem=0, glass=True)
            (y0, z0), (y1, z1) = p.min(0), p.max(0)
            if y1 - y0 > 1.2:  # the upper part tilts in
                sheet(bag, st.deeper(SKIN, 0.006), SIDE, [(y0 + 0.01, z1 - 0.44), (y1 - 0.01, z1 - 0.44), (y1 - 0.01, z1 - 0.40), (y0 + 0.01, z1 - 0.40)], "black", gap=0, hem=0.02, cell=0.5)
        else:
            sheet(bag, st.deeper(SKIN, -0.006), SIDE, p, "aglow", cell=0.5, fine=False)
    for a, b in doors:
        if fine:  # the frame above, and the step
            sheet(bag, st.deeper(SKIN, 0.003), SIDE, [(a, DOOR_HIGH), (b, DOOR_HIGH), (b, HEAD), (a, HEAD)], "black", cell=0.5, gap=0.004)
            block(bag, (0.05, b - a, 0.05), (HALF - 0.045, (a + b) / 2, DOOR_LOW - 0.025), "steel", 0.01)
            for y in (a, b):
                st.tube(bag, [(HALF + float(section(z)) - 0.030, y, z) for z in np.linspace(DOOR_LOW, DOOR_HIGH, 7)], 0.022, "black", 6)
        else:
            sheet(bag, SKIN, SIDE, [(a, SILL), (b, SILL), (b, HEAD), (a, HEAD)], "black", cell=0.5, fine=False)
            for y0, y1 in ((a + 0.07, (a + b) / 2 - 0.06), ((a + b) / 2 + 0.06, b - 0.07)):
                sheet(bag, st.deeper(SKIN, -0.006), SIDE, rect(y0, y1, 0.55, 2.36, 0.04), "aglow", cell=0.5, fine=False)
    if doors:
        sheet(bag, SKIN, SIDE, [(BACK_SEAM, HEAD), (FRONT_SEAM, HEAD), (FRONT_SEAM, ROOF_LINE), (BACK_SEAM, ROOF_LINE)], "cream", cell=0.5, gap=0.005, **g)
    else:
        sheet(bag, SKIN, SIDE, [(BACK_SEAM, HEAD), (FRONT_SEAM, HEAD), (FRONT_SEAM, ROOF_LINE), (BACK_SEAM, ROOF_LINE)], "cream", cell=0.5, gap=0.005, **g)
    for y in AXLES:
        st.well(bag, (y, R), ARCH - 0.01, 0.46, HALF - 0.02, fine)
        if fine:  # a rubber lip round the arch
            bow = lift(SKIN, SIDE, [p for p in arch(y, ARCH + 0.012)])
            st.tube(bag, bow + [0.004, 0, 0], 0.016, "plastic", 5)


ROOF_LINE = 2.86


def half(bag, fine=True):
    """What is the same on both sides: nose, tail and roof."""
    w = WRAP
    g = dict(fine=fine)
    f, s, b, end = w.f, w.s, w.b, w.ends[4]
    lamp = soft([f(0.66, 0.560), f(1.00, 0.580), s(5.60, 0.640), s(5.56, 0.800), f(1.02, 0.795), f(0.64, 0.735)], 0.03)
    grin = soft([(0.0, 0.335), f(0.72, 0.335), f(0.86, 0.380), f(0.80, 0.470), (0.0, 0.470)], [0, 0.03, 0.03, 0.03, 0])
    plate_ = soft([(0, 0.600), f(0.30, 0.600), f(0.30, 0.740), (0, 0.740)], [0, 0.015, 0.015, 0])
    # The lower edge of the windscreen dips in the middle like a smile, and runs on into the window band.
    foot = bow([(0, 0.935), f(0.55, 0.950), s(5.62, 1.005), s(FRONT_SEAM, BELT)])
    sheet(bag, SKIN, w, [(0, SILL), f(0.7, SILL), f(1.05, SILL), s(5.6, SILL), s(FRONT_SEAM, SILL), *foot[::-1]], "paint", [lamp, grin] if fine else [], cell=0.34, gap=0.006, hem=[0.016, 0.05, 0.05] if fine else 0, **g)
    boards = [([f(0.70, 0.700), f(1.00, 0.744), s(5.62, 0.756), s(5.62, 0.776), f(1.00, 0.766), f(0.70, 0.720)], "led_side", 0.012)]
    for a, c in ((0.70, 0.79), (0.815, 0.905), (0.93, 1.02)):
        boards.append(([f(a, 0.590 + (a - 0.7) * 0.06), f(c, 0.590 + (c - 0.7) * 0.06), f(c, 0.655 + (c - 0.7) * 0.10), f(a, 0.655 + (a - 0.7) * 0.10)], "led_head", 0.03))
    boards.append(([s(5.74, 0.640), s(5.61, 0.660), s(5.61, 0.720), s(5.74, 0.710)], "led_turn", 0.014))
    st.lamp(bag, SKIN, w, lamp, boards, fine=fine, deep=0.055)
    if fine:
        sheet(bag, st.deeper(SKIN, 0.05), w, grin, "dark", gap=0, hem=0, cell=0.3)
        for z in (0.365, 0.415):
            sheet(bag, st.deeper(SKIN, 0.014), w, [(0, z), f(0.78, z), f(0.80, z + 0.025), (0, z + 0.025)], "plastic", gap=0, hem=0.03, cell=0.3)
    brow = bow([s(FRONT_SEAM, HEAD), s(5.60, 2.64), f(0.90, 2.735), (0, 2.80)])
    glass = [*foot, *brow]
    if fine:
        low, high = bow([(0, 0.965), f(0.55, 0.980), s(5.62, 1.040), s(FRONT_SEAM + 0.07, 1.060)]), bow([s(FRONT_SEAM + 0.07, 2.36), s(5.62, 2.39), f(0.90, 2.46), (0, 2.49)])
        pane = [*low, *high]
        sheet(bag, st.deeper(SKIN, 0.003), w, glass, "black", [pane], cell=0.34, gap=0.005, hem=[0.016, 0.02])
        sheet(bag, st.deeper(SKIN, 0.010), w, pane, "window", cell=0.34, gap=0, hem=0, glass=True)
    else:
        sheet(bag, SKIN, w, glass, "black", cell=0.34, fine=False)
        sheet(bag, st.deeper(SKIN, -0.006), w, [(0, 1.3), f(0.95, 1.32), s(5.55, 1.33), s(5.55, 2.40), f(0.95, 2.43), (0, 2.45)], "aglow", cell=0.34, fine=False)
    sheet(bag, SKIN, w, [*brow[::-1], s(FRONT_SEAM, ROOF_LINE), s(5.56, ROOF_LINE), f(0.95, 2.90), f(0.5, 2.915), (0, 2.92)], "cream", cell=0.34, gap=0.005, **g)
    # The tail
    lamp = soft([b(1.035, 0.90), s(-5.79, 0.90), s(-5.70, 0.93), s(-5.70, 1.33), s(-5.79, 1.36), b(1.035, 1.36)], 0.025)
    back = soft([(end, 1.42), b(0.90, 1.42), b(0.90, 2.34), (end, 2.34)], [0, 0.07, 0.07, 0])
    sheet(bag, SKIN, w, [s(BACK_SEAM, SILL), s(-5.75, SILL), b(0.9, SILL), (end, SILL), (end, BELT), b(0.9, BELT), s(-5.75, BELT), s(BACK_SEAM, BELT)], "paint", [lamp[lamp[:, 1] < 0]] if False else [], cell=0.34, gap=0.005, **g)
    upper = [s(BACK_SEAM, BELT), s(-5.75, BELT), b(0.9, BELT), (end, BELT), (end, 2.88), b(0.9, 2.87), s(-5.75, ROOF_LINE), s(BACK_SEAM, ROOF_LINE)]
    sheet(bag, SKIN, w, upper, "cream", [back] if fine else [], cell=0.34, gap=0.005, hem=[0.016, 0.035] if fine else 0, **g)
    planks = [([b(1.05, 1.285), s(-5.79, 1.285), s(-5.72, 1.287), s(-5.72, 1.325), s(-5.79, 1.327), b(1.05, 1.327)], "led_tail", 0.010), ([b(1.05, 1.190), s(-5.79, 1.190), s(-5.72, 1.192), s(-5.72, 1.230), s(-5.79, 1.232), b(1.05, 1.232)], "led_brake", 0.012),
        ([b(1.05, 1.070), s(-5.75, 1.070), s(-5.75, 1.125), b(1.05, 1.125)], "led_turn", 0.016), ([b(1.05, 0.950), s(-5.75, 0.950), s(-5.75, 1.00), b(1.05, 1.00)], "led_reverse", 0.016)]
    st.lamp(bag, st.deeper(SKIN, -0.016), w, lamp, planks, "red", fine=fine, deep=0.014)
    if fine:
        sheet(bag, st.deeper(SKIN, 0.006), w, inset_half(back, 0.0), "black", [inset_half(back, 0.06)], gap=0.004, hem=[0, 0.03], cell=0.34)
        sheet(bag, st.deeper(SKIN, 0.012), w, inset_half(back, 0.055), "window", gap=0, hem=0, cell=0.34, glass=True)
        for z in np.arange(0.50, 0.84, 0.062):  # the flap for the motor: slats
            sheet(bag, st.deeper(SKIN, -0.008), w, [(end, z), b(0.72, z), b(0.72, z + 0.034), (end, z + 0.034)], "plastic", gap=0, hem=0.02, cell=0.34)
    else:
        sheet(bag, st.deeper(SKIN, -0.006), w, back, "aglow", cell=0.34, fine=False)
    # The roof begins where the side panels end: the same line in space
    line = np.array([*[(0, 2.92), f(0.5, 2.915), f(0.95, 2.90)], s(5.56, ROOF_LINE), s(FRONT_SEAM, ROOF_LINE), s(BACK_SEAM, ROOF_LINE), s(-5.75, ROOF_LINE), b(0.9, 2.87), (end, 2.88)])
    line = np.concatenate([st.along_open(line, 0.04 if fine else 0.3)])
    edge = TOP.flat(lift(SKIN, w, line))
    sheet(bag, SKIN, TOP, edge, "cream", cell=0.45, gap=0.004, hem=0, **g)
    pods(bag, fine)
    # Underneath, so that no light falls through
    block(bag, (0.84, 11.3, 0.05), (0.42, 0, 0.29), "dark", 0.01, fine=False)
    for y0, y1 in ((TAIL + 0.35, AXLES[1] - ARCH), (AXLES[1] + ARCH, AXLES[0] - ARCH), (AXLES[0] + ARCH, NOSE - 0.45)):  # wider where no wheel is
        block(bag, (HALF - 0.88, y1 - y0, 0.05), ((HALF + 0.80) / 2, (y0 + y1) / 2, 0.29), "dark", 0.01, fine=False)
    st.tube(bag, [(0.35, NOSE - 0.02, 0.985), (0.55, NOSE - 0.06, 1.03), (0.95, NOSE - 0.15, 1.06)], 0.012, "ink", 4) if fine else None


def bow(points, many=14):
    """A calm line through a few places of the wrapped paper, whichever way they run."""
    points = np.array(points, float)
    x = np.linspace(points[0, 0], points[-1, 0], many)
    return list(np.stack([x, curve(*points)(x)], 1))


def inset_half(line, by):
    """A closed line that ends in the middle of the tail, moved inwards, but not from the middle."""
    line, end = np.asarray(line, float), WRAP.ends[4]
    low, high = line.min(0), line.max(0)
    return soft([(end, low[1] + by), (low[0] + by, low[1] + by), (low[0] + by, high[1] - by), (end, high[1] - by)], [0, 0.05, 0.05, 0])


def pods(bag, fine):
    """What an electric bus carries on its roof, under covers that run into each other like carriages of a toy train."""
    for y, long, tall, wide in ((3.55, 2.1, 0.22, 1.72), (1.05, 2.5, 0.27, 1.80), (-1.60, 2.4, 0.27, 1.80), (-4.10, 2.1, 0.20, 1.66)):
        r = 0.09
        block(bag, (wide / 2 + r, long, tall + 0.10), (wide / 4 - r / 2, y, TOP_Z + tall / 2 - 0.02), "cream", r, swell=lambda p: np.stack([p[:, 0], p[:, 1] * (1 - 0.06 * (p[:, 2] > 0)), p[:, 2]], 1), fine=fine)
        if fine:
            for k in (-1, 0, 1):
                block(bag, (wide * 0.30, 0.05, 0.02), (wide * 0.18, y + k * 0.22, TOP_Z + tall + 0.032), "plastic", 0.005, fine=False)


def build(fine=True):
    bag = Bag()
    half(bag, fine)
    bag.mirror()
    side(bag, RIGHT, DOORS, fine)
    left = Bag()
    side(left, LEFT, [], fine, driver=True)
    bag.take(left, turn=np.diag([-1.0, 1, 1]))
    return bag


def leaf():
    """One of two leaves of a door, the same for all. Its middle is (0, 0, 0) at the height of the road; it lies where the flank is."""
    bag = Bag()
    wide = (DOORS[0][1] - DOORS[0][0]) / 2 - 0.016
    y0, y1 = -wide / 2, wide / 2
    hole = rect(y0 + 0.055, y1 - 0.055, 0.50, 2.37, 0.05)
    sheet(bag, side_, SIDE, rect(y0, y1, DOOR_LOW, DOOR_HIGH - 0.01, 0.02), "black", [hole], cell=0.5, gap=0, hem=[0.035, 0.02])
    sheet(bag, st.deeper(side_, 0.010), SIDE, hole, "window", cell=0.5, gap=0, hem=0, glass=True)
    for y in (y0, y1):  # rubber where they meet
        line = [(HALF + float(section(z)) - 0.018, y, z) for z in np.linspace(DOOR_LOW + 0.01, DOOR_HIGH - 0.02, 7)]
        st.tube(bag, line, 0.014, "rubber", 5)
    st.tube(bag, [(HALF - 0.07, y0 + 0.09, 1.0), (HALF - 0.09, y0 + 0.09, 1.05), (HALF - 0.11, y0 + 0.09, 1.6), (HALF - 0.09, y0 + 0.09, 1.65)], 0.014, "pole", 5)
    return bag


def show(things, hubs, clay, views, samples):
    kit = st.kit
    kit.fresh()
    kit.stage()
    paints = st.paints_for((0.012, 0.085, 0.060), clay)
    bags = [(things[n], (0, 0, 0)) for n in things if n in ("body", "inside")]
    for a, b in DOORS:
        bags += [(things["leaf"], (0, (a * 3 + b) / 4, 0)), (things["leaf"], (0, (a + 3 * b) / 4, 0))]
    for one, at in bags:
        for kind in ("body", "glass"):
            data = one.whole(kind)
            if data is not None:
                st.to_mesh(kind, data, paints).location = at
    for x, y, z in hubs.values():
        made = st.to_mesh("wheel", things["wheel"].whole(), paints)
        made.location = (x, y, z)
        if x < 0:
            made.rotation_euler = (0, 0, math.pi)
    folder = os.path.abspath(os.path.join(HERE, "..", "..", "..", "captures", "street"))
    os.makedirs(folder, exist_ok=True)
    sights = {"front": ((7.5, 13.0, 2.0), (0, 0.6, 1.45), 60), "back": ((7.5, -13.0, 2.2), (0, -0.6, 1.5), 60), "side": ((21, 0, 1.7), (0, 0, 1.55), 55), "left": ((-7.5, 12.5, 1.7), (0, 0.4, 1.45), 60),
        "nose": ((0, 15, 1.5), (0, 0, 1.55), 100), "tail": ((0, -15, 1.5), (0, 0, 1.55), 100), "lamp": ((2.2, 8.6, 1.0), (0.8, 5.6, 0.75), 70), "tail_lamp": ((2.6, -8.4, 1.3), (0.9, -5.7, 1.1), 70), "door": ((4.6, 2.6, 1.5), (1.2, 0.5, 1.4), 45), "wheel": ((3.2, 4.6, 0.9), (1.1, 3.15, 0.5), 60),
        "inside": ((4.6, -3.2, 1.9), (0, -1.0, 1.3), 40), "along": ((0.1, -5.2, 1.9), (0, 3, 1.4), 24)}
    for one in views:
        eye, at, lens = sights[one]
        kit.shoot(os.path.join(folder, f"bus_{one}.png"), eye, at, (1280, 800), lens, samples=samples)


def main():
    given = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    folder, *how = given or ["game/car/street/bus"]
    views = [v for one in how if one.startswith("look=") for v in one[5:].split(",")]
    hub_x = HALF - 0.03 - TYRE / 2
    hubs = {"wheel_f" + s: (hub_x * k, AXLES[0], R) for s, k in (("r", 1), ("l", -1))} | {"wheel_b" + s: (hub_x * k, AXLES[1], R) for s, k in (("r", 1), ("l", -1))}
    if "far" in how:
        body = build(False)
        for at in hubs.values():
            body.take(st.wheel(R, TYRE, RIM, "lorry", fine=False, steps=18), at, np.diag([math.copysign(1.0, at[0]), 1, 1]))
        print("FAR", body.count())
        things = {"body": body, "leaf": Bag(), "wheel": Bag()}
        show(things, {}, "rough" in how, views, 16)
        return
    things = {"body": build(), "leaf": leaf(), "wheel": st.wheel(R, TYRE, RIM, "lorry")}
    for name, one in things.items():
        print("COUNT", name, one.count())
    if views:
        show(things, hubs, "rough" in how, views, 16 if "draft" in how else 40)


if __name__ == "__main__":
    main()
