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
    "stripe": ((0.62, 0.05, 0.02), 0, 0.35, 0, None),  # the red line at the tail, the cable on the roof
    "window": ((0.006, 0.007, 0.008), 0, 0.04, 0, None),  # clearer than the glass of a car: one is to see who waves
    "wall": ((0.50, 0.50, 0.47), 0, 0.7, 0, None),
    "floor": ((0.075, 0.080, 0.085), 0, 0.8, 0, None),
    "pole": ((0.55, 0.57, 0.60), 0, 0.30, 0, None),  # steel, with blue where the hand goes
    "grip": ((0.020, 0.200, 0.620), 0, 0.5, 0, None),
    "edge": ((0.80, 0.42, 0.02), 0, 0.5, 0, None),  # where one could stumble
    "print": ((0.5, 0.5, 0.5), 0, 0.5, 0, None),  # pictures inside, see inside.py
    "screen": ((0.5, 0.5, 0.5), 0, 0.3, 0, None),
    "bench": ((0.020, 0.130, 0.420), 0, 0.9, 0, None),
    "shell": ((0.030, 0.032, 0.035), 0, 0.6, 0, None),  # the backs of the seats
    "ceiling": ((0.80, 0.78, 0.70), 0, 0.5, 0, None),
    "strip": ((1.0, 0.95, 0.84), 0, 0.5, 0, None),  # the lamps along it
    "route": ((0.01, 0.01, 0.01), 0, 0.4, 0, None),  # boards with the route, drawn by the game
    "route_side": ((0.01, 0.01, 0.01), 0, 0.4, 0, None),
    "route_back": ((0.01, 0.01, 0.01), 0, 0.4, 0, None),
    "mirror": ((0.10, 0.12, 0.15), 0, 0.03, 0.9, None),
    "aglow": ((0.60, 0.52, 0.38), 0, 0.5, 0, None),  # windows of the far model
})
st.NUMBER.update({name: i for i, name in enumerate(st.STUFF)})
st.PRINTED += ["print", "screen"]
INDOORS = ["wall", "floor", "pole", "grip", "edge", "print", "screen", "bench", "shell", "ceiling", "strip", "aglow", "trim", "cloth"]
WEATHER = ["paint", "stripe", "black", "plastic", "rubber", "steel", "alloy", "red", "plate", "board", "route", "route_side", "route_back"]

NOSE, TAIL, HALF, TOP_Z = 6.10, -6.10, 1.27, 3.00  # TOP_Z: the floor of the trough on the roof
AXLES, R, TYRE, RIM, ARCH = (3.28, -2.72), 0.475, 0.29, 0.290, 0.560
MIDDLE = sum(AXLES) / 2  # the lettering stands between the axles
SILL, BELT, HEAD = 0.26, 1.06, 2.60  # lower edge, lower and upper edge of the window band
DOORS = [(4.18, 5.42), (0.02, 1.26), (-5.00, -3.76)]  # back and front edge
DOOR_LOW, DOOR_HIGH = 0.33, 2.48
FLOOR = 0.36
RIGHT = [(2.77, 4.09), (1.36, 2.69), (-1.72, -0.08), (-3.66, -1.80), (-5.58, -5.10)]
LEFT = [(4.38, 5.44), (2.98, 4.30), (1.58, 2.90), (0.18, 1.50), (-1.22, 0.10), (-2.62, -1.30), (-4.02, -2.70), (-5.58, -4.10)]
FRONT_SEAM, BACK_SEAM = 5.62, -5.72
TOP = Flat(Z, 4.0)
SIDE = Flat(X, 2.2)
WRAP = Wrap(NOSE, TAIL, HALF, 0.20, front=0.34, back=0.26)

section = curve((0.25, -0.022), (0.55, -0.004), (1.1, 0.0), (2.0, -0.016), (2.6, -0.040), (3.2, -0.105))
nose = curve((0.25, NOSE - 0.030), (0.55, NOSE), (1.0, NOSE - 0.010), (1.8, NOSE - 0.055), (2.5, NOSE - 0.115), (3.0, NOSE - 0.170))
tail = curve((0.25, TAIL + 0.050), (0.7, TAIL), (1.4, TAIL + 0.005), (2.3, TAIL + 0.035), (3.2, TAIL + 0.090))
crest = curve((6.1, 2.985), (5.2, 3.005), (4.3, 3.130), (3.3, 3.265), (1.5, 3.300), (-4.8, 3.300), (-6.1, 3.235))  # the edge of the roof: low over the driver, then a wall that hides the boxes
side_ = face_of("x", lambda y, z: HALF + section(z))
front_ = face_of("y", lambda x, z: nose(z) - 0.055 * x * x)
back_ = face_of("y", lambda x, z: tail(z) + 0.030 * x * x, -1)
roof_ = face_of("z", lambda x, y: crest(y) + 0.03 - 0.045 * x * x)
SKIN = works.meet(works.meet(works.meet(side_, front_, r=0.17), back_, r=0.15), roof_, r=0.14)


