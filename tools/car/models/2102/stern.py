"""The tail of the estate: a lamp like a pylon on each pillar, what the two doors hang on and are opened by, our lettering,
bumper, plate and the end of the exhaust.

    make(metal, paints, folder) -> its parts, both sides. `metal` is a shapes.Metal.

The owner drew it (docs/decisions/0008): the lamp stands on the pillar alone, never on the door, and stays within the body.
"""
import body  # noqa: F401  before the saloon's

import math
import os
import subprocess

import brand
import coin
import factory as f
import kit
import numpy as np
import tail as saloon
from ends import STRIP, number_plate
from glass import CAR, MM, tail
from shapes import block, curve, group, lathe, loft, outline, spread, sweep, unit

LINES = CAR.lines()
BACK = (0, -1, 0)

# --- The lamp --------------------------------------------------------------------------------------------

LAMP = {"low": 0.604, "high": 1.300, "gap": 0.0135, "edge": 0.0045, "tip": 0.0270}  # z of its ends, how far it keeps from the door and from the corner, its width at the top
FIELDS = (("reverse", 0.604, 0.676), ("brake", 0.676, 0.757), ("tail", 0.757, 0.838), ("turn", 0.838, 0.922), ("tail", 0.922, 1.300))  # from below: what each part of the glass is for


def edges(metal):
    """x of the lamp's inner and outer edge at a height. Outside it keeps clear of where the metal turns to the side, so that
    from nowhere it stands past the body."""
    z = np.linspace(LAMP["low"] - 0.01, LAMP["high"] + 0.01, 60)
    x = np.linspace(0.45, 0.76, 311)
    at = np.stack(np.meshgrid(x, z), -1)
    lies = np.abs(metal.outside(CAR.on_tail(at.reshape(-1, 2))).reshape(at.shape[:2])) < 0.5 * MM
    corner = np.array([x[row].max() for row in lies])
    near = np.abs(z[:, None] - z) < 0.045  # never further out than anywhere close by
    corner = np.where(near, corner[None], 9).min(1)
    soft = np.exp(-((z[:, None] - z) / 0.018)**2)
    corner = (soft * corner).sum(1) / soft.sum(1)
    inner = CAR.gate_x(z) + LAMP["gap"]
    wide = corner - LAMP["edge"] - inner
    share = np.clip((z - 0.93) / (LAMP["high"] - 0.93), 0, 1)
    wide = np.minimum(wide, np.interp(share, [0, 0.12, 1], [0.060, 0.046, LAMP["tip"]]))
    wide = (soft * wide).sum(1) / soft.sum(1)
    return (lambda at: np.interp(at, z, inner)), (lambda at: np.interp(at, z, inner + wide))


