"""The load space of the estate: a long floor of boards behind the bench, its lining, the cards on the rear doors, what somebody
left in there, and on the roof a rack with a sledge.

    make(paints) -> what lies inside, outside(metal, paints) -> what stands on the roof

Nothing here comes from a photo of somebody's car: the boards and the junk are ours, as it is a barn.
"""
import body  # noqa: F401  before the saloon's

import math

import cabin as c
import factory as f
import kit
import lining
import numpy as np
from glass import CAR, MM, tail
from inner import floor_z
from shapes import block, curve, group, lathe, loft, outline, sweep

FLOOR = 0.566  # z of the boards: level with the sill of the doors, so that a fridge slides in
AHEAD, BEHIND = -1.262, -1.990  # y of the ends of the boards
BACK = (0, -1, 0)


def paints(pots):
    """What the saloon has no use for."""
    have = kit.bpy.data.materials
    new = lambda name, *rest, **more: have.get(name) or kit.paint(name, *rest, **more)
    return {**pots, "plank": new("plank", (0.210, 0.125, 0.060), 0.72), "plank_old": new("plank_old", (0.150, 0.100, 0.058), 0.80), "sack": new("sack", (0.300, 0.225, 0.120), 0.95),
            "jar": new("jar", (0.055, 0.110, 0.030), 0.08), "lid": new("lid", (0.62, 0.52, 0.22), 0.35, metal=0.8), "can": new("can", (0.060, 0.085, 0.045), 0.5), "rope": new("rope", (0.42, 0.36, 0.25), 0.9)}


def boards(pots):
    made, wide, rough = [], 1.312, np.random.default_rng(2102)
    many = 9
    each = wide / many
    for k in range(many):
        x = -wide / 2 + each * (k + 0.5)
        drop = rough.uniform(0, 1.6) * MM
        start = AHEAD - rough.uniform(0, 4) * MM
        made.append(block("plank", (each - 3.2 * MM, start - BEHIND, 14 * MM), (x, (start + BEHIND) / 2, FLOOR - 7 * MM - drop), pots["plank" if k not in (2, 7) else "plank_old"], 1.5 * MM, 1))
        made += [f.bolt("screw", np.array([x + by, at, FLOOR - drop - 0.6 * MM]), np.array([0, 0, 1.0]), pots["iron"], 7 * MM, 1.6 * MM, "cross") for by in (-0.045, 0.045) for at in (AHEAD - 0.05, BEHIND + 0.05)]
    for at in (-1.38, -1.66, -1.94):  # the bearers they are screwed to, on the floor
        low = float(floor_z(at)) - 1 * MM
        made.append(block("bearer", (0.940, 0.045, FLOOR - 13 * MM - low), (0, at, (FLOOR - 13 * MM + low) / 2), pots["plank_old"], 1 * MM, 1))
    # Strips of aluminium to slide on, and the edge over the sill
    made += [block("rail", (0.022, AHEAD - BEHIND - 0.10, 4 * MM), (x, (AHEAD + BEHIND) / 2, FLOOR + 1.6 * MM), pots["flute"], 1 * MM, 1) for x in (-0.36, 0.0, 0.36)]
    x = np.linspace(-0.585, 0.585, 15)
    y = CAR.tail_y(x, FLOOR)[0] + 0.030
    made.append(loft("edge", [np.c_[x, y + by, 0 * x + z] for by, z in ((0.040, FLOOR + 1.5 * MM), (0.006, FLOOR + 2.5 * MM), (0.0, FLOOR - 1 * MM), (0.0, FLOOR - 0.050))], pots["flute"], around=False, look=(0, -0.4, 1), smooth=40))
    return group("load_floor", made)