def under_roof(y):
    """Where the sides end and the roof begins."""
    return float(crest(y)) - 0.165


BLUE = (0.012, 0.215, 0.640)  # that of the city's buses, near enough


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
    # The band of windows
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
            block(bag, (0.05, b - a, 0.05), (HALF - 0.040, (a + b) / 2, DOOR_LOW - 0.030), "edge", 0.01)
            for y in (a, b):
                st.tube(bag, [(HALF + float(section(z)) - 0.030, y, z) for z in np.linspace(DOOR_LOW, DOOR_HIGH, 7)], 0.022, "black", 6)
        else:
            sheet(bag, SKIN, SIDE, [(a, SILL), (b, SILL), (b, HEAD), (a, HEAD)], "black", cell=0.5, fine=False)
            for y0, y1 in ((a + 0.07, (a + b) / 2 - 0.06), ((a + b) / 2 + 0.06, b - 0.07)):
                sheet(bag, st.deeper(SKIN, -0.006), SIDE, rect(y0, y1, 0.55, 2.36, 0.04), "aglow", cell=0.5, fine=False)
    upper = [(y, under_roof(y)) for y in np.linspace(FRONT_SEAM, BACK_SEAM, 24)]
    sheet(bag, SKIN, SIDE, [(BACK_SEAM, HEAD), (FRONT_SEAM, HEAD), *upper], "paint", cell=0.5, gap=0.005, **g)
    wedge = [(2.3, 2.625), (5.55, 2.625), (5.55, 2.70), (5.05, 2.80), (4.3, 2.83), (3.5, 2.78), (2.3, 2.635)]  # a black eyebrow below the rise of the roof
    sheet(bag, st.deeper(SKIN, -0.0015), SIDE, wedge, "black", gap=0, hem=0, cell=0.5, **g)
    for y in AXLES:
        st.well(bag, (y, R), ARCH - 0.01, 0.46, HALF - 0.02, fine)
        if fine:  # a rubber lip round the arch
            reach = ARCH + 0.012
            round_ = lift(SKIN, SIDE, [(y - reach, z) for z in np.linspace(SILL, R - 0.03, 4)] + arch(y, reach) + [(y + reach, z) for z in np.linspace(R - 0.03, SILL, 4)])
            st.tube(bag, round_ + [0.004, 0, 0], 0.016, "plastic", 6)



