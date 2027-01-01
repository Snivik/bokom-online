"""Steering wheel, horn ring, stalks, ignition lock and the shroud round the column.

    make(paints) -> all of them

The wheel is built round its own zero, X to the right, Z up along the wheel and Y ahead through the column, so that it
turns about Y. The laced cover is a leather sleeve over the thin rim: people put them on against the cold.
"""
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HERE, "..", "..", "blender"), HERE]
import cabin as c  # noqa: E402
import factory as f  # noqa: E402
import kit  # noqa: E402
import plates  # noqa: E402
from shapes import block, curve, group, lathe, loft, sweep, unit  # noqa: E402

MM = 0.001
RIGHT, UP, OUT = c.wheel_frame()
AXES = np.array([RIGHT, -OUT, UP])
FACES = 13  # half the number of rosettes on the cover


def on(x, ahead, up):
    """A place in the wheel's own directions, in the car. Millimetres."""
    x, ahead, up = np.broadcast_arrays(*(np.asarray(one, float) for one in (x, ahead, up)))
    return c.WHEEL["middle"] + (x[..., None] * RIGHT - ahead[..., None] * OUT + up[..., None] * UP) * MM


def torus(name, big, turns, section, paint, smooth=50):
    """A ring about Y. `section(turn)` gives the outline there: how far out from the rim's middle line, and how far ahead."""
    rows = []
    for a in np.linspace(0, 2 * np.pi, turns, endpoint=False):
        s = np.asarray(section(a), float)
        r = big + s[:, 0]
        rows.append(np.stack([r * np.cos(a), s[:, 1], r * np.sin(a)], 1) * MM)
    return loft(name, rows, paint, closed=True, smooth=smooth)


def cover(paints):
    """The laced leather. Its two edges meet in waves on the inner side, held by rosettes, and a cord runs beside them."""
    big, r = c.WHEEL["radius"] / MM, 14.2
    seam = lambda a: np.radians(212 + 9 * np.cos(2 * FACES * a))  # where the edge lies: 180 is right inside, 270 towards the driver
    ring = lambda angle, by: np.stack([(r + by) * np.cos(angle), (r + by) * np.sin(angle)], -1)

    def skin(a):  # thick all round except in the gap between the two edges
        angles = np.linspace(seam(a), seam(a) + 2 * np.pi - np.radians(18), 22)
        gap = np.linspace(angles[-1] + np.radians(2), seam(a) + 2 * np.pi - np.radians(2), 4)
        breath = 0.35 * np.sin(5 * a) + 0.25 * np.sin(11 * a + 1)  # leather is never drawn on quite evenly
        soft = np.r_[0.0, 0.8, 1.0, np.ones(len(angles) - 6), 1.0, 0.8, 0.0]
        return np.concatenate([ring(angles, soft * 1.1 + breath), ring(gap, -1.4)])
    made = [torus("sleeve", big, 208, lambda a: skin(a)[:, [0, 1]] * [1, 1], paints["skin_brown"], smooth=60)]
    place = lambda a, angle, by: np.array([(big + (r + by) * np.cos(angle)) * np.cos(a), (r + by) * np.sin(angle), (big + (r + by) * np.cos(angle)) * np.sin(a)]) * MM
    outward = lambda a, angle: np.array([np.cos(angle) * np.cos(a), np.sin(angle), np.cos(angle) * np.sin(a)])
    for k in range(2 * FACES):
        a = 2 * np.pi * k / (2 * FACES)
        angle = seam(a) + np.radians(14)
        made.append(lathe("rosette", [(3.7 * MM, -0.5 * MM), (3.7 * MM, 0.5 * MM), (3.1 * MM, 1.1 * MM), (1.8 * MM, 1.0 * MM), (1.5 * MM, 1.7 * MM), (0.02 * MM, 2.0 * MM)], place(a, angle, 1.1), paints["steel"], outward(a, angle), 10))
    many = 168
    for k in range(many):
        a0, a1 = 2 * np.pi * (k + 0.16) / many, 2 * np.pi * (k + 0.84) / many
        points = [place(a, seam(a) + np.radians(38), by) for a, by in ((a0, 0.7), ((a0 + a1) / 2, 1.6), (a1, 0.7))]
        made.append(sweep("cord", points, np.array([(-0.75, -0.4), (0.75, -0.4), (0.45, 0.45), (-0.45, 0.45)]) * MM, paints["rubber"], up=outward(a0, seam(a0) + np.radians(38))))
    return made


