"""The tail of the 21011: tail lamps, reversing lamp, our lettering, the coin, lock, bumper with its lamp, plate, exhaust.

    make(metal, paints, folder) -> its parts, both sides. `metal` is a shapes.Metal, `folder` keeps the drawing of the coin.

Where a measure comes from stands in docs/cars/2101/parts.md. The tail lamp and the end of the wing it stands on are
settled: do not move them.
"""
import math
import os
import subprocess
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HERE, "..", "..", "blender"), HERE]
import brand  # noqa: E402
import coin  # noqa: E402
import factory as f  # noqa: E402
import kit  # noqa: E402
from ends import STRIP, bar, face, number_plate  # noqa: E402
from shapes import block, curve, group, lathe, loft, outline, spread, sweep, unit  # noqa: E402
from skeleton import Skeleton  # noqa: E402

LINES = Skeleton().lines()


def turned(made):
    """Built as if it were in front, now at the tail."""
    for one in made:
        places = np.array([v.co[:] for v in one.data.vertices]) * [1, -1, 1]
        one.data.vertices.foreach_set("co", places.ravel())
        one.data.flip_normals()
        one.data.update()
    return made


def pyramids(name, x0, x1, z0, z1, wide, high, y, paint, tall=0.0016):
    """The pattern in a lamp's glass: small pyramids, seen from behind the car. `y` gives the depth at each x."""
    xs, zs = np.linspace(x0, x1, max(2, round((x1 - x0) / wide)) + 1), np.linspace(z0, z1, max(2, round((z1 - z0) / high)) + 1)
    corners, faces = [], []
    for a, b in zip(xs, xs[1:]):
        for c, d in zip(zs, zs[1:]):
            n = len(corners)
            corners += [(a, y(a), c), (b, y(b), c), (b, y(b), d), (a, y(a), d), ((a + b) / 2, y((a + b) / 2) - tall, (c + d) / 2)]
            faces += [(n, n + 1, n + 4), (n + 1, n + 2, n + 4), (n + 2, n + 3, n + 4), (n + 3, n, n + 4)]
    return kit.thing(name, corners, faces, paint, None)


# --- Tail lamps ------------------------------------------------------------------------------------------

SHAPE = (0.3790, 0.7035, 0.0075), (0.6840, 0.7035, 0.0075), (0.6840, 0.9080, 0.0060), (0.6665, 0.9080, 0.0060), (0.6440, 0.7860, 0.0350), (0.3790, 0.7860, 0.0075)
SPLIT, MIDDLE, REFLECTOR = 0.7920, 0.7400, 0.5330  # where amber begins above the red, where brake ends and tail begins, the reflector


def rounded_line(shape, by=0.0, many=6, step=None):
    """A shape of (x, z, radius) as a closed line, against the clock, `by` wider all round. Corners may turn inwards. With
    `step` there are points along the sides too, as many for every `by`: what stands on bent metal needs them."""
    places, r = np.array([p[:2] for p in shape]), np.array([p[2] for p in shape])
    ways = np.roll(places, -1, 0) - places
    ways /= np.linalg.norm(ways, axis=1)[:, None]
    out, line = np.stack([ways[:, 1], -ways[:, 0]], 1), []
    for k in range(len(shape)):
        a, b = out[k - 1], out[k]
        turn = math.atan2(a[0] * b[1] - a[1] * b[0], a @ b)
        way = 1 if turn > 0 else -1
        size = max(r[k] + way * by, 0.0003)
        middle = np.linalg.solve([a, b], [a @ places[k] + by - way * size, b @ places[k] + by - way * size])
        start = math.atan2(a[1], a[0])
        line.append([middle + way * size * np.array([math.cos(v), math.sin(v)]) for v in start + np.linspace(0, turn, max(many, round(r[k] * abs(turn) / 0.0032)) + 1)])
    if step:
        for k, some in enumerate(line):
            a, b, parts = some[-1], line[(k + 1) % len(line)][0], max(1, round(float(np.linalg.norm(places[(k + 1) % len(shape)] - places[k])) / step))
            line[k] = some + [a + (b - a) * t / parts for t in range(1, parts)]
    return np.array([p for some in line for p in some])