def lamp(metal, paints):
    inner, outer = edges(metal)
    low, high = LAMP["low"], LAMP["high"]
    z = np.linspace(low, high, 50)
    whole = [np.c_[[inner(low), outer(low)], [low, low]], np.c_[outer(z), z], np.c_[[outer(high), inner(high)], [high, high]], np.c_[inner(z), z][::-1]]
    ring = [6 * MM] * 4
    seal = f.framed("seal", whole, ring, tail, np.array([(-3.4, -1.5), (-3.4, 1.6), (-2.4, 2.6), (0.6, 2.6), (0.6, -1.5)]) * MM, paints["rubber"], step=0.02)
    edge = f.framed("edge", whole, ring, tail, np.array([(-2.0, 0.5), (-2.0, 5.2), (-1.2, 7.0), (0.4, 7.8), (2.0, 7.2), (2.9, 5.6), (2.9, 0.5)]) * MM, paints["chrome"], step=0.02)
    back = loft("back", [tail(np.c_[np.linspace(inner(at) + 2 * MM, outer(at) - 2 * MM, 5), np.full(5, at)], 1.0 * MM) for at in np.linspace(low + 2 * MM, high - 2 * MM, 30)], paints["mirror"], around=False, caps=False, look=BACK)
    lenses, webs, bulbs = {}, [], []
    for name, a, b in FIELDS:
        a, b = a + (3.4 if a == low else 0.9) * MM, b - (3.4 if b == high else 0.9) * MM
        many = 2 * round((b - a) / 4.4 / MM) + 1
        rows = [(a, 2.0, 0), (a, 7.0, 0)]
        rows += [(at, 9.6 + (0.9 if k % 2 else 0), 1) for k, at in enumerate(np.linspace(a + 1.6 * MM, b - 1.6 * MM, many))]
        rows += [(b, 7.0, 0), (b, 2.0, 0)]
        lines = []
        for at, tall, full in rows:
            l, r = inner(at) + 3.4 * MM, outer(at) - 3.4 * MM
            x = np.array([l, l, l + 1.4 * MM, l + 4 * MM, (l + r) / 2, r - 4 * MM, r - 1.4 * MM, r, r])
            rise = np.array([2.0, 7.0, 8.9, 9.6, 10.2, 9.6, 8.9, 7.0, 2.0]) * MM
            rise = np.minimum(rise, (tall + 0.6) * MM) + (tall - 9.6) * MM * full * np.array([0, 0, 0.3, 1, 1, 1, 0.3, 0, 0])
            lines.append(tail(np.c_[x, np.full(9, at)], rise))
        lenses.setdefault(name, []).append(loft("glass", lines, paints[name], around=False, caps=False, look=BACK, smooth=28))
        if b < high - 0.01:
            at = b + 0.9 * MM
            x = np.linspace(inner(at) + 2.5 * MM, outer(at) - 2.5 * MM, 7)
            webs.append(sweep("web", tail(np.c_[x, 0 * x + at], 8.6 * MM), outline(-0.9 * MM, 0.9 * MM, -7 * MM, 2.4 * MM, 0.5 * MM, 1), paints["chrome" if name != "brake" else "tail"], up=(0, -1, 0)))
        for at in ((a + b) / 2,) if b - a < 0.2 else np.linspace(a + 0.05, b - 0.05, 4):
            bulbs.append(lathe("bulb", kit.rounded([(0.0055, 0.0), (0.0066, 0.004), (0.0050, 0.0065), (0.0, 0.0072)], 0.002, 2), tail([((inner(at) + outer(at)) / 2, at)], 1.2 * MM)[0], paints["bulb"], BACK, 14))
    called = {"reverse": "lamp_reverse_r", "brake": "lamp_brake_r", "tail": "lamp_tail_r", "turn": "lamp_turn_rear_r"}
    return [*[group(called[name], those) for name, those in lenses.items()], group("bulb_tail_r", bulbs), group("housing_tail_r", [seal, edge, back, *webs])]


# --- On the doors -----------------------------------------------------------------------------------------

PIN = (0.598, -2.040)  # x and y of the line a door turns about. car.py hangs it there


def hinges(paints):
    """Straps as on a barn: a barrel on the pin, a pointed strap on the door, a short leaf on the pillar. The pin is upright and
    the gap is not, so each hinge keeps to its own side of it by itself."""
    doors, leaves = [], []
    for at in (0.668, 0.868):
        root, skin = float(CAR.gate_x(at)) - 3.5 * MM, float(CAR.tail_y(PIN[0], at)[0])
        doors.append(lathe("barrel", kit.rounded([(0.0, -0.030), (0.0066, -0.030), (0.0066, 0.030), (0.0, 0.030)], 0.0012, 2), (*PIN, at), paints["chrome"], (0, 0, 1), 16, smooth=40))
        shape = f.cornered([(root, at - 0.019), (root, at + 0.019), (root - 0.026, at + 0.016), (root - 0.050, at), (root - 0.026, at - 0.016)], [1 * MM, 1 * MM, 6 * MM, 3 * MM, 6 * MM], step=0.006)
        middle = shape.mean(0)
        doors.append(loft("strap", [tail(middle + (shape - middle) * by, high * MM) for by, high in ((1, 0.2), (1, 3.0), (0.93, 3.8))], paints["chrome"], smooth=30))
        doors += [f.bolt("bolt", tail([(root - by, at)], 3.6 * MM)[0], unit(np.array([0.05, -1, 0.0])), paints["alloy"], 8 * MM, 3 * MM) for by in (0.017, 0.032)]
        # The eye of the strap reaches out to the pin.
        eye = np.array([(root - 0.006, skin - 2.4 * MM), (root - 0.006, PIN[1] - 2 * MM), (PIN[0], PIN[1] - 2 * MM), (PIN[0], skin - 2.4 * MM)])
        doors.append(loft("eye", [np.c_[eye, np.full(4, at + by)] for by in (-0.013, 0.013)], paints["chrome"], smooth=20))
        box = outline(root + 7.0 * MM, root + 12.0 * MM, at - 0.017, at + 0.017, 0.0015, 2)
        leaves.append(loft("leaf", [tail(box, 0.2 * MM), tail(box, 3.6 * MM)], paints["chrome"], smooth=30))
    return [group("gate_hinge_r", doors), group("gate_leaf_r", leaves)]


