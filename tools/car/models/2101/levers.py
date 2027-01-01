"""What stands on the floor: gear lever with its bellows and the rose in resin, handbrake, and three pedals.

    make(paints) -> all of them. Each lever is an object that turns about its own Y axis.
"""
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HERE, "..", "..", "blender"), HERE]
import cabin as c  # noqa: E402
import factory as f  # noqa: E402
import kit  # noqa: E402
from shapes import block, curve, group, lathe, loft, sweep, unit  # noqa: E402

MM = 0.001
AROUND = np.linspace(0, 2 * np.pi, 20, endpoint=False)
ROUND = np.stack([np.cos(AROUND), np.sin(AROUND)], 1)

def rose(at, size, paints, way=(0, -0.55, 0.84)):
    """A small rose of bent petals, as it was cast into resin and sold at every market."""
    way = unit(np.asarray(way, float))
    one = unit(np.cross(way, (0, 0, 1)))
    two = np.cross(way, one)
    made = []
    for ring, many, open_, long in ((0, 3, 0.10, 0.62), (1, 4, 0.34, 0.74), (2, 5, 0.70, 0.86), (3, 6, 1.05, 0.95)):
        for k in range(many):
            a = 2 * np.pi * (k / many) + ring * 0.7
            rows = []
            for t in np.linspace(0, 1, 5):  # from the foot of the petal to its edge
                far = size * long * (np.sin(open_) * t + 0.10 * ring * t)
                high = size * (0.95 * np.cos(open_) * t - 0.10 * ring * t * t)
                half = 0.75 * np.sqrt(np.clip(t * 1.15 - 0.6 * t**3, 0, None))
                curl = 0.10 * size * t**4 * ring / 2
                rows.append([at + way * (high - curl * (1 + abs(s))) + (one * np.cos(a + s * half * 1.2) + two * np.sin(a + s * half * 1.2)) * (far + 0.10 * size + curl) for s in np.linspace(-1, 1, 5)])
            made.append(loft("petal", rows, paints["rose"], around=False, look=way, smooth=60))
    for k in range(3):
        a = 2 * np.pi * k / 3 + 0.4
        out = one * np.cos(a) + two * np.sin(a)
        side = np.cross(way, out)
        rows = [at - way * size * 0.18 + out * size * t * 1.25 + way * size * 0.22 * t + side * s * size * 0.30 * np.sin(np.pi * (0.12 + 0.85 * t)) for t in np.linspace(0, 1, 5) for s in (-1, 0, 1)]
        made.append(loft("leaf", np.array(rows).reshape(5, 3, 3), paints["leaf"], around=False, look=way, smooth=60))
    for one_ in made:  # seen from both sides
        kit.change(one_, "SOLIDIFY", thickness=0.0005, offset=0)
        kit.settle(one_)
    return made

def shifter(paints):
    """The lever turns about the ball under the bellows: its own X points to the right, its own Z runs along the lever."""
    foot, knob = c.GEAR["foot"], c.GEAR["knob"]
    ball = foot + [0, 0, 0.018]
    z = unit(knob - ball)
    x = unit(np.cross((0, 1, 0), z))
    y = np.cross(z, x)
    long = np.linalg.norm(knob - ball) / MM
    line = np.array([(7.0, 20), (7.0, 95), (6.0, 120), (5.2, 160), (5.0, long - 24)])
    made = [lathe("rod", line * MM, (0, 0, 0), paints["enamel_black"], (0, 0, 1), 20)]
    made.append(lathe("collar", np.array([(8.0, long - 40), (9.6, long - 37), (10.4, long - 24), (10.4, long - 21), (8, long - 20)]) * MM, (0, 0, 0), paints["chrome"], (0, 0, 1), 28))
    # The knob: a clear drop with a flat face to the driver, and a rose in it
    r = 23.0

    drop = [(r * np.sin(a) ** 0.95 * (1 - 0.10 * np.cos(a)), long - r * 0.96 * np.cos(a) * (1.06 if np.cos(a) > 0 else 1.0)) for a in np.linspace(np.pi - 0.42, 0.04, 20)]
    drop = [(max(one, 0.02), high) for one, high in drop]
    made.append(lathe("crystal", np.array([(9.0, long - 21.6), *drop]) * MM, (0, 0, 0), paints["crystal"], (0, 0, 1), 40, smooth=70))
    made += rose(np.array([0, 0, long - 7]) * MM, 13.5 * MM, paints, way=(0.05, -0.62, 0.78))

    return c.placed(group("shifter", made), ball, np.array([x, y, z]))