def cut_level(line, at, above):
    """The part of a closed line above or below a height. It keeps its number of points: the others gather where it is cut."""
    line, high = line.copy(), line[:, 1] > at
    ends = [k for k in range(len(line)) if high[k] != high[k - 1]]
    if not ends:
        return line
    spot = {k: line[k - 1] + (line[k] - line[k - 1]) * (at - line[k - 1, 1]) / (line[k, 1] - line[k - 1, 1]) for k in ends}
    up, down = (next(k for k in ends if high[k] == want) for want in (True, False))
    n, first, last = len(line), *((up, down) if not above else (down, up))  # what goes lies from first up to last
    count = (last - first) % n
    for s in range(count):
        line[(first + s) % n] = spot[first] if s < count / 2 else spot[last]
    return line


def ribs(name, line, y, paint, step, tall):
    """Level ribs across a closed line, as in the glass of a lamp seen from behind the car. `y` gives the depth at (x, z)."""
    low, high = line[:, 1].min(), line[:, 1].max()
    levels = np.linspace(low, high, 2 * max(1, round((high - low) / step)) + 1)
    flat_ = [z for (_, z), (_, w) in zip(line, np.roll(line, -1, 0)) if abs(z - w) < 1e-6 and low + 1e-4 < z < high - 1e-4]
    rows = sorted([(z, k % 2) for k, z in enumerate(levels)] + [(z + d, 0) for z in flat_[:1] for d in (-1e-5, 0.0012)])
    corners = []
    for z, out in rows:
        xs = []
        for (x0, z0), (x1, z1) in zip(line, np.roll(line, -1, 0)):
            if min(z0, z1) - 1e-9 <= z <= max(z0, z1) + 1e-9:
                xs += [x0, x1] if abs(z1 - z0) < 1e-9 else [x0 + (x1 - x0) * (z - z0) / (z1 - z0)]
        # Level at both ends, or the outline shows as a saw. They end short: a long slope there catches the sun as a row of teeth.
        a, b = min(xs), max(xs)
        end = min(0.0011, (b - a) / 4)
        corners += [(x, y(x, z) - tall * out * full, z) for x, full in ((a, 0), (a + end, 1), (b - end, 1), (b, 0))]
    return kit.thing(name, corners, [(4 * k + i, 4 * k + i + 1, 4 * k + i + 5, 4 * k + i + 4) for k in range(len(rows) - 1) for i in range(3)], paint, 15)


