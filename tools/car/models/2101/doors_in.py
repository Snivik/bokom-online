"""The doors from inside: painted inner sheet, trim with its flutes and bright strips, winder, handle and pull.

    make(paints) -> all of them. The right ones are built, the left ones are their mirror image.
"""
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HERE, "..", "..", "blender"), HERE]
import cabin as c  # noqa: E402
import factory as f  # noqa: E402
import kit  # noqa: E402
from shapes import block, curve, group, lathe, loft, sweep  # noqa: E402

MM = 0.001
SHEET, CARD = 0.7085, 0.7000  # x of the painted inner sheet, and of the trim's face
STRIPS = [(0.575, 0.602), (0.700, 0.722)]  # z of the two bright strips
ARCH = (-1.212, 0.400, 0.372)  # the wheel arch that the rear trim keeps clear of: y, z, radius
LINES = c.CAR.lines()


def sheet(name, front, rear, paint):
    """The inner sheet of a door, from its gaps to the window, 14 mm inside its edge and folded towards the outer one."""
    front = np.asarray(front, float)
    if np.linalg.norm(front[0] - rear[0]) < np.linalg.norm(front[-1] - rear[0]):  # it has to end where the other one begins
        front = front[::-1]
    line = np.concatenate([front, rear])[:, 1:]
    line = line[line[:, 1] < 0.9465]
    around = np.c_[np.full(len(line), SHEET), line]
    around = f.dense(around, 0.012, closed=True, sharp=30)
    surface = lambda p: SHEET - p[..., 0] - 0.10 * np.maximum(p[..., 2] - 0.905, 0) ** 1.2
    around = f.onto(surface, around, (-1, 0, 0))
    edge = around
    around = f.aside(surface, around, inward(around) * 9 * MM, closed=True)
    near = np.linalg.norm(around[:, None] - edge[None], axis=2).min(1)
    around = around[near > 8.7 * MM]  # in a corner the moved line would cross itself
    return f.press(name, surface, (-1, 0, 0), around, paint, cell=0.10, hem=0.016, lip=2 * MM)


def within(y):
    """x of the inner sheet's upper edge. Towards the tail the cabin gets narrower, and it with it."""
    return np.minimum(SHEET, c.CAR.cabin(y, c.CAR.window_z(y) + 0.005) - 0.0195)


def sill(name, y0, y1, paints):
    """Under the window the inner sheet turns over to the glass, where a rubber lip wipes it."""
    y = np.linspace(y0, y1, 14)
    top, near = c.CAR.window_z(y), within(y)
    edge = [(0.0000, -0.026), (-0.0004, -0.014), (0.0008, -0.0050), (0.0045, 0.0005), (0.0130, 0.0020)]
    lip = [(0.0085, -0.004), (0.0085, 0.0045), (0.0105, 0.0070), (0.0150, 0.0070), (0.0165, 0.0), (0.0150, -0.006)]
    made = [loft("edge", [[(x0 + x, one, z + high) for x, high in edge] for one, z, x0 in zip(y, top, near)], paints["red"], around=False, look=(-1, 0, 1), smooth=50)]
    made.append(loft("lip", [[(x0 + x, one, z + high) for x, high in lip] for one, z, x0 in zip(y, top, near)], paints["rubber"], smooth=50))
    return group(name, made)


def inward(line):
    """Which hand of the line is its inner side, when one looks from inside the car."""
    y, z = line[:, 1], line[:, 2]
    area = np.sum(y * np.roll(z, -1) - np.roll(y, -1) * z)
    return -1 if area < 0 else 1


