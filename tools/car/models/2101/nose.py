"""The face of the 21011: headlamps, turn lamps, side lamps, the grille with our badge, bumper and plate.

    make(metal, paints) -> its parts, both sides. `metal` is a shapes.Metal: every part asks it where the body is.

Where a measure comes from stands in docs/cars/2101/parts.md. Lines that the metal shares come from skeleton.py.
"""
import math
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HERE, "..", "..", "blender"), HERE]
import badge  # noqa: E402
import factory as f  # noqa: E402
import face as face_  # noqa: E402
import kit  # noqa: E402
from ends import STRIP, bar, face, number_plate  # noqa: E402
from shapes import beside, block, group, lathe, loft, outline, solid, sweep, unit  # noqa: E402
from skeleton import Skeleton  # noqa: E402

MM = 0.001
CAR = Skeleton()
LINES = CAR.lines()


# --- Headlamp ---------------------------------------------------------------------------------------------
# Drawn upright round an axis, with y as it is in the car, and leant back to the nose at the end.

LAMP_X, _, LAMP_Z = CAR.n["ring"]["middle"]
RING = CAR.n["ring"]["radius"] / 0.1130  # the ring was drawn 226 mm wide
GLASS, GLASS_RIM = 0.0858 * RING, 1.6845  # radius of the glass, and how far forward its rim lies


def dome(r):
    """The front of the glass, further out in its middle."""
    return GLASS_RIM + 0.0155 * (1 - (r / GLASS)**2)


def leaning(made):
    up, inner = np.tan(np.radians(CAR.n["ring"]["lean"]))
    p = np.array([v.co[:] for v in made.data.vertices])
    p[:, 1] += up * (p[:, 2] - LAMP_Z) - inner * (p[:, 0] - LAMP_X)
    made.data.vertices.foreach_set("co", p.ravel())
    made.data.update()
    return made