def tail_lamp(metal, paints):
    """One lamp in one housing: red across the panel, and at its outer end it runs up into the fin of the wing, where it is
    amber. Wide below, narrow at the tip. The metal falls away to the outside but the lamp looks straight back, so its foot
    is higher there. The part in the fin stands upright on the end of the wing, with the same foot all round."""
    rim = lambda x, z: -2.1617 + 0.0175 * (x - 0.38) + 0.0 * z
    skin = lambda line: metal.rear(line[:, 0], line[:, 1])

    def row(by, y, part=lambda line: line, step=None):
        line = part(rounded_line(SHAPE, by, step=step))
        return np.stack([line[:, 0], y(line), line[:, 1]], 1)
    level = lambda far: lambda l: rim(l[:, 0], l[:, 1]) - far
    on = lambda by, y: row(by, y, step=0.018)
    seal = loft("seal", [on(0.0046, lambda l: skin(l) + 0.004), on(0.0046, lambda l: skin(l) - 0.0034), on(0.0028, lambda l: skin(l) - 0.0046)], paints["rubber"], look=(0, -1, 0), caps=False)
    foot = loft("foot", [on(0.0032, lambda l: skin(l) + 0.002), on(0.0030, lambda l: skin(l) - 0.0044), on(0.0010, lambda l: np.minimum(rim(l[:, 0], l[:, 1]) + 0.0016, skin(l) - 0.0049))], paints["alloy"], look=(0, -1, 0), caps=False)
    edge = loft("edge", [on(0.0010, level(-0.0018)), on(0.0014, level(-0.0004)), on(0.0010, level(0.0006)), on(-0.0008, level(0.0006)), on(-0.0014, level(-0.0004)), on(-0.0014, level(-0.0050))], paints["chrome"], look=(0, -1, 0), caps=False)
    fields = {
        "amber": lambda l: cut_level(l, SPLIT + 0.0007, True),
        "upper": lambda l: cut_level(cut_level(l, SPLIT - 0.0007, False), MIDDLE + 0.0002, True),
        "lower": lambda l: cut_level(l, MIDDLE - 0.0002, False),
        "red": lambda l: cut_level(l, SPLIT - 0.0007, False)}

    def back(field, x, z):
        mouth = row(-0.0010, level(-0.0040), fields[field], 0.018)
        return loft("back", [mouth, np.broadcast_to([x, rim(x, z) + 0.0045, z], mouth.shape)], paints["mirror"], look=(0, -1, 0), caps=False)

    def glass(name, paint):
        rows = [row(by, level(far), fields[name], 0.040 if name == "lower" else 0.011) for by, far in ((-0.0018, -0.0030), (-0.0018, 0.0010), (-0.0034, 0.0030), (-0.0068, 0.0098), (-0.0076, 0.0112), (-0.0088, 0.0120), (-0.0098, 0.0122))]
        side = loft(name, rows, paint, look=(0, -1, 0), caps=False, smooth=28)
        return group(name, [side, ribs("field", rows[-1][:, [0, 2]], lambda x, z: float(rim(x, z)) - 0.0122, paint, 0.0040, 0.0008)])
    amber, upper, lower = glass("amber", paints["turn"]), glass("upper", paints["tail"]), glass("lower", paints["brake"])
    # A thin bright web lies between the two colours. A square reflector in a frame sits in the middle of the red.
    ends = lambda by: cut_level(rounded_line(SHAPE, by), SPLIT, True)
    web = []
    for by, far in ((-0.0018, -0.0030), (-0.0018, 0.0014), (-0.0068, 0.0102), (-0.0088, 0.0124), (-0.0098, 0.0126)):
        line = ends(by)
        base = line[np.abs(line[:, 1] - SPLIT) < 1e-6]
        a, b = base[:, 0].min(), base[:, 0].max()
        web.append([(x, float(rim(x, z)) - far, z) for x, z in ((b, SPLIT + 0.0006), (a, SPLIT + 0.0006), (a, SPLIT - 0.0006), (b, SPLIT - 0.0006))])
    web = loft("web", web, paints["chrome"], smooth=28)
    half, at = 0.0277, 0.7437
    square = lambda by, r, far: np.stack([(l := outline(REFLECTOR - half - by, REFLECTOR + half + by, at - half - by, at + half + by, r, 4))[:, 0], rim(l[:, 0], 0.74) - far, l[:, 1]], 1)
    frame = loft("frame", [square(0, 0.004, 0.0100), square(0, 0.004, 0.0152), square(-0.0006, 0.0036, 0.0160), square(-0.0022, 0.0028, 0.0160), square(-0.0026, 0.0026, 0.0150), square(-0.0026, 0.0026, 0.0130)], paints["chrome"], look=(0, -1, 0), caps=False)
    red = loft("red", [square(-0.0024, 0.0026, 0.0132), square(-0.0024, 0.0026, 0.0146), square(-0.0034, 0.0022, 0.0150), square(-0.0040, 0.0018, 0.0150)], paints["reflector"], look=(0, -1, 0), caps=False)
    cut = pyramids("cut", REFLECTOR - half + 0.0040, REFLECTOR + half - 0.0040, at - half + 0.0040, at + half - 0.0040, 0.0045, 0.0045, lambda x: float(rim(x, 0.74)) - 0.0146, paints["reflector"])
    bulbs = [lathe("bulb", kit.rounded([(0.0062, 0.0), (0.0075, 0.005), (0.0060, 0.0085), (0.0, 0.0092)], 0.003, 2), (x, float(rim(x, z)) + 0.0042, z), paints["bulb"], (0, -1, 0), 14) for x, z in ((0.6740, 0.828), (0.450, 0.763), (0.450, 0.722), (0.612, 0.763), (0.612, 0.722))]
    return [group("lamp_turn_rear_r", [amber]), group("lamp_tail_r", [upper]), group("lamp_brake_r", [lower]), group("reflector_r", [red, cut]), group("bulb_tail_r", bulbs),
            group("housing_tail_r", [seal, foot, edge, back("amber", 0.6740, 0.828), back("red", 0.533, 0.7448), web, frame])]


