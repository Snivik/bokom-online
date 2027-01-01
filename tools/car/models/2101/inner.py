"""The dark metal behind the painted one: floor, inner wheel arches, the frame behind the grille, and the trays under the
slots of the bonnet and behind the fuel flap. It holds the rest together, and nobody looks through the car.

    make(metal, paints) -> its parts. `metal` is a surfaces.Metal.

What hangs below the floor is in below.py.
"""
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HERE, "..", "..", "blender"), HERE]
import cabin  # noqa: E402
import factory as f  # noqa: E402
from shapes import block, group, loft, unit  # noqa: E402

MM = 0.001
AHEAD, UP, OUT = np.eye(3)[1], np.eye(3)[2], np.eye(3)[0]

# How far in the walls beside the engine and beside the boot stand. In front the wheel needs room to steer.
WALL = {"arch_front": 0.430, "arch_rear": 0.500}
FRAME = 1.5795  # y of the plate behind the grille, against the back of the quilt
# The floor from the tail to the nose: y and height. Between the arches it climbs over the rear axle, whose casing
# stands 19 mm below it with the car as low as the owner wants it. The rear seat begins at 490.
STEPS = [(-2.110, 0.424), (-1.460, 0.424), (-1.340, 0.450), (-1.030, 0.450), (-0.800, 0.312), (0.840, 0.264), (1.590, 0.300)]


def floor_z(y, half=0.05):
    """Straight stretches with an even bend between them, a hand's width long, or no press could make it."""
    y0, z0 = np.array([(-9.0, STEPS[0][1]), *STEPS, (9.0, STEPS[-1][1])]).T
    slope = np.diff(z0) / np.diff(y0)
    area = np.r_[0, np.cumsum((z0[1:] + z0[:-1]) / 2 * np.diff(y0))]

    def below(at):  # the area under the straight stretches up to here
        k = np.clip(np.searchsorted(y0, at) - 1, 0, len(slope) - 1)
        far = at - y0[k]
        return area[k] + z0[k] * far + slope[k] * far**2 / 2
    y = np.asarray(y, float)
    return (below(y + half) - below(y - half)) / (2 * half)


def tunnel_sides(y):
    """How far from the middle the top of the tunnel ends, and how far its foot."""
    at = [-0.7, -0.2, 0.40, 0.566, 0.80]
    return np.interp(y, at, [0.050, 0.050, 0.062, 0.080, 0.105]), np.interp(y, at, [0.120, 0.120, 0.150, 0.190, 0.250])


def tunnel_z(x, y):
    """How far the floor rises over gearbox and shaft: 10 mm under the mat of lining.py, which has the same bends. It ends
    before the engine, where the plate that guards the sump begins."""
    eased = lambda t: (lambda k: k * k * (3 - 2 * k))(np.clip(t, 0, 1))
    crest, foot = tunnel_sides(y)
    high = np.maximum(cabin.tunnel(y) - 10 * MM - floor_z(y), 0) * eased((y + 1.06) / 0.20) * (1 - eased((y - 0.765) / 0.065))
    return high * (1 - eased((np.abs(x) - crest) / (foot - crest)))


def floor(metal, paint):
    surface = lambda p: floor_z(p[..., 1]) + tunnel_z(p[..., 0], p[..., 1]) - p[..., 2]  # it is seen from below
    front, rear = WALL["arch_front"], WALL["arch_rear"]
    half = [(front, 1.575), (front, 0.842), (0.698, 0.842), (0.698, -0.862), (rear, -0.862), (rear, -1.558), (0.686, -1.558)]
    half = np.array([(x, y, 0.3) for x, y in half])
    # It ends 8 mm before the tail, which is not straight. The folded edge of the tail lies on it.
    end = f.onto(metal.outside, [(x, -2.10, STEPS[0][1]) for x in np.linspace(0.63, 0, 12)], -AHEAD) + [0, 8 * MM, 0]
    half = np.concatenate([half, end])
    outline = np.concatenate([half, half[::-1][1:] * [-1, 1, 1]])
    outline = f.onto(surface, f.dense(outline, 0.02, closed=True), UP)
    along = np.arange(-1.05, 0.83, 0.02)  # points along the bends of the tunnel, or its edges come out ragged
    crest, foot = tunnel_sides(along)
    rows = [np.c_[side * (crest + (foot - crest) * share), along, np.zeros(len(along))] for side in (-1, 1) for share in (0.0, 0.2, 0.4, 0.6, 0.8, 1.0)]
    return f.press("floor", surface, -UP, outline, paint, rows=rows, cell=0.12, hem=0.010, fine=16 * MM, turn=26.0, even=True)


