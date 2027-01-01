"""What was put into and on to the racing car: tow straps, rubber latches, a cage of tubes and two bucket seats.

    straps(paints), latches(paints), cage(paints), seats(paints) -> parts

The seats follow the surface of the usual ones (seats.py), so whoever sits in this car sits as in the other. The tubes keep 30 mm from the
lining, whose places were measured in the finished car.
"""
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HERE, "..", "..", "blender"), HERE]
import kit  # noqa: E402
from shapes import block, curve, group, lathe, loft, sweep  # noqa: E402

TUBE = 0.0190  # half of 38 mm


def paints():
    return {
        "strap": kit.paint("strap", (0.235, 0.070, 0.022), 0.85),
        "strap_dark": kit.paint("strap_dark", (0.020, 0.016, 0.015), 0.85),
        "iron": kit.paint("rust_iron", (0.045, 0.034, 0.028), 0.85, metal=0.2),
        "rubber": kit.paint("rubber", (0.013, 0.013, 0.014), 0.55),
        "cage": kit.paint("cage", (0.30, 0.31, 0.32), 0.38, metal=0.35),
        "cloth": kit.paint("seat_cloth", (0.020, 0.022, 0.030), 0.90),
        "shell": kit.paint("plastic_black", (0.016, 0.016, 0.017), 0.38),
        "belt": kit.paint("belt_red", (0.30, 0.012, 0.014), 0.75),
    }


def round_(r, many=12):
    t = np.linspace(0, 2 * np.pi, many, endpoint=False)
    return np.stack([np.cos(t), np.sin(t)], 1) * r


def band(wide, thick):
    return np.array([(-thick, -wide), (thick, -wide), (thick, wide), (-thick, wide)]) / 2


# --- Outside ----------------------------------------------------------------------------------------------

def strap(name, at, line, paint, iron, wide=0.045):
    """A loop of webbing through a bolted eye. `line` are places from the eye to the far end, (ahead or back, up), as the loop's middle."""
    x, y, z = at
    path = curve([(x, y + a, z + b) for a, b in line], 0.012)
    way = np.gradient(path, axis=0)
    side = np.cross(way, (1.0, 0, 0))
    side /= np.linalg.norm(side, axis=1, keepdims=True)
    t = np.linspace(0, 1, len(path))[:, None]
    apart = side * (0.003 + 0.007 * np.sin(np.pi * t**1.6)) # the two layers part a little where it bends round at the end
    loop = np.concatenate([path + apart, (path - apart)[::-1]])
    made = sweep("webbing", loop, band(wide, 0.0032), paint, up=(1, 0, 0), closed=True)
    eye = [block("plate", (0.050, 0.006, 0.050), (x, y + 0.010, z), iron, 0.002), lathe("bolt", [(0.0, -0.030), (0.0085, -0.030), (0.0085, 0.010)], (x, y, z), iron, steps=10),
           lathe("nut", [(0.0, -0.022), (0.0150, -0.022), (0.0150, -0.010), (0.0, -0.010)], (x, y, z), iron, steps=6)]
    return group(name, [made, *eye])


def straps(p):
    return [
        strap("strap_rear_r", (0.470, -2.088, 0.520), [(-0.018, 0.004), (-0.034, -0.030), (-0.040, -0.120), (-0.030, -0.210)], p["strap"], p["iron"]),
        # The other one is stiff with old mud and stands off, up and away.
        strap("strap_rear_l", (-0.460, -2.118, 0.520), [(-0.018, -0.004), (-0.060, 0.020), (-0.130, 0.075), (-0.195, 0.150)], p["strap"], p["iron"]),
        strap("strap_front", (-0.250, 1.655, 0.330), [(0.022, 0.002), (0.034, -0.030), (0.036, -0.100), (0.028, -0.185)], p["strap_dark"], p["iron"]),
        group("eye_front", [block("plate", (0.055, 0.050, 0.007), (0.400, 1.640, 0.325), p["iron"], 0.002), block("lip", (0.055, 0.007, 0.035), (0.400, 1.664, 0.312), p["iron"], 0.002)]),
        group("wires", [sweep("wire", curve(line, 0.008), round_(0.0026, 6), p["rubber"], up=(1, 0, 0)) for line in (
            [(0.000, -2.120, 0.500), (0.002, -2.150, 0.480), (0.010, -2.155, 0.420), (0.002, -2.150, 0.370), (-0.018, -2.152, 0.335)],
            [(0.004, -2.120, 0.500), (0.007, -2.152, 0.478), (0.012, -2.160, 0.420), (0.016, -2.153, 0.375), (0.034, -2.158, 0.345)])]),
    ]