def reversing_lamp(metal, paints):
    """Only on the right: clear glass with ribs, in a foot of grey plastic on a black seal, two screws across the corners."""
    x0, x1, z0, z1 = 0.4460, 0.5880, 0.6150, 0.6790
    skin = lambda line: metal.rear(line[:, 0], line[:, 1])
    level = lambda x: -2.1580 + 0.080 * (x - 0.452)

    def row(by, r, y):
        line = outline(x0 - by, x1 + by, z0 - by, z1 + by, r, 4)
        return np.stack([line[:, 0], y(line), line[:, 1]], 1)
    seal = loft("seal", [row(0.0022, 0.009, lambda l: skin(l) + 0.004), row(0.0022, 0.009, lambda l: skin(l) - 0.0034), row(-0.0008, 0.007, lambda l: skin(l) - 0.0044)], paints["rubber"], look=(0, -1, 0), caps=False)
    foot = loft("foot", [row(-0.0004, 0.008, lambda l: skin(l) + 0.002), row(-0.0010, 0.008, lambda l: skin(l) - 0.0046), row(-0.0042, 0.006, lambda l: level(l[:, 0]) + 0.0042), row(-0.0052, 0.0055, lambda l: level(l[:, 0]) + 0.0042), row(-0.0052, 0.0055, lambda l: level(l[:, 0]) + 0.0090)], paints["alloy"], look=(0, -1, 0), caps=False)
    back = loft("back", [row(-0.0050, 0.0055, lambda l: level(l[:, 0]) + 0.0085), np.broadcast_to([0.517, level(0.517) + 0.0085, 0.647], (20, 3))], paints["mirror"], look=(0, -1, 0), caps=False)
    lens = loft("lens", [row(-0.0050, 0.0055, lambda l: level(l[:, 0]) + 0.0060), row(-0.0050, 0.0055, lambda l: level(l[:, 0]) + 0.0018), row(-0.0060, 0.0050, lambda l: level(l[:, 0]) + 0.0004), row(-0.0074, 0.0040, lambda l: level(l[:, 0])), row(-0.0150, 0.0020, lambda l: level(l[:, 0]))], paints["reverse"], smooth=28)
    ribs = pyramids("ribs", x0 + 0.018, x1 - 0.018, z0 + 0.010, z1 - 0.010, 0.0045, 0.011, lambda x: float(level(x)) + 0.0058, paints["reverse"])
    screws = [lathe("screw", [(0.0036, -0.006), (0.0036, 0.0008), (0.0028, 0.0013), (0.0011, 0.0012), (0.0009, 0.0002), (0.0, 0.0002)], (x, float(level(x)), z), paints["alloy"], (0, -1, 0), 14) for x, z in ((x0 + 0.014, z0 + 0.0125), (x1 - 0.014, z1 - 0.0125))]
    bulb = lathe("bulb", kit.rounded([(0.0055, 0.0), (0.0062, 0.0010), (0.0040, 0.0020), (0.0, 0.0022)], 0.001, 2), ((x0 + x1) / 2, float(level(0.517)) + 0.0086, (z0 + z1) / 2), paints["bulb"], (0, -1, 0), 14)
    return [group("lamp_reverse_r", [lens]), group("housing_reverse_r", [seal, foot, back, ribs, *screws]), group("bulb_reverse_r", [bulb])]


# --- What tells whose car it is --------------------------------------------------------------------------

def our_name(metal, paints):
    """Амбар in bent wire, under the left tail lamp where others carry the name of their car."""
    word = brand.lettering(paints["chrome"], high=0.053, name="lettering")
    kit.change(word, "DECIMATE", decimate_type="DISSOLVE", angle_limit=math.radians(4))  # straight strokes need few faces
    kit.settle(word)
    p = np.array([v.co[:] for v in word.data.vertices])
    p[:, 0] -= (p[:, 0].min() + p[:, 0].max()) / 2
    p[:, 2] -= (p[:, 2].min() + p[:, 2].max()) / 2
    x, z = p[:, 0] - 0.4430, p[:, 2] + 0.6530
    places = np.stack([x, metal.rear(x, z), z], 1)
    out = metal.out(places * [-1, 1, 1]) * [-1, 1, 1]
    word.data.vertices.foreach_set("co", (places - out * (p[:, 1:2] - 0.0002)).ravel())
    word.data.update()
    return [word]


def our_coin(metal, paints, folder):
    """The worn öre beside the lock, not quite straight: it covers the hole that an older lock left."""
    heights = os.path.join(folder, "ore.png")
    if not os.path.exists(heights):
        subprocess.run(["rsvg-convert", "-w", "512", os.path.join(HERE, "..", "..", "..", "..", "docs", "brand", "ore.svg"), "-o", heights], check=True)
    made = coin.coin(heights, "coin", 24, 60)
    made.data.materials.clear()
    made.data.materials.append(paints["bronze"])
    at = np.array([0.0640, 0, 0.8790])
    at[1] = metal.rear(at[0], at[2])[0]
    out = metal.out([at])[0]
    right = unit(np.cross(out, (0, 0, 1))) * -1
    up = np.cross(out, right) * -1
    p = np.array([v.co[:] for v in made.data.vertices])
    turn = math.radians(17)
    x, z = p[:, 0] * math.cos(turn) - p[:, 2] * math.sin(turn), p[:, 0] * math.sin(turn) + p[:, 2] * math.cos(turn)
    made.data.vertices.foreach_set("co", (at + np.outer(x, right) + np.outer(z, up) + np.outer(-p[:, 1] - 0.0002, out)).ravel())
    made.data.update()
    return [made]


