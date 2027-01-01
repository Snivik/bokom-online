"""What is fixed to the sides, the scuttle and the wheel openings of the 21011: handles, mirror, aerial, wipers, jets,
vents, mud flaps, and the dark that one sees through the gaps and the glass until there is a cabin.

    make(metal, paints) -> its parts, both sides. `metal` is a shapes.Metal.

Where a measure comes from stands in docs/cars/2101/parts.md.
"""
import math
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HERE, "..", "..", "blender"), HERE]
import factory as f  # noqa: E402
import kit  # noqa: E402
import trim  # noqa: E402
from shapes import beside, block, curve, group, lathe, loft, outline, sweep, unit  # noqa: E402

MM = 0.001
CAR, LINES = trim.CAR, trim.LINES


def only_left(made, name=None):
    """For what the car has once, on the left, though it was drawn on the right."""
    left = f.mirrored(made)
    kit.bpy.data.objects.remove(made)
    if name:
        left.name = left.data.name = name
    return left


# --- On the doors -----------------------------------------------------------------------------------------

def handle(metal, paints, middle, locked):
    """A bright visor above, the flap one lifts below it, and a square end, which in front holds the lock. The hollow for the
    fingers is pressed into the door."""
    y0, z0 = middle
    around = np.array([[y0 + a, z0 + b] for a in (-0.085, 0.085) for b in (-0.024, 0.024)])
    corners = np.stack([metal.side(around[:, 0], around[:, 1]), around[:, 0], around[:, 1]], 1)
    # The hollow lies behind the handle, so it sits on the plane through the metal beside it.
    high = np.array([[y0 + a, z0 + 0.0290] for a in (-0.080, 0.080)])
    top = np.stack([metal.side(high[:, 0], high[:, 1]), high[:, 0], high[:, 1]], 1)
    low = np.array([[y0 + a, z0 - 0.0260] for a in (-0.080, 0.080)])
    foot = np.stack([metal.side(low[:, 0], low[:, 1]), low[:, 0], low[:, 1]], 1)
    along, up = unit((top[1] - top[0]) + (foot[1] - foot[0])), unit((top - foot).mean(0))
    out = unit(np.cross(along, up))
    out = out if out[0] > 0 else -out
    at = np.r_[top, foot].mean(0) - up * 0.0015 - out * 0.0006
    place = lambda u, v, w: at + np.outer(np.asarray(u, float) * 0.93, along) + np.outer(v, up) + np.outer(w, out)  # 157 mm long on p131, p353 and p364
    box = lambda name, u0, u1, v0, v1, w0, w1, r, paint, slim=0.0016: loft(name, [(lambda l: place(l[:, 0], l[:, 1], 0 * l[:, 0] + w))(outline(u0 + by, u1 - by, v0 + by, v1 - by, max(0.0004, r - by), 4)) for by, w in ((0, w0), (0, w1 - slim), (slim * 0.35, w1 - slim * 0.35), (slim, w1))], paint, smooth=35)
    base = box("base", -0.0818, 0.0818, -0.0212, 0.0222, -0.0060, 0.0045, 0.0060, paints["under"])
    # The visor: one section dragged along, falling away at both ends.
    u = np.r_[-0.0845, -0.0838, -0.0818, -0.0780, -0.0720, np.linspace(-0.045, 0.045, 5), 0.0720, 0.0780, 0.0818, 0.0838, 0.0845]
    end = np.sqrt(np.clip(1 - (1 - np.clip((0.0845 - np.abs(u)) / 0.0125, 0, 1))**2, 0, 1))
    section = np.array([(0.0238, -0.0050), (0.0238, 0.0060), (0.0226, 0.0120), (0.0196, 0.0165), (0.0150, 0.0190), (0.0085, 0.0200), (0.0040, 0.0196), (0.0022, 0.0182), (0.0022, 0.0060), (0.0022, -0.0050)])
    rows = []
    for a, k in zip(u, end):
        s = section.copy()
        s[:, 1] = np.where(s[:, 1] > 0, s[:, 1] * (0.42 + 0.58 * k), s[:, 1])
        s[:, 0] = 0.0022 + (s[:, 0] - 0.0022) * (0.80 + 0.20 * k)
        rows.append(place(0 * s[:, 0] + a, s[:, 0], s[:, 1]))
    parts = [base, loft("visor", rows, paints["chrome"], smooth=40)]
    parts.append(box("cheek", 0.0705, 0.0835, -0.0232, 0.0040, -0.0050, 0.0158, 0.0045, paints["chrome"], 0.0030))
    flap = np.array([(0.0010, 0.0030), (0.0010, 0.0108), (-0.0060, 0.0118), (-0.0078, 0.0148), (-0.0105, 0.0158), (-0.0185, 0.0160), (-0.0212, 0.0145), (-0.0218, 0.0118), (-0.0218, 0.0030)])
    parts.append(loft("flap", [place(0 * flap[:, 0] + a, flap[:, 0], np.minimum(flap[:, 1], most)) for a, most in ((-0.0520, 0.0105), (-0.0508, 0.0160), (0.0683, 0.0160), (0.0695, 0.0105))], paints["chrome"], smooth=35))
    parts.append(box("end", -0.0835, -0.0535, -0.0228, 0.0012, -0.0050, 0.0140, 0.0040, paints["chrome"], 0.0022))
    if not locked:
        return [group("handle_br", parts)]
    centre = place(np.array([-0.0690]), np.array([-0.0110]), np.array([0.0]))[0]
    lock = [lathe("barrel", [(0.0078, -0.0010), (0.0078, 0.0162), (0.0070, 0.0172), (0.0058, 0.0172), (0.0054, 0.0160), (0.0, 0.0160)], centre, paints["chrome"], out, 24),
            block("key", (0.0012, 0.0060, 0.0012), centre + out * 0.0160, paints["under"], 0, turn=np.array([out, up, along]))]
    return [group("handle_fr", parts), group("lock_fr", lock)]