def latches(p, lid, panel):
    """Rubber straps with a handle, as on a lorry's bonnet. `lid` and `panel` say how far back the metal is at a place (x, z)."""
    made = []
    for side, x in (("l", -0.330), ("r", 0.330)):
        high, low = lid(x, 0.866), panel(x, 0.742)
        made.append(group(f"latch_{side}", [
            block("hook", (0.034, 0.016, 0.026), (x, high - 0.007, 0.868), p["rubber"], 0.004),
            sweep("rubber", curve([(x, high - 0.018, 0.866), (x, min(high, low) - 0.022, 0.820), (x, low - 0.018, 0.752)], 0.01), band(0.019, 0.010), p["rubber"], up=(1, 0, 0)),
            block("foot", (0.030, 0.020, 0.022), (x, low - 0.009, 0.752), p["rubber"], 0.004),
            sweep("handle", curve([(x - 0.032, low - 0.032, 0.728), (x, low - 0.026, 0.736), (x + 0.032, low - 0.032, 0.728)], 0.008), round_(0.0075, 8), p["rubber"]),
            block("neck", (0.014, 0.012, 0.022), (x, low - 0.022, 0.744), p["rubber"], 0.003)]))
    return made


# --- Inside -----------------------------------------------------------------------------------------------

def tube(points, paint, bend=0.10):
    """A tube through points, with the round corners of a bending machine."""
    p = np.asarray(points, float)
    line = [p[0]]
    for a, b, c in zip(p, p[1:], p[2:]):
        cut = min(bend, 0.45 * np.linalg.norm(b - a), 0.45 * np.linalg.norm(c - b))
        start, end = b + (a - b) / np.linalg.norm(a - b) * cut, b + (c - b) / np.linalg.norm(c - b) * cut
        line += [start * (1 - t)**2 + b * 2 * t * (1 - t) + end * t * t for t in np.linspace(0, 1, 7)]
    line = np.array([*line, p[-1]])
    way = p[-1] - p[0]
    return sweep("tube", line, round_(TUBE), paint, up=(0, 1, 0) if abs(way[1]) < 0.5 * np.linalg.norm(way) else (0, 0, 1))


def foot(at, paint, out=(0, 0, 1)):
    turn = None if out == (0, 0, 1) else [(0, 1, 0), (0, 0, 1), out]
    return block("foot", (0.095, 0.095, 0.004), np.array(at, float), paint, 0.001, turn=turn)


def cage(p, rear=True):
    """`rear` False leaves out what ends on the shelf behind the seats, for a car that has none."""
    paint, made = p["cage"], []
    top, back = 1.383, -0.425
    hoop = [(-0.605, back, 0.312), (-0.605, back, 0.930), (-0.545, back, top), (0.545, back, top), (0.605, back, 0.930), (0.605, back, 0.312)]
    made.append(tube(hoop, paint))
    made.append(tube([(-0.590, back, 0.430), (0.515, back, 1.345)], paint))
    made.append(tube([(0.590, back + 0.001, 0.430), (0.028, back + 0.001, 0.893)], paint))
    made.append(tube([(-0.028, back + 0.001, 0.939), (-0.515, back + 0.001, 1.345)], paint))
    for s in (-1, 1):
        made.append(tube([(s * 0.520, back, top - 0.004), (s * 0.545, 0.230, 1.352), (s * 0.592, 0.480, 1.170), (s * 0.640, 0.700, 0.900), (s * 0.640, 0.640, 0.300)], paint, 0.13))
        if rear:
            made.append(tube([(s * 0.500, back, top - 0.012), (s * 0.545, -1.130, 0.760)], paint))
        made.append(tube([(s * 0.604, back, 0.640), (s * 0.622, 0.640, 0.500)], paint))
        made.append(tube([(s * 0.604, back, 0.400), (s * 0.622, 0.640, 0.420)], paint))
        made += [foot((s * 0.600, back, 0.313), paint), foot((s * 0.622, 0.640, 0.285), paint)]
    made.append(tube([(-0.548, 0.255, 1.340), (0.548, 0.255, 1.340)], paint))
    if rear:
        made.append(tube([(-0.505, -0.560, 1.262), (0.530, -1.080, 0.808)], paint))
    return [group("cage", made)]