def lock(metal, paints):
    """A barrel in a black ring, the slot for the key upright."""
    at = np.array([0, metal.rear(0.0, 0.880)[0], 0.880])
    out = metal.out([at])[0]
    ring = lathe("ring", kit.rounded([(0.0146, -0.002), (0.0146, 0.0012), (0.0134, 0.0024), (0.0120, 0.0024)], 0.0008, 2), at, paints["rubber"], out, 32, look=tuple(out))
    barrel = lathe("barrel", kit.rounded([(0.0134, 0.0), (0.0132, 0.0050), (0.0118, 0.0135), (0.0108, 0.0143), (0.0098, 0.0136), (0.0096, 0.0118)], 0.0012, 3), at, paints["chrome"], out, 36, look=tuple(out))
    plug = lathe("plug", [(0.0097, 0.0112), (0.0097, 0.0124), (0.0090, 0.0130), (0.0, 0.0131)], at, paints["alloy"], out, 28)
    up = unit(np.cross(out, (1, 0, 0)))
    slot = block("slot", (0.0018, 0.0010, 0.0085), at + out * 0.0129, paints["under"], 0.0003, 1, [(1, 0, 0), out, up])
    return [group("boot_lock", [ring, barrel, plug, slot])]


def boot_seal(metal, paints):
    """A round rubber in the gap of the boot lid. It carries the lid, and one looks at it instead of into the car."""
    half = np.concatenate([LINES["boot_front"][::-1], LINES["boot_side"][1:]])
    half = spread(half[half[:, 1] > -2.120], 0.020)
    half = half - metal.out(half) * 0.0130
    path = np.concatenate([half[:0:-1] * [-1, 1, 1], half])
    t = np.linspace(0, math.tau, 8, endpoint=False)
    return [sweep("boot_seal", path, np.stack([np.cos(t), np.sin(t)], 1) * 0.0026, paints["rubber"], smooth=None)]


# --- Bumper ----------------------------------------------------------------------------------------------

PATH = [(0.0, 2.2460), (0.10, 2.2455), (0.20, 2.2430), (0.30, 2.2390), (0.40, 2.2335), (0.50, 2.2255), (0.60, 2.2145), (0.68, 2.1990), (0.728, 2.1810), (0.758, 2.1580), (0.778, 2.1300), (0.7900, 2.0950), (0.7970, 2.0550), (0.7990, 2.0050)]
BLADE = [(-0.058, 0.5650), (-0.045, 0.5665), (-0.031, 0.5655), (-0.0185, 0.5620), (-0.0090, 0.5560), (-0.0030, 0.5490), (0.0, 0.5400), (0.0004, 0.5300), (0.0, 0.5150), (-0.0016, 0.5070), (-0.0060, 0.4995), (-0.0140, 0.4950), (-0.0340, 0.4925)]
RUBBER = [(-0.0012, 0.5480), (0.0085, 0.5470), (STRIP - 0.0008, 0.5410), (STRIP, 0.5380), (STRIP, 0.5220), (STRIP - 0.0025, 0.5180), (0.0080, 0.5160), (-0.0012, 0.5160)]


def bumper(metal, paints):
    half = face(PATH)
    blade, *strips = turned(bar(half, BLADE, RUBBER, 0.531, paints, 0.122, 0.062))
    x = 0.46
    y = float(np.interp(x, half[:, 0], half[:, 1]))
    back = -float(metal.rear(x, 0.535)[0])
    holder = turned([block("holder", (0.045, y - back + 0.010, 0.006), (x, (y + back) / 2 - 0.0100, 0.5400), paints["under"], 0.001, 1),
                     block("holder", (0.045, 0.006, 0.030), (x, y - 0.0062, 0.5260), paints["under"], 0.001, 1)])
    return [group("bumper_rear", [blade]), group("bumper_rear_rubber", strips), group("bumper_rear_holder_r", holder)]


