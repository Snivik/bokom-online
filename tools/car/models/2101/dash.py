"""The dashboard of the 21011 without its dials: soft top, pads, glovebox lid, hood, fluted strip, vents and heater.

    make(paints) -> all of them. Every number that another part needs too comes from cabin.py.

The real cover is one skin over foam. Here it is cut where it has a step or a fold anyway: top, pads, hood, lip.
"""
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HERE, "..", "..", "blender"), HERE]
import cabin as c  # noqa: E402
import factory as f  # noqa: E402
from shapes import block, group, lathe, loft, spread, sweep, unit  # noqa: E402

MM = 0.001


# --- Soft parts ----------------------------------------------------------------------------------------------

def slope(x, y, h=1e-4):
    """Which way the soft top faces there."""
    dx = (c.dash_top(x + h, y) - c.dash_top(x - h, y)) / (2 * h)
    dy = (c.dash_top(x, y + h) - c.dash_top(x, y - h)) / (2 * h)
    return unit(np.array([-dx, -dy, 1.0]))


def top(paint):
    """One pressing from windscreen to step, with holes for the vents. Under the hood it is cut away for the dials."""
    surface = lambda p: p[..., 2] - c.dash_top(p[..., 0], p[..., 1])
    h, front = c.HOOD, c.STEP[0]
    x = np.linspace(c.END, -c.END, 40)
    left, right, behind = h["middle"] - h["half"] + 7 * MM, h["middle"] + h["half"] - 7 * MM, 0.700
    corners = [*[(one, float(c.dash_rear(one)[0])) for one in x], (-c.END, front), (left, front), (left, behind), (right, behind), (right, front), (c.END, front)]
    radii = [0.012, *[0.0] * 38, 0.012, 0.006, 0.002, 0.004, 0.004, 0.002, 0.006]
    flat = f.cornered(corners, radii, step=0.006)
    lay = lambda line: np.c_[line, c.dash_top(line[:, 0], line[:, 1])]
    turn = np.linspace(0, 2 * np.pi, 64, endpoint=False)
    holes = []
    for middle in c.VENTS:
        up = slope(*middle)
        ahead = unit(np.array([0, 1, 0]) - up * up[1])
        side = np.cross(ahead, up)
        ring = np.array([*middle, c.dash_top(*middle)]) + (c.VENT_R - 3 * MM) * (np.cos(turn)[:, None] * side + np.sin(turn)[:, None] * ahead)
        holes.append(lay(ring[:, :2]))
    return f.press("dash_top", surface, (0, -0.35, 0.94), lay(flat), paint, holes=holes, hem=[0.009, 0.012, 0.012], lip=2.2 * MM, cell=0.022)


def section(corners, radii, many):
    return by_bends(f.cornered(corners, radii, closed=False, step=0.0015), many)


def by_bends(line, many):
    """The same line with `many` places, closer to each other where it bends."""
    line = spread(line, 0.7e-3)
    far = np.r_[0, np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))]
    way = np.abs(np.gradient(np.unwrap(np.arctan2(*np.gradient(line, axis=0).T))))
    weight = np.r_[0, np.cumsum((way[1:] + way[:-1]) / 2 / np.pi * 3 + np.diff(far) / far[-1])]  # more places where it bends
    t = np.interp(np.linspace(0, weight[-1], many), weight, far)
    return np.stack([np.interp(t, far, line[:, k]) for k in (0, 1)], 1)