def half(bag, fine=True):
    """What is the same on both sides: nose, tail and roof. The face is one black shield in a frame of blue, as on every electric bus of the city."""
    w = WRAP
    g = dict(fine=fine)
    f, s, b, end = w.f, w.s, w.b, w.ends[4]
    top = 2.815
    shield = [(0, 0.475), f(0.86, 0.480), f(0.955, 0.520), f(1.075, 0.98), f(1.115, 1.10), f(1.135, 2.0), f(1.125, top)]
    frame = [(0, SILL), f(1.06, SILL), s(5.90, SILL), s(FRONT_SEAM, SILL), s(FRONT_SEAM, under_roof(FRONT_SEAM)), s(5.88, 2.825), f(1.125, top)]
    sheet(bag, SKIN, w, [*frame, *shield[:-1][::-1]], "paint", cell=0.34, gap=0.006, **g)
    lamp = soft([f(0.795, 0.515), f(0.925, 0.520), f(0.960, 0.56), f(1.060, 0.965), f(0.955, 0.985), f(0.925, 0.96)], 0.018)
    foot, rim = 1.035, 1.115
    sheet(bag, SKIN, w, [*shield[:4], f(1.085, foot), (0, foot)], "black", [lamp] if fine else [], cell=0.34, gap=0.005, hem=[0.016, 0.05] if fine else 0, **g)
    at = lambda d, z: f(0.872 + d + (z - 0.58) * 0.28, z)  # along the lamps, which lean outwards
    boards = [([f(0.812, 0.535), f(0.830, 0.535), f(0.958, 0.965), f(0.938, 0.965)], "led_side", 0.008)]
    for z in (0.590, 0.720, 0.850):
        boards.append((soft([at(-0.015, z - 0.046), at(0.072, z - 0.046), at(0.072, z + 0.046), at(-0.015, z + 0.046)], 0.03), "led_head", 0.022))
    boards.append(([at(-0.012, 0.915), at(0.070, 0.915), at(0.070, 0.945), at(-0.012, 0.945)], "led_turn", 0.014))
    st.lamp(bag, SKIN, w, lamp, boards, fine=fine, deep=0.05, bowl="plastic")
    glass = [(0, foot), f(1.085, foot), f(1.115, 1.10), f(1.135, 2.0), f(1.125, top), (0, top)]
    if fine:
        pane = soft([(0, rim), f(1.055, rim), f(1.082, 2.0), f(1.078, 2.43), (0, 2.45)], [0, 0.05, 0, 0.05, 0])
        sheet(bag, st.deeper(SKIN, 0.002), w, glass, "black", [pane], cell=0.34, gap=0.005, hem=[0.016, 0.02])
        sheet(bag, st.deeper(SKIN, 0.009), w, pane, "window", cell=0.34, gap=0, hem=0, glass=True)
        sheet(bag, st.deeper(SKIN, -0.001), w, [(0, 2.515), f(0.90, 2.505), f(0.90, 2.705), (0, 2.715)], "route", gap=0, hem=0, cell=0.34)
    else:
        sheet(bag, SKIN, w, glass, "black", cell=0.34, fine=False)
        sheet(bag, st.deeper(SKIN, -0.006), w, [(0, 1.45), f(1.05, 1.45), f(1.07, 2.40), (0, 2.42)], "aglow", cell=0.34, fine=False)
    # The tail: black above, blue below, round lamps one over the other at the corners
    low, high, side_x = 1.43, 2.97, 0.985
    lamp = soft([b(1.010, 0.70), b(1.135, 0.70), b(1.150, 1.02), b(1.135, 1.56), b(1.030, 1.56)], 0.03)
    frame = [s(BACK_SEAM, SILL), b(1.10, SILL), (end, SILL), (end, low), b(side_x, low), b(side_x - 0.02, high), b(1.13, high + 0.01), s(BACK_SEAM, under_roof(BACK_SEAM))]
    sheet(bag, SKIN, w, frame, "paint", cell=0.34, gap=0.005, **g)
    back = [(end, 1.62), b(0.88, 1.62), b(0.87, 2.44), (end, 2.44)]
    hole = soft(back, [0, 0.07, 0.07, 0])
    sheet(bag, st.deeper(SKIN, 0.002), w, [(end, low), b(side_x, low), b(side_x - 0.02, high), (end, high)], "black", [hole] if fine else [], cell=0.34, gap=0.005, hem=[0.016, 0.03] if fine else 0, **g)
    ball = lambda x, z, r=0.046: [b(x + r * math.cos(t), z + r * math.sin(t)) for t in np.linspace(0, math.tau, 14, endpoint=False)]
    rounds = [(ball(1.088, 1.475), "led_tail", 0.006), (ball(1.088, 1.345), "led_brake", 0.006), (ball(1.086, 1.215), "led_turn", 0.006), (ball(1.082, 1.085), "led_brake", 0.006), (ball(1.078, 0.955), "led_tail", 0.006), (ball(1.074, 0.825), "led_reverse", 0.006)]
    st.lamp(bag, st.deeper(SKIN, -0.014), w, lamp, rounds, "red", fine=fine, deep=0.013, bowl="red")
    if fine:
        sheet(bag, st.deeper(SKIN, 0.010), w, inset(hole, -0.002) if False else hole, "window", gap=0, hem=0, cell=0.34, glass=True)
        sheet(bag, st.deeper(SKIN, -0.002), w, [(end, 2.60), b(0.36, 2.60), b(0.36, 2.80), (end, 2.80)], "route_back", gap=0, hem=0.01, cell=0.34)
    else:
        sheet(bag, st.deeper(SKIN, -0.006), w, back, "aglow", cell=0.34, fine=False)
    grille = soft([(end, 0.60), b(0.60, 0.60), b(0.74, 0.68), b(0.74, 0.88), b(0.68, 0.94), (end, 0.94)], [0, 0.03, 0.03, 0.03, 0.03, 0])
    sheet(bag, st.deeper(SKIN, -0.004), w, grille, "black", gap=0, hem=0.01, cell=0.3, **g)
    if fine:  # slats that run to a point, like a basket
        for k in range(5):
            x = 0.06 + k * 0.135
            for z in (0.665, 0.775):
                sheet(bag, st.deeper(SKIN, -0.012), w, [b(x, z), b(x + 0.022, z), b(x + 0.085, z + 0.05), b(x + 0.022, z + 0.10), b(x, z + 0.10), b(x + 0.060, z + 0.05)], "plastic", gap=0, hem=0.008, cell=0.3)
    sheet(bag, st.deeper(SKIN, -0.003), w, [(end, 0.475), b(1.02, 0.475), b(1.02, 0.493), (end, 0.493)], "stripe", gap=0, hem=0, cell=0.3, **g)
    # The roof begins where the side panels end: the same line in space. In the middle it is a trough for what an electric bus carries.
    line = [(0, top), f(0.6, top), f(1.125, top), s(5.88, 2.825), *[s(y, under_roof(y)) for y in np.linspace(FRONT_SEAM, BACK_SEAM, 24)], b(1.13, high + 0.01), b(side_x - 0.02, high), b(0.5, high), (end, high)]
    edge = TOP.flat(lift(SKIN, w, st.along_open(line, 0.05 if fine else 0.3)))
    trough = [(0, 4.05), (0.84, 4.05), (0.90, 3.9), (0.90, -5.35), (0.84, -5.5), (0, -5.5)]
    sheet(bag, SKIN, TOP, edge, "paint", [trough], cell=0.45, gap=0.004, hem=[0, 0.26] if fine else 0, **g)
    sheet(bag, st.deeper(SKIN, -0.002), TOP, [(0, 4.75), (0.70, 4.75), (1.03, 5.02), (1.09, 5.70), (1.03, 5.86), (0, 5.91)], "black", gap=0, hem=0, cell=0.45, **g)
    block(bag, (0.94, 9.7, 0.04), (0.46, -0.72, TOP_Z - 0.02), "white", 0.01, fine=False)
    on_roof(bag, fine)
    # Underneath, so that no light falls through
    block(bag, (0.80, 11.1, 0.05), (0.40, 0, 0.30), "dark", 0.01, fine=False)
    for y0, y1 in ((TAIL + 0.75, AXLES[1] - ARCH), (AXLES[1] + ARCH, AXLES[0] - ARCH), (AXLES[0] + ARCH, NOSE - 0.80)):  # wider where no wheel is
        block(bag, (HALF - 0.88, y1 - y0, 0.05), ((HALF + 0.80) / 2, (y0 + y1) / 2, 0.29), "dark", 0.01, fine=False)
    if fine:
        st.tube(bag, lift(SKIN, w, [(0.10, 1.09), (0.30, 1.13), (0.62, 1.20), (0.92, 1.30)]) + [0, 0.018, 0], 0.011, "ink", 4)