def bellows(paints):
    """Rubber folds, wide on the floor and narrow round the lever, following it as it leans."""
    foot, knob = c.GEAR["foot"], c.GEAR["knob"]
    ball = foot + [0, 0, 0.018]
    top = ball + unit(knob - ball) * 0.074
    path = curve([foot, foot + [0, 0, 0.022], foot * 0.45 + top * 0.55, top], 0.004)
    way = unit(np.gradient(path, axis=0))
    far = np.r_[0, np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))]
    r = c.GEAR["boot"] / MM
    folds = [(r + 3, 0), (r + 3, 4), (r - 2, 7)]
    for k in range(5):
        a, b = 0.115 + 0.158 * k, 0.115 + 0.158 * (k + 1)
        big = r - 4 - 9.2 * k
        folds += [(big - 6, far[-1] / MM * a), (big, far[-1] / MM * (a + 0.055)), (big + 0.6, far[-1] / MM * (a + 0.085)), (big - 1.2, far[-1] / MM * (a + 0.115)), (big - 12, far[-1] / MM * b)]
    folds += [(10.5, far[-1] / MM * 0.94), (10.5, far[-1] / MM * 0.99), (7.2, far[-1] / MM)]
    rows = []
    for radius, along in folds:
        at = np.array([np.interp(along * MM, far, path[:, k]) for k in range(3)])
        z = unit(np.array([np.interp(along * MM, far, way[:, k]) for k in range(3)]))
        x = unit(np.cross((0, 1, 0), z))
        y = np.cross(z, x)
        turn = np.linspace(0, 2 * np.pi, 44, endpoint=False)
        rows.append(at + radius * MM * (np.cos(turn)[:, None] * x + np.sin(turn)[:, None] * y))

    return loft("bellows", rows, paints["rubber"], smooth=38)

def handbrake(paints):
    """A pressed lever with a black grip and a chromed button, between the seats. It turns about the bolt at its foot."""
    tip, foot = c.BRAKE_TIP, np.array([-0.003, 0.030, 0.452])
    z = unit(tip - foot)
    x = np.array([1.0, 0, 0])
    y = np.cross(z, x)
    long = np.linalg.norm(tip - foot) / MM
    made, turn = [], np.linspace(0, 2 * np.pi, 20, endpoint=False)
    oval = lambda at, wide, deep, bow=0.0: np.c_[wide * np.cos(turn), deep * np.sin(turn) + bow, np.full(20, at)] * MM
    made.append(loft("lever", [oval(-14, 5, 12), oval(0, 6.5, 15), oval(40, 7, 14), oval(130, 8, 11), oval(long - 128, 8.5, 9.5)], paints["enamel_black"], smooth=50))
    made.append(loft("grip", [oval(long - 132, 9, 10), oval(long - 130, 11.8, 12.6), oval(long - 90, 12.2, 13.4), oval(long - 45, 11.8, 12.8), oval(long - 19, 11.6, 12.4), oval(long - 16, 10, 11)], paints["plastic"], smooth=50))
    made.append(lathe("button", np.array([(9.6, long - 17), (9.6, long - 13), (6.2, long - 12), (6.2, long - 3), (5.0, long - 0.6), (0.02, long)]) * MM, (0, 0, 0), paints["chrome"], (0, 0, 1), 24))
    own = c.placed(group("handbrake", made), foot, np.array([-y, x, z]))  # its own Y lies across the car
    own.data.transform(kit.Matrix([[0, -1, 0, 0], [1, 0, 0, 0], [0, 0, 1, 0], [0, 0, 0, 1]]))
    base = [block("cheek", (3 * MM, 62 * MM, 58 * MM), foot + [side * 11 * MM, -0.004, -0.018], paints["enamel_black"], 1 * MM) for side in (-1, 1)]
    base.append(lathe("bolt", np.array([(6, -14), (6, 14), (4.6, 15.5), (0.02, 15.5)]) * MM, foot, paints["steel"], (1, 0, 0), 6))
    return [own, group("handbrake_base", base)]