def walls(pots):
    """Black leatherette below the long window, from the bench to the doors, and the closing board behind the bench's back."""
    y = np.linspace(-1.035, -1.985, 24)
    rows = []
    # Over the wheel it ends on top of the arch, or one would see it from the street, as a plate behind the tyre.
    arch = CAR.lines()["arch_rear"]
    arch = arch[np.argsort(arch[:, 1])]
    near = np.linspace(-0.025, 0.025, 7)
    foot = np.maximum(FLOOR - 0.03, np.max([np.interp(y + by, arch[:, 1], arch[:, 2]) for by in near], 0) + 0.008)
    for z, by in ((foot, 0.040), (0.70, 0.038), (0.84, 0.040)):
        rows.append(np.c_[np.minimum(CAR.flank(y, np.broadcast_to(z, len(y))), CAR.flank(y, np.full(len(y), 0.86))) - by, y, np.broadcast_to(z, len(y))])
    # Above that the metal leans in to the foot of the window, and this with it.
    sill = [np.c_[CAR.cabin(y, np.full(len(y), 0.962)) - by, y, np.full(len(y), z)] for z, by in ((0.905, -0.002), (0.935, 0.006), (0.954, 0.016))]
    made = loft("load_wall_r", [*rows, *sill], pots["skin_black"], around=False, look=(-1, 0, 0), smooth=40)
    board = f.cornered([(-0.600, 0.545), (0.600, 0.545), (0.600, 0.905), (-0.600, 0.905)], 0.03, step=0.02)
    lean = lambda z, by: -1.118 - (z - 0.50) * math.tan(math.radians(20)) - 0.040 - by
    ring = lambda by, off: np.c_[board[:, 0] * (1 - by), lean(0.725 + (board[:, 1] - 0.725) * (1 - by * 2), off), 0.725 + (board[:, 1] - 0.725) * (1 - by * 2)]
    return [made, f.mirrored(made), loft("seat_board", [ring(0, 0.0), ring(0, 0.010), ring(0.006, 0.013)], pots["skin_black"], smooth=35)]


def cards(pots):
    """On the inner side of each rear door: a card below the window and a dark frame round the glass."""
    deep = -26 * MM
    low, high = 0.618, 0.955
    z = np.linspace(low, high, 9)
    def ring(by, off):
        line = np.concatenate([np.c_[np.full(2, 0.030 + by), [high - by, low + by]], np.c_[CAR.gate_x(z) - 0.030 - by, low + by + (z - low) * (high - low - 2 * by) / (high - low)]])
        return tail(line, deep - off)
    card = loft("gate_card_r", [ring(0, 0), ring(0, 2.5 * MM), ring(1.5 * MM, 3.5 * MM), ring(0.055, 3.5 * MM), ring(0.058, 2.6 * MM), ring(0.061, 3.5 * MM), ring(0.110, 3.5 * MM)], pots["skin_black"], look=(0, 1, 0), smooth=35)
    sides = CAR.gate_window
    reveal = f.framed("gate_reveal_r", sides, [CAR.n["window_gate"]["round"]] * 4, tail, np.array([(-2, -8), (1.0, -8), (1.0, -26), (-5, -29), (-16, -29), (-16, -26)]) * MM, pots["plastic"], step=0.03)
    pull = block("gate_pull_r", (0.130, 0.018, 0.024), (0.19, float(CAR.tail_y(0.19, 0.90)[0]) + 0.038, 0.915), pots["plastic"], 0.006)
    bar = [lathe("gate_bar", [(0, 0), (5 * MM, 0), (5 * MM, 0.60), (0, 0.60)], (0.018, float(CAR.tail_y(0.02, 0.62)[0]) + 0.036, 0.625), pots["steel"], (0, 0.005, 1), 10)]
    return [card, f.mirrored(card), reveal, f.mirrored(reveal), pull, f.mirrored(pull), *bar]