def handle(paints, folder):
    """The plate over the gap, on the right door: our coin above, a lever under it that lifts the bar inside, and the lock."""
    z, half = 0.765, (0.041, 0.072)
    shape = lambda by: f.cornered([(-half[0] + by, z - half[1] + by), (half[0] - by, z - half[1] + by), (half[0] - by, z + half[1] - by), (-half[0] + by, z + half[1] - by)], max(0.008 - by, 0.002), step=0.008)
    flat = lambda xz, high: np.c_[xz[:, 0], 0 * xz[:, 0] + float(CAR.tail_y(0, z)[0]) - high, xz[:, 1]]
    plate = loft("plate", [flat(shape(0), 2.2 * MM), flat(shape(0), 5.0 * MM), flat(shape(1 * MM), 6.4 * MM), flat(shape(3 * MM), 7.0 * MM)], paints["chrome"], smooth=30)
    foot = lathe("foot", [(0.0, 0.004), (0.0130, 0.004), (0.0130, 0.012), (0.0105, 0.016), (0.0090, 0.024), (0.0, 0.024)], flat(np.array([(-0.018, z - 0.022)]), 0)[0], paints["chrome"], BACK, 20)
    line = curve([flat(np.array([p]), h * MM)[0] for p, h in (((-0.024, z - 0.022), 22), ((-0.006, z - 0.022), 25), ((0.022, z - 0.023), 24), ((0.050, z - 0.026), 21))], 0.008)
    lever = sweep("lever", line, outline(-0.0070, 0.0070, -0.0034, 0.0034, 0.0030, 3), paints["chrome"], up=(0, 0, 1), smooth=50)
    at = flat(np.array([(0.016, z - 0.053)]), 0)[0]
    barrel = lathe("barrel", [(0.0, 0.006), (0.0085, 0.006), (0.0085, 0.0100), (0.0070, 0.0112), (0.0, 0.0112)], at, paints["alloy"], BACK, 20)
    slot = block("slot", (0.0014, 0.0010, 0.0070), at + [0, -0.0112, 0], paints["under"], 0.0002, 1)
    heights = os.path.join(folder, "ore.png")
    if not os.path.exists(heights):
        subprocess.run(["rsvg-convert", "-w", "512", os.path.join(f.HERE if hasattr(f, "HERE") else os.path.dirname(f.__file__), "..", "..", "..", "docs", "brand", "ore.svg"), "-o", heights], check=True)
    made = coin.coin(heights, "coin", 30, 72)
    made.data.materials.clear()
    made.data.materials.append(paints["bronze"])
    p = np.array([v.co[:] for v in made.data.vertices])
    made.data.vertices.foreach_set("co", (flat(np.array([(0.0, z + 0.030)]), 6.0 * MM)[0] + p * [2.6, 1.2, 2.6]).ravel())
    made.data.update()
    return [group("gate_handle", [plate, foot, lever, barrel, slot, made])]