def arch(metal, name, called, paint):
    """A deep-drawn bowl over the wheel. Its wall runs straight in from the lip of the wing, so the mud flap lies flat on
    it, and turns round into an upright side."""
    line = metal.lines[name]
    line = line[::-1] if line[0, 1] > line[-1, 1] else line
    flat = f.dense(line[:, 1:], 0.02, sharp=60)
    way = unit(np.gradient(flat, axis=0))
    out = np.stack([-way[:, 1], way[:, 0]], 1)
    middle = np.array([1.212 if name == "arch_front" else -1.212, 0.40])
    out *= np.sign(np.sum(out * (flat - middle), 1))[:, None]
    x = np.interp(flat[:, 0], line[:, 1], line[:, 0])
    wall, r, rows = WALL[name], 0.045, []
    # At the nose the lip turns under the front panel, and its fold with it: there the bowl keeps further behind, or it cuts through the fold.
    near = np.clip((flat[:, :1] - 1.540) / 0.040, 0, 1)
    room = 1.2 + 2 * near * near * (3 - 2 * near) * (name == "arch_front")
    for by in np.linspace(0, 1, 5):  # from the lip in to where the bend begins
        p = flat + out * room * MM
        rows.append(np.c_[(x - 3 * MM) * (1 - by) + (wall + r) * by, p])
    for angle in np.radians([18, 36, 54, 72, 90]):
        p = flat + out * (room * MM - r * (1 - np.cos(angle)))
        rows.append(np.c_[0 * x + wall + r * (1 - np.sin(angle)), p])
    last = rows[-1][:, 1:]
    for by in (0.55, 0.15):  # the upright side, down to a line above the floor
        low = np.c_[last[:, 0], np.minimum(last[:, 1], floor_z(last[:, 0]) - 3 * MM)]
        rows.append(np.c_[0 * x + wall, low + (last - low) * by])
    return loft(called, rows, paint, around=False, look=(1, 0, 0), smooth=50)


def front_frame(metal, paint):
    """A shallow tray, open to the front. Its rim is welded to the back of the front panel."""
    corners = lambda by: f.cornered([(0.476 - by, 0.312 + by), (0.476 - by, 0.752 - by), (-0.476 + by, 0.752 - by), (-0.476 + by, 0.312 + by)], 0.02)
    rim, foot = corners(0), corners(4 * MM)
    front = np.array([f.onto(metal.outside, np.array([[abs(a), 1.70, b]]), AHEAD)[0, 1] for a, b in rim[::1]]) if len(rim) < 400 else None
    edge = np.minimum(front - 12 * MM, 1.655)
    rows = [np.c_[rim[:, 0], edge, rim[:, 1]], np.c_[foot[:, 0], 0 * edge + FRAME, foot[:, 1]]]
    for by in (0.6, 0.2):
        rows.append(np.c_[foot[:, 0] * by, 0 * edge + FRAME, 0.532 + (foot[:, 1] - 0.532) * by])
    rows.append(np.c_[0 * foot[:, 0], 0 * edge + FRAME, 0 * foot[:, 1] + 0.532])
    return loft("front_frame", rows, paint, caps=False, look=(0, 1, 0), smooth=40)


def behind(metal, name, outline, way, deep, paint):
    """A flat piece that lies `deep` behind the painted metal."""
    way = np.asarray(way, float)
    surface = lambda p: metal.outside(p + unit(way) * deep)
    return f.press(name, surface, way, f.lay(surface, outline, way, 0.01, closed=True), paint, hem=0.004, cell=0.05)


def hinges(metal, paint):
    """Plain blocks where the doors and the lid hang. One sees no more of them than something dark in the gap."""
    made = []
    for name, gap, heights in (("hinge_door_fr", "gap_door_front", (0.50, 0.79)), ("hinge_door_br", "gap_door_middle", (0.50, 0.79))):
        line = metal.lines[gap]
        line = line[np.argsort(line[:, 2])]
        both = []
        for z in heights:
            y = float(np.interp(z, line[:, 2], line[:, 1]))
            x = f.onto(metal.outside, [(0.9, y - 0.015, z)], OUT)[0, 0]
            # From the folded edge of the door in to the frame, which lies 30 mm deep.
            both.append(block("hinge", (0.022, 0.026, 0.060), (x - 0.021, y - 0.014, z), paint, 0.002))
        made.append(group(name, both))
    made += [f.mirrored(one) for one in made]
    if "boot_front" not in metal.lines:
        return made
    line = metal.lines["boot_front"]
    line = line[np.argsort(line[:, 0])]
    both = []
    for x in (0.43, -0.43):
        y = float(np.interp(abs(x), line[:, 0], line[:, 1]))
        z = f.onto(metal.outside, [(abs(x), y, 1.05)], UP)[0, 2]
        both.append(block("hinge", (0.040, 0.034, 0.008), (x, y, z - 0.012), paint, 0.002))
    return [*made, group("hinge_boot", both)]


def bulkhead(paint):
    """Behind the rear seat. Without it one sees through the gap below the lid right under the car."""
    y = -1.330
    low = float(floor_z(y)) - 0.5 * MM
    line = f.cornered([(0.625, low), (0.625, 0.925), (-0.625, 0.925), (-0.625, low)], 0.03)
    return [loft("bulkhead", [np.c_[line[:, 0], 0 * line[:, 0] + at, line[:, 1]] for at in (y, y + 1.2 * MM)], paint, smooth=40)]


def make(metal, paints):
    dark = paints["under"]
    tray = np.array([(0.045, 0.890, 0.95), (0.283, 0.890, 0.95), (0.283, 1.000, 0.95), (0.045, 1.000, 0.95)])
    pairs = [arch(metal, "arch_front", "arch_fr", dark), arch(metal, "arch_rear", "arch_br", dark), behind(metal, "bonnet_slots_r", tray, (0, 0, 1), 12.5 * MM, dark)]
    flap = metal.lines["flap"]
    middle = flap.mean(0)
    dish = middle + (flap - middle) * 1.16
    return [floor(metal, dark), *bulkhead(dark), front_frame(metal, dark), *pairs, *[f.mirrored(one) for one in pairs], behind(metal, "flap_tray", dish, (1, 0, 0), 8.2 * MM, dark), *hinges(metal, dark)]