def mirror(metal, paints):
    """Rectangular, on the left door only, on a bent arm with a foot like a drop. p364 and p019 show it there, p353 its twin."""
    middle, turn = np.array([0.7710, 0.4740, 1.0085]), math.radians(9)
    along, out, up = np.array([math.cos(turn), -math.sin(turn), 0.0]), np.array([-math.sin(turn), -math.cos(turn), 0.03]), np.array([0, 0.03, 1.0])
    place = lambda wide, high, r, w: (lambda l: middle + np.outer(l[:, 0], along) + np.outer(l[:, 1], up) + out * w)(outline(-wide, wide, -high, high, r, 5))
    shell = loft("shell", [place(0.0715, 0.0355, 0.0100, 0.0040), place(0.0735, 0.0375, 0.0120, 0.0068), place(0.0748, 0.0388, 0.0130, 0.0060), place(0.0750, 0.0390, 0.0130, 0.0020), place(0.0742, 0.0382, 0.0130, -0.0080), place(0.0700, 0.0345, 0.0140, -0.0180), place(0.0610, 0.0265, 0.0150, -0.0250), place(0.0430, 0.0130, 0.0100, -0.0290)], paints["chrome"], smooth=35)
    dark = loft("rim", [place(0.0722, 0.0362, 0.0110, 0.0036), place(0.0722, 0.0362, 0.0110, 0.0056), place(0.0690, 0.0330, 0.0085, 0.0056), place(0.0688, 0.0328, 0.0085, 0.0040)], paints["rubber"], caps=False, smooth=35)
    face = loft("face", [place(0.0692, 0.0332, 0.0085, 0.0010), place(0.0692, 0.0332, 0.0085, 0.0048)], paints["chrome"], smooth=20)
    foot = np.array([0.0, 0.5330, 0.9155])
    foot[0] = metal.side(foot[1], foot[2])[0]
    skin_out = metal.out(foot[None])[0]
    lengthways = unit(np.array([0, 1.0, -0.10]) - skin_out * (np.array([0, 1.0, -0.10]) @ skin_out))
    across = np.cross(skin_out, lengthways)
    start = middle - along * 0.040 - out * 0.0265 - up * 0.004
    path = curve([start, start - out * 0.016 - up * 0.004, foot + skin_out * 0.030 + [0, 0, 0.042], foot + skin_out * 0.016 + [0, 0, 0.012], foot + skin_out * 0.002], 0.008)
    t = np.linspace(0, math.tau, 12, endpoint=False)
    thick = np.interp(np.linspace(0, 1, len(path)), [0, 0.12, 0.6, 1], [0.0056, 0.0050, 0.0056, 0.0080])
    arm = sweep("arm", path, np.stack([np.stack([np.cos(t) * r, np.sin(t) * r], 1) for r in thick], 0), paints["chrome"], up=(0, 1, 0.2), smooth=50)
    ball = lathe("ball", [(0.0, -0.0105), (0.0062, -0.0085), (0.0098, -0.0040), (0.0105, 0.0), (0.0098, 0.0040), (0.0062, 0.0085), (0.0, 0.0105)], start - out * 0.002, paints["chrome"], out, 20, smooth=60)
    t = np.linspace(0, math.tau, 28, endpoint=False)
    drop = np.stack([0.014 + 0.047 * np.cos(t), 0.0125 * np.sin(t) * (1 - 0.38 * np.cos(t))], 1)
    level = lambda much, off: (lambda p: np.stack([metal.side(p[:, 1], p[:, 2]), p[:, 1], p[:, 2]], 1) + skin_out * off)(foot + np.outer(drop[:, 0] * much, lengthways) + np.outer(drop[:, 1] * much, across))
    plate = loft("plate", [level(1.0, -0.0015), level(1.0, 0.0022), level(0.93, 0.0050), level(0.70, 0.0088), level(0.35, 0.0108), level(0.02, 0.0112)], paints["chrome"], smooth=50)
    screw = lathe("screw", [(0.0042, 0.0), (0.0042, 0.0085), (0.0030, 0.0094), (0.0, 0.0094)], foot + lengthways * 0.042, paints["alloy"], skin_out, 12)
    made = group("mirror_r", [shell, dark, arm, ball, plate, screw]), group("mirror_face_r", [face])
    return [only_left(one) for one in made]