def our_name(paints):
    """Амбар in bent wire on the left door, between its cross and its window."""
    word = brand.lettering(paints["chrome"], high=0.034, name="gate_lettering")
    kit.change(word, "DECIMATE", decimate_type="DISSOLVE", angle_limit=math.radians(4))
    kit.settle(word)
    p = np.array([v.co[:] for v in word.data.vertices])
    p[:, [0, 2]] -= (p[:, [0, 2]].min(0) + p[:, [0, 2]].max(0)) / 2
    places = tail(np.c_[p[:, 0] - 0.395, p[:, 2] + 0.9440], -p[:, 1] + 0.0002)
    word.data.vertices.foreach_set("co", places.ravel())
    word.data.update()
    return [word]


def seals(paints):
    """A round rubber in the gap all round the doors and between them: one looks at it instead of into the car."""
    t = np.linspace(0, math.tau, 8, endpoint=False)
    section = np.stack([np.cos(t), np.sin(t)], 1) * 0.0030
    line = np.concatenate([LINES["gate_top"][:-1], LINES["gate_side"], LINES["gate_low"][1:]])
    line = spread(line, 0.020)
    deep = lambda line: tail(line[:, [0, 2]], -0.0120)
    path = deep(line)
    path = np.concatenate([path[:0:-1] * [-1, 1, 1], path])
    return [sweep("gate_seal", path, section, paints["rubber"], smooth=None), sweep("gate_seal_middle", deep(spread(LINES["gate_middle"], 0.02)), section * 1.3, paints["rubber"], smooth=None)]


# --- Below ------------------------------------------------------------------------------------------------

NEARER = 0.105  # the tail stands so much further forward than the saloon's, and the bumper with it
saloon.PATH = [(x, y - NEARER) for x, y in saloon.PATH]


def plate(paints):
    """Under the bumper, with two small lamps that shine down on it from behind the blade."""
    y = -(saloon.PATH[0][1] - 0.040)
    made, *_ = number_plate(paints, (0, y, 0.4890), (0, y, 0.3770), -1, 0.012)
    y_metal = float(CAR.tail_y(0.2, 0.43)[0])
    made += [block("arm", (0.020, y_metal - y - 0.004, 0.060), (x, (y + y_metal) / 2 + 0.001, 0.440), paints["under"], 0.001, 1) for x in (-0.20, 0.20)]
    lamps, houses = [], []
    for x in (-0.13, 0.13):
        houses.append(block("house", (0.060, 0.018, 0.016), (x, y - 0.0120, 0.5050), paints["rubber"], 0.003))
        lamps.append(block("lens", (0.050, 0.013, 0.005), (x, y - 0.0120, 0.4955), paints["number"], 0.0015))
    return [group("plate_rear", made), group("lamp_plate", lamps), group("housing_plate", houses)]


def exhaust(paints):
    """Out under the bumper on the right, beside the plate."""
    path = np.array(curve([(0.261, -1.92, 0.338), (0.272, -1.98, 0.326), (0.318, -2.07, 0.320), (0.332, -2.165, 0.328)], 0.02))
    t = np.linspace(0, math.tau, 18, endpoint=False)
    way = unit(np.gradient(path, axis=0))
    left = unit(np.cross((0, 0, 1.0), way))
    above = np.cross(way, left)
    ring = lambda k, r, by=0.0: path[k] + way[k] * by + np.cos(t)[:, None] * left[k] * r + np.sin(t)[:, None] * above[k] * r
    rows = [ring(k, 0.0185) for k in range(len(path))] + [ring(-1, 0.0168, 0.0004), ring(-1, 0.0166, -0.06)]
    return [group("exhaust", [loft("pipe", rows, paints["iron"], smooth=50)])]


def make(metal, paints, folder):
    blade, rubber, holder = saloon.bumper(metal, paints)
    pairs = [*lamp(metal, paints), *hinges(paints), holder]
    return [*pairs, *[f.mirrored(one) for one in pairs], *handle(paints, folder), *our_name(paints), *seals(paints), blade, rubber, *plate(paints), *exhaust(paints)]