def ribbed_glass(paint):
    """Upright ribs, finer in the middle, inside a smooth band. On the outside, where they show also in the game."""
    field, pitch = 0.0775 * RING, 0.0036
    x = np.arange(0, 0.072 * RING, pitch / 4)
    x = np.r_[x, field * np.cos(np.linspace(np.arccos(0.0735 * RING / field), 0, 6))]
    x = np.r_[-x[:0:-1], x]
    x[0], x[-1] = -field, field
    s = np.array([-1, -0.93, -0.75, -0.5, -0.30, -0.27, -0.1, 0.1, 0.3, 0.55, 0.8, 0.94, 1])
    high = np.sqrt(np.maximum(field**2 - x**2, 0))
    grid = np.stack([np.broadcast_to(x[:, None], (len(x), len(s))), high[:, None] * s], -1)
    r = np.linalg.norm(grid, axis=2)
    deep = 0.00055 * np.clip((field - r) / 0.006, 0, 1) * (1 - np.abs(np.sin(np.pi * grid[..., 0] / pitch)))
    step = 0.0007 * np.clip((field - r) / 0.01, 0, 1) * (grid[..., 1] < -0.021)  # the lower field is a little thicker
    n, m = grid.shape[:2]
    corners = np.stack([LAMP_X + grid[..., 0], dome(r) - deep + step, LAMP_Z + grid[..., 1]], -1).reshape(-1, 3).tolist()
    faces = [(i * m + j, i * m + j + 1, (i + 1) * m + j + 1, (i + 1) * m + j) for i in range(n - 1) for j in range(m - 1)]
    rim = [i * m for i in range(n)] + [i * m + m - 1 for i in range(n - 2, 0, -1)]  # round the field against the clock
    turn = np.array([math.atan2(grid[i // m, i % m, 1], grid[i // m, i % m, 0]) for i in rim])
    last = rim
    for radius, y in ((0.0805 * RING, dome(0.0805 * RING)), (0.0845 * RING, dome(0.0845 * RING)), (GLASS, GLASS_RIM - 0.0015), (GLASS, GLASS_RIM - 0.006), (0.083 * RING, GLASS_RIM - 0.006),
                      (0.060, dome(0.060) - 0.0035), (0.030, dome(0.030) - 0.0035)):
        now = list(range(len(corners), len(corners) + len(rim)))
        corners += [(LAMP_X + radius * math.cos(t), y, LAMP_Z + radius * math.sin(t)) for t in turn]
        faces += [(last[k], last[(k + 1) % len(rim)], now[(k + 1) % len(rim)], now[k]) for k in range(len(rim))]
        last = now
    corners.append((LAMP_X, dome(0) - 0.0035, LAMP_Z))
    faces += [(last[k], last[(k + 1) % len(rim)], len(corners) - 1) for k in range(len(rim))]
    made = kit.thing("glass", corners, faces, paint, None)
    solid(made)
    made.data.set_sharp_from_angle(angle=math.radians(40))
    return made


def headlamp(metal, paints):
    at = (LAMP_X, 0, LAMP_Z)
    wide = lambda line: [(r * RING, y) for r, y in line]
    # From outside to inside: a flat outer band, the crest, a wide funnel with a fine step before the glass.
    ring = kit.rounded([(0.1130, 1.6440), (0.1130, 1.6935), (0.1118, 1.6998), (0.1085, 1.7040), (0.1062, 1.7032), (0.1025, 1.6975), (0.0965, 1.6920), (0.0915, 1.6890), (0.0893, 1.6850), (0.0886, 1.6740)], 0.0030, 2)
    ring = lathe("ring_head_r", wide([*ring, (0.0886, 1.6675), (0.1100, 1.6640), (0.1100, 1.6440)]), at, paints["chrome"], steps=84, closed=True, smooth=50)
    # Between ring and glass lies a thin dark gap. A wire holds the glass in the bowl.
    gap = lathe("gap", wide([(0.0888, 1.6735), (0.0888, 1.6755), (0.0838, 1.6765), (0.0838, 1.6745)]), at, paints["under"], steps=64, closed=True)
    wire = lathe("wire", wide([(0.0866 + 0.0011 * math.cos(t), 1.6825 + 0.0011 * math.sin(t)) for t in np.linspace(0, math.tau, 6, endpoint=False)]), at, paints["chrome"], steps=64, closed=True)
    pot = lathe("pot", wide([(0.1080, 1.6660), (0.1080, 1.6300), (0.0600, 1.5780), (0.0, 1.5780)]), at, paints["under"], steps=48, look=(0, 1, 0))
    r = np.linspace(0.0842, 0.016, 14)
    bowl = lathe("bowl", wide([(a, 1.600 + (a / 0.0842)**2 * 0.0775) for a in r]), at, paints["mirror"], steps=64, look=(0, 1, 0))
    seat = lathe("seat", [(0.0165, 1.596), (0.0165, 1.6045), (0.0090, 1.6050), (0.0090, 1.6100), (0.0, 1.6100)], at, paints["alloy"], steps=24)
    bulb = lathe("bulb_head_r", kit.rounded([(0.0062, 1.609), (0.0068, 1.622), (0.0085, 1.632), (0.0072, 1.641), (0.0, 1.644)], 0.004, 3), at, paints["bulb"], steps=20)
    # The cap before the bulb, on two arms: on p326 it is what one sees in the middle of the glass.
    cap = lathe("cap", kit.rounded([(0.0105, 1.6440), (0.0108, 1.6535), (0.0085, 1.6580), (0.0, 1.6590)], 0.003, 3), at, paints["mirror"], steps=24)
    arms = [sweep("arm", [(LAMP_X + s * 0.0095, 1.6470, LAMP_Z), (LAMP_X + s * 0.030, 1.6350, LAMP_Z), (LAMP_X + s * 0.0505, 1.6262, LAMP_Z)], outline(-0.0006, 0.0006, -0.0025, 0.0025, 0.0004, 1), paints["mirror"]) for s in (1, -1)]
    glass = group("lamp_head_r", [ribbed_glass(paints["lens"])])
    ring, housing, *rest = [leaning(one) for one in (ring, group("housing_head_r", [gap, wire, pot]), group("reflector_head_r", [bowl, seat, cap, *arms]), bulb, glass)]
    # Three screws carry the bowl on the back of the metal, and turning them aims the lamp.
    screws = []
    for angle in np.radians([90, 210, 330]):
        x, z = LAMP_X + 0.1012 * math.cos(angle), LAMP_Z + 0.1012 * math.sin(angle)
        y = metal.front(x, z)[0]
        screws.append(lathe("screw", [(0.0, y - 0.0005), (0.0030, y - 0.0005), (0.0030, 1.640), (0.0, 1.640)], (x, 0, z), paints["under"], steps=10))
    return [ring, group("housing_head_r", [housing, *screws]), *rest]


# --- Turn lamps and side lamps ----------------------------------------------------------------------------

def turn_lamp(metal, paints):
    """A flat amber cover on a grey wedge. The metal falls away to the side of the car and the lamp looks ahead, so its
    housing is next to nothing at the inner end and deep at the outer one. p353, p358 and p019 show it from close by."""
    x0, x1, z0, z1 = 0.5285, 0.6395, 0.4880, 0.5405
    skin = lambda line: metal.front(line[:, 0], line[:, 1])
    inner = float(metal.front(x0, (z0 + z1) / 2)[0])
    plane = lambda x: inner + 9 * MM - 0.030 * (x - x0)

    def row(by, r, y, outer=0.0):
        """`outer` makes the foot wider on the side where it is deep: its walls lean, or it would stay in its mould."""
        line = outline(x0 - by, x1 + by, z0 - by, z1 + by, r, 4)
        share = np.clip((line[:, 0] - x0) / (x1 - x0), 0, 1)
        line[:, 0] += outer * share
        line[:, 1] += outer * 0.45 * share * np.sign(line[:, 1] - (z0 + z1) / 2)
        return np.stack([line[:, 0], y(line), line[:, 1]], 1)
    face_ = lambda off: lambda line: plane(line[:, 0]) + off
    on = lambda off: lambda line: skin(line) + off
    seal = loft("seal", [row(5 * MM, 7 * MM, on(-3 * MM), 7 * MM), row(5 * MM, 7 * MM, on(1.6 * MM), 7 * MM), row(3.4 * MM, 6 * MM, on(2.2 * MM), 7 * MM), row(1 * MM, 5 * MM, on(2.0 * MM), 7 * MM)], paints["rubber"], look=(0, 1, 0), caps=False)
    foot = loft("foot", [row(3.4 * MM, 6 * MM, on(0.5 * MM), 7 * MM), row(3.0 * MM, 6 * MM, on(2.4 * MM), 6.6 * MM), row(1.6 * MM, 4 * MM, face_(-1.2 * MM)), row(0.6 * MM, 3.4 * MM, face_(0)),
                         row(-1.2 * MM, 2.4 * MM, face_(0)), row(-1.6 * MM, 2.2 * MM, face_(-0.6 * MM)), row(-1.6 * MM, 2.2 * MM, face_(-5 * MM))], paints["alloy"], look=(0, 1, 0), caps=False, smooth=30)
    back = loft("back", [row(-1.2 * MM, 2.2 * MM, face_(-4.6 * MM)), row(-26.2 * MM, 0.1 * MM, face_(-4.6 * MM))], paints["mirror"], look=(0, 1, 0), caps=False)
    lens = [row(-1.9 * MM, 2 * MM, face_(-2.6 * MM)), row(-1.9 * MM, 2 * MM, face_(1.2 * MM)), row(-2.4 * MM, 2 * MM, face_(2.0 * MM)), row(-3.6 * MM, 2 * MM, face_(2.4 * MM)), row(-14 * MM, 1 * MM, face_(2.7 * MM))]
    lens = loft("lamp_turn_r", lens, paints["turn"], smooth=30)
    # Fine upright ribs on its inner side: they stiffen the cover and break the light
    many = 26
    xs, rows = np.linspace(x0 + 4 * MM, x1 - 4 * MM, 2 * many + 1), []
    for k, x in enumerate(xs):
        y = float(plane(x)) - (2.7 if k % 2 else 3.5) * MM
        rows.append([(x, y, z0 + 4 * MM), (x, y, z1 - 4 * MM)])
    ribs = loft("ribs", rows, paints["side"], around=False, caps=False, look=(0, 1, 0), smooth=None)
    screws = []
    for x, z in ((x0 + 10 * MM, z0 + 12 * MM), (x1 - 10 * MM, z0 + 10 * MM)):
        screws.append(f.bolt("screw", (x, float(plane(x)) + 2.5 * MM, z), (0.03, 1, 0), paints["iron"], 6.6 * MM, 1.8 * MM, "cross"))
        screws.append(block("slot", (4.2 * MM, 0.5 * MM, 0.9 * MM), (x, float(plane(x)) + 4.2 * MM, z), paints["under"], 0))
    return [group("housing_turn_r", [seal, foot, back]), group("lamp_turn_r", [lens, ribs]), group("screws_turn_r", screws)]


def side_lamp(metal, paints):
    """Small and round, high on the wing: a chrome cone with an amber cap that has a flat step in its middle."""
    y, z = 1.609, 0.758
    at = np.array([metal.side(y, z)[0], y, z])
    way = metal.out(at)[0]
    cone = lathe("housing_side_r", kit.rounded([(0.0180, -0.006), (0.0180, 0.0014), (0.0172, 0.0030), (0.0158, 0.0062), (0.0146, 0.0066), (0.0140, 0.0050), (0.0140, -0.004)], 0.001, 2), at, paints["chrome"], way, 36)
    cap = lathe("lamp_side_r", kit.rounded([(0.0142, 0.0035), (0.0136, 0.0075), (0.0118, 0.0102), (0.0082, 0.0112), (0.0078, 0.0124), (0.0060, 0.0128), (0.0, 0.0129)], 0.0012, 3), at, paints["side"], way, 36, smooth=30)
    return [cone, cap]


# --- Grille -----------------------------------------------------------------------------------------------

G = CAR.n["grille"]
SLATS = np.linspace(G["top"] - 0.0275, G["low"] + 0.0300, 7)
BARS, PITCH = 19, 0.0497


def grille_front(x, z):
    """How far forward the front of the grille lies: nearly flat, leaning back below."""
    y, sweep_, lean = G["plane"]
    return y + sweep_ * np.asarray(x, float)**2 + lean * (np.asarray(z, float) - 0.563)


def grille_sides():
    """Its outline, one side after the other: above, round the right lamp, the cut corner, below, and back on the left."""
    line = LINES["grille"][:, [0, 2]]
    top, low = np.flatnonzero(line[:, 1] > G["top"] - 1e-6), np.flatnonzero(line[:, 1] < G["low"] + 1e-6)
    corner = int(np.abs(line[:, 1] - G["corner"][1]).argmin())
    right = [line[top[-1]:corner + 1], line[corner:low[0] + 1]]
    over = [[-line[top[-1], 0], G["top"]], [0, G["top"]], [line[top[-1], 0], G["top"]]]
    under = [[line[low[0], 0], G["low"]], [0, G["low"]], [-line[low[0], 0], G["low"]]]
    return [np.array(over), *right, np.array(under), *[one[::-1] * [-1, 1] for one in right[::-1]]]


def grille(paints):
    """One casting: a frame, seven slats, bright and unbroken, and nineteen thin uprights a little further back."""
    sides = grille_sides()
    chart = lambda xz, high=0.0: np.stack([xz[:, 0], grille_front(xz[:, 0], xz[:, 1]) + high, xz[:, 1]], 1)
    section = [(0, -16), (0, -1.6), (1.2, -0.2), (3, 0), (7, -0.5), (7.8, -1.4), (7.8, -6), (6, -6.5), (6, -16)]
    out = [f.framed("frame", sides, [1.5 * MM] * len(sides), chart, np.array(section) * MM, paints["chrome"], smooth=40, step=0.05)]
    within = beside(f.ring(sides, [1.5 * MM] * len(sides), 0, step=0.01))
    if "fin" in CAR.n:
        return [group("grille", out + face_.roof_slats(chart, within, paints, G["low"], G["top"]))]
    lean = G["plane"][2]
    slat = np.array([(-0.015, 0.0020), (-0.0060, 0.0036), (-0.0012, 0.0045), (-0.0002, 0.0041), (0.0004, 0.0010), (0.0, -0.0040), (-0.0010, -0.0045), (-0.0060, -0.0036), (-0.015, -0.0020)])
    for z in SLATS:
        x = np.linspace(0.40, 0.56, 1601)
        end = x[within(np.c_[x, 0 * x + z]) < -4 * MM][-1]
        x = np.linspace(-end, end, 15)
        out.append(sweep("slat", chart(np.c_[x, 0 * x + z]), slat, paints["chrome"], up=(0, lean, 1), smooth=40))
    for k in range(BARS):
        x = (k - BARS // 2) * PITCH
        z = np.linspace(G["low"], G["top"], 200)
        z = z[within(np.c_[0 * z + x, z]) < -4 * MM]
        out.append(sweep("bar", chart(np.c_[[x, x, x], np.linspace(z[0], z[-1], 3)], -0.0110), outline(-0.0010, 0.0010, -0.0100, 0.0, 0.0004, 1), paints["chrome"], up=(0, 1, 0), smooth=40))
    # Small ears with screws hold it from behind.
    for x in (-0.375, 0.0, 0.375):
        z = SLATS[0] + 8 * MM
        y = float(grille_front(x, z)) - 0.0120
        out.append(block("ear", (0.013, 0.0016, 0.026), (x, y, z), paints["chrome"], 0.0004, 1))
        out.append(f.bolt("screw", (x, y + 0.8 * MM, z - 0.002), (0, 1, 0), paints["iron"], 7 * MM, 2.4 * MM, "cross"))
    return [group("grille", out)]


def our_badge(paints):
    """The barn in the grille, a little above the middle, its box half before the slats, which end at its sides."""
    made = badge.badge(quick=True)
    for one, paint in zip(made, ("chrome", "enamel", "chrome")):
        one.data.materials.clear()
        one.data.materials.append(paints[paint])
    whole = group("badge", made)
    lean, z = math.atan(G["plane"][2]) * 0.8, 0.6720
    # It looks along -Y, so turn it round, and lean it as the grille leans.
    p = np.array([v.co[:] for v in whole.data.vertices]) * [-1, -1, 1]
    p = np.stack([p[:, 0], p[:, 1] * math.cos(lean) + p[:, 2] * math.sin(lean), p[:, 2] * math.cos(lean) - p[:, 1] * math.sin(lean)], 1)
    p += [0, float(grille_front(0, z)) - 0.0138, z]
    whole.data.vertices.foreach_set("co", p.ravel())
    whole.data.update()
    return [whole]


def quilt(paints):
    """The blanket that keeps the engine warm: sewn in diamonds, 90 mm wide, and hung a little crooked."""
    x, z = np.meshgrid(np.linspace(-0.470, 0.470, 95), np.linspace(G["low"] - 0.004, G["top"] - 0.012, 23), indexing="ij")
    u, v = (x + z * 1.35 + 0.012) / 0.090, (x - z * 1.35 - 0.02) / 0.090
    puff = np.minimum(np.abs(np.sin(np.pi * u)), np.abs(np.sin(np.pi * v)))**0.6
    y = grille_front(x, z) - 0.064 + 0.011 * puff + 0.004 * np.sin(x * 9 + 1) * np.cos(z * 14) + 0.0025 * np.sin(x * 41 + z * 30)
    edge = np.minimum(1, np.minimum(0.475 - np.abs(x), np.minimum(z - z.min() + 0.005, z.max() + 0.005 - z)) / 0.008)
    return [loft("quilt", np.stack([x, y - (1 - edge) * 0.030, z], 2), paints["quilt"], around=False, look=(0, 1, 0), smooth=None)]


# --- Bumper and plate --------------------------------------------------------------------------------------

BLADE = [(-0.058, 0.4775), (-0.045, 0.4800), (-0.031, 0.4785), (-0.0185, 0.4735), (-0.0090, 0.4655), (-0.0030, 0.4555), (0.0, 0.4440), (0.0004, 0.4350), (0.0, 0.4100), (-0.0018, 0.4048), (-0.0070, 0.4020), (-0.0160, 0.4008), (-0.0340, 0.4000)]
RUBBER = [(-0.0012, 0.4350), (0.0085, 0.4340), (STRIP - 0.0008, 0.4270), (STRIP, 0.4240), (STRIP, 0.4100), (STRIP - 0.0025, 0.4060), (0.0080, 0.4040), (-0.0012, 0.4040)]
PATH = [(0.0, 1.7970), (0.10, 1.7962), (0.20, 1.7940), (0.30, 1.7895), (0.40, 1.7830), (0.50, 1.7740), (0.60, 1.7625), (0.68, 1.7490), (0.728, 1.7350), (0.758, 1.7130), (0.776, 1.6850), (0.7855, 1.6500), (0.7895, 1.6200), (0.7905, 1.5980)]


def bumper(metal, paints):
    half = face(PATH)
    blade, *strips = bar(half, BLADE, RUBBER, 0.436, paints)
    # A holder of flat steel on each side, from the frame to the back of the blade.
    x = 0.43
    y = float(np.interp(x, half[:, 0], half[:, 1]))
    back = float(metal.front(x, 0.44)[0])
    holder = [block("holder", (0.045, y - back + 0.010, 0.006), (x, (y + back) / 2 - 0.0100, 0.4380), paints["under"], 0.001, 1),
              block("holder", (0.045, 0.006, 0.046), (x, y - 0.0052, 0.4240), paints["under"], 0.001, 1)]
    return [group("bumper_front", [blade]), group("bumper_front_rubber", strips), group("bumper_front_holder_r", holder)]


def front_plate(paints):
    those, mid, up, out = number_plate(paints, (0, 1.7915, 0.4055), (0, 1.7560, 0.2875))
    for s in (1, -1):  # two strips of steel up to the lower lip of the bumper
        path = np.array([mid + up * -0.02 - out * 0.0050, mid + up * 0.045 - out * 0.0050, mid + up * 0.058 - out * 0.012, (0, 1.7560, 0.3965)]) + [s * 0.17, 0, 0]
        those.append(sweep("strap", path, outline(-0.010, 0.010, -0.0015, 0.0015, 0.0004, 1), paints["under"], up=np.array([out, out, unit(out + [0, 0, 0.5]), (0, 0, 1)])))
    return [group("plate_front", those)]


def make(metal, paints):
    pairs = headlamp(metal, paints)
    pairs += [*face_.corner_lamp(metal, paints), *face_.intake(metal, paints)] if "fin" in CAR.n else [*turn_lamp(metal, paints), *side_lamp(metal, paints)]
    blade, rubber, holder = bumper(metal, paints)
    pairs.append(holder)
    return [*pairs, *[f.mirrored(one) for one in pairs], *grille(paints), *our_badge(paints), *quilt(paints), blade, rubber, *front_plate(paints)]