def card(name, z_ends, y_front, y_rear, paints, pitch=0.052):
    """The trim: hardboard under leatherette. Above it is fluted, in the middle plain, below it has welded lines."""
    low, high = z_ends
    a, b = STRIPS
    made = []

    def piece(z0, z1, upright, across, soft=0.0022):
        """`upright` are seams that run up and down, given as y, `across` seams that run along the car, given as z."""
        z = sorted({z0, z1, z0 + 2 * MM, z0 + 9 * MM, z1 - 2 * MM, z1 - 9 * MM, *[one + by * MM for one in across for by in (-6, -2.5, 0, 2.5, 6)], *np.linspace(z0, z1, max(3, int((z1 - z0) / 0.03)))})
        z = [one for one in z if z0 <= one <= z1]
        rows = []
        for one in z:
            y0, y1 = y_rear(one), y_front(one)
            # every row has all seams: one that lies outside is pressed together at the end
            all_ = np.clip(np.sort(upright), y0 + 0.004, y1 - 0.004) if len(upright) else np.array([])
            stops = np.r_[y0, y0 + 0.003, all_, y1 - 0.003, y1] if len(upright) else np.r_[y0, y0 + 0.003, np.linspace(y0 + 0.02, y1 - 0.02, 13), y1 - 0.003, y1]
            full = min(1.0, (one - z0) / 0.009, (z1 - one) / 0.009)  # towards strip and edge the padding runs out
            y, x = [], []
            for k in range(len(stops) - 1):
                wide = stops[k + 1] - stops[k]
                shares = [0, 0.045, 0.5, 0.955] if len(upright) and 0 < k < len(stops) - 2 else [0]
                for s in shares:
                    y.append(stops[k] + wide * s)
                    x.append(full * soft * (1.6 if s == 0 else 0.25 if s in (0.045, 0.955) else -1.0) if len(shares) > 1 else 0)
            y.append(stops[-1])
            x.append(0)
            y, x = np.array(y), np.array(x)
            seam = sum((0.0028 * np.clip(1 - abs(one - k) / 0.005, 0, 1) for k in across), 0.0)
            edge = np.clip(1 - np.minimum(y - y0, y1 - y) / 0.003, 0, 1) * 0.004
            rows.append(np.c_[CARD + x + seam + edge, y, np.full(len(y), one)])
        made.append(loft("field", rows, paints["skin_tan"], around=False, look=(-1, 0, 0), smooth=40))
    y0, y1 = min(y_rear(one) for one in np.linspace(low, high, 20)), max(y_front(one) for one in np.linspace(low, high, 20))
    middle = (y0 + y1) / 2
    flutes = middle + (np.arange(40) - 19.5) * pitch
    piece(b[1] - 0.003, high, flutes[(flutes > y0 + 0.02) & (flutes < y1 - 0.02)], [])
    piece(a[1] - 0.003, b[0] + 0.003, [], [])
    piece(low, a[0] + 0.003, [], [low + 0.022, low + 0.062, low + 0.080, a[0] - 0.048, a[0] - 0.030])
    # Where it ends it is folded round the board
    z = np.linspace(low, high, 40)
    line = np.concatenate([np.c_[y_front(z), z][::-1], np.c_[y_rear(z), z]])
    made.append(loft("fold", [np.c_[np.full(len(line), x), line] for x in (CARD + 0.004, SHEET + 0.001)], paints["skin_tan"], look=(-1, 0, 0), caps=False, smooth=30))
    for z0, z1 in STRIPS:  # two bright edges with a dark band between them
        h, m = z1 - z0, (z0 + z1) / 2
        y = np.linspace(y_rear(m) + 0.005, y_front(m) - 0.012, 12)
        s = [(1, 0), (-1.6, 0), (-3.4, 0.10), (-3.4, 0.24), (-2.2, 0.30), (-2.2, 0.70), (-3.4, 0.76), (-3.4, 0.90), (-1.6, 1), (1, 1)]
        made.append(loft("strip", [[(CARD + x * MM, one, z0 + h * share) for x, share in s] for one in y], paints["chrome"], smooth=35))
        made.append(loft("band", [[(CARD + x * MM, one, z0 + h * share) for x, share in ((-1.8, 0.27), (-2.7, 0.29), (-2.7, 0.71), (-1.8, 0.73))] for one in y[[0, -1]] + [0.002, -0.002]], paints["plastic"], smooth=30))
    return group(name, made)


def winder(name, hub, angle, paints):
    """The crank of the window: a chromed cone, a flat arm and a black knob. It turns about its own Y, out of the door."""
    made = [lathe("cone", np.array([(23, 0), (23, 4), (21.5, 6), (21, 9), (19, 11), (17.5, 20), (10.5, 29), (6, 31), (0.02, 31.5)]) * MM, (0, 0, 0), paints["chrome"], (0, -1, 0), 40)]
    long = 88
    path = curve([(0, -22, 8), (0, -27, 20), (0, -33, 48), (0, -35, long)], 6) * MM
    t = np.linspace(0, 1, len(path))[:, None, None]
    s = np.array([(-7.5, -2), (-5, -3.4), (5, -3.4), (7.5, -2), (7.5, 1.5), (-7.5, 1.5)]) * (1.25 - 0.55 * t) * MM
    made.append(sweep("arm", path, s, paints["chrome"], up=(0, -1, 0), smooth=45))
    made.append(lathe("boss", np.array([(7.5, 29), (7.5, 39), (5, 41), (0.02, 41)]) * MM, np.array([0, 0, long]) * MM, paints["chrome"], (0, -1, 0), 20))
    made.append(lathe("knob", np.array([(7, 40), (8.2, 42), (9.2, 52), (11.6, 70), (11.8, 74), (10.5, 76.5), (0.02, 77)]) * MM, np.array([0, 0, long]) * MM, paints["plastic"], (0, -1, 0), 24))
    one = group(name, made)
    a = np.radians(angle)
    # its -Y looks into the car, which is -X on the right side; its Z leans by `angle` towards the nose
    return c.placed(one, hub, np.array([(0, -np.cos(a), np.sin(a)), (1, 0, 0), (0, np.sin(a), np.cos(a))]))