def on_roof(bag, fine):
    """In the trough: batteries under white humps, the cooler, and folded in front the arms that reach for the charger. Half of it, or x = 0 and mirrored."""
    for y, long, tall in ((1.05, 1.25, 0.30), (-0.35, 1.25, 0.30), (-1.75, 1.25, 0.30), (-3.15, 1.25, 0.33), (-4.60, 1.30, 0.33)):
        block(bag, (0.80, long, tall), (0.42, y, TOP_Z + tall / 2), "white", 0.07, swell=lambda p: np.stack([p[:, 0], p[:, 1], p[:, 2] + 0.14 * (1 - p[:, 1] ** 2) * (p[:, 2] > 0)], 1), fine=fine)
        if fine:
            for k in (-0.3, 0, 0.3):
                block(bag, (0.62, 0.03, 0.02), (0.42, y + k, TOP_Z + tall + 0.005), "plastic", 0.005, fine=False)
    block(bag, (0.62, 1.55, 0.10), (0.31, 2.95, TOP_Z + 0.05), "plastic", 0.02, fine=False)
    if fine:
        for x in (0.20, 0.34):
            st.tube(bag, [(x, 3.60, TOP_Z + 0.16), (x, 2.95, TOP_Z + 0.24), (x, 2.30, TOP_Z + 0.16)], 0.018, "steel", 5)
        st.tube(bag, [(0, 3.55, TOP_Z + 0.27), (0.42, 3.55, TOP_Z + 0.27)], 0.030, "chrome", 6)
        st.tube(bag, [(0.46, 2.3, TOP_Z + 0.12), (0.52, 2.7, TOP_Z + 0.26), (0.48, 3.2, TOP_Z + 0.22), (0.50, 3.7, TOP_Z + 0.10)], 0.022, "stripe", 5)