def spokes(paints):
    """The bar across the wheel: one moulding with a skirt below, two glossy arms to the rim, and the bright strip."""
    ahead, low = 15.0, -22.0
    made, rows = [], []
    for x in np.r_[-116, -115, -113, np.linspace(-108, 108, 25), 113, 115, 116]:
        skirt = 9 + 31 * float(np.clip((104 - abs(x)) / 40, 0, 1)) ** 0.8 * (1 - 0.12 * (1 - (x / 116) ** 2))
        end = np.sqrt(max(0.0, 1 - (np.clip(abs(x) - 111, 0, None) / 5.2) ** 2))
        line = [(9.0, 8.5), (2.0, 9.6), (0.0, 7.6), (0.0, -6.4), (1.6, -8.4), (8 + skirt * 0.10, -skirt * 0.6), (11 + skirt * 0.24, -skirt), (19 + skirt * 0.20, -skirt - 1.5), (30, -skirt + 3), (32, 4)]
        line = np.array(line)
        rows.append(np.c_[np.full(len(line), x), ahead + 16 + (line[:, 0] - 16) * (0.75 + 0.25 * end), low + line[:, 1] * (0.80 + 0.20 * end)] * MM)
    made.append(loft("bar", rows, paints["plastic"], smooth=38))
    # a bright frame with a white strip in it, as the badge of the maker has
    strip = np.array([(0.6, -4.6), (-0.9, -4.6), (-1.3, -4.1), (-1.3, 4.1), (-0.9, 4.6), (0.6, 4.6)])
    made.append(loft("strip", [np.c_[np.full(6, x), ahead + strip[:, 0], low + 0.6 + strip[:, 1]] * MM for x in (-104, 104)], paints["chrome"], smooth=30))
    inset = np.array([(0, -2.9), (-1.55, -2.9), (-1.55, 2.9), (0, 2.9)])
    made.append(loft("white", [np.c_[np.full(4, x), ahead + inset[:, 0], low + 0.6 + inset[:, 1]] * MM for x in (-102, 101)], paints["ivory"], smooth=30))
    made += word("АМБАР", 88.0, low + 0.6, ahead - 1.6, 4.2, 0.85, paints["enamel"])
    for side in (-1, 1):
        path = curve([(side * 82, ahead + 24, low - 5), (side * 118, ahead + 18, low - 5), (side * 150, 14, low - 3), (side * 172, 6, low - 1), (side * 188, 1, low)], 6)
        flat = np.array([(-8.5, -3), (-5.5, -5.4), (5.5, -5.4), (8.5, -3), (8.5, 2), (5.5, 4.4), (-5.5, 4.4), (-8.5, 2)])
        slim = np.linspace(1.25, 0.8, len(path))[:, None, None]
        made.append(sweep("arm", path * MM, flat * slim * MM, paints["enamel_black"], up=(0, -1, 0), smooth=45))
    # The soft hub behind the bar, a bell that leans away from the driver
    rows, across = [], np.linspace(-1, 1, 33)
    bell = lambda half, high, out: np.c_[across * half, np.full(33, out), low + 6 + high * np.clip(1 - np.abs(across) ** 2.0, 0, 1) ** 0.9]
    for half, high, out in ((60, 45, 52), (60.5, 48, 46), (60, 49.5, 40), (59, 49.5, 36), (57, 47.5, 32), (52, 42, 28), (40, 29, 22), (24, 11, 17)):
        rows.append(bell(half, high, ahead - 15 + out) * MM)
    made.append(loft("bell", rows, paints["skin_black"], smooth=60))
    made.append(lathe("hub", [(0.02, 30), (34, 30), (42, 36), (44, 44), (40, 56), (0.02, 56)] * np.array([MM, MM]), (0, 0, low * MM), paints["plastic"], (0, 1, 0), 40))
    return made