VENT = [(-1.0750, 1.0760), (-1.2280, 1.0760), (-1.2720, 1.0100), (-1.1080, 1.0115)]  # outer edge of its frame, along and up


def vent(metal, paints):
    """Black plastic: a round frame on the rear pillar, fifteen blades across it, darkness behind them. The metal below has no
    hole, so all of it lies on top."""
    sides = [np.array([a, b]) for a, b in zip(VENT, VENT[1:] + VENT[:1])]
    line_ = lambda by: f.ring(sides, [10 * MM] * 4, -by, step=0.05)
    def row(by, off):
        line = line_(by)
        places = np.stack([metal.side(line[:, 0], line[:, 1]), line[:, 0], line[:, 1]], 1)
        return places + metal.out(places) * off
    frame = loft("frame", [row(0.0, -0.0006), row(0.0, 0.0014), row(-0.0010, 0.0030), row(-0.0030, 0.0036), row(-0.0050, 0.0028), row(-0.0060, 0.0006), row(-0.0060, -0.0006)], paints["rubber"], look=(1, 0, 0), caps=False, smooth=40)
    edge, heart, dark = line_(-0.0050), line_(-0.0050).mean(0), []
    for by in (1, 0.7, 0.4, 0.02):  # the pillar bulges a little, and so does this
        spots = heart + (edge - heart) * by
        places = np.stack([metal.side(spots[:, 0], spots[:, 1]), spots[:, 0], spots[:, 1]], 1)
        dark.append(places + metal.out(places) * 0.0005)
    back = loft("back", dark, paints["under"], look=(1, 0, 0), caps=False)
    line = line_(-0.0055)
    within = beside(line)
    blades, low, high = [], line[:, 1].min(), line[:, 1].max()
    for k in range(15):
        z = low + (high - low) * (k + 0.7) / 15.2
        y = np.linspace(-1.30, -1.04, 521)
        y = y[within(np.c_[y, 0 * y + z]) < 0.0004]
        y = np.linspace(y[-1], y[0], 4)
        places = np.stack([metal.side(y, z), y, 0 * y + z], 1)
        blades.append(sweep("blade", places, np.array([(0.0028, -0.0009), (0.0029, 0.0002), (0.0006, 0.0018), (0.0005, 0.0010)]), paints["rubber"], smooth=None))
    return [group("vent_r", [frame, back, *blades])]