def build(fine=True):
    bag = Bag()
    half(bag, fine)
    bag.mirror()
    side(bag, RIGHT, DOORS, fine)
    left = Bag()
    side(left, LEFT, [], fine, driver=True)
    bag.take(left, turn=np.diag([-1.0, 1, 1]))
    mirrors(bag, fine)
    st.plate(bag, (0, NOSE + 0.002, 0.375), 1, 0, False, frame=fine)
    st.plate(bag, (0, TAIL - 0.006, 0.385), -1, 0, True, frame=fine)
    if fine:
        bag.take(inside())
        for y0, y1 in ((2.84, 4.02),):  # the board beside the first door
            sheet(bag, st.deeper(SKIN, 0.022), SIDE, rect(y0, y1, 2.32, 2.49, 0.01), "route_side", gap=0, hem=0.01, cell=0.5)
    return bag


def inside():
    """Floor, wheel boxes, seats, poles, lamps, and the place of the driver. Passengers are not part of it, see bus/folk.py."""
    bag = Bag()
    block(bag, (2.36, 11.2, 0.04), (0, -0.05, FLOOR - 0.02), "floor", 0.01, fine=False)
    block(bag, (2.10, 10.9, 0.03), (0, -0.05, 2.80), "ceiling", 0.01, fine=False)
    for k in (-1, 1):
        block(bag, (0.17, 10.2, 0.03), (k * 0.66, -0.10, 2.775), "strip", 0.01, fine=False)
        block(bag, (0.30, 10.6, 0.14), (k * 0.99, -0.10, 2.70), "wall", 0.05, about_y(k * 24), fine=False)
        for y in AXLES:
            block(bag, (0.03, 1.26, 0.74), (k * 0.765, y, FLOOR + 0.37), "wall", 0.01, fine=False)
            block(bag, (0.46, 1.26, 0.03), (k * 0.99, y, FLOOR + 0.73), "wall", 0.01, fine=False)
            for end in (-0.62, 0.62):
                block(bag, (0.46, 0.03, 0.74), (k * 0.99, y + end, FLOOR + 0.37), "wall", 0.01, fine=False)
        st.tube(bag, [(k * 0.50, y, 2.12) for y in (-4.9, -2, 1, 3.9)], 0.017, "pole", 6)
    for x, y in ((0.52, 2.0), (0.52, 1.24), (0.52, -0.20), (0.52, -1.8), (0.52, -3.48), (-0.52, 2.72), (-0.52, 1.24), (-0.52, -0.24), (-0.52, -1.9), (-0.52, -3.4), (0.52, 3.94), (-0.52, 3.80)):
        st.tube(bag, [(x, y, FLOOR), (x, y, 1.2), (x, y, 2.78)], 0.018, "pole", 6)
        for z in (1.62, 2.12):
            st.tube(bag, [(x, y, z - 0.04), (x, y, z + 0.04)], 0.026, "grip", 6)
    for x, y, high in SEATS:
        low = FLOOR if high < 0.9 else high - 0.45
        block(bag, (0.43, 0.42, 0.07), (x, y, high - 0.035), "bench", 0.03, fine=False)
        block(bag, (0.43, 0.07, 0.56), (x, y - 0.235, high + 0.25), "bench", 0.03, st.about("x", 9))
        block(bag, (0.45, 0.03, 0.58), (x, y - 0.275, high + 0.25), "shell", 0.012, st.about("x", 9), fine=False)
        block(bag, (0.10, 0.10, high - low - 0.07), (x, y - 0.05, (high + low) / 2 - 0.03), "shell", 0.01, fine=False)
        st.tube(bag, [(x - 0.14, y - 0.285, high + 0.50), (x - 0.12, y - 0.295, high + 0.565), (x + 0.12, y - 0.295, high + 0.565), (x + 0.14, y - 0.285, high + 0.50)], 0.014, "pole", 5)
    block(bag, (2.34, 0.80, 0.60), (0, -5.50, FLOOR + 0.30), "wall", 0.03, fine=False)  # the last row stands on the motor
    for x, y, z, out in ((0.62, 2.28, 1.50, 1), (0.62, -1.50, 1.50, 1)):  # where one holds one's card. It purrs
        block(bag, (0.09, 0.10, 0.20), (x - 0.07, y, z), "grip", 0.02, fine=False)
    hang(bag, "screen", (0.0, 3.30, 2.56), -1, 1.00, 0.28, (0.0, 0.0, 0.5, 0.28))
    hang(bag, "screen", (0.0, -0.62, 2.56), 1, 1.00, 0.28, (0.0, 0.28, 0.5, 0.56))
    hang(bag, "screen", (0.0, -0.70, 2.56), -1, 1.00, 0.28, (0.0, 0.56, 0.5, 0.84))
    hang(bag, "print", (-0.72, 4.006, 1.32), -1, 0.62, 0.62, (0.5, 0.0, 1.0, 1.0), False)
    # The driver's place: a wall behind it, half of glass, a dashboard, a wheel the size of a tray
    block(bag, (1.05, 0.05, 1.25), (-0.70, 4.04, FLOOR + 0.62), "shell", 0.02, fine=False)
    block(bag, (2.05, 0.38, 0.30), (-0.02, 5.53, 0.88), "trim", 0.08)
    block(bag, (0.62, 0.16, 0.16), (-0.62, 5.40, 1.07), "trim", 0.05, st.about("x", -25))
    block(bag, (0.42, 0.012, 0.09), (-0.62, 5.318, 1.085), "dash", 0.004, st.about("x", -25), fine=False)
    st.steering(bag, (-0.62, 5.18, 1.08), 58, 0.23)
    st.seat(bag, DRIVER, 0.50, 0.66)
    return bag