def sack(at, pots):
    """Sackcloth: it has slumped under its own weight, potatoes push it out from inside, and the string gathers it in folds."""
    round_ = np.linspace(0, math.tau, 72, endpoint=False)
    shape = np.array([(0.0005, 0.100), (0.003, 0.146), (0.014, 0.170), (0.040, 0.184), (0.080, 0.186), (0.120, 0.176), (0.160, 0.156), (0.195, 0.124), (0.220, 0.086), (0.237, 0.050), (0.246, 0.037), (0.255, 0.037), (0.268, 0.050), (0.285, 0.064), (0.302, 0.069)])
    far = np.r_[0, np.cumsum(np.linalg.norm(np.diff(shape, axis=0), axis=1))]
    fine = np.linspace(0, far[-1], 46)
    z, r = (np.interp(fine, far, shape[:, k]) for k in (0, 1))
    for _ in range(3):
        z[1:-1], r[1:-1] = (z[:-2] + 2 * z[1:-1] + z[2:]) / 4, (r[:-2] + 2 * r[1:-1] + r[2:]) / 4
    rng = np.random.default_rng(12)
    # Potatoes in rows like bricks, each a little out of its place
    knobs = [((k + 0.5 * (row % 2) + rng.uniform(-0.2, 0.2)) * math.tau / 15, 0.030 + 0.042 * row + rng.uniform(-0.009, 0.009), rng.uniform(0.027, 0.036), rng.uniform(0.007, 0.014)) for row in range(4) for k in range(15)]
    phase, rows = rng.uniform(0, math.tau, 6), []
    for h, wide in zip(z, r):
        out = np.full(len(round_), wide)
        push = [much * np.exp(-(np.hypot(np.angle(np.exp(1j * (round_ - a))) * 0.17, h - high) / size)**2 * 1.4) for a, high, size, much in knobs]
        out += np.sum(np.array(push)**3, axis=0)**(1 / 3)  # the cloth lies on the one that stands out most
        neck = np.exp(-((h - 0.250) / 0.045)**2)
        fold = np.sin(14 * round_ + phase[0] + 0.8 * np.sin(3 * round_ + phase[1])) + 0.5 * np.sin(23 * round_ + phase[2])
        out *= 1 + 0.070 * neck * fold * (0.45 if 0.243 < h < 0.258 else 1)
        out += 0.006 * np.sin(2 * round_ + phase[3]) * min(1, h / 0.05) * (h < 0.2)  # leaning to one side
        mouth = 0.008 * max(h - 0.27, 0) / 0.03 * np.sin(3 * round_ + phase[4])
        rows.append(np.c_[at[0] + 1.08 * out * np.cos(round_), at[1] + 0.92 * out * np.sin(round_) + 0.10 * max(h - 0.1, 0), at[2] + h + mouth])
    inner = [np.c_[rows[-1][:, :2] * (1 - by) + np.array([at[0], at[1] + 0.02]) * by, rows[-1][:, 2] - drop] for by, drop in ((0.05, 0.001), (0.30, 0.022), (0.60, 0.045))]
    return loft("sack", [*rows, *inner], pots["sack"], smooth=80, caps=True)