def pad(name, x0, x1, paint, ribs=(), ends=("cut", "cut")):
    """The rounded edge towards the people. A rib is a line pressed into the foam. An end is "cut" where the next piece follows,
    "door" where it turns away towards the door, and "in" where it runs on into the hood."""
    line = section(c.PAD, c.PAD_ROUND, 34)
    ahead = unit(np.gradient(line, axis=0))
    out = np.stack([ahead[:, 1], -ahead[:, 0]], 1)
    out *= np.sign(out[len(out) // 2] @ [-1, 0.3])
    far = np.linspace(0, 1, len(line))
    fades = np.clip((far - 0.07) / 0.14, 0, 1) * np.clip((0.97 - far) / 0.12, 0, 1)
    # How far the skin lies in at some distance from an end: a small radius, a large one beside the door, a hollow at the hood
    quarter = np.linspace(0, np.pi / 2, 12)
    falls = {"cut": [(4.5 * MM * (1 - np.cos(a)), 4.5 * MM * (1 - np.sin(a))) for a in quarter[::2]],
             "door": [(30 * MM * (1 - np.cos(a)), 22 * MM * (1 - np.sin(a))) for a in quarter],
             "in": [(by * MM, deep * MM) for by, deep in ((0, 15), (4, 11.5), (8, 7.5), (13, 3.8), (19, 1.2), (26, 0))]}
    stations = {}  # x: how far the skin lies in there, all along and where a rib is
    for x, way, kind in ((x0, 1, ends[0]), (x1, -1, ends[1])):
        stations.update({x + way * by: (deep, 0.0) for by, deep in falls[kind]})
    for rib in ribs:
        for by, deep in ((-7, 0), (-4.5, 0.10), (-2.6, 0.55), (-1.2, 1.45), (0, 1.9), (1.2, 1.45), (2.6, 0.55), (4.5, 0.10), (7, 0)):
            stations[rib + by * MM] = (0.0, deep * MM)
    rows = []
    for x in sorted(stations):
        whole, rib = stations[x]
        near = ends[0] if x < (x0 + x1) / 2 else ends[1]
        share = np.clip(far / 0.25, 0, 1) if near == "door" else 1.0  # beside the door the pad stays under the step
        yz = line - out * (whole * share + rib * fades)[:, None]
        back = np.array([(0.660, yz[-1, 1]), (0.660, yz[0, 1])])
        rows.append(np.c_[np.full(len(yz) + 2, x), np.concatenate([yz, back])])
    # Between two stations lies at most the width of a hand, or the light would show long thin triangles
    dense = [rows[0]]
    for row in rows[1:]:
        steps = max(1, int(np.ceil((row[0, 0] - dense[-1][0, 0]) / 0.05)))
        a = dense[-1]
        dense += [a + (row - a) * (k + 1) / steps for k in range(steps)]
    return loft(name, dense, paint, smooth=50)


def loop(half, low, side, high, r_low, r_high, many=72):
    """Outline of hood or frame as seen from the driver: flat below, upright sides, and an even bow above. (x, z) round its middle."""
    x = np.linspace(1, 0, 6)
    bow = [(half * a, high - (high - side) * a * a) for a in x]
    right = f.cornered([(0, low), (half, low), *bow], [0, r_low, r_high, *[0.12] * 4, 0], closed=False, step=0.001)
    right = by_bends(right, many // 2 + 1)
    return np.concatenate([right, right[::-1][1:-1] * [-1, 1]])


def hood(paint):
    """The visor over the dials, a frame that runs back into the soft top."""
    h, lean = c.HOOD, np.radians(c.DIAL_LEAN)
    r = h["rim"] / 2
    outer = lambda by: loop(h["half"] - by, h["low"] + by * 0.3, h["side"] - by, h["top"] - by, 8 * MM, h["round"] - by)
    opening = loop(h["half"] - h["rim"], 0.8600, h["side"] - 14 * MM, h["top"] - h["rim"], 6 * MM, 16 * MM)
    frame = loop(0.1290, 0.8655, 0.9535, 0.9568, 6 * MM, 9 * MM)  # just inside the edge of the chromed frame
    leaning = lambda z, by: c.DIAL_FOOT[1] + (z - c.DIAL_FOOT[2]) * np.tan(lean) + by
    rows = []

    def add(line, y):
        fall = np.maximum(y - h["front"] - r, 0) * h["falls"] if np.ndim(y) == 0 else 0
        z = h["low"] + (line[:, 1] - h["low"]) * (1 - fall / (h["top"] - h["low"]))
        rows.append(np.c_[line[:, 0] + h["middle"], 0 * z + y, z])
    add(frame, leaning(frame[:, 1], 7 * MM))
    edge = frame + (opening - frame) * 0.4
    add(edge, leaning(edge[:, 1], 4 * MM))
    mid = outer(r)
    for a in np.linspace(0, np.pi, 9):  # the front edge is a soft roll
        side = opening if a < np.pi / 2 else outer(0)
        add(mid + (side - mid) * abs(np.cos(a)), h["front"] + r * (1 - np.sin(a)))
    for y in np.linspace(h["front"] + r + 0.012, 0.752, 9):
        add(outer(0), y)
    return loft("dash_hood", rows, paint, caps=False, look=np.r_[0, h["middle"], 0.70, 0.90], smooth=50)


def lip(name, x0, x1, paint, catch=None):
    """The black edge under the strip. On the lid it has a place for the fingers in its middle."""
    s = np.array([(0.6475, 0.7800), (0.6300, 0.7790), (0.6262, 0.7755), (0.6255, 0.7690), (0.6270, 0.7620), (0.6310, 0.7575), (0.6380, 0.7560), (0.6560, 0.7560), (0.6560, 0.7800)])
    at = [x0, x1]
    if catch:
        at = sorted([x0, x1, *[catch + side * by * MM for side in (-1, 1) for by in (54, 50, 46, 42, 38, 20)], catch])
    rows = []
    for x in at:
        much = 0.0 if not catch else 0.5 - 0.5 * np.cos(np.pi * np.clip((54 * MM - abs(x - catch)) / (16 * MM), 0, 1))
        row = s.copy()
        low = np.clip((0.7755 - s[:, 1]) / 0.0195, 0, 1)
        row[:, 1] -= 9 * MM * much * low
        row[:, 0] -= 5 * MM * much * low * (s[:, 0] < 0.645)
        rows.append(np.c_[0 * row[:, :1] + x, row])
    return loft(name, rows, paint, smooth=50)


# --- The strip -----------------------------------------------------------------------------------------------

def face(z):
    """y of the strip's face: its lower edge lies a little further away."""
    s = c.STRIP
    return s["y"] - s["lean"] / 2 + s["lean"] * (s["high"] - np.asarray(z, float)) / (s["high"] - s["low"])


def slant(z, side):
    low, high = c.STRIP["end"]
    return side * (low + (high - low) * (np.asarray(z, float) - c.STRIP["low"]) / (c.STRIP["high"] - c.STRIP["low"]))


def fluted(name, x0, x1, z0, z1, paint, proud=0.0, pitch=1.55 * MM):
    """Aluminium with fine ridges along it. An end of None is the slanted end beside the door."""
    many = int((z1 - z0) / pitch)
    edge = (z1 - z0 - many * pitch) / 2
    line = [(0.0, z0)]
    for k in range(many):
        z = z0 + edge + k * pitch
        line += [(0.0, z + 0.10 * pitch), (-0.42 * MM, z + 0.30 * pitch), (-0.42 * MM, z + 0.72 * pitch), (0.0, z + 0.92 * pitch)]
    line = np.array([*line, (0.0, z1), (6 * MM + proud, z1), (6 * MM + proud, z0)])
    y = face(line[:, 1]) + line[:, 0] - proud
    rows = []
    for x, side in ((x0, -1), (x1, 1)):
        rows.append(np.c_[slant(line[:, 1], side) if x is None else np.full(len(y), x), y, line[:, 1]])
    return loft(name, rows, paint, smooth=20)


def bead(name, x0, x1, z, high, deep, paint):
    """The bright edge above and below the ridges."""
    a = np.linspace(-np.pi / 2, np.pi / 2, 7)
    s = np.concatenate([np.c_[-deep * np.cos(a), high / 2 * np.sin(a)], [(4 * MM, high / 2), (4 * MM, -high / 2)]])
    rows = [np.c_[slant(s[:, 1] + z, side) if x is None else np.full(len(s), x), face(z) + s[:, 0], s[:, 1] + z] for x, side in ((x0, -1), (x1, 1))]
    return loft(name, rows, paint, smooth=40)


def strip(paints):
    s, (low, high) = c.STRIP, c.FIELD
    a, b = c.LID["x"]
    gap = 1.2 * MM
    made = []
    for name, x0, x1 in (("strip", None, a - gap), ("strip_lid", a + gap, b - gap), ("strip_right", b + gap, None)):
        whole = [bead("bead", x0, x1, s["high"] - 1.6 * MM, 3.2 * MM, 2.6 * MM, paints["chrome"]), bead("bead", x0, x1, s["low"] + 1.2 * MM, 2.4 * MM, 1.4 * MM, paints["chrome"])]
        z0, z1 = s["low"] + 2.2 * MM, s["high"] - 3.2 * MM
        if name == "strip":
            cuts = [(x0, c.PLATE[0]), (c.PLATE[1], c.LENS[0]), (c.HEATER[1], c.ASH[0]), (c.ASH[1], x1)]
            whole += [fluted("ridges", *cut, z0, z1, paints["flute"]) for cut in cuts]
            for x in ((c.PLATE[0], c.PLATE[1]), (c.LENS[0], c.HEATER[1]), (c.ASH[0], c.ASH[1])):  # above and below the fields it runs on
                whole += [fluted("ridges", *x, z0, low, paints["flute"]), fluted("ridges", *x, high, z1, paints["flute"])]
        else:
            whole.append(fluted("ridges", x0, x1, z0, z1, paints["flute"]))
        made.append(group(f"dash_{name}", whole))
    return made


def border(x0, x1, z0, z1, wide, proud, paint, deep=5 * MM):
    """A flat frame with rounded edges, standing on the strip."""
    sides = [np.array(one, float) for one in ([(x0, z0), (x1, z0)], [(x1, z0), (x1, z1)], [(x1, z1), (x0, z1)], [(x0, z1), (x0, z0)])]
    chart = lambda uv, high: np.c_[uv[:, 0], face(uv[:, 1]) - high, uv[:, 1]]
    r = 0.6 * MM
    s = [(0, -deep), (0, proud - r), (0.3 * r, proud - 0.3 * r), (r, proud), (wide - r, proud), (wide - 0.3 * r, proud - 0.3 * r), (wide, proud - r), (wide, -deep)]
    return f.framed("border", sides, [1.2 * MM] * 4, chart, np.array(s), paint)


def field(name, x0, x1, paints):
    """A black frame with a ridged plate in it: the ashtray, and the plate that closes the hole of the radio."""
    low, high = c.FIELD
    return group(name, [border(x0, x1, low, high, 2.6 * MM, 0.8 * MM, paints["plastic"]), fluted("plate", x0 + 2.4 * MM, x1 - 2.4 * MM, low + 2.4 * MM, high - 2.4 * MM, paints["flute"], proud=-1.0 * MM)])


def keys(paints):
    """Three rocker keys in a black frame: lamps, light of the dials, fan. They turn about their middles."""
    x0, x1 = c.KEYS
    low, high = 0.7845, 0.8215
    made = [border(x0, x1, low, high, 2.0 * MM, 2.0 * MM, paints["plastic"]), block("bed", (x1 - x0, 2 * MM, high - low), ((x0 + x1) / 2, face(0.803) + 1 * MM, 0.803), paints["plastic"], 0)]
    wide = (x1 - x0 - 4 * MM) / 3
    out = [group("dash_keys", made)]
    for k, name in enumerate(("key_lamps", "key_dials", "key_fan")):
        x = x0 + 2 * MM + wide * (k + 0.5)
        h = (high - low - 4.6 * MM) / 2
        # Seen from the side a key is a shallow roof: pressed below, it stands out above
        s = np.array([(4, -h / MM), (-1.8, -h / MM), (-2.4, -h / MM + 0.7), (-3.2, 0), (-5.6, h / MM - 0.7), (-5.2, h / MM), (4, h / MM)]) * MM
        half = wide / 2 - 0.35 * MM
        middle = np.array([x, float(face(0.803)), 0.803])
        rows = [np.c_[np.full(len(s), at), s[:, 0] + (0.5 * MM if edge else 0) * (s[:, 0] < 0), s[:, 1] * (0.97 if edge else 1)] for at, edge in ((-half, 1), (-half + 0.5 * MM, 0), (half - 0.5 * MM, 0), (half, 1))]
        key = [loft(name, rows, paints["plastic"], smooth=30)]
        key += sign(k, paints["print"])
        one = group(name, key)
        one.location = middle
        out.append(one)
    return out


def sign(which, paint):
    """The white signs on the lower halves of the keys, drawn with a thin line: a headlamp, a small sun, a fan's sector."""
    turn = lambda r, a, b, n=14, x=0.0, z=0.0: np.stack([x + r * np.cos(np.radians(np.linspace(a, b, n))), z + r * np.sin(np.radians(np.linspace(a, b, n)))], 1)
    if which == 0:
        lines = [np.r_[turn(3.0, 90, 270, x=1.0), [(1.0, 3.0)]], *[np.array([(2.4, z), (5.0, z - 0.7)]) for z in (-2.2, 0, 2.2)]]
    elif which == 1:
        lines = [turn(1.7, 0, 360, 20), *[np.array([(2.7 * np.cos(a), 2.7 * np.sin(a)), (4.0 * np.cos(a), 4.0 * np.sin(a))]) for a in np.arange(8) * np.pi / 4]]
    else:
        lines = [np.r_[turn(4.6, 40, 140), turn(2.0, 140, 40), turn(4.6, 40, 41, 2)], np.array([(0, 2.0), (0, -2.2)])]
    out = []
    for line in lines:
        path = np.asarray(line, float) * 0.95 * MM + [0, -7.2 * MM]
        lean = 0.8 / 15.5
        path = np.c_[path[:, 0], -3.2 * MM + (-path[:, 1]) * lean - 0.05 * MM, path[:, 1]]
        out.append(sweep("line", path, np.array([(-0.24, 0), (0.24, 0), (0.24, 0.12), (-0.24, 0.12)]) * MM, paint, up=(0, -1, 0)))
    return out


def blank(paints):
    """The round plug where early cars had the button of the washer."""
    x, r = c.BLANK
    at = (x, float(face(0.801)), 0.801)
    way = unit(np.array([0, -1, 0.1]))
    ring = lathe("ring", [(r, -2 * MM), (r, 1.0 * MM), (r - 0.8 * MM, 1.8 * MM), (r - 2.2 * MM, 1.8 * MM), (r - 3.0 * MM, 0.8 * MM), (r - 3.0 * MM, -2 * MM)], at, paints["chrome"], way, 48)
    plug = lathe("plug", [(r - 2.8 * MM, -2 * MM), (r - 2.8 * MM, 0.6 * MM), (r - 4.2 * MM, 2.0 * MM), (r * 0.45, 2.7 * MM), (0.02 * MM, 2.9 * MM)], at, paints["plastic"], way, 48)
    return group("dash_blank", [ring, plug])


def heater(paints):
    """Two slots in a chromed frame, each with its lever, and beside them the marks for warm and cold."""
    x0, x1 = c.HEATER
    low, high = c.FIELD
    y = float(face(0.804))
    out = [block("bed", (x1 - c.LENS[0], 2 * MM, high - low), ((x1 + c.LENS[0]) / 2, y + 14 * MM, 0.804), paints["plastic"], 0)]
    # a black tray with room for the levers
    chart = lambda uv, deep: np.c_[uv[:, 0], face(uv[:, 1]) - deep, uv[:, 1]]
    sides = lambda a, b: [np.array(one, float) for one in ([(a, low), (b, low)], [(b, low), (b, high)], [(b, high), (a, high)], [(a, high), (a, low)])]
    out.append(f.framed("tray", sides(c.LENS[0], x1), [1 * MM] * 4, chart, np.array([(0, -15), (0, 0.4), (1.2, 0.8), (2.0, 0.2), (2.0, -15)]) * MM, paints["plastic"]))
    # the frame round both slots, and the bar between them
    out.append(f.framed("frame", sides(x0 + 2 * MM, x1 - 2 * MM), [3 * MM] * 4, lambda uv, deep: chart(np.c_[uv[:, 0], 0.804 + (uv[:, 1] - 0.804) * 0.86], deep),
                        np.array([(0, -6), (0, 2.0), (0.8, 3.2), (3.2, 3.2), (4.4, 1.6), (4.8, -6)]) * MM, paints["chrome"]))
    bar = np.array([(-6, -1.6), (2.2, -1.6), (3.0, -0.8), (3.0, 0.8), (2.2, 1.6), (-6, 1.6)]) * MM
    out.append(loft("bar", [np.c_[np.full(6, x), y - bar[:, 0], 0.804 + bar[:, 1]] for x in (x0 + 5 * MM, x1 - 5 * MM)], paints["chrome"], smooth=30))
    lens = (c.LENS[0] + c.LENS[1]) / 2
    for z, paint in ((0.8135, paints["cold"]), (0.7950, paints["warm"])):
        out.append(block("mark", (13 * MM, 1.2 * MM, 2.6 * MM), (lens, float(face(z)) + 1.2 * MM, z), paint, 0.5 * MM))
    out.append(block("panel", (c.LENS[1] - c.LENS[0] - 3 * MM, 4 * MM, high - low - 4 * MM), (lens, y + 4 * MM, 0.804), paints["plastic"], 0.6 * MM))
    made = [group("dash_heater", out)]
    for name, z, x in (("lever_air", 0.8125, 0.036), ("lever_heat", 0.7955, 0.020)):
        stem = block("stem", (5 * MM, 26 * MM, 2.2 * MM), (0, -1 * MM, 0), paints["chrome"], 0.6 * MM)
        knob = loft("knob", [np.c_[(line := f.cornered([(-1, -1), (1, -1), (1, 1), (-1, 1)], 0.55, step=0.25))[:, 0] * w * MM, np.full(len(line), at * MM), line[:, 1] * h * MM] for at, w, h in ((-9, 5, 3.0), (-10, 6.4, 3.8), (-17, 7.2, 4.2), (-20, 6.4, 3.6), (-21, 4.6, 2.4))], paints["chrome"], smooth=40)
        one = group(name, [stem, knob])
        one.location = (x, y, z)
        made.append(one)
    return made


# --- Vents ---------------------------------------------------------------------------------------------------

def vent(number, paints):
    """A round nozzle that turns in the soft top. Two ears to hold it by, slats inside, and three bright wires across."""
    middle = c.VENTS[number]
    up = slope(*middle)
    ahead = unit(np.array([0, 1, 0]) - up * up[1])
    turn = np.radians(-24 if number == 0 else -20)  # both are turned a little towards the driver
    a0, s0 = ahead, np.cross(ahead, up)
    ahead, side = a0 * np.cos(turn) + s0 * np.sin(turn), s0 * np.cos(turn) - a0 * np.sin(turn)
    at, r = np.array([*middle, float(c.dash_top(*middle))]), c.VENT_R
    frame = np.array([side, ahead, up])
    made = [lathe("ring", [(r - 7 * MM, -22 * MM), (r - 4.6 * MM, -4 * MM), (r - 3.6 * MM, 1.2 * MM), (r - 2.0 * MM, 2.2 * MM), (r - 0.6 * MM, 1.6 * MM), (r, 0.2 * MM), (r - 0.8 * MM, -1.5 * MM), (r - 4 * MM, -22 * MM)], at, paints["plastic"], up, 72, closed=True)]
    made.append(lathe("bottom", [(0.02 * MM, -20 * MM), (r - 6 * MM, -20 * MM), (r - 6 * MM, -21 * MM), (0.02 * MM, -21 * MM)], at, paints["under"], up, 32))
    inner = r - 4.4 * MM
    for k in np.linspace(-0.82, 0.82, 7):  # slats lie across and lean towards the people
        half = inner * np.sqrt(1 - k * k)
        lean = np.radians(38)
        turned = np.array([side, ahead * np.cos(lean) + up * np.sin(lean), up * np.cos(lean) - ahead * np.sin(lean)])
        made.append(block("slat", (2 * half + 2 * MM, 9.5 * MM, 1.1 * MM), at + ahead * k * inner - up * 6.5 * MM, paints["plastic"], 0.3 * MM, 1, turned))
    for k in (-0.5, 0.0, 0.5):
        half = inner * np.sqrt(1 - k * k)
        made.append(block("wire", (1.1 * MM, 2 * half + 2 * MM, 1.6 * MM), at + side * k * inner - up * 1.4 * MM, paints["plastic_light"], 0.4 * MM, 1, frame))
    for way in (-1, 1):  # the ears
        ear = [(-6, 0), (6, 0), (4.6, 5), (1.6, 11), (-1.6, 11), (-4.6, 5)]
        line = f.cornered(np.array(ear, float), [0.6, 0.6, 3, 1.2, 1.2, 3], step=1.0) * MM
        base = at + ahead * way * (r - 6.5 * MM) - up * 1 * MM
        rows = [base + side * line[:, :1] + up * line[:, 1:] + ahead * way * (deep * MM - line[:, 1:] * 0.18) for deep in (-1.3, 1.3)]
        made.append(loft("ear", rows, paints["plastic"], smooth=40))
    return group(f"dash_vent_{'lr'[number]}", made)


def make(paints):
    a, b = c.LID["x"]
    soft, gap, h = paints["skin_black"], 1.4 * MM, c.HOOD
    left, right = h["middle"] - h["half"] + 4 * MM, h["middle"] + h["half"] - 4 * MM
    rib_l, *ribs = c.RIBS
    made = [top(soft), hood(soft)]
    made.append(pad("dash_pad_l", -c.END, left, soft, [rib_l], ("door", "in")))
    made.append(pad("dash_pad_m", right, a - gap, soft, ribs, ("in", "cut")))
    lid = [pad("pad", a + gap, b - gap, soft, [c.LID["rib"]]), lip("lip", a + gap, b - gap, soft, catch=(a + b) / 2)]
    made.append(pad("dash_pad_r", b + gap, c.END, soft, [], ("cut", "door")))
    made += [lip("dash_lip_l", -c.STRIP["end"][0], a - gap, soft), lip("dash_lip_r", b + gap, c.STRIP["end"][0], soft)]
    metal = strip(paints)
    lid.append(next(one for one in metal if one.name == "dash_strip_lid"))
    made += [one for one in metal if one.name != "dash_strip_lid"]
    made.append(group("glovebox", lid))
    made += [field("dash_plate", *c.PLATE, paints), field("ashtray", *c.ASH, paints), blank(paints), *keys(paints), *heater(paints), vent(0, paints), vent(1, paints)]
    # The steel under the pads. Nobody sees it, but without it lamps outside shine through the seams on to the strip.
    for name, x0, x1 in (("dash_steel_l", -0.620, -0.475), ("dash_steel_r", -0.180, 0.620)):
        made.append(block(name, (x1 - x0, 0.092, 0.002), ((x0 + x1) / 2, 0.670, 0.878), paints["enamel_black"], 0))
    return made