def hang(bag, stuff, at, out, wide, high, part, box=True):
    """A flat picture in the middle of the bus that looks back (-1) or ahead (1). `part` is its piece of inside.png: left, top, right, bottom."""
    if box:
        block(bag, (wide + 0.05, 0.05, high + 0.05), np.array(at) - [0, 0.027 * out, 0], "shell", 0.01, fine=False)
    spots = np.array([(-0.5, -0.5), (0.5, -0.5), (0.5, 0.5), (-0.5, 0.5)])
    places = np.stack([spots[:, 0] * wide, np.zeros(4), spots[:, 1] * high], 1) + np.asarray(at, float)
    u, v = 0.5 - spots[:, 0] * out, 0.5 - spots[:, 1]
    bag.add(places, np.tile(Y * out, (4, 1)), [(0, 1, 2), (0, 2, 3)], stuff, extra=np.stack([part[0] + (part[2] - part[0]) * u, part[1] + (part[3] - part[1]) * v], 1))


def about_y(degrees):
    return st.about("y", degrees)


# Where one can sit: x, y and the height of the seat. The game reads them from facts.json. The first of each pair is at the window.
DRIVER = (-0.62, 4.60, 0.86)
ROWS = [(-1, 3.14, 1.12), (-1, 2.22, 0.80), (-1, 1.48, 0.80), (-1, 0.74, 0.80), (-1, 0.00, 0.80), (-1, -0.74, 0.80), (-1, -1.48, 0.80), (-1, -2.60, 1.12), (-1, -3.62, 0.80), (-1, -4.36, 0.80),
    (1, 3.14, 1.12), (1, 2.22, 0.80), (1, 1.54, 0.80), (1, -0.52, 0.80), (1, -1.24, 0.80), (1, -2.60, 1.12)]
SEATS = [(k * x, y, z) for k, y, z in ROWS for x in (0.97, 0.53 if z < 1 else 0.60) if z < 1 or x > 0.9] + [(x, -5.22, 1.02) for x in (-0.94, -0.47, 0.0, 0.47, 0.94)]


def mirrors(bag, fine=True):
    """They hang from the upper corners like the ears of a spaniel."""
    for k in (-1, 1):
        root = np.array([k * 1.17, NOSE - 0.34, 2.66])
        out = np.array([k * 1.39, NOSE + 0.04, 2.58])
        st.tube(bag, [root, (root + out) / 2 + [k * 0.06, 0, 0.05], out + [-k * 0.02, -0.06, 0.03]], 0.050, "paint", 8 if fine else 4)
        turn = st.about("z", k * 14)
        drop = lambda p: np.stack([p[:, 0] * (0.86 + 0.14 * p[:, 2]), p[:, 1] * (1 - 0.35 * np.abs(p[:, 0]) ** 2 * (p[:, 1] > 0)) * (0.80 - 0.20 * p[:, 2]), p[:, 2]], 1)
        block(bag, (0.24, 0.17, 0.60), out + [0, 0.02, -0.25], "plastic", 0.080, turn, drop, fine=fine)
        if fine:
            spots = np.array([(a * 0.092, -0.088, c * 0.20 - 0.02) for a, c in ((-1, -1), (1, -1), (1, 1), (-1, 1))]) @ turn.T + out + [0, 0.02, -0.25]
            bag.add(spots, np.tile(turn @ -Y, (4, 1)), [(0, 1, 2), (0, 2, 3)], "mirror")