def junk(pots):
    """A sack of potatoes, a crate with two jars of pickles, a can and a shovel for the snow. All of it lower than the windows."""
    made = []
    t = np.linspace(0, math.tau, 28, endpoint=False)
    at = np.array([-0.325, -1.490, FLOOR])
    made.append(sack(at, pots))
    tie = np.c_[at[0] + 0.046 * np.cos(t), at[1] + 0.014 + 0.038 * np.sin(t), at[2] + 0 * t + 0.246]
    made.append(sweep("tie", tie, outline(-3 * MM, 3 * MM, -3 * MM, 3 * MM, 2 * MM, 1), pots["rope"], closed=True))
    # The crate
    x, y = 0.300, -1.440
    for z in (0.030, 0.085):
        for side in (-1, 1):
            made.append(block("slat", (0.360, 0.009, 0.040), (x, y + side * 0.125, FLOOR + z), pots["plank"], 0.001, 1))
            made.append(block("slat", (0.009, 0.241, 0.040), (x + side * 0.176, y, FLOOR + z), pots["plank"], 0.001, 1))
    made += [block("post", (0.020, 0.020, 0.110), (x + a * 0.160, y + b * 0.110, FLOOR + 0.056), pots["plank_old"], 0.001, 1) for a in (-1, 1) for b in (-1, 1)]
    made.append(block("bottom", (0.340, 0.235, 0.008), (x, y, FLOOR + 0.008), pots["plank_old"], 0.001, 1))
    jar = [(0, 0.0), (0.060, 0.0), (0.072, 0.010), (0.075, 0.030), (0.075, 0.165), (0.066, 0.190), (0.044, 0.208), (0.041, 0.212)]
    lid = [(0, 0.226), (0.042, 0.226), (0.045, 0.222), (0.045, 0.210), (0.041, 0.209)]
    for by, turn in ((-0.082, 0), (0.082, 1)):
        foot = np.array([x + by, y + 0.012 * turn, FLOOR + 0.013])
        made.append(lathe("jar", jar, foot, pots["jar"], (0, 0, 1), 28, smooth=50))
        made.append(lathe("lid", lid[::-1], foot, pots["lid"], (0, 0, 1), 28, smooth=35))
    # A can of petrol, flat against the left side
    made.append(loft("can", [(lambda l: np.c_[-0.520 + 0 * l[:, 0] + off, -1.800 + l[:, 0], FLOOR + 0.1605 + l[:, 1]])(outline(-0.115 + by, 0.115 - by, -0.160 + by, 0.160 - by, 0.03, 4)) for off, by in ((-0.062, 0.010), (-0.055, 0.0), (0.0, 0.0), (0.045, 0.0), (0.052, 0.010))], pots["can"], smooth=40))
    made.append(sweep("grip", curve([(-0.525, -1.745, FLOOR + 0.3135), (-0.525, -1.745, FLOOR + 0.345), (-0.525, -1.835, FLOOR + 0.345), (-0.525, -1.835, FLOOR + 0.3135)], 0.008), outline(-5 * MM, 5 * MM, -5 * MM, 5 * MM, 4 * MM, 2), pots["can"], up=(1, 0, 0), smooth=50))
    # The shovel lies across, its blade by the right wall
    a, b = np.array([-0.38, -1.905, FLOOR + 0.0150]), np.array([0.27, -1.700, FLOOR + 0.0560])
    made.append(sweep("shaft", np.linspace(a, b, 6), np.c_[np.cos(t[::3]), np.sin(t[::3])] * 15 * MM, pots["plank"], smooth=60))
    way = f.unit(b - a)
    across = np.array([-way[1], way[0], 0])
    blade = [b + way * s + np.outer(np.linspace(-1, 1, 9), across) * w + np.outer(np.linspace(-1, 1, 9)**2, (0, 0, 1)) * 0.028 - [0, 0, drop] for s, w, drop in ((-0.02, 0.060, 0.022), (0.02, 0.135, 0.034), (0.13, 0.150, 0.046), (0.245, 0.150, 0.056))]
    made.append(loft("blade", blade, pots["flute"], around=False, look=(0, 0, 1), smooth=50))
    return group("load_junk", made)


def make(pots):
    pots = paints(pots)
    return [*walls(pots), *cards(pots), junk(pots)]


# --- On the roof ------------------------------------------------------------------------------------------

def rack(metal, pots):
    """A frame of tube on six feet that are clamped into the gutter, slats across it, and a child's sledge tied on with a rope."""
    pots = paints(pots)
    t = np.linspace(0, math.tau, 12, endpoint=False)
    tube = lambda r: np.c_[np.cos(t), np.sin(t)] * r
    gutter = CAR.lines()["gutter"]
    roof = gutter[gutter[:, 2] > 1.25]
    edge = lambda y: np.array([np.interp(-y, -roof[::-1 if roof[0, 1] < roof[-1, 1] else 1][:, 1], roof[::-1 if roof[0, 1] < roof[-1, 1] else 1][:, k]) for k in (0, 2)])
    ahead, behind, half, high = -0.160, -1.740, 0.520, 1.500
    made = []
    for z, by in ((high, 0.0), (high + 0.085, 0.012)):
        ring = f.cornered([(-half - by, behind - by), (half + by, behind - by), (half + by, ahead + by), (-half - by, ahead + by)], 0.07, step=0.012)
        made.append(sweep("rail", np.c_[ring, np.full(len(ring), z)], tube(8.5 * MM), pots["plastic"], closed=True, smooth=60))
    for y in np.linspace(behind + 0.15, ahead - 0.15, 7):
        made.append(sweep("slat", np.array([(-half, y, high), (0, y, high + 2 * MM), (half, y, high)]), outline(-13 * MM, 13 * MM, -4 * MM, 4 * MM, 2 * MM, 2), pots["plastic"], smooth=40))
    for side in (-1, 1):
        for y in (behind + 0.16, (behind + ahead) / 2, ahead - 0.16):
            x, z = edge(y)
            path = curve([(side * (x + 6.5 * MM), y, z - 3 * MM), (side * (x + 8 * MM), y, z + 0.030), (side * (x - 0.018), y, z + 0.075), (side * half, y, high)], 0.010)
            made.append(sweep("leg", path, outline(-14 * MM, 14 * MM, -3.5 * MM, 3.5 * MM, 2 * MM, 2), pots["plastic"], up=(side, 0, 0.3), smooth=50))
            made.append(f.bolt("screw", np.array([side * (x + 13 * MM), y, z + 0.022]), np.array([side, 0, 0.0]), pots["alloy"], 11 * MM, 9 * MM))
        for y in np.linspace(behind + 0.10, ahead - 0.10, 6):
            made.append(sweep("post", np.array([(side * half, y, high), (side * (half + 0.006), y, high + 0.045), (side * (half + 0.012), y, high + 0.085)]), tube(5.5 * MM), pots["plastic"], smooth=60))
    for end, y in ((-1, behind), (1, ahead)):
        made += [sweep("post", np.array([(x, y, high), (x, y + end * 0.006, high + 0.045), (x, y + end * 0.012, high + 0.085)]), tube(5.5 * MM), pots["plastic"], smooth=60) for x in (-0.25, 0.25)]
    return [group("rack", made)]