def pedals(paints):
    """Clutch and brake hang on bent steel arms from a shaft behind the dashboard, the accelerator is one bent rod with a
    long rubber sole at the tunnel."""
    out = []
    shaft = np.array([0.0, 0.860, 0.700])
    for name, x, pad, wide, high in (("pedal_clutch", -0.388, (0.776, 0.478), 51, 56), ("pedal_brake", -0.284, (0.768, 0.483), 56, 56)):
        at = np.array([x, *pad])
        up = unit(np.array([0, 0.36, 1.0]))  # the pad leans, its face looks up at the driver
        face = np.cross((1, 0, 0), up)
        face = face if face[1] < 0 else -face
        line = f.cornered(np.array([(-wide / 2, -high / 2), (wide / 2, -high / 2), (wide / 2, high / 2), (-wide / 2, high / 2)]), [8] * 4, step=2)
        flat = lambda by, squeeze=1.0: at + np.array([1, 0, 0]) * line[:, :1] * squeeze * MM + up * line[:, 1:] * squeeze * MM + face * by * MM
        made = [loft("pad", [flat(-7, 0.96), flat(-5), flat(0), flat(1.6, 0.95)], paints["rubber"], smooth=40)]
        for k in range(6):  # rubber with cross ribs
            z = (k - 2.5) * 8.2
            made.append(block("rib", ((wide - 9) * MM, 3.4 * MM, 3.6 * MM), at + up * z * MM + face * 1.8 * MM, paints["rubber"], 0.8 * MM, 1, np.array([(1, 0, 0), -face, up])))
        path = curve([[x, *shaft[1:]], [x, 0.852, 0.640], [x, 0.823, 0.550], at - face * 8 * MM + up * 0.004], 0.012)
        bar = np.array([(-4, -11), (4, -11), (4, 11), (-4, 11)]) * MM
        made.append(sweep("arm", path, bar, paints["enamel_black"], up=(0, 1, 0.2), smooth=30))
        made.append(lathe("eye", np.array([(15, -14), (15, 14)]) * MM, [x, *shaft[1:]], paints["enamel_black"], (1, 0, 0), 20))
        one = group(name, made)
        out.append(turning(one, [x, *shaft[1:]]))
    x, top = -0.176, np.array([-0.176, 0.800, 0.585])
    foot = np.array([-0.183, 0.690, 0.352])
    way = unit(foot - top)
    face = unit(np.cross(way, (1, 0, 0)))
    face = face if face[2] > 0 else -face
    side = np.cross(way, face)
    line = f.cornered(np.array([(-20, 0), (20, 0), (24, 60), (25, 176), (-25, 176), (-24, 60)]), [9, 9, 30, 12, 12, 30], step=4)
    middle = top + (foot - top) * 0.28
    flat = lambda by, squeeze=1.0: middle + side * line[:, :1] * squeeze * MM + way * (line[:, 1:] * squeeze) * MM + face * by * MM
    made = [loft("sole", [flat(-5, 0.98), flat(-3), flat(2), flat(3.2, 0.97)], paints["rubber"], smooth=40)]
    for k in range(7):
        made.append(block("rib", (2.4 * MM, 1.8 * MM, 150 * MM), middle + side * (k - 3) * 6 * MM + way * 90 * MM + face * 3.6 * MM, paints["rubber"], 0.6 * MM, 1, np.array([side, face, way])))
    rod = curve([top + [0.004, 0.028, 0.050], top + [0, 0.006, 0.010], middle + way * 0.05 - face * 6 * MM], 0.01)
    made.append(sweep("rod", rod, ROUND[::2] * 4.5 * MM, paints["enamel_black"], up=(1, 0, 0), smooth=70))
    out.append(turning(group("pedal_gas", made), top + [0, 0.02, 0.05]))
    return out

def turning(made, at):
    """Give a finished part its own zero at `at`, with its own Y across the car, so that turning it about Y presses it."""
    at = np.asarray(at, float)
    axes = np.array([(0, -1, 0), (1, 0, 0), (0, 0, 1)], float)
    made.data.transform(kit.Matrix([[*axes[k], -axes[k] @ at] for k in range(3)] + [[0, 0, 0, 1]]))
    return c.placed(made, at, axes)

def make(paints):
    return [shifter(paints), bellows(paints), *handbrake(paints), *pedals(paints)]