def handle(name, at, paints):
    """The lever that opens the door, on a round foot. It turns about its own Y too."""
    made = [lathe("foot", np.array([(20, 0), (20, 3), (18, 5), (13, 13), (9, 21), (0.02, 22)]) * MM, (0, 0, 0), paints["chrome"], (0, -1, 0), 36)]
    path = curve([(0, -14, 0), (-12, -20, 4), (-36, -26, 10), (-62, -27, 13), (-78, -25, 13)], 6) * MM  # towards the nose
    t = np.linspace(0, 1, len(path))[:, None, None]
    s = np.array([(-6, -1.5), (-4, -3), (4, -3), (6, -1.5), (6, 1.5), (4, 3), (-4, 3), (-6, 1.5)]) * (0.8 + 0.5 * np.sin(np.pi * t**0.7)) * MM
    made.append(sweep("lever", path, s, paints["enamel_black"], up=(0, -1, 0), smooth=50))
    return c.placed(group(name, made), at, np.array([(0, -1, 0), (1, 0, 0), (0, 0, 1)]))


def pull(name, y0, y1, z, paints):
    """A black bar to pull the door shut, thick enough to rest an arm on."""
    line = curve([(CARD, y0, z - 0.004), (CARD - 0.020, y0 + 0.010, z - 0.002), (CARD - 0.044, y0 + 0.034, z), (CARD - 0.050, (y0 + y1) / 2, z + 0.002), (CARD - 0.044, y1 - 0.034, z), (CARD - 0.020, y1 - 0.010, z - 0.002), (CARD, y1, z - 0.004)], 0.008)
    a = np.linspace(0, 2 * np.pi, 16, endpoint=False)
    oval = np.c_[np.sign(np.cos(a)) * np.abs(np.cos(a)) ** 0.7 * 9, np.sign(np.sin(a)) * np.abs(np.sin(a)) ** 0.7 * 14] * MM
    made = [sweep("bar", line, oval, paints["plastic"], up=(0, 0, 1), smooth=60)]
    for y in (y0 + 0.004, y1 - 0.004):
        made.append(block("plate", (0.006, 0.040, 0.036), (CARD - 0.002, y, z - 0.004), paints["plastic"], 0.0025))
    return group(name, made)


def pin(name, at, paints):
    """The small knob on the window's edge that locks the door."""
    return lathe(name, np.array([(4.2, -14), (4.2, 0), (2.6, 3), (3.0, 12), (4.4, 17), (4.2, 20), (2.4, 22), (0.02, 22.4)]) * MM, at, paints["plastic"], (0, 0, 1), 16)


def make(paints):
    side = np.interp
    front_front = lambda z: side(z, [0.40, 0.42, 0.46, 0.70, 0.88], [0.520, 0.555, 0.578, 0.596, 0.604])
    front_rear = lambda z: side(z, [0.40, 0.42, 0.45, 0.88], [-0.165, -0.187, -0.195, -0.197])
    rear_front = lambda z: side(z, [0.41, 0.43, 0.46, 0.88], [-0.318, -0.298, -0.290, -0.288])
    y, z, r = ARCH
    behind = lambda one: y + np.sqrt(np.maximum(r**2 - np.minimum(np.abs(np.asarray(one, float) - z), r - 1e-4)**2, 0))
    rear_rear = lambda one: np.maximum(behind(one), side(one, [0.70, 0.86, 0.885], [-1.045, -1.060, -1.048]))
    right = [sheet("door_in_fr", LINES["gap_door_front"], ordered(LINES["gap_door_middle"]), paints["red"]),
             sheet("door_in_br", LINES["gap_door_rear"], ordered(LINES["gap_door_middle"]), paints["red"]),
             card("trim_fr", (0.400, 0.879), front_front, front_rear, paints), card("trim_br", (0.410, 0.882), rear_front, rear_rear, paints),
             sill("sill_in_fr", -0.212, 0.600, paints), sill("sill_in_br", -1.070, -0.246, paints),
             pull("pull_fr", -0.075, 0.180, 0.672, paints), pull("pull_br", -0.800, -0.560, 0.672, paints),
             pin("pin_fr", (0.7110, -0.150, 0.950), paints), pin("pin_br", (0.7090, -0.330, 0.952), paints)]
    made = [*right, *[f.mirrored(one) for one in right]]
    for end, way in (("r", 1), ("l", -1)):
        for name, hub, angle in ((f"winder_f{end}", (0.6995, 0.512, 0.752), 24), (f"winder_b{end}", (0.6995, -0.420, 0.752), -30)):
            one = winder(name, hub, angle, paints)
            made.append(one if way > 0 else other_side(one))
        for name, at in ((f"handle_in_f{end}", (0.6995, 0.395, 0.640)), (f"handle_in_b{end}", (0.6995, -0.480, 0.640))):
            one = handle(name, at, paints)
            made.append(one if way > 0 else other_side(one))
    return made


def ordered(line):
    """The gap between the doors, from below to above."""
    line = np.asarray(line, float)
    return line if line[0, 2] < line[-1, 2] else line[::-1]


def other_side(made):
    """Mirror a part that turns, and keep its own axes a right-handed set."""
    m = np.array(made.matrix_world)
    axes, at = m[:3, :3].T * [-1, 1, 1], m[:3, 3] * [-1, 1, 1]
    axes[0] = -axes[0]  # mirroring turned the set round, so its own X is mirrored too
    made.data.transform(kit.Matrix.Diagonal((-1, 1, 1, 1)))
    made.data.flip_normals()
    return c.placed(made, at, axes)