def wheel():
    """The kit's lorry wheel, with a round cap over its hub: one stands beside it at the stop."""
    bag = st.wheel(R, TYRE, RIM, "lorry", steps=64)
    out = TYRE * 0.30
    st.turned(bag, [(0.128, out - 0.080), (0.126, out - 0.030), (0.116, out + 0.000), (0.092, out + 0.018), (0.050, out + 0.026), (0.0, out + 0.028)], "alloy_dark", 48, smooth=50)
    for i in range(10):
        a = math.tau * (i + 0.5) / 10
        st.turned(bag, [(0.0165, out - 0.085), (0.0165, out - 0.052), (0.012, out - 0.046), (0.0, out - 0.045)], "steel", 12, at=(0, 0.166 * math.sin(a), 0.166 * math.cos(a)), smooth=50)
    return bag


def snow():
    """What lies on the roof of one that has stood: it fills the trough and covers what is in it."""
    bag = Bag()
    st.loaf(bag, face_of("z", lambda x, y: TOP_Z + 0.02 + 0 * x), None, [(0, 3.9), (0.86, 3.9), (0.86, -5.35), (0, -5.35)], 0.62, cell=0.35, edge=0.4, chart=TOP)
    st.loaf(bag, SKIN, None, [(0, 5.55), (0.80, 5.45), (1.00, 5.1), (1.00, 4.3), (0, 4.3)], 0.14, cell=0.3, chart=TOP)
    return bag.mirror()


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


def printed(paints, folder):
    """Lay what livery.py drew over the paint and the glass, as the game does: seen from the side, from the front and from behind."""
    bpy = st.kit.bpy
    pictures = {name: bpy.data.images.load(os.path.join(os.path.abspath(folder), name + ".png")) for name in ("side", "front", "back")}
    for name in ("paint", "black", "window"):
        made = paints[st.NUMBER[name]]
        nodes, links = made.node_tree.nodes, made.node_tree.links
        main = nodes["Principled BSDF"]
        place, xyz, way, n = nodes.new("ShaderNodeNewGeometry"), nodes.new("ShaderNodeSeparateXYZ"), nodes.new("ShaderNodeSeparateXYZ"), None
        links.new(place.outputs["Position"], xyz.inputs[0])
        links.new(place.outputs["True Normal"], way.inputs[0])

        def sum_(kind, a, b, c=0.0):
            one = nodes.new("ShaderNodeMath")
            one.operation = kind
            for i, v in enumerate((a, b, c)):
                if isinstance(v, (int, float)):
                    one.inputs[i].default_value = v
                else:
                    links.new(v, one.inputs[i])
            return one.outputs[0]
        x, y, z = xyz.outputs
        v = sum_("DIVIDE", z, 3.4)
        colour = main.inputs["Base Color"].links[0].from_socket if main.inputs["Base Color"].links else None
        plain = tuple(main.inputs["Base Color"].default_value)
        alpha = main.inputs["Alpha"].default_value
        for picture, u, here in (("side", sum_("DIVIDE", sum_("ADD", y, 6.0 - MIDDLE), 12.0), sum_("GREATER_THAN", way.outputs[0], 0.6)), ("side", sum_("DIVIDE", sum_("SUBTRACT", 6.0 + MIDDLE, y), 12.0), sum_("LESS_THAN", way.outputs[0], -0.6)),
                ("front", sum_("DIVIDE", sum_("SUBTRACT", 1.3, x), 2.6), sum_("GREATER_THAN", y, 5.9)), ("back", sum_("DIVIDE", sum_("ADD", x, 1.3), 2.6), sum_("LESS_THAN", y, -5.9))):
            uv, image, mix = nodes.new("ShaderNodeCombineXYZ"), nodes.new("ShaderNodeTexImage"), nodes.new("ShaderNodeMix")
            links.new(u, uv.inputs[0])
            links.new(v, uv.inputs[1])
            image.image, image.extension = pictures[picture], "CLIP"
            links.new(uv.outputs[0], image.inputs[0])
            on = sum_("MULTIPLY", image.outputs["Alpha"], here)
            mix.data_type = "RGBA"
            links.new(on, mix.inputs["Factor"])
            if colour is None:
                mix.inputs[6].default_value = plain
            else:
                links.new(colour, mix.inputs[6])
            links.new(image.outputs["Color"], mix.inputs[7])
            colour = mix.outputs[2]
            if alpha != 1 or not isinstance(alpha, float):
                alpha = sum_("MAXIMUM", alpha, on)
        links.new(colour, main.inputs["Base Color"])
        if not isinstance(alpha, float):
            links.new(alpha, main.inputs["Alpha"])