def sledge(pots):
    """Steel runners bent up in front and five painted laths: every yard had it. It lies a little askew."""
    pots = paints(pots)
    t = np.linspace(0, math.tau, 10, endpoint=False)
    tube = np.c_[np.cos(t), np.sin(t)] * 7 * MM
    made, foot = [], 1.500 + 11 * MM
    for x in (-0.145, 0.145):
        path = curve([(x, -0.400, foot), (x, 0.240, foot), (x, 0.330, foot + 0.030), (x, 0.372, foot + 0.100), (x, 0.340, foot + 0.165), (x, 0.270, foot + 0.185), (x, -0.370, foot + 0.185)], 0.02)
        made.append(sweep("runner", path, tube, pots["steel"], up=(1, 0, 0), smooth=60))
        made += [sweep("leg", np.array([(x, y, foot), (x * 0.99, y, foot + 0.09), (x * 0.97, y, foot + 0.185)]), tube * 0.8, pots["steel"], up=(1, 0, 0), smooth=60) for y in (-0.340, -0.060, 0.200)]
    for y in (-0.340, -0.060, 0.200):
        made.append(sweep("across", np.array([(-0.142, y, foot + 0.180), (0, y, foot + 0.180), (0.142, y, foot + 0.180)]), tube * 0.8, pots["steel"], up=(0, 1, 0), smooth=60))
    for k, x in enumerate(np.linspace(-0.128, 0.128, 5)):
        made.append(block("lath", (0.046, 0.680, 0.012), (x, -0.050, foot + 0.1905), pots["enamel" if k % 2 == 0 else "plank"], 0.003, 2))
    # The rope: twice over it and down to the rack
    for y in (-0.230, 0.110):
        over = curve([(-0.45, y - 0.01, 1.494), (-0.19, y, foot + 0.19), (-0.13, y, foot + 0.2005), (0.13, y, foot + 0.2005), (0.19, y, foot + 0.19), (0.45, y + 0.02, 1.494)], 0.02)
        made.append(sweep("rope", over, tube * 0.55, pots["rope"], up=(0, 1, 0), smooth=60))
    one = group("sledge", made)
    turn = math.radians(5)
    p = np.array([v.co[:] for v in one.data.vertices])
    one.data.vertices.foreach_set("co", (np.c_[p[:, 0] * math.cos(turn) - p[:, 1] * math.sin(turn), p[:, 0] * math.sin(turn) + p[:, 1] * math.cos(turn), p[:, 2]] + [0.06, -0.93, 0]).ravel())
    one.data.update()
    return [one]


def outside(metal, pots):
    return [*rack(metal, pots), *sledge(pots)]


lining.END = -2.2
lining.shelf = lambda pots: boards(paints(pots))
saloon = lining.make
lining.make = lambda pots: [one for one in saloon(pots) if not one.name.startswith("quarter_")] + make(pots)