def word(text, middle, z, y, high, thick, paint):
    """Small letters lying on a strip, in millimetres. `middle` is where the word's middle is."""
    tall = high - thick
    signs = {**plates.SIGNS, "Б": (0.60, [[(0.56, 0), (0, 0), (0, 1)], [(0, 0.44)] + plates.arc(0.33, 0.72, 0.26, 0.28, 270, 450) + [(0, 1.0)]])}
    x = middle - (sum(signs[one][0] * tall for one in text) + 0.32 * high * (len(text) - 1)) / 2
    out = []
    for one in text:
        for line in signs[one][1]:
            path = np.array([(x + px * tall, y, z + high / 2 - thick / 2 - py * tall) for px, py in line]) * MM
            out.append(sweep("letter", path, np.array([(-thick / 2, -0.1), (thick / 2, -0.1), (thick / 2, 0.12), (-thick / 2, 0.12)]) * MM, paint, up=(0, -1, 0)))
        x += signs[one][0] * tall + 0.32 * high
    return out


def horn(paints):
    r = c.WHEEL["ring"] / MM
    turn = np.linspace(0, 2 * np.pi, 14, endpoint=False)
    made = [torus("ring", r, 120, lambda a: np.c_[3.6 * np.cos(turn), 18 + 3.6 * np.sin(turn)], paints["chrome"], smooth=80)]
    for side in (-1, 1):  # it is held by a small foot at each end of the bar
        made.append(block("foot", (12 * MM, 7 * MM, 13 * MM), np.array([side * 118, 21, -22]) * MM, paints["plastic"], 2 * MM))
    return group("horn_ring", made)


def shroud(paints):
    """Two plastic shells round the column, with a hood towards the wheel."""
    made, rows = [], []
    turn = np.linspace(-np.pi / 2, 1.5 * np.pi, 40, endpoint=False)
    power = lambda v, n: np.sign(v) * np.abs(v) ** n
    for ahead, half, top, low in ((56, 44, 26, 36), (54, 47.5, 29, 39), (58, 49, 30.5, 40.5), (92, 50, 31, 45), (150, 50, 30, 48), (220, 48, 22, 48), (300, 46, 13, 48)):
        ca, sa = np.cos(turn), np.sin(turn)
        x = half * power(ca, 0.62)
        z = np.where(sa > 0, top * power(sa, 0.72), low * power(sa, 0.5))
        rows.append(on(x, ahead, z - 6))
    made.append(loft("shell", rows, paints["skin_black"], smooth=50))
    made.append(loft("joint", [on(side * np.array([45, 52, 52, 45]), a, np.array([-7, -7, -5.6, -5.6])) for side in (1,) for a in (60, 296)], paints["rubber"], smooth=None))
    made.append(loft("joint", [on(-np.array([45, 51.6, 51.6, 45]), a, np.array([-7, -7, -5.6, -5.6])) for a in (60, 296)], paints["rubber"], smooth=None))
    down = np.linspace(290, 640, 3)
    made.append(loft("tube", [on(21 * np.cos(turn), a, 21 * np.sin(turn) - 8) for a in down], paints["enamel_black"], smooth=60))
    return group("column", made)


def stalk(name, side, ahead, rise, bend, paints):
    """A lever of the column: steel in a plastic sleeve with a flat grip. It turns about its own Y, up and down."""
    long = 168
    path = curve([(0, 0, 0), (36, 0, bend * 0.1), (96, -5, bend * 0.55), (long, -12, bend)], 8)
    t = np.linspace(0, 1, len(path))
    wide = np.interp(t, [0, 0.55, 0.70, 0.94, 1], [3.6, 3.3, 6.4, 6.8, 5.2])
    thick = np.interp(t, [0, 0.55, 0.70, 0.94, 1], [3.6, 3.3, 3.0, 2.8, 1.8])
    turn = np.linspace(0, 2 * np.pi, 14, endpoint=False)
    rows = path[:, None] + np.stack([0 * turn * t[:, None], thick[:, None] * np.sin(turn), wide[:, None] * np.cos(turn)], -1)
    rows[..., 0] *= side
    made = [loft("lever", rows * MM, paints["plastic"], smooth=60)]
    made.append(lathe("collar", np.array([(7.5, -4), (7.5, 5), (6.0, 8), (0.02, 8)]) * MM, np.array([side * 2, 0, 0]) * MM, paints["plastic"], (side, 0, 0), 20))
    lean = np.radians(rise)
    x, up = np.array([np.cos(lean), 0, side * np.sin(lean)]), np.array([-side * np.sin(lean), 0, np.cos(lean)])
    own = np.array([x @ AXES, AXES[1], up @ AXES])
    return c.placed(group(name, made), on(side * 49, ahead, -3), own)