# --- On wings and scuttle ---------------------------------------------------------------------------------

def aerial(metal, paints):
    """A whip on the left wing, just before the windscreen: three thin tubes, a metre long. p353 shows it to its tip."""
    at = np.array([0.7300, 0.8180, 0.9])
    at[2] = metal.top(at[0], at[1])[0]
    out = metal.out(at[None])[0]
    boot = lathe("boot", [(0.0185, -0.0060), (0.0185, 0.0020), (0.0165, 0.0050), (0.0125, 0.0090), (0.0105, 0.0150), (0.0100, 0.0200), (0.0, 0.0200)], at, paints["rubber"], unit(out + [0, 0, 1.2]), 20)
    way = unit(np.array([0.0, -0.030, 0.942]))
    foot = at + unit(out + [0, 0, 1.2]) * 0.016
    nut = lathe("nut", [(0.0082, 0.0), (0.0082, 0.0100), (0.0062, 0.0120), (0.0048, 0.0220), (0.0, 0.0220)], foot, paints["chrome"], way, 12)
    rod = lathe("rod", [(0.0033, 0.0), (0.0033, 0.292), (0.0030, 0.294), (0.0023, 0.295), (0.0023, 0.614), (0.0020, 0.616), (0.0015, 0.617), (0.0015, 0.944), (0.0030, 0.946), (0.0034, 0.9495), (0.0030, 0.953), (0.0, 0.954)], foot, paints["chrome"], way, 8, smooth=50)
    return [only_left(group("aerial_foot_r", [boot, nut]), "aerial_foot"), only_left(group("aerial_r", [rod]), "aerial")]