def show(things, hubs, clay, views, samples, livery=None, name="bus"):
    kit = st.kit
    kit.fresh()
    kit.stage()
    paints = st.paints_for(BLUE, clay)
    main = paints[st.NUMBER["window"]].node_tree.nodes["Principled BSDF"]
    main.inputs["Alpha"].default_value = 1.0 if clay else 0.30
    for one in ("plate", "board"):
        paints[st.NUMBER[one]].node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.80, 0.42, 0.01, 1)
    lamp = paints[st.NUMBER["strip"]].node_tree.nodes["Principled BSDF"]
    lamp.inputs["Emission Color"].default_value, lamp.inputs["Emission Strength"].default_value = (1, 0.93, 0.80, 1), 0 if clay else 6
    if livery and not clay:
        printed(paints, livery)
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
    sights = {"front": ((7.6, 13.2, 2.1), (0.2, 1.0, 1.5), 45), "back": ((-7.2, -13.4, 2.3), (-0.2, -1.0, 1.55), 45), "side": ((21, 0, 1.9), (0, 0, 1.6), 53), "left": ((-7.5, 13.0, 1.7), (-0.2, 1.0, 1.5), 45), "above": ((9, 11, 7.5), (0, 0.5, 1.6), 45),
        "nose": ((0, 15, 1.5), (0, 0, 1.55), 100), "tail": ((0, -15, 1.5), (0, 0, 1.55), 100), "lamp": ((2.2, 8.6, 1.0), (0.8, 5.6, 0.75), 70), "tail_lamp": ((2.6, -8.4, 1.3), (0.9, -5.7, 1.1), 70), "door": ((4.6, 2.6, 1.5), (1.2, 0.5, 1.4), 45), "wheel": ((3.2, 4.6, 0.9), (1.1, 3.15, 0.5), 60),
        "inside": ((4.6, -3.2, 1.9), (0, -1.0, 1.3), 40), "along": ((0.1, -5.2, 1.9), (0, 3, 1.4), 24)}
    for one in views:
        eye, at, lens = sights[one]
        kit.shoot(os.path.join(folder, f"{name}_{one}.png"), eye, at, (1280, 800), lens, samples=samples)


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
    things = {"body": build(), "leaf": leaf(), "wheel": wheel()}
    for name, one in things.items():
        print("COUNT", name, one.count())
    if "draft" not in how:
        far = build(False)
        for at in hubs.values():
            far.take(st.wheel(R, TYRE, RIM, "lorry", fine=False, steps=18), at, np.diag([math.copysign(1.0, at[0]), 1, 1]))
        print("COUNT far", far.count())
        stand = Bag()  # one that is parked, in one piece
        stand.take(things["body"])
        stand.take(snow())
        for a, b in DOORS:
            for y in ((a * 3 + b) / 4, (a + 3 * b) / 4):
                stand.take(things["leaf"], (0, y, 0))
        for at in hubs.values():
            stand.take(things["wheel"], at, np.diag([math.copysign(1.0, at[0]), math.copysign(1.0, at[0]), 1]))
        st.write(os.path.join(folder, "car.gltf"), {**things, "stand": stand, "far": far, **hubs})
        game = lambda p: [round(float(p[0]), 3), round(float(p[2]), 3), round(float(-p[1]), 3)]
        facts = {"length": NOSE - TAIL, "width": HALF * 2, "height": 3.25, "wheelbase": AXLES[0] - AXLES[1], "wheel": R, "tyre": TYRE, "front_axle": -AXLES[0], "head": [0.93, 0.72, -5.98], "tail": [1.08, 1.34, 6.03],
            "doors": [round(-(a + (b - a) * t), 3) for a, b in DOORS for t in (0.75, 0.25)], "middle": -MIDDLE, "driver": game(DRIVER), "seats": [game(one) for one in SEATS]}
        with open(os.path.join(folder, "facts.json"), "w") as out:
            json.dump(facts, out)
        with open(os.path.join(folder, "stuff.json"), "w") as out:
            json.dump([one + [one[0] in WEATHER, one[0] in INDOORS] for one in st.stuff_list()], out)
    if views:
        livery = [one[7:] for one in how if one.startswith("livery=")] or [None]
        for one in livery:
            show(things, hubs, "rough" in how, views, 24 if "draft" in how else 48, one, "bus_" + os.path.basename(one) if one else "bus")


if __name__ == "__main__":
    main()