SIT = [(0.292, 0.585), (0.280, 0.604), (0.235, 0.608), (0.120, 0.573), (0.000, 0.543), (-0.075, 0.525), (-0.122, 0.543), (-0.150, 0.600), (-0.183, 0.700), (-0.220, 0.800), (-0.252, 0.900), (-0.285, 1.000), (-0.312, 1.080), (-0.322, 1.160), (-0.318, 1.225)]
# Along that line, from the front edge to the head: half its width, and how far the sides stand up beside whoever sits in it
SHARES = [0.00, 0.10, 0.30, 0.42, 0.52, 0.66, 0.80, 0.88, 0.95, 1.00]
HALF = [0.215, 0.232, 0.240, 0.238, 0.236, 0.245, 0.242, 0.170, 0.140, 0.105]
SIDES = [0.020, 0.045, 0.095, 0.130, 0.115, 0.125, 0.105, 0.055, 0.050, 0.020]


def seat(name, x, p, belts):
    line = curve([(0, *one) for one in SIT], 0.022)[:, 1:]
    far = np.r_[0, np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))]
    t = far / far[-1]
    way = np.gradient(line, axis=0)
    way /= np.linalg.norm(way, axis=1, keepdims=True)
    out = np.stack([-way[:, 1], way[:, 0]], 1) * -1  # towards whoever sits there
    if out[len(out) // 3] @ (0, 1) < 0:
        out = -out
    half, side = np.interp(t, SHARES, HALF), np.interp(t, SHARES, SIDES)
    for _ in range(3):  # no corners where one number takes over from the next
        half[1:-1], side[1:-1] = (half[:-2] + 2 * half[1:-1] + half[2:]) / 4, (side[:-2] + 2 * side[1:-1] + side[2:]) / 4
    share = np.sin(np.linspace(-np.pi / 2, np.pi / 2, 23))

    def layer(name, low, high, narrow, paint):
        rows = []
        for (y, z), n, h, s in zip(line, out, half, side):
            # The sides rise late and steeply, as in a shell of glass fibre.
            rise = s * np.abs(share)**5
            front = [(x + (h - narrow) * u, y + n[0] * (high + r), z + n[1] * (high + r)) for u, r in zip(share, rise)]
            behind = [(x + (h - narrow) * u, y + n[0] * (low + r), z + n[1] * (low + r)) for u, r in zip(share, rise)]
            rows.append(front + behind[::-1])
        return loft(name, rows, paint, smooth=50)

    made = [layer("shell", -0.036, -0.020, 0.0, p["shell"]), layer("cloth", -0.022, 0.0, 0.009, p["cloth"])]
    for s in (-1, 1):  # rails down to the floor
        made.append(block("rail", (0.030, 0.360, 0.018), (x + s * 0.185, 0.060, 0.322), p["shell"], 0.003))
        made += [block("leg", (0.026, 0.040, 0.190), (x + s * 0.185, y, 0.420), p["shell"], 0.003) for y in (0.200, -0.060)]
    if belts:
        over = curve([(0, *one) for one in SIT[4:13]], 0.02)[:, 1:]
        for s in (-1, 1):
            made.append(sweep("belt", [(x + s * (0.050 + 0.035 * k), y + 0.010, z + 0.008) for k, (y, z) in zip(np.linspace(0, 1, len(over)), over)], band(0.048, 0.003), p["belt"], up=(1, 0, 0)))
        made.append(block("buckle", (0.060, 0.050, 0.012), (x, 0.010, 0.562), p["cage"], 0.004))
    return group(name, made)


def seats(p):
    return [seat("seat_fl", -0.330, p, False), seat("seat_fr", 0.330, p, True)]


if __name__ == "__main__":
    kit.fresh()
    pots = paints()
    kit.export(os.path.join(kit.arguments(".")[0], "race_gear.glb"), [*straps(pots), *cage(pots), *seats(pots)])