def wiper(metal, paints, side, pivot, joint, first, last):
    """A bright arm from a stub on the scuttle to the middle of a black blade that lies on the glass."""
    chart, _, _, up = trim.screen("screen")
    n = CAR.n["screen"]
    long = np.linalg.norm(np.array(n["top"]) - n["foot"])

    def on(line, high):
        """Places on the glass, or `high` before it, seen from ahead as (x, z)."""
        line = np.asarray(line, float)
        t = (line[:, 1] - n["foot"][1]) / (n["top"][1] - n["foot"][1]) * long
        return chart(np.c_[line[:, 0], t], high)
    x, y = pivot
    at = np.array([x, y, metal.top(abs(x), y)[0]])
    out = unit(metal.out(at[None] * [np.sign(x), 1, 1])[0] * [np.sign(x), 1, 1] + [0, 0.35, 0.8])
    stub = lathe("stub", [(0.0150, -0.0060), (0.0150, 0.0020), (0.0130, 0.0050), (0.0100, 0.0075), (0.0092, 0.0180), (0.0, 0.0180)], at, paints["alloy"], out, 20)
    a, b = np.array(first), np.array(last)
    t = np.linspace(0, 1, 13)[:, None]
    line = a * (1 - t) + b * t
    glass = -0.0012
    middle = a * (1 - joint) + b * joint
    way = unit(on(line[-1:], 0)[0] - on(line[:1], 0)[0])
    face = unit(on(line, 0.01) - on(line, 0.0)).mean(0)
    # The rubber: a thin lip on the glass under a thicker back. The holder over it is bowed.
    sides = lambda off, wide: np.stack([on(line, glass + off) + np.cross(face, way) * wide], 0)[0]
    rubber = loft("rubber", np.stack([sides(o, w) for o, w in ((0.0002, -0.0006), (0.0045, -0.0010), (0.0048, -0.0032), (0.0085, -0.0032), (0.0085, 0.0032), (0.0048, 0.0032), (0.0045, 0.0010), (0.0002, 0.0006))], 1), paints["rubber"], smooth=25)
    bow = 0.0085 + 0.0085 * (1 - ((t[:, 0] - joint) / max(joint, 1 - joint))**2)
    holder = loft("holder", np.stack([sides(o, w) for o, w in ((bow - 0.0016, -0.0036), (bow + 0.0024, -0.0036), (bow + 0.0034, -0.0020), (bow + 0.0034, 0.0020), (bow + 0.0024, 0.0036), (bow - 0.0016, 0.0036))], 1), paints["rubber"], smooth=25)
    claws = [loft("claw", np.stack([on(line[i:i + 1] * 1.0, glass + o) + np.cross(face, way) * w + way * s for s in (-0.006, 0.006) for o, w in ((0.0050, -0.0040), (0.0125, -0.0040), (0.0125, 0.0040), (0.0050, 0.0040))]).reshape(2, 4, 3), paints["rubber"], smooth=25) for i in (1, 4, 8, 11)]
    head = at + out * 0.0150
    end = on(middle[None], glass + 0.0215)[0]
    lift = on(middle[None] * 0.45 + 0.55 * np.array([[head[0], max(head[2], 0.985)]]), 0.030)[0]
    path = curve([head, head * 0.72 + lift * 0.28 + out * 0.006, lift, end * 0.88 + lift * 0.12 + face * 0.002, end], 0.018)
    far = np.linspace(0, 1, len(path))
    wide, high = np.interp(far, [0, 0.20, 0.26, 1], [0.0095, 0.0072, 0.0046, 0.0032]), np.interp(far, [0, 0.20, 0.26, 1], [0.0062, 0.0050, 0.0026, 0.0018])
    ring = np.array(outline(-1, 1, -1, 1, 0.5, 2))
    arm = sweep("arm", path, ring[None] * np.stack([wide, high], 1)[:, None], paints["chrome"], up=face, smooth=40)
    knob = lathe("knob", [(0.0112, -0.0070), (0.0118, 0.0), (0.0112, 0.0062), (0.0080, 0.0098), (0.0, 0.0108)], head, paints["chrome"], out, 20, smooth=50)
    clip = lathe("clip", [(0.0052, -0.0075), (0.0052, 0.0040), (0.0034, 0.0056), (0.0, 0.0056)], end, paints["chrome"], face, 12)
    axle = group(f"wiper_axle_{side}", [stub])
    return [axle, group(f"wiper_{side}", [knob, arm, clip], tuple(at)), group(f"wiper_blade_{side}", [holder, rubber, *claws], tuple(at))]


def jets(metal, paints):
    """Two washer jets between the wipers."""
    at = np.array([0.2330, 0.8450, 0.0])
    at[2] = metal.top(at[0], at[1])[0]
    jet = lathe("jet", [(0.0072, -0.0040), (0.0072, 0.0016), (0.0050, 0.0026), (0.0046, 0.0070), (0.0060, 0.0086), (0.0062, 0.0120), (0.0046, 0.0146), (0.0, 0.0152)], at, paints["chrome"], metal.out(at[None])[0], 16)
    return [group("jet_r", [jet, block("nozzle", (0.0030, 0.0060, 0.0024), at + [0, -0.0052, 0.0102], paints["under"], 0)])]


# --- Mud flaps ----------------------------------------------------------------------------------------------

FLAPS = {"f": ("arch_front", 0, 0.460, 0.165, 0.515, 0.712), "b": ("arch_rear", -1, 0.500, 0.185, 0.507, 0.738)}  # lip, its end behind the wheel, top, bottom, width