def ignition(paints):
    """The lock left of the column, and in it the key, which turns, with a ring and a leather tag that hang down."""
    at = np.array([-0.3560, 0.598, 0.7590])
    way = unit(np.array([-0.30, -0.90, 0.28]))
    made = [lathe("lock", np.array([(17, -46), (17, -6), (15.5, -2), (12.5, 0), (12.5, 2.6), (11.0, 3.6), (8.0, 3.6), (7.4, 2.4), (0.02, 2.4)]) * MM, at, paints["plastic"], way, 32)]
    made.append(lathe("rim", np.array([(12.9, 0.4), (12.9, 3.0), (11.4, 4.0), (9.8, 4.0), (9.8, 1.0)]) * MM, at, paints["chrome"], way, 32))
    side = unit(np.cross(way, (0, 0, 1)))
    up = np.cross(side, way)
    lock = group("ignition_lock", made)
    outline = f.cornered(np.array([(-10.5, 13), (10.5, 13), (11.5, 24), (6, 33), (-6, 33), (-11.5, 24)]), [2, 2, 5, 4, 4, 5], step=1.2)
    key = [kit.plate("bow", [outline.tolist(), [(2.4 * np.cos(a), 28 + 2.4 * np.sin(a)) for a in np.linspace(0, 2 * np.pi, 14, endpoint=False)]], paints["steel"], 1.0, 0.2)]
    made = key[0]  # it was drawn lying on the ground: X stays, up becomes out of the lock
    made.data.transform(kit.Matrix([[1, 0, 0, 0], [0, 0, 1, -0.0005], [0, 1, 0, 0], [0, 0, 0, 1]]))
    made.data.flip_normals()
    blade = block("blade", (7 * MM, 1.8 * MM, 16 * MM), (0, 0, 7 * MM), paints["steel"], 0.3 * MM)
    key = group("ignition", [made, blade])
    # its own Y has to run along the lock, because it turns about that
    key.data.transform(kit.Matrix([[1, 0, 0, 0], [0, 0, -1, 0], [0, 1, 0, 0], [0, 0, 0, 1]]))
    c.placed(key, at + way * 2.4 * MM, np.array([-side, -way, up]))
    ring_at = at + way * 33 * MM + np.array([0, 0, -9 * MM])
    a = np.linspace(0, 2 * np.pi, 28, endpoint=False)
    ring = sweep("ring", ring_at + 11 * MM * (np.cos(a)[:, None] * way + np.sin(a)[:, None] * np.array([0, 0, 1])), np.array([(np.cos(b), np.sin(b)) for b in np.linspace(0, 2 * np.pi, 6, endpoint=False)]) * 0.7 * MM, paints["steel"], up=side, closed=True, smooth=80)
    tag = f.cornered(np.array([(-9, 0), (9, 0), (12, 34), (0, 46), (-12, 34)]), [5, 5, 6, 8, 6], step=2) * MM
    face = unit(np.array([0.35, -0.94, 0]))
    along = np.cross((0, 0, 1), face)
    flat = lambda by: ring_at + np.array([0, 0, -10 * MM]) + along * tag[:, :1] - np.array([0, 0, 1]) * tag[:, 1:] + face * by * MM
    tag = loft("tag", [flat(-1.1), flat(-0.7) * 1.0, flat(0.7), flat(1.1)], paints["skin_brown"], smooth=40)
    return [lock, key, group("key_tag", [ring, tag])]


def make(paints):
    wheel = c.placed(group("steering", [*cover(paints), *spokes(paints)]), c.WHEEL["middle"], AXES)
    ring = c.placed(horn(paints), c.WHEEL["middle"], AXES)
    return [wheel, ring, shroud(paints), stalk("stalk_turn", -1, 66, 24, 18, paints), stalk("stalk_lamps", -1, 84, -14, -8, paints), stalk("stalk_wiper", 1, 70, 16, 14, paints), *ignition(paints)]