def plate_lamp(paints):
    """A small hood in the middle of the bumper, open towards the plate, on a thick rubber."""
    out, high = np.array(sorted(BLADE[:7])).T
    front = 2.2460 - STRIP
    on = lambda y: np.interp(y - front, out, high)

    def ring(wide, near, far, r, z):
        line = outline(-wide, wide, near, far, r, 4)
        return np.stack([line[:, 0], line[:, 1], np.broadcast_to(z(line[:, 1]) if callable(z) else z, len(line))], 1)
    rubber = loft("rubber", [ring(0.0610, 2.1690, 2.2270, 0.010, lambda y: on(y) - 0.002), ring(0.0610, 2.1690, 2.2270, 0.010, lambda y: on(y) + 0.0035), ring(0.0600, 2.1700, 2.2260, 0.010, 0.5690), ring(0.0585, 2.1705, 2.2245, 0.009, 0.5705)], paints["rubber"], smooth=40)
    hood = loft("hood", [ring(0.0575, 2.1760, 2.2235, 0.009, 0.5700), ring(0.0570, 2.1760, 2.2230, 0.009, 0.5740), ring(0.0535, 2.1760, 2.2175, 0.008, 0.5810), ring(0.0500, 2.1760, 2.2100, 0.007, 0.5860), ring(0.0470, 2.1760, 2.2040, 0.006, 0.5872)], paints["chrome"], smooth=30)
    lens = loft("lens", [np.stack([(l := outline(-0.0500 + by, 0.0500 - by, 0.5712 + by, 0.5836 - by, max(0.0005, 0.004 - by), 4))[:, 0], 0 * l[:, 0] + y, l[:, 1]], 1) for by, y in ((0, 2.1770), (0, 2.1725), (0.0012, 2.1712), (0.0036, 2.1708))], paints["number"], smooth=30)
    return [group("lamp_plate", turned([lens])), group("housing_plate", turned([rubber, hood]))]


def rear_plate(paints):
    return [group("plate_rear", number_plate(paints, (0, -2.1668, 0.7910), (0, -2.1660, 0.6790), -1, 0.012)[0])]


def exhaust(paints):
    """The end of the exhaust pipe, right of the middle. It comes out of the big silencer of below.py."""
    path = [(0.261, -1.92, 0.338), (0.260, -1.98, 0.330), (0.258, -2.10, 0.334), (0.2565, -2.198, 0.352)]
    path = np.array(curve(path, 0.03))
    t = np.linspace(0, math.tau, 18, endpoint=False)
    way = unit(np.gradient(path, axis=0))
    left = unit(np.cross((0, 0, 1.0), way))
    above = np.cross(way, left)
    ring = lambda k, r, by=0.0: path[k] + way[k] * by + np.cos(t)[:, None] * left[k] * r + np.sin(t)[:, None] * above[k] * r
    rows = [ring(k, 0.0185) for k in range(len(path))] + [ring(-1, 0.0168, 0.0004), ring(-1, 0.0166, -0.06)]
    pipe = loft("pipe", rows, paints["iron"], smooth=50)
    # It hangs from the floor by a ring of rubber round a hook
    at = np.array([0.2585, -2.060, 0.4000])
    t = np.linspace(0, math.tau, 24, endpoint=False)
    loop = np.stack([0 * t + at[0] + 0.012, at[1] + 0.017 * np.sin(t), at[2] + 0.026 * np.cos(t)], 1)
    ring_ = sweep("ring", loop, outline(-0.004, 0.004, -0.004, 0.004, 0.002, 2), paints["rubber"], up=(1, 0, 0), closed=True, smooth=50)
    hook = lambda *places: sweep("hook", curve(places, 0.008), outline(-0.003, 0.003, -0.003, 0.003, 0.0014, 1), paints["iron"], up=(0, 1, 0.01), smooth=50)
    x, y, z = at
    return [group("exhaust", [pipe, ring_, hook((x - 0.010, y, z + 0.026), (x - 0.010, y, z + 0.018), (x + 0.004, y, z + 0.018), (x + 0.024, y, z + 0.018)), hook((x, y, z - 0.051), (x, y, z - 0.026), (x + 0.004, y, z - 0.018), (x + 0.024, y, z - 0.018))])]


def make(metal, paints, folder):
    blade, rubber, holder = bumper(metal, paints)
    pairs = [*tail_lamp(metal, paints), holder]
    return [*pairs, *[f.mirrored(one) for one in pairs], *reversing_lamp(metal, paints), *our_name(metal, paints), *our_coin(metal, paints, folder), *lock(metal, paints),
            *boot_seal(metal, paints), blade, rubber, *plate_lamp(paints), *rear_plate(paints), *exhaust(paints)]