def mud_flap(which, paints):
    """A sheet of black rubber behind a wheel. Its upper part lies flat against the wall of the wheel opening, from the
    lip of the wing inwards, pressed on by a strip of steel with three bolts, and two screws go through the lip. Below
    the sill it hangs free. p353 shows a front one, p364 and p131 a rear one."""
    line, end, top, low, x0, x1 = FLAPS[which]
    lip = LINES[line] if end == 0 else LINES[line][::-1]
    foot = lip[0]
    wall = lip[: int(lip[:, 2].argmax())]
    head = np.array([np.interp(top, wall[:, 2], wall[:, 1]), top])
    path = f.cornered([head, foot[1:], [foot[1] - 4 * MM, low]], [0, 0.05, 0], closed=False)
    path = f.dense(path, 0.012, sharp=60)
    way = unit(np.gradient(path, axis=0))
    out = np.stack([-way[:, 1], way[:, 0]], 1)  # square to the sheet, towards the wheel, which is ahead of it
    out *= np.sign(out[:, :1])
    left = np.r_[0, np.cumsum(np.linalg.norm(np.diff(path[::-1], axis=0), axis=1))][::-1]  # how far it still is to the lower edge
    round_ = 0.018 - np.sqrt(np.maximum(0.018**2 - np.maximum(0.018 - left, 0)**2, 0))
    rows = []
    for (y, z), (oy, oz), less in zip(path, out, round_):
        a, b = x0 + less, x1 - less
        section = [(a, 0.6), (b, 0.6), (b, 5), (b - 0.014, 5), (b - 0.015, 6.2), (b - 0.018, 6.2), (b - 0.019, 5), (a + 0.019, 5), (a + 0.018, 6.2), (a + 0.015, 6.2), (a + 0.014, 5), (a, 5)]
        rows.append([(x, y + oy * h * MM, z + oz * h * MM) for x, h in section])
    sheet = loft(f"mud_flap_{which}r", rows, paints["rubber"], smooth=25)
    # What holds it
    k = int(np.abs(path[:, 1] - (top - 0.030)).argmin())
    (y, z), (oy, oz), (wy, wz) = path[k], out[k], way[k]
    turn = np.array([(1, 0, 0), (0, oy, oz), (0, wy, wz)])
    at = np.array([0, y + oy * 6.2 * MM, z + oz * 6.2 * MM])
    a, b = x0 + 0.012, x1 - 0.012
    those = [block("strip", (b - a, 2.5 * MM, 0.022), at + [(a + b) / 2, 0, 0], paints["iron"], 0.0006, 1, turn)]
    those += [f.bolt("bolt", at + turn[1] * 1.2 * MM + [x, 0, 0], turn[1], paints["iron"], 10 * MM, 5 * MM) for x in np.linspace(a + 0.018, b - 0.018, 3)]
    for high in (foot[2] + 0.030, foot[2] + 0.085):
        k = int(np.abs(path[:, 1] - high).argmin())
        spot, o = np.array([x1 - 0.0085, *path[k]]), np.array([0, *out[k]])
        those.append(lathe("washer", [(0.0075, 0.0045), (0.0075, 0.0060), (0.0, 0.0060)], spot, paints["iron"], o, 16))
        those.append(f.bolt("screw", spot + o * 6 * MM, o, paints["iron"], 8 * MM, 3 * MM, "cross"))
    return [sheet, group(f"mud_flap_screws_{which}r", those)]


def make(metal, paints):
    pairs = [*handle(metal, paints, (-0.1020, 0.8480), True), *handle(metal, paints, (-0.9820, 0.8515), False), *vent(metal, paints), *jets(metal, paints), *mud_flap("f", paints), *mud_flap("b", paints)]
    out = [*pairs, *[f.mirrored(one) for one in pairs], *mirror(metal, paints), *aerial(metal, paints)]
    out += wiper(metal, paints, "r", (0.1257, 0.8440), 0.60, (0.5880, 0.9780), (0.2920, 1.0400))  # both parked towards the passenger
    out += wiper(metal, paints, "l", (-0.3680, 0.8170), 0.60, (0.1240, 1.0060), (-0.1720, 1.0360))
    return out
